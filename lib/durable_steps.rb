# frozen_string_literal: true

require "durable_steps/version"
require "durable_steps/configuration"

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
  end
end

require "durable_steps/engine" if defined?(Rails)
