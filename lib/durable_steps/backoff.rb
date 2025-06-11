module DurableSteps
  module Backoff
    DEFAULT_BASE = 5.seconds

    # Calculate the delay before the next retry using exponential back-off.
    #
    # attempts – Integer number of previous attempts (starting at 0).
    # base     – Initial delay. Defaults to DEFAULT_BASE.
    # cap      – Maximum interval. If provided, delay will be clamped to this value.
    # Returns ActiveSupport::Duration instance.
    def self.delay(attempts:, base: DEFAULT_BASE, cap: nil)
      interval = base * (2 ** attempts)
      cap ? [interval, cap].min : interval
    end
  end
end