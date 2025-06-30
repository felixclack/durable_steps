require "rails_helper"

RSpec.describe FlowControlPolicy, type: :model do
  let(:function_class) do
    Class.new do
      include DurableSteps::Function
      id "test"
      concurrency key: :account_id, limit: 1
      throttle limit: 2, period: 1.minute
    end
  end

  let(:key) { "42" }
  subject(:policy) { described_class.new(function: function_class, key:) }

  after { FlowControlCounter.delete_all }

  it "allows execution when under limits" do
    expect(policy.evaluate!).to eq(:allow)
    policy.complete!
  end

  it "blocks when concurrency exceeded" do
    policy.evaluate!
    other = described_class.new(function: function_class, key:)
    expect(other.evaluate!).to eq(:concurrency)
  end

  it "blocks when throttle exceeded" do
    2.times do
      p = described_class.new(function: function_class, key:)
      expect(p.evaluate!).to eq(:allow)
      p.complete!
    end
    expect(policy.evaluate!).to eq(:throttle)
  end
end
