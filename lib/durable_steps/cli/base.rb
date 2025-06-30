# frozen_string_literal: true

require "thor"

module DurableSteps
  module CLI
    class Base < Thor
      def self.exit_on_failure?
        true
      end

      protected

      def load_environment
        require_relative "../../../config/environment"
      end

      def client
        @client ||= DurableSteps::Client.new
      end

      def format_time(time)
        return "N/A" unless time
        time.strftime("%Y-%m-%d %H:%M:%S")
      end

      def format_json(data)
        JSON.pretty_generate(data)
      rescue JSON::GeneratorError
        data.to_s
      end

      def handle_error(error)
        case error
        when DurableSteps::Client::AuthenticationError
          say "Authentication failed. Check your API key.", :red
        when DurableSteps::Client::NetworkError
          say "Network error: #{error.message}", :red
        when DurableSteps::Client::ServerError
          say "Server error: #{error.message}", :red
        else
          say "Error: #{error.message}", :red
          say error.backtrace.join("\n") if options[:debug]
        end
        exit 1
      end
    end
  end
end
