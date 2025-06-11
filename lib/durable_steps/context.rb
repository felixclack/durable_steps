require "active_support/core_ext/hash/indifferent_access"

class DurableSteps::Context
  attr_reader :event, :run_id

  def initialize(event:, run_id:)
    @event = event.with_indifferent_access
    @run_id = run_id
    @memo = {}
  end

  # Store an arbitrary key/value for the duration of the function execution.
  def memoize(key, value)
    @memo[key.to_sym] = value
  end

  # Retrieve a memoized value.
  def [](key)
    @memo[key.to_sym]
  end

  # Convenience helper to fetch-and-memoize in one call.
  def fetch(key)
    @memo[key.to_sym]
  end
end