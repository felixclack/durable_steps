class FlowControlPolicy
  DEFAULT_PERIOD = 60.seconds
  DEFAULT_LIMIT = 1

  def initialize(function:, key:)
    @function = function
    @key_hash = Digest::SHA256.hexdigest(key.to_s)
    @concurrency = function._concurrency_options[:limit] || DEFAULT_LIMIT
    throttle = function._throttle_options
    @throttle_limit = throttle[:limit]
    @period = throttle[:period] || DEFAULT_PERIOD
  end

  def evaluate!
    FlowControlCounter.transaction do
      counter = FlowControlCounter.lock.find_or_initialize_by(key_hash: @key_hash)
      counter.window_beg ||= Time.current

      refresh_window!(counter)

      if @throttle_limit && counter.completed >= @throttle_limit
        return :throttle
      elsif counter.in_flight >= @concurrency
        return :concurrency
      else
        counter.in_flight += 1
        counter.save!
        return :allow
      end
    end
  end

  def complete!
    FlowControlCounter.where(key_hash: @key_hash)
      .update_all("in_flight = GREATEST(in_flight - 1, 0), completed = completed + 1")
  end

  private

  def refresh_window!(counter)
    if Time.current - counter.window_beg >= @period
      counter.window_beg = Time.current
      counter.completed = 0
    end
  end
end
