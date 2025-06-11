require "rails_helper"

RSpec.describe "Health endpoint", type: :request do
  it "returns 200 OK on /up" do
    get "/up"

    expect(response).to have_http_status(:ok)
  end
end 