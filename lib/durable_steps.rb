# frozen_string_literal: true

require "durable_steps/version"
require "durable_steps/configuration"
require "durable_steps/memo_store"
require "durable_steps/backoff"

module DurableSteps
  class << self
    # Public: Get or set the configuration object.
    #
    # Example:
    #   DurableSteps.configure do |config|
    #     config.app_id = "my-app"
    #   end
    def configure
      @configuration ||= Configuration.new
      yield(@configuration) if block_given?
      @configuration
    end

    def memo_store
      @memo_store ||= MemoStore.new
    end

    attr_writer :memo_store
  end
end

require "durable_steps/engine" if defined?(Rails)
