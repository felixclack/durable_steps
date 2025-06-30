require "spec_helper"
require "active_support/testing/time_helpers"
require "active_support/cache"
require "active_support/notifications"
require "durable_steps"

RSpec.describe DurableSteps::MemoStore do
  include ActiveSupport::Testing::TimeHelpers

  let(:cache) { ActiveSupport::Cache::MemoryStore.new }
  let(:store) { described_class.new(store: cache) }

  it "reads and writes values" do
    store.write("run", "step", "value")
    expect(store.fetch("run", "step")).to eq("value")
  end

  it "expires values after TTL" do
    store.write("run", "step", "value")
    travel 31.days do
      expect(store.fetch("run", "step")).to be_nil
    end
  end

  it "fetch_or_store returns cached value" do
    store.write("run", "step", "value")
    result = store.fetch_or_store("run", "step") { "new" }
    expect(result).to eq("value")
  end
end
