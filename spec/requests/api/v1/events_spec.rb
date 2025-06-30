require "rails_helper"

RSpec.describe "Api::V1::Events", type: :request do
  let(:valid_headers) { {"X-API-Key" => "test-api-key"} }
  let(:valid_params) do
    {
      id: "event-123",
      name: "user.created",
      data: {user_id: 42, email: "test@example.com"}
    }
  end

  before do
    # Configure test API key
    DurableSteps.configure do |config|
      config.api_key = "test-api-key"
      config.app_id = "test-app"
    end

    # Stub EventRouterJob
    stub_const("EventRouterJob", Class.new(ApplicationJob))
    allow(EventRouterJob).to receive(:perform_later)
  end

  describe "POST /api/v1/e/:key" do
    context "with valid API key" do
      it "creates a new event" do
        expect {
          post "/api/v1/e/test-api-key", params: valid_params, as: :json
        }.to change(Event, :count).by(1)

        expect(response).to have_http_status(:created)

        json = JSON.parse(response.body)
        expect(json["success"]).to be true
        expect(json["event"]["id"]).to eq("event-123")
        expect(json["event"]["name"]).to eq("user.created")
        expect(json["event"]["status"]).to eq("processing")

        event = Event.last
        expect(event.event_id).to eq("event-123")
        expect(event.name).to eq("user.created")
        expect(event.data).to eq({"user_id" => 42, "email" => "test@example.com"})
        expect(event.app_id).to eq("test-app")
      end

      it "handles duplicate events via deduplication" do
        # Create first event
        post "/api/v1/e/test-api-key", params: valid_params, as: :json
        expect(response).to have_http_status(:created)

        # Try to create duplicate
        expect {
          post "/api/v1/e/test-api-key", params: valid_params, as: :json
        }.not_to change(Event, :count)

        expect(response).to have_http_status(:created)
        json = JSON.parse(response.body)
        expect(json["event"]["id"]).to eq("event-123")
      end

      it "processes the event asynchronously" do
        post "/api/v1/e/test-api-key", params: valid_params, as: :json

        expect(EventRouterJob).to have_received(:perform_later).with(Event.last)
      end

      it "accepts API key in URL parameter" do
        post "/api/v1/e/test-api-key", params: valid_params, as: :json
        expect(response).to have_http_status(:created)
      end

      it "accepts API key in header" do
        post "/api/v1/e/ignored", params: valid_params, headers: valid_headers, as: :json
        expect(response).to have_http_status(:created)
      end

      it "validates required fields" do
        post "/api/v1/e/test-api-key", params: {data: {foo: "bar"}}, as: :json

        expect(response).to have_http_status(:unprocessable_entity)
        json = JSON.parse(response.body)
        expect(json["error"]).to eq("Validation failed")
        expect(json["errors"]).to include("Name can't be blank")
      end

      it "handles missing event_id by returning bad request" do
        params = valid_params.except(:id)

        post "/api/v1/e/test-api-key", params: params, as: :json

        expect(response).to have_http_status(:bad_request)
        json = JSON.parse(response.body)
        expect(json["error"]).to eq("Bad request")
        expect(json["message"]).to eq("event_id is required")
      end
    end

    context "with invalid API key" do
      it "returns unauthorized" do
        post "/api/v1/e/wrong-key", params: valid_params, as: :json

        expect(response).to have_http_status(:unauthorized)
        json = JSON.parse(response.body)
        expect(json["error"]).to eq("Invalid or missing API key")
      end

      it "returns unauthorized with missing key" do
        post "/api/v1/e/", params: valid_params, as: :json

        expect(response).to have_http_status(:unauthorized)
      end
    end

    context "with malformed data" do
      it "handles non-JSON data gracefully" do
        post "/api/v1/e/test-api-key",
          params: "not json",
          headers: {"Content-Type" => "text/plain"}

        expect(response).to have_http_status(:bad_request)
      end
    end

    context "error handling" do
      it "handles unexpected errors gracefully" do
        allow(Event).to receive(:create_with_deduplication!).and_raise(StandardError, "Unexpected error")

        post "/api/v1/e/test-api-key", params: valid_params, as: :json

        expect(response).to have_http_status(:internal_server_error)
        json = JSON.parse(response.body)
        expect(json["error"]).to eq("Internal server error")
      end
    end
  end
end
