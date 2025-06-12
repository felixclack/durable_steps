require "active_support/core_ext/hash/indifferent_access"
require "durable_steps/memo_store"

class DurableSteps::Context
  attr_reader :event, :run_id

  def initialize(event:, run_id:)
    @event       = event.with_indifferent_access
    @run_id      = run_id

    # A per-run cache backed by Solid Cache for durable memoisation between
    # ActiveJob continuations and even across full process restarts.
    @memo_store  = DurableSteps::MemoStore.new
  end

  # Public: Memoize the return value of the supplied block under +key+. When a
  # memoised value already exists, it is returned immediately and the block is
  # *not* executed. Otherwise, the block is executed, its return value stored in
  # Solid Cache, and the value returned to the caller.
  #
  # The API also supports a read-only shorthand when no block is given:
  #   ctx.memoize(:foo) # => returns cached value or nil
  def memoize(key, &block)
    if block_given?
      @memo_store.fetch(@run_id, key.to_s, &block)
    else
      @memo_store.read(@run_id, key.to_s)
    end
  end

  # Retrieve a memoized value.
  def [](key)
    memoize(key)
  end

  # Convenience helper to fetch-and-memoize in one call.
  def fetch(key)
    memoize(key)
  end
end