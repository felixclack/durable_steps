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
  def perform(function_class_name, event:, run_id: SecureRandom.uuid, crash_after_step: nil, attempts: 0)
    function_class = function_class_name.constantize
    ctx = DurableSteps::Context.new(event: event, run_id: run_id)
    checkpoint = DurableSteps::Checkpoint.new(run_id: run_id, function_class: function_class)

    policy_key = event[function_class._concurrency_options[:key]] if function_class._concurrency_options[:key]
    policy = FlowControlPolicy.new(function: function_class, key: policy_key)

    case policy.evaluate!
    when :concurrency, :throttle
      delay = DurableSteps::Backoff.retry_in(attempts, policy.send(:instance_variable_get, :@period))
      self.class.set(wait: delay).perform_later(function_class_name, event:, run_id:, crash_after_step:, attempts: attempts + 1)
      return
    end

    begin
      # Resume from the next uncompleted step
      start_index = checkpoint.next_step_index

      DurableSteps.with_tags(run_id: run_id, function_id: function_class._function_id) do
        if start_index > 0
          Rails.logger.info("[resume] Resuming from step #{start_index + 1} of #{function_class._steps.length}")
        else
          Rails.logger.info("[start] Starting new function execution")
        end
      end

      function_class._steps[start_index..].each_with_index do |step, relative_idx|
        idx = start_index + relative_idx
        step_name = step[:name]

        # Skip if already completed (defensive check)
        if checkpoint.step_completed?(step_name)
          DurableSteps.with_tags(run_id: run_id, step_id: step_name) do
            Rails.logger.info("[skip] Step already completed")
          end
          next
        end

        ctx.memoize(step_name) do
          DurableSteps.with_tags(run_id: run_id, step_id: step_name) do
            ActiveSupport::Notifications.instrument("durable_steps.step", run_id:, step: step_name) do
              Rails.logger.info("[start] executing step")
              function_class.new.instance_exec(ctx, &step[:block])
            end
          end
        end

        # Mark step as completed after successful execution
        checkpoint.complete_step(step_name)

        DurableSteps.with_tags(run_id: run_id, step_id: step_name) do
          Rails.logger.info("[finish] step complete")
        end

        # Simulate crash after specified step (used by integration specs).
        if crash_after_step && (idx + 1) == crash_after_step.to_i
          raise "Simulated crash after step #{step_name} (#{idx + 1})"
        end
      end

      DurableSteps.with_tags(run_id: run_id, function_id: function_class._function_id) do
        Rails.logger.info("[complete] All steps completed successfully")
      end
    ensure
      policy.complete!
    end
  end
end
