module DurableSteps
  module Backoff
    BASE = 5.seconds

    module_function

    def retry_in(attempts, period)
      delay = BASE * (2 ** attempts)
      [ delay, period ].min
    end
  end
end
