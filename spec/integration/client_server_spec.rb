require "rails_helper"

RSpec.describe "Client-Server Integration", type: :request do
  include ActiveJob::TestHelper

  before do
    # Configure DurableSteps
    DurableSteps.configure do |config|
      config.api_key = "test-api-key"
      config.app_id = "test-app"
    end

    # Stub EventRouterJob
    stub_const("EventRouterJob", Class.new(ApplicationJob))
    allow(EventRouterJob).to receive(:perform_later)
  end

  describe "using client to send events" do
    it "demonstrates end-to-end workflow" do
      # Step 1: Send event via API
      post "/api/v1/e/test-api-key",
        params: {
          id: "demo-event-123",
          name: "user.signup",
          data: {
            user_id: 42,
            email: "demo@example.com"
          }
        },
        as: :json

      expect(response).to have_http_status(:created)
      json_response = JSON.parse(response.body)
      expect(json_response["success"]).to be true

      # Step 2: Verify event was created
      event = Event.find_by(event_id: "demo-event-123")
      expect(event).to be_present
      expect(event.name).to eq("user.signup")
      expect(event.status).to eq("processing")

      # Step 3: Verify EventRouterJob was enqueued
      expect(EventRouterJob).to have_received(:perform_later).with(event)
    end

    it "handles duplicate events correctly" do
      event_params = {
        id: "duplicate-123",
        name: "test.event",
        data: {test: true}
      }

      # First request
      post "/api/v1/e/test-api-key", params: event_params, as: :json
      expect(response).to have_http_status(:created)

      # Duplicate request
      post "/api/v1/e/test-api-key", params: event_params, as: :json
      expect(response).to have_http_status(:created)

      # Should only have one event
      expect(Event.where(event_id: "duplicate-123").count).to eq(1)
    end

    it "validates API key" do
      post "/api/v1/e/wrong-key",
        params: {
          id: "test-123",
          name: "test.event",
          data: {}
        },
        as: :json

      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "health check" do
    it "responds to health endpoint" do
      get "/up"
      expect(response).to have_http_status(:ok)
    end
  end
end