require "rails_helper"

RSpec.describe "Crash Recovery", type: :job do
  let(:run_id) { SecureRandom.uuid }

  # Create a test function with multiple steps
  let!(:test_function) do
    Class.new do
      include DurableSteps::Function

      id "crash-test-function"

      step :step_one do |ctx|
        Rails.logger.info "Executing step one"
        "result_one"
      end

      step :step_two do |ctx|
        Rails.logger.info "Executing step two"
        "result_two"
      end

      step :step_three do |ctx|
        Rails.logger.info "Executing step three"
        "result_three"
      end
    end
  end

  before do
    Rails.cache.clear
    # Make the function discoverable
    stub_const("CrashTestFunction", test_function)
  end

  describe "resuming after crash" do
    it "resumes from the next uncompleted step" do
      event = {test: "data"}

      # First execution - simulate crash after step one
      expect {
        RunFunctionJob.perform_now("CrashTestFunction", event: event, run_id: run_id, crash_after_step: 1)
      }.to raise_error(/Simulated crash after step step_one/)

      # Verify step one was completed and memoized
      expect(Rails.cache.read("#{run_id}:step_one")).to eq("result_one")
      checkpoint = DurableSteps::Checkpoint.new(run_id: run_id, function_class: test_function)
      expect(checkpoint.step_completed?("step_one")).to be true
      expect(checkpoint.step_completed?("step_two")).to be false

      # Second execution - simulate crash after step two
      expect {
        RunFunctionJob.perform_now("CrashTestFunction", event: event, run_id: run_id, crash_after_step: 2)
      }.to raise_error(/Simulated crash after step step_two/)

      # Verify step two was completed and memoized
      expect(Rails.cache.read("#{run_id}:step_two")).to eq("result_two")
      checkpoint = DurableSteps::Checkpoint.new(run_id: run_id, function_class: test_function)
      expect(checkpoint.step_completed?("step_two")).to be true
      expect(checkpoint.step_completed?("step_three")).to be false

      # Third execution - complete successfully
      expect {
        RunFunctionJob.perform_now("CrashTestFunction", event: event, run_id: run_id)
      }.not_to raise_error

      # Verify all steps completed
      expect(Rails.cache.read("#{run_id}:step_three")).to eq("result_three")
      checkpoint = DurableSteps::Checkpoint.new(run_id: run_id, function_class: test_function)
      expect(checkpoint.completed?).to be true
    end

    it "doesn't re-execute completed steps" do
      event = {test: "data"}
      execution_count = Hash.new(0)

      # Create a function that tracks execution count
      tracking_function = Class.new do
        include DurableSteps::Function

        id "tracking-function"

        step :counted_step do |ctx|
          count = execution_count[:counted_step] += 1
          Rails.logger.info "Step executed #{count} times"
          "result_#{count}"
        end
      end

      stub_const("TrackingFunction", tracking_function)

      # First execution - crash after step
      expect {
        RunFunctionJob.perform_now("TrackingFunction", event: event, run_id: run_id, crash_after_step: 1)
      }.to raise_error(/Simulated crash/)

      expect(execution_count[:counted_step]).to eq(1)

      # Second execution - should not re-execute the step
      expect {
        RunFunctionJob.perform_now("TrackingFunction", event: event, run_id: run_id)
      }.not_to raise_error

      # Step should still have been executed only once
      expect(execution_count[:counted_step]).to eq(1)
      expect(Rails.cache.read("#{run_id}:counted_step")).to eq("result_1")
    end
  end

  describe "flow control with checkpoints" do
    it "completes function execution after recovery" do
      event = {user_id: "user123"}

      # Create a function with some work
      recoverable_function = Class.new do
        include DurableSteps::Function

        id "recoverable-function"

        step :work do |ctx|
          "work done"
        end

        step :more_work do |ctx|
          "more work done"
        end
      end

      stub_const("RecoverableFunction", recoverable_function)

      # Start execution and simulate crash after first step
      expect {
        RunFunctionJob.perform_now("RecoverableFunction", event: event, run_id: run_id, crash_after_step: 1)
      }.to raise_error(/Simulated crash/)

      # Verify checkpoint was saved
      checkpoint = DurableSteps::Checkpoint.new(run_id: run_id, function_class: recoverable_function)
      expect(checkpoint.step_completed?("work")).to be true
      expect(checkpoint.step_completed?("more_work")).to be false

      # Resume the crashed execution
      expect {
        RunFunctionJob.perform_now("RecoverableFunction", event: event, run_id: run_id)
      }.not_to raise_error

      # Verify all steps completed
      checkpoint = DurableSteps::Checkpoint.new(run_id: run_id, function_class: recoverable_function)
      expect(checkpoint.completed?).to be true
    end
  end
end