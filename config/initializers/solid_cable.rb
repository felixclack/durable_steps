# frozen_string_literal: true

# Ensure Action Cable uses the database-backed Solid Cable adapter.
if Rails.env.production? || Rails.env.development?
  config = Rails.application.config.action_cable
  # Older/newer Rails versions expose the adapter writer differently; play it safe.
  config.adapter = :solid_cable if config.respond_to?(:adapter=)
end
