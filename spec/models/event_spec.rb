require "rails_helper"

RSpec.describe Event, type: :model do
  describe "validations" do
    it "requires event_id" do
      event = Event.new(name: "test.event")
      expect(event).not_to be_valid
      expect(event.errors[:event_id]).to include("can't be blank")
    end

    it "requires name" do
      event = Event.new(event_id: "123")
      expect(event).not_to be_valid
      expect(event.errors[:name]).to include("can't be blank")
    end

    it "validates status inclusion" do
      event = Event.new(event_id: "123", name: "test", status: "invalid")
      expect(event).not_to be_valid
      expect(event.errors[:status]).to include("is not included in the list")
    end

    it "enforces unique event_id" do
      Event.create!(event_id: "unique-123", name: "test.event")
      duplicate = Event.new(event_id: "unique-123", name: "test.event")
      expect(duplicate).not_to be_valid
      expect(duplicate.errors[:event_id]).to include("has already been taken")
    end
  end

  describe ".create_with_deduplication!" do
    it "creates a new event if event_id doesn't exist" do
      expect {
        Event.create_with_deduplication!(
          event_id: "dedup-123",
          name: "test.event",
          data: {foo: "bar"}
        )
      }.to change(Event, :count).by(1)
    end

    it "returns existing event if event_id already exists" do
      original = Event.create_with_deduplication!(
        event_id: "dedup-456",
        name: "test.event",
        data: {foo: "bar"}
      )

      duplicate = Event.create_with_deduplication!(
        event_id: "dedup-456",
        name: "different.event",
        data: {baz: "qux"}
      )

      expect(duplicate).to eq(original)
      expect(duplicate.name).to eq("test.event")
      expect(duplicate.data).to eq({"foo" => "bar"})
    end

    it "handles race conditions gracefully" do
      event_id = "race-123"

      # Create the existing event first
      existing = Event.create!(event_id: event_id, name: "test.event")

      # Mock the transaction block to simulate a race condition
      call_count = 0
      allow(Event).to receive(:find_by).with(event_id: event_id) do
        call_count += 1
        (call_count == 1) ? nil : existing
      end

      allow(Event).to receive(:create!).and_raise(ActiveRecord::RecordNotUnique.new("duplicate"))
      allow(Event).to receive(:find_by!).with(event_id: event_id).and_return(existing)

      result = Event.create_with_deduplication!(event_id: event_id, name: "test.event")
      expect(result.id).to eq(existing.id)
    end

    it "raises ArgumentError if event_id is missing" do
      expect {
        Event.create_with_deduplication!(name: "test.event")
      }.to raise_error(ArgumentError, "event_id is required")
    end
  end

  describe "#process!" do
    let(:event) { Event.create!(event_id: "process-123", name: "test.event") }

    before do
      # Stub EventRouterJob since it doesn't exist yet
      stub_const("EventRouterJob", Class.new(ApplicationJob))
      allow(EventRouterJob).to receive(:perform_later)
    end

    it "changes status to processing and enqueues EventRouterJob" do
      event.process!

      expect(EventRouterJob).to have_received(:perform_later).with(event)
      expect(event.reload.status).to eq("processing")
    end

    it "does nothing if already processing" do
      event.update!(status: "processing")

      event.process!

      expect(EventRouterJob).not_to have_received(:perform_later)
    end

    it "does nothing if already completed" do
      event.update!(status: "completed")

      event.process!

      expect(EventRouterJob).not_to have_received(:perform_later)
    end
  end

  describe "#complete!" do
    let(:event) { Event.create!(event_id: "complete-123", name: "test.event", status: "processing") }

    it "changes status to completed" do
      event.complete!
      expect(event.reload.status).to eq("completed")
    end
  end

  describe "#fail!" do
    let(:event) { Event.create!(event_id: "fail-123", name: "test.event", status: "processing") }

    it "changes status to failed and increments retry count" do
      event.fail!("Something went wrong")

      expect(event.reload.status).to eq("failed")
      expect(event.error_message).to eq("Something went wrong")
      expect(event.retry_count).to eq(1)
    end

    it "increments retry count on subsequent failures" do
      event.fail!("First failure")
      event.fail!("Second failure")

      expect(event.reload.retry_count).to eq(2)
      expect(event.error_message).to eq("Second failure")
    end
  end

  describe "#retryable?" do
    let(:event) { Event.create!(event_id: "retry-123", name: "test.event") }

    it "returns false for non-failed events" do
      expect(event.retryable?).to be(false)
    end

    it "returns true for failed events with retry count < 3" do
      event.update!(status: "failed", retry_count: 2)
      expect(event.retryable?).to be(true)
    end

    it "returns false for failed events with retry count >= 3" do
      event.update!(status: "failed", retry_count: 3)
      expect(event.retryable?).to be(false)
    end
  end

  describe "scopes" do
    before do
      Event.create!(event_id: "s1", name: "test", status: "pending")
      Event.create!(event_id: "s2", name: "test", status: "processing")
      Event.create!(event_id: "s3", name: "test", status: "completed")
      Event.create!(event_id: "s4", name: "test", status: "failed")
    end

    it "filters by status" do
      expect(Event.pending.count).to eq(1)
      expect(Event.processing.count).to eq(1)
      expect(Event.completed.count).to eq(1)
      expect(Event.failed.count).to eq(1)
    end
  end

  describe "defaults" do
    it "sets received_at to current time if not provided" do
      event = Event.create!(event_id: "default-123", name: "test.event")
      expect(event.received_at).to be_within(1.second).of(Time.current)
    end
  end
end
