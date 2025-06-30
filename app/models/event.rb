class Event < ApplicationRecord
  VALID_STATUSES = %w[pending processing completed failed].freeze

  validates :event_id, presence: true, uniqueness: true
  validates :name, presence: true
  validates :received_at, presence: true
  validates :status, inclusion: {in: VALID_STATUSES}

  scope :pending, -> { where(status: "pending") }
  scope :processing, -> { where(status: "processing") }
  scope :completed, -> { where(status: "completed") }
  scope :failed, -> { where(status: "failed") }
  scope :recent, -> { order(received_at: :desc) }

  before_validation :set_defaults, on: :create

  def self.create_with_deduplication!(attributes)
    event_id = attributes[:event_id] || attributes["event_id"]

    raise ArgumentError, "event_id is required" unless event_id.present?

    transaction do
      existing = find_by(event_id: event_id)
      return existing if existing

      create!(attributes)
    end
  rescue ActiveRecord::RecordNotUnique
    find_by!(event_id: event_id)
  end

  def process!
    with_lock do
      return if completed? || processing?

      update!(status: "processing")
    end

    EventRouterJob.perform_later(self)
  end

  def complete!
    update!(status: "completed")
  end

  def fail!(error_message = nil)
    update!(
      status: "failed",
      error_message: error_message,
      retry_count: retry_count + 1
    )
  end

  def pending?
    status == "pending"
  end

  def processing?
    status == "processing"
  end

  def completed?
    status == "completed"
  end

  def failed?
    status == "failed"
  end

  def retryable?
    failed? && retry_count < 3
  end

  private

  def set_defaults
    self.received_at ||= Time.current
  end
end
