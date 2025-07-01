module DurableSteps
  # Checkpoint manages the state of function execution,
  # tracking which steps have been completed and allowing resumption
  class Checkpoint
    attr_reader :run_id, :function_class, :completed_steps

    def initialize(run_id:, function_class:)
      @run_id = run_id
      @function_class = function_class
      @completed_steps = load_completed_steps
    end

    # Mark a step as completed
    def complete_step(step_name)
      @completed_steps << step_name unless @completed_steps.include?(step_name)
      save_completed_steps
    end

    # Check if a step has been completed
    def step_completed?(step_name)
      @completed_steps.include?(step_name.to_s)
    end

    # Get the next step to execute
    def next_step
      all_steps = @function_class._steps
      all_steps.find do |step|
        !step_completed?(step[:name])
      end
    end

    # Get the index of the next step to execute
    def next_step_index
      all_steps = @function_class._steps
      all_steps.index { |step| !step_completed?(step[:name]) } || all_steps.length
    end

    # Check if all steps are completed
    def completed?
      all_steps = @function_class._steps
      all_steps.all? { |step| step_completed?(step[:name]) }
    end

    # Clear the checkpoint (for testing or retries)
    def clear!
      @completed_steps = []
      Rails.cache.delete(checkpoint_key)
    end

    private

    def checkpoint_key
      "checkpoint:#{run_id}"
    end

    def load_completed_steps
      Rails.cache.read(checkpoint_key) || []
    end

    def save_completed_steps
      Rails.cache.write(checkpoint_key, @completed_steps, expires_in: DurableSteps::MemoStore::TTL)
    end
  end
end