# frozen_string_literal: true

module DurableSteps
  # Holds gem-level configuration accessible via DurableSteps.configure
  class Configuration
    attr_accessor :app_id, :api_key

    def initialize
      @app_id = nil
      @api_key = nil
    end
  end
end
