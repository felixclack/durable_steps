# frozen_string_literal: true

require "net/http"
require "json"
require "securerandom"

module DurableSteps
  class Client
    class Error < StandardError; end

    class ConfigurationError < Error; end

    class NetworkError < Error; end

    class ServerError < Error; end

    class AuthenticationError < Error; end

    attr_reader :app_id, :api_key, :base_url, :timeout

    def initialize(app_id: nil, api_key: nil, base_url: nil, timeout: 30)
      # Use provided values, falling back to configuration/environment
      @app_id = app_id.nil? ? DurableSteps.configuration.app_id : app_id
      @api_key = api_key.nil? ? DurableSteps.configuration.api_key : api_key
      @base_url = if base_url.nil?
        ENV.fetch("DURABLE_STEPS_BASE_URL", "http://localhost:3000")
      else
        base_url
      end
      @timeout = timeout

      validate_configuration!
    end

    # Send an event to the DurableSteps API
    #
    # @param name [String] The event name (e.g., "user.created")
    # @param data [Hash] The event payload
    # @param id [String] Optional event ID for deduplication
    # @return [Hash] The response from the API
    #
    # @example
    #   client.send_event(
    #     name: "user.created",
    #     data: { user_id: 123, email: "test@example.com" },
    #     id: "unique-event-123"
    #   )
    def send_event(name:, data: {}, id: nil)
      event_id = id || SecureRandom.uuid

      payload = {
        id: event_id,
        name: name,
        data: data,
        app_id: app_id
      }

      response = post("/api/v1/e/#{api_key}", payload)
      parse_response(response)
    rescue => e
      handle_error(e)
    end

    # Send multiple events in a batch (for future implementation)
    def send_batch(events)
      raise NotImplementedError, "Batch sending not yet implemented"
    end

    # Check if the client can connect to the API
    def ping
      response = get("/up")
      response.code == "200"
    rescue
      false
    end

    private

    def validate_configuration!
      raise ConfigurationError, "api_key is required" if api_key.nil? || api_key.empty?
      raise ConfigurationError, "app_id is required" if app_id.nil? || app_id.empty?
      raise ConfigurationError, "base_url is required" if base_url.nil? || base_url.empty?
    end

    def post(path, body)
      uri = URI.join(base_url, path)
      request = Net::HTTP::Post.new(uri)
      request["Content-Type"] = "application/json"
      request["X-API-Key"] = api_key
      request["User-Agent"] = "DurableSteps-Ruby/#{DurableSteps::VERSION}"
      request.body = body.to_json

      execute_request(uri, request)
    end

    def get(path)
      uri = URI.join(base_url, path)
      request = Net::HTTP::Get.new(uri)
      request["User-Agent"] = "DurableSteps-Ruby/#{DurableSteps::VERSION}"

      execute_request(uri, request)
    end

    def execute_request(uri, request)
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = uri.scheme == "https"
      http.open_timeout = timeout
      http.read_timeout = timeout

      http.request(request)
    end

    def parse_response(response)
      case response.code.to_i
      when 200, 201
        JSON.parse(response.body)
      when 401
        raise AuthenticationError, "Invalid API key"
      when 400
        error = begin
          JSON.parse(response.body)
        rescue
          {}
        end
        raise ServerError, "Bad request: #{error["message"] || response.body}"
      when 422
        error = begin
          JSON.parse(response.body)
        rescue
          {}
        end
        raise ServerError, "Validation failed: #{error["errors"]&.join(", ") || response.body}"
      when 500..599
        raise ServerError, "Server error: #{response.code} #{response.message}"
      else
        raise NetworkError, "Unexpected response: #{response.code} #{response.message}"
      end
    end

    def handle_error(error)
      case error
      when Net::OpenTimeout, Net::ReadTimeout
        raise NetworkError, "Request timed out after #{timeout} seconds"
      when SocketError, Errno::ECONNREFUSED
        raise NetworkError, "Could not connect to #{base_url}"
      when JSON::ParserError
        raise ServerError, "Invalid response from server"
      else
        raise error
      end
    end
  end
end
