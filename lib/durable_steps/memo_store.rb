require 'active_support/core_ext/numeric/time'

module DurableSteps
  # MemoStore persists step results using Rails.cache (Solid Cache).
  class MemoStore
    TTL = 30.days

    def initialize(store: Rails.cache)
      @store = store
    end

    def fetch(run_id, step)
      @store.read(key(run_id, step))
    end

    def write(run_id, step, value)
      @store.write(key(run_id, step), value, expires_in: TTL)
    end

    def fetch_or_store(run_id, step)
      cached = fetch(run_id, step)
      return cached unless cached.nil?

      value = yield
      write(run_id, step, value)
      value
    end

    private

    def key(run_id, step)
      "#{run_id}:#{step}"
    end
  end
end
