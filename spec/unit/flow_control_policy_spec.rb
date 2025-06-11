require "rails_helper"

class DummyFunction
  include DurableSteps::Function

  concurrency key: :account_id, limit: 2
  throttle   key: :account_id, limit: 3, period: 1.minute
end

RSpec.describe DurableSteps::FlowControlPolicy do
  let(:key) { "acct_123" }
  let(:policy) { described_class.new(function: DummyFunction, key:) }

  before do
    FlowControlCounter.delete_all
  end

  it "allows first run and increments in_flight" do
    expect(policy.evaluate!).to eq(:allow)
    counter = FlowControlCounter.find(policy.send(:instance_variable_get, :@key_hash))
    expect(counter.in_flight).to eq(1)
  end

  it "blocks when concurrency limit exceeded" do
    # Simulate 2 in-flight runs already
    described_class.new(function: DummyFunction, key:).evaluate!
    described_class.new(function: DummyFunction, key:).evaluate!

    expect(policy.evaluate!).to eq(:concurrency)
  end

  it "blocks when throttle limit exceeded inside window" do
    policy.evaluate!
    policy.complete!
    2.times do
      p = described_class.new(function: DummyFunction, key:)
      p.evaluate!
      p.complete!
    end

    expect(policy.evaluate!).to eq(:throttle)
  end
end