# frozen_string_literal: true

# Configure Solid Cache store to use the primary database with a namespace.
Rails.application.config.cache_store = :solid_cache_store, { namespace: "durable_steps" }
