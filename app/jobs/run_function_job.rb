class RunFunctionJob < ApplicationJob
  queue_as :default

  # Perform the durable execution of a given function class.
  #
  # function_class_name - String name of the Function subclass (e.g. "HelloWorld").
  # event               - Hash payload that triggered the function.
  # run_id              - A unique identifier for this function invocation (defaults
  #                       to a random UUID). Helps correlate retries/logs.
  # crash_after_step    - Integer index (1-based) to simulate a crash immediately
  #                       after that step has completed (test-only helper).
  # attempts            - Internal retry counter used for exponential back-off when
  #                       flow-control limits are hit. Must start at 0.
  def perform(function_class_name, event:, run_id: SecureRandom.uuid, crash_after_step: nil, attempts: 0)
    function_class = function_class_name.constantize
    ctx           = DurableSteps::Context.new(event: event, run_id: run_id)

    # ---------------------------------------------------------------------
    # Flow-Control evaluation (concurrency keys & throttle windows)
    # ---------------------------------------------------------------------
    flow_policy = nil
    flow_policy_allowed = false
    begin
      concurrency_opts = function_class._concurrency_options
      throttle_opts    = function_class._throttle_options

      if concurrency_opts.present? || throttle_opts.present?
        # Determine the key from the event payload.
        key_expr = concurrency_opts[:key] || throttle_opts[:key]
        key_value = ctx.event[key_expr.to_s]

        unless key_value
          raise ArgumentError, "Flow-control key '#{key_expr}' missing in event payload"
        end

        flow_policy = DurableSteps::FlowControlPolicy.new(function: function_class, key: key_value)
        reason = flow_policy.evaluate!

        if reason != DurableSteps::FlowControlPolicy::REASON_ALLOW
          # Defer the run with exponential back-off instead of executing.
          base    = 5.seconds
          period  = throttle_opts[:period] if reason == :throttle
          delay   = DurableSteps::Backoff.delay(attempts: attempts, base: base, cap: period)

          Rails.logger.info("[flow_control.block] reason=#{reason} key=#{key_value} run_id=#{run_id} defer_for=#{delay}")

          self.class.set(wait: delay).perform_later(function_class_name,
                                                   event: event,
                                                   run_id: run_id,
                                                   crash_after_step: crash_after_step,
                                                   attempts: attempts + 1)
          return # early exit – do not execute steps
        else
          flow_policy_allowed = true
        end
      end

    rescue => e
      # Fail fast if policy evaluation blew up for unexpected reason.
      Rails.logger.error("[flow_control.error] #{e.class}: #{e.message}")
      raise
    end

    function_class._steps.each_with_index do |step, idx|
      step_name = step[:name]
      cache_key = cache_key_for(run_id, step_name)

      # Skip if step result already cached.
      if (cached_result = Rails.cache.read(cache_key))
        DurableSteps.with_tags(run_id: run_id, step_id: step_name) do
          Rails.logger.info("[skip] cached result found")
        end
        next
      end

      DurableSteps.with_tags(run_id: run_id, step_id: step_name) do
        Rails.logger.info("[start] executing step")
      end

      # Execute the step block in the context of the function instance.
      function_instance = function_class.new
      result = function_instance.instance_exec(ctx, &step[:block])

      # Persist the result so future retries resume after this point.
      Rails.cache.write(cache_key, result)

      DurableSteps.with_tags(run_id: run_id, step_id: step_name) do
        Rails.logger.info("[finish] step complete")
      end

      # Simulate crash after specified step (used by integration specs).
      if crash_after_step && (idx + 1) == crash_after_step.to_i
        raise "Simulated crash after step #{step_name} (#{idx + 1})"
      end
    end
  ensure
    # Decrement in-flight counter when run completes, regardless of success.
    flow_policy&.complete! if flow_policy_allowed
  end

  private

  def cache_key_for(run_id, step_name)
    "durable_steps:#{run_id}:#{step_name}"
  end
end