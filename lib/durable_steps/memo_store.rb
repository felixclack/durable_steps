require "active_support/core_ext/integer/time" # provides Numeric#days

module DurableSteps
  # MemoStore provides a very small wrapper around Rails.cache (Solid Cache in
  # production) that namespaces keys by the current function run and step
  # identifier. It is intentionally simple – only the subset of operations we
  # need for step memoisation are included.
  #
  # NOTE: We purposely avoid using a class-level cache instance.  In test
  # environments Rails.cache may be reconfigured between examples, so we keep a
  # reference injected at construction time rather than relying on the global
  # constant.
  class MemoStore
    # Default Time-to-Live for step return values.  We keep them around for 30
    # days which is plenty for most replay / debugging sessions.
    DEFAULT_TTL_SECONDS = 30.days

    def initialize(cache: Rails.cache)
      @cache = cache
    end

    # Retrieve a previously stored value. Returns nil when missing.
    def read(run_id, key)
      @cache.read(cache_key(run_id, key))
    end

    # Persist +value+ under the given key for the supplied run_id.
    # The record will automatically expire after +ttl+ seconds.
    def write(run_id, key, value, ttl: DEFAULT_TTL_SECONDS)
      @cache.write(cache_key(run_id, key), value, expires_in: ttl)
    end

    # Atomically fetch the value from the cache, or evaluate the provided block
    # and store the result when missing. This is the primary API used by
    # DurableSteps::Context#memoize.
    def fetch(run_id, key, ttl: DEFAULT_TTL_SECONDS)
      raise ArgumentError, "block required" unless block_given?

      @cache.fetch(cache_key(run_id, key), expires_in: ttl) do
        yield
      end
    end

    private

    def cache_key(run_id, raw_key)
      "durable_steps:#{run_id}:#{raw_key}"
    end
  end
end