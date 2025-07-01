require "rails_helper"

RSpec.describe DurableSteps::Checkpoint do
  let(:run_id) { SecureRandom.uuid }
  let(:function_class) do
    Class.new do
      include DurableSteps::Function

      id "test-function"

      step :first_step do |ctx|
        "first result"
      end

      step :second_step do |ctx|
        "second result"
      end

      step :third_step do |ctx|
        "third result"
      end

      def self._steps
        @_steps ||= [
          {name: "first_step", block: proc {}},
          {name: "second_step", block: proc {}},
          {name: "third_step", block: proc {}}
        ]
      end
    end
  end

  subject(:checkpoint) { described_class.new(run_id: run_id, function_class: function_class) }

  before(:each) do
    Rails.cache.clear
  end

  describe "#initialize" do
    it "loads completed steps from cache" do
      key = "checkpoint:#{run_id}"
      Rails.cache.write(key, ["first_step"])
      # Verify it was written
      expect(Rails.cache.read(key)).to eq(["first_step"])

      checkpoint = described_class.new(run_id: run_id, function_class: function_class)
      expect(checkpoint.completed_steps).to eq(["first_step"])
    end

    it "starts with empty completed steps if nothing cached" do
      expect(checkpoint.completed_steps).to eq([])
    end
  end

  describe "#complete_step" do
    it "marks a step as completed" do
      checkpoint.complete_step("first_step")
      expect(checkpoint.step_completed?("first_step")).to be true
    end

    it "persists completed steps to cache" do
      checkpoint.complete_step("first_step")
      cached = Rails.cache.read("checkpoint:#{run_id}")
      expect(cached).to eq(["first_step"])
    end

    it "doesn't duplicate completed steps" do
      checkpoint.complete_step("first_step")
      checkpoint.complete_step("first_step")
      expect(checkpoint.completed_steps).to eq(["first_step"])
    end
  end

  describe "#step_completed?" do
    it "returns true for completed steps" do
      checkpoint.complete_step("first_step")
      expect(checkpoint.step_completed?("first_step")).to be true
    end

    it "returns false for uncompleted steps" do
      expect(checkpoint.step_completed?("first_step")).to be false
    end

    it "handles string and symbol step names" do
      checkpoint.complete_step("first_step")
      expect(checkpoint.step_completed?(:first_step)).to be true
    end
  end

  describe "#next_step" do
    it "returns the first uncompleted step" do
      expect(checkpoint.next_step[:name]).to eq("first_step")
    end

    it "returns the next uncompleted step after completing some" do
      checkpoint.complete_step("first_step")
      expect(checkpoint.next_step[:name]).to eq("second_step")
    end

    it "returns nil when all steps are completed" do
      checkpoint.complete_step("first_step")
      checkpoint.complete_step("second_step")
      checkpoint.complete_step("third_step")
      expect(checkpoint.next_step).to be_nil
    end
  end

  describe "#next_step_index" do
    it "returns 0 for the first step" do
      expect(checkpoint.next_step_index).to eq(0)
    end

    it "returns the correct index after completing steps" do
      checkpoint.complete_step("first_step")
      checkpoint.complete_step("second_step")
      expect(checkpoint.next_step_index).to eq(2)
    end

    it "returns the total number of steps when all are completed" do
      checkpoint.complete_step("first_step")
      checkpoint.complete_step("second_step")
      checkpoint.complete_step("third_step")
      expect(checkpoint.next_step_index).to eq(3)
    end
  end

  describe "#completed?" do
    it "returns false when no steps are completed" do
      expect(checkpoint.completed?).to be false
    end

    it "returns false when some steps are completed" do
      checkpoint.complete_step("first_step")
      expect(checkpoint.completed?).to be false
    end

    it "returns true when all steps are completed" do
      checkpoint.complete_step("first_step")
      checkpoint.complete_step("second_step")
      checkpoint.complete_step("third_step")
      expect(checkpoint.completed?).to be true
    end
  end

  describe "#clear!" do
    it "removes all completed steps" do
      checkpoint.complete_step("first_step")
      checkpoint.complete_step("second_step")
      checkpoint.clear!
      expect(checkpoint.completed_steps).to eq([])
    end

    it "removes checkpoint from cache" do
      checkpoint.complete_step("first_step")
      checkpoint.clear!
      cached = Rails.cache.read("checkpoint:#{run_id}")
      expect(cached).to be_nil
    end
  end
end