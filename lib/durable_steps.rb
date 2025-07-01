# frozen_string_literal: true

require_relative "durable_steps/version"
require_relative "durable_steps/configuration"
require_relative "durable_steps/memo_store"
require_relative "durable_steps/checkpoint"
require_relative "durable_steps/backoff"
require_relative "durable_steps/client"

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

    def configuration
      @configuration ||= Configuration.new
    end

    def memo_store
      @memo_store ||= MemoStore.new
    end

    attr_writer :memo_store
  end
end

require "durable_steps/engine" if defined?(Rails)
