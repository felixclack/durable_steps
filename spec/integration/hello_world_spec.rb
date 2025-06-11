require "rails_helper"
require "securerandom"

RSpec.describe "HelloWorld durable execution", type: :job do
  let(:event)  { { message: "demo" } }
  let(:run_id) { SecureRandom.uuid }
  let(:counter_key) { "executions_#{run_id}" }

  before do
    Rails.cache.delete("durable_steps:#{run_id}:say_hi")
    Rails.cache.delete(counter_key)
  end

  it "executes the step exactly once even across retries" do
    # 1. First attempt crashes after the first (and only) step.
    expect do
      expect {
        RunFunctionJob.perform_now("HelloWorld", event:, run_id:, crash_after_step: 1)
      }.to raise_error(/Simulated crash/)
    end.to change { Rails.cache.read(counter_key) }.from(nil).to(1)

    # 2. Second attempt resumes without re-executing the step.
    expect {
      RunFunctionJob.perform_now("HelloWorld", event:, run_id:)
    }.not_to change { Rails.cache.read(counter_key) }
  end
end