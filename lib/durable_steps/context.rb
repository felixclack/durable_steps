require "active_support/core_ext/hash/indifferent_access"

class DurableSteps::Context
  attr_reader :event, :run_id

  def initialize(event:, run_id:)
    @event = event.with_indifferent_access
    @run_id = run_id
    @memo = {}
  end

  # Fetch a memoized value or compute and persist it via MemoStore.
  def memoize(key)
    sym = key.to_sym
    return @memo[sym] if @memo.key?(sym)

    cached = DurableSteps.memo_store.fetch(run_id, sym)
    if cached.nil?
      raise ArgumentError, "block required" unless block_given?
      cached = yield
      DurableSteps.memo_store.write(run_id, sym, cached)
    end

    @memo[sym] = cached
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

