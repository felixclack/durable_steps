module DurableSteps
  # Helper for consistent tagged logs inside steps and the runner.
  def self.with_tags(**tags, &block)
    logger.tagged(*tags.map { |k, v| "#{k}:#{v}" }, &block)
  end

  def self.logger
    @logger ||= Rails.logger
  end

  def self.logger=(val)
    @logger = val
  end
end

Rails.logger = ActiveSupport::TaggedLogging.new(Rails.logger)
DurableSteps.logger = Rails.logger
