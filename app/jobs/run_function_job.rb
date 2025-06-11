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
  def perform(function_class_name, event:, run_id: SecureRandom.uuid, crash_after_step: nil)
    function_class = function_class_name.constantize
    ctx           = DurableSteps::Context.new(event: event, run_id: run_id)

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
  end

  private

  def cache_key_for(run_id, step_name)
    "durable_steps:#{run_id}:#{step_name}"
  end
end