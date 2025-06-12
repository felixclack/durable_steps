require "securerandom"

class RunFunctionJob < ApplicationJob
  queue_as :default

  # Perform the durable execution of a given function class.
  #
  # Each invocation of this job is responsible for executing **at most one step**.
  # When additional steps remain, we enqueue a *continuation* (a fresh instance of
  # this job) with an incremented `step_index` so that the run can be resumed
  # safely even if the process crashes between steps.
  #
  # Arguments
  # function_class_name - String. The constantised class name that includes
  #                       DurableSteps::Function.
  # event               - Hash. The triggering event payload.
  # run_id              - String. Stable id for this run used for log correlation
  #                       and memoisation key-namespacing.
  # step_index          - Integer. Zero-based index of the step to execute. The
  #                       default (0) starts at the first step.
  # crash_after_step    - Integer (test-only). When provided, we raise a runtime
  #                       error once that 1-based step number has finished to
  #                       simulate a hard crash so that specs can verify resume
  #                       behaviour.
  def perform(
    function_class_name,
    event:,
    run_id: SecureRandom.uuid,
    step_index: 0,
    crash_after_step: nil
  )
    function_class = function_class_name.constantize
    steps          = function_class._steps

    # Guard: nothing to do if the requested step index is beyond the total steps
    return if step_index >= steps.size

    step          = steps[step_index]
    step_name     = step[:name]

    ctx = DurableSteps::Context.new(event: event, run_id: run_id)

    DurableSteps.with_tags(run_id: run_id, step_id: step_name) do
      Rails.logger.info("[entry] RunFunctionJob step ##{step_index} (#{step_name})")
    end

    # Retrieve memoised result or execute the step block.
    function_instance = function_class.new
    result = ctx.memoize(step_name) do
      DurableSteps.with_tags(run_id: run_id, step_id: step_name) do
        Rails.logger.info("[start] executing step")
      end

      function_instance.instance_exec(ctx, &step[:block])
    end

    DurableSteps.with_tags(run_id: run_id, step_id: step_name) do
      Rails.logger.info("[finish] step complete")
    end

    # Simulate crash for test-only scenarios *after* memoisation took place so
    # that resume behaviour can be validated.
    if crash_after_step && (step_index + 1) == crash_after_step.to_i
      raise "Simulated crash after step #{step_name} (#{step_index + 1})"
    end

    # Enqueue continuation for the next step when any remain.
    next_step_index = step_index + 1
    if next_step_index < steps.size
      self.class.perform_later(
        function_class_name,
        event: event,
        run_id: run_id,
        step_index: next_step_index
      )
    end
  end
end