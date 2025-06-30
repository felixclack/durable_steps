require "rails_helper"
require "webmock/rspec"

RSpec.describe DurableSteps::Client do
  let(:client) do
    described_class.new(
      app_id: "test-app",
      api_key: "test-key",
      base_url: "http://example.com"
    )
  end

  describe "#initialize" do
    it "uses provided configuration" do
      expect(client.app_id).to eq("test-app")
      expect(client.api_key).to eq("test-key")
      expect(client.base_url).to eq("http://example.com")
      expect(client.timeout).to eq(30)
    end

    it "falls back to DurableSteps configuration" do
      allow(DurableSteps.configuration).to receive(:app_id).and_return("config-app")
      allow(DurableSteps.configuration).to receive(:api_key).and_return("config-key")

      client = described_class.new
      expect(client.app_id).to eq("config-app")
      expect(client.api_key).to eq("config-key")
    end

    it "uses environment variable for base_url if not provided" do
      allow(ENV).to receive(:fetch).with("DURABLE_STEPS_BASE_URL", "http://localhost:3000").and_return("http://env-url.com")

      client = described_class.new(app_id: "app", api_key: "key")
      expect(client.base_url).to eq("http://env-url.com")
    end

    context "validation" do
      before do
        # Ensure configuration returns nil for these tests
        allow(DurableSteps.configuration).to receive(:app_id).and_return(nil)
        allow(DurableSteps.configuration).to receive(:api_key).and_return(nil)
      end

      it "raises error when api_key is missing" do
        expect {
          described_class.new(app_id: "app", api_key: "")
        }.to raise_error(DurableSteps::Client::ConfigurationError, "api_key is required")
      end

      it "raises error when app_id is missing" do
        expect {
          described_class.new(app_id: "", api_key: "key")
        }.to raise_error(DurableSteps::Client::ConfigurationError, "app_id is required")
      end

      it "raises error when base_url is missing" do
        expect {
          described_class.new(app_id: "app", api_key: "key", base_url: "")
        }.to raise_error(DurableSteps::Client::ConfigurationError, "base_url is required")
      end
    end
  end

  describe "#send_event" do
    let(:event_data) { {user_id: 123, email: "test@example.com"} }

    before do
      stub_request(:post, "http://example.com/api/v1/e/test-key")
        .with(
          headers: {
            "Content-Type" => "application/json",
            "X-API-Key" => "test-key",
            "User-Agent" => "DurableSteps-Ruby/#{DurableSteps::VERSION}"
          },
          body: hash_including(
            name: "user.created",
            data: event_data,
            app_id: "test-app"
          )
        )
        .to_return(
          status: 201,
          body: {
            success: true,
            event: {
              id: "event-123",
              name: "user.created",
              status: "processing"
            }
          }.to_json,
          headers: {"Content-Type" => "application/json"}
        )
    end

    it "sends event successfully" do
      response = client.send_event(
        name: "user.created",
        data: event_data,
        id: "event-123"
      )

      expect(response).to eq({
        "success" => true,
        "event" => {
          "id" => "event-123",
          "name" => "user.created",
          "status" => "processing"
        }
      })
    end

    it "generates event ID if not provided" do
      allow(SecureRandom).to receive(:uuid).and_return("generated-uuid")

      client.send_event(name: "user.created", data: event_data)

      expect(WebMock).to have_requested(:post, "http://example.com/api/v1/e/test-key")
        .with(body: hash_including(id: "generated-uuid"))
    end

    context "error handling" do
      it "handles authentication errors" do
        stub_request(:post, "http://example.com/api/v1/e/test-key")
          .to_return(status: 401, body: "Unauthorized")

        expect {
          client.send_event(name: "user.created", data: event_data)
        }.to raise_error(DurableSteps::Client::AuthenticationError, "Invalid API key")
      end

      it "handles bad request errors" do
        stub_request(:post, "http://example.com/api/v1/e/test-key")
          .to_return(
            status: 400,
            body: {error: "Bad request", message: "Missing required field"}.to_json
          )

        expect {
          client.send_event(name: "user.created", data: event_data)
        }.to raise_error(DurableSteps::Client::ServerError, "Bad request: Missing required field")
      end

      it "handles validation errors" do
        stub_request(:post, "http://example.com/api/v1/e/test-key")
          .to_return(
            status: 422,
            body: {error: "Validation failed", errors: ["Name can't be blank", "Data is invalid"]}.to_json
          )

        expect {
          client.send_event(name: "user.created", data: event_data)
        }.to raise_error(DurableSteps::Client::ServerError, "Validation failed: Name can't be blank, Data is invalid")
      end

      it "handles server errors" do
        stub_request(:post, "http://example.com/api/v1/e/test-key")
          .to_return(status: 500, body: "Internal Server Error")

        expect {
          client.send_event(name: "user.created", data: event_data)
        }.to raise_error(DurableSteps::Client::ServerError, /Server error: 500/)
      end

      it "handles network timeouts" do
        stub_request(:post, "http://example.com/api/v1/e/test-key")
          .to_timeout

        expect {
          client.send_event(name: "user.created", data: event_data)
        }.to raise_error(DurableSteps::Client::NetworkError, "Request timed out after 30 seconds")
      end

      it "handles connection errors" do
        stub_request(:post, "http://example.com/api/v1/e/test-key")
          .to_raise(Errno::ECONNREFUSED)

        expect {
          client.send_event(name: "user.created", data: event_data)
        }.to raise_error(DurableSteps::Client::NetworkError, "Could not connect to http://example.com")
      end
    end
  end

  describe "#ping" do
    it "returns true when API is available" do
      stub_request(:get, "http://example.com/up")
        .to_return(status: 200, body: "OK")

      expect(client.ping).to be true
    end

    it "returns false when API is unavailable" do
      stub_request(:get, "http://example.com/up")
        .to_return(status: 500)

      expect(client.ping).to be false
    end

    it "returns false on network error" do
      stub_request(:get, "http://example.com/up")
        .to_raise(SocketError)

      expect(client.ping).to be false
    end
  end

  describe "#send_batch" do
    it "raises NotImplementedError" do
      expect {
        client.send_batch([])
      }.to raise_error(NotImplementedError, "Batch sending not yet implemented")
    end
  end
end
