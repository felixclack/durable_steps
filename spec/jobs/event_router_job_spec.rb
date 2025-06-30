require "rails_helper"

RSpec.describe EventRouterJob, type: :job do
  include ActiveJob::TestHelper

  before do
    ActiveJob::Base.queue_adapter = :test
  end

  let(:event) do
    Event.create!(
      event_id: "test-#{SecureRandom.hex(4)}",
      name: "test.event",
      data: {test: "data"},
      status: "processing"
    )
  end

  describe "#perform" do
    it "completes events when no functions match" do
      job = EventRouterJob.new
      job.perform(event)

      expect(event.reload.status).to eq("completed")
    end

    it "handles errors gracefully" do
      job = EventRouterJob.new
      allow(job).to receive(:find_matching_functions).and_raise("Test error")

      job.perform(event)

      expect(event.reload.status).to eq("failed")
      expect(event.error_message).to include("Test error")
    end
  end

  describe "#calculate_retry_delay" do
    let(:job) { EventRouterJob.new }

    it "uses exponential backoff" do
      expect(job.send(:calculate_retry_delay, 1)).to eq(5.seconds)
      expect(job.send(:calculate_retry_delay, 2)).to eq(25.seconds)
      expect(job.send(:calculate_retry_delay, 3)).to eq(125.seconds)
    end
  end
end
