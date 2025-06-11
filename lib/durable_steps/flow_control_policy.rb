require "zlib"

module DurableSteps
  # Implements concurrency-key and throttle flow-control evaluation.
  # A single FlowControlPolicy instance is tied to one function invocation key
  # (e.g. account_id) and evaluates whether a new run is allowed.
  #
  # The algorithm stores counters in the flow_control_counters table and uses
  # a row-level lock to guarantee atomic mutations.
  #
  # Usage:
  #   policy = DurableSteps::FlowControlPolicy.new(function: MyFunction,
  #                                                key: "123")
  #   reason = policy.evaluate! # => :allow / :concurrency / :throttle
  #   … when run completes …
  #   policy.complete!
  class FlowControlPolicy
    REASON_ALLOW        = :allow
    REASON_CONCURRENCY  = :concurrency
    REASON_THROTTLE     = :throttle

    def initialize(function:, key:)
      @function            = function
      @key_hash            = crc64(key)
      @concurrency_options = function._concurrency_options || {}
      @throttle_options    = function._throttle_options    || {}
    end

    # Evaluate the policy and return one of the REASON_* symbols.
    # If :allow is returned, the caller MUST eventually invoke #complete!
    # to decrement the in-flight counter.
    def evaluate!
      FlowControlCounter.transaction do
        row = FlowControlCounter.lock.find_by(key_hash: @key_hash)

        now = Time.current
        row ||= FlowControlCounter.new(key_hash: @key_hash, window_beg: now)

        period = throttle_period_seconds
        # Reset rolling window if needed (only relevant when throttling enabled)
        if period && now >= row.window_beg + period
          row.window_beg = now
          row.completed  = 0
        end

        # Evaluate throttle first (completed inside window)
        if throttle_limit && row.completed >= throttle_limit
          row.save! if row.new_record? || row.changed?
          return REASON_THROTTLE
        end

        # Evaluate concurrency second (current in-flight)
        if concurrency_limit && row.in_flight >= concurrency_limit
          row.save! if row.new_record? || row.changed?
          return REASON_CONCURRENCY
        end

        # Allowed – increment in_flight
        row.in_flight += 1
        row.save!
        REASON_ALLOW
      end
    end

    # Decrement the in-flight counter and increment completed.
    # Should be called in an ensure block.
    def complete!
      FlowControlCounter.where(key_hash: @key_hash)
                        .update_all("in_flight = CASE WHEN in_flight > 0 THEN in_flight - 1 ELSE 0 END, completed = completed + 1")
    end

    # Convenience helpers ---------------------------------------------------

    def concurrency_limit
      @concurrency_options[:limit]
    end

    def throttle_limit
      @throttle_options[:limit]
    end

    def throttle_period_seconds
      period = @throttle_options[:period]
      period&.to_f
    end

    private

    # Zlib.crc32 returns 32-bit – promote to 64-bit to avoid collisions when
    # used as bigint primary key by offsetting by a fixed high-bit segment.
    def crc64(str)
      # Simple promotion: use two crc32 on halves and combine.
      half = (str.length / 2.0).ceil
      high = Zlib.crc32(str[0, half])
      low  = Zlib.crc32(str[half..] || "")
      (high << 32) | low
    end
  end
end