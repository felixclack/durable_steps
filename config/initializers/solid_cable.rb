# frozen_string_literal: true

# Ensure Action Cable uses the database-backed Solid Cable adapter.
Rails.application.config.action_cable.adapter = :solid_cable
