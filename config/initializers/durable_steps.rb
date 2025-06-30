# frozen_string_literal: true

# Load the DurableSteps gem module with configuration
require_relative "../../lib/durable_steps"

# Configure DurableSteps
DurableSteps.configure do |config|
  config.app_id = ENV.fetch("DURABLE_STEPS_APP_ID", "durable-steps-dev")
  config.api_key = ENV.fetch("DURABLE_STEPS_API_KEY", Rails.application.credentials.durable_steps_api_key)
rescue KeyError
  # In development/test, use a default key if not configured
  config.api_key = "development-api-key" if Rails.env.development? || Rails.env.test?
end
