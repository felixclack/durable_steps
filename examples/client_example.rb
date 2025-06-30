#!/usr/bin/env ruby
# frozen_string_literal: true

require_relative "../lib/durable_steps"

# Configure DurableSteps
DurableSteps.configure do |config|
  config.app_id = "example-app"
  config.api_key = ENV.fetch("DURABLE_STEPS_API_KEY", "development-api-key")
end

# Create a client instance
client = DurableSteps::Client.new

# Example 1: Send a simple event
puts "=== Example 1: Sending a simple event ==="
begin
  response = client.send_event(
    name: "user.created",
    data: {
      user_id: 123,
      email: "john@example.com",
      created_at: Time.now.iso8601
    }
  )
  puts "Event sent successfully!"
  puts "Response: #{response.inspect}"
rescue DurableSteps::Client::Error => e
  puts "Error sending event: #{e.message}"
end

puts "\n=== Example 2: Sending an event with custom ID ==="
begin
  response = client.send_event(
    name: "order.placed",
    id: "order-#{Time.now.to_i}",
    data: {
      order_id: 456,
      customer_id: 123,
      total: 99.99,
      items: [
        {product_id: 1, quantity: 2},
        {product_id: 2, quantity: 1}
      ]
    }
  )
  puts "Order event sent successfully!"
  puts "Event ID: #{response.dig("event", "id")}"
rescue DurableSteps::Client::Error => e
  puts "Error sending event: #{e.message}"
end

puts "\n=== Example 3: Checking API availability ==="
if client.ping
  puts "API is available!"
else
  puts "API is not responding"
end

puts "\n=== Example 4: Error handling ==="
# Create a client with invalid credentials
invalid_client = DurableSteps::Client.new(api_key: "invalid-key", app_id: "test")

begin
  invalid_client.send_event(name: "test.event", data: {test: true})
rescue DurableSteps::Client::AuthenticationError => e
  puts "Authentication failed: #{e.message}"
rescue DurableSteps::Client::NetworkError => e
  puts "Network error: #{e.message}"
rescue DurableSteps::Client::ServerError => e
  puts "Server error: #{e.message}"
end

puts "\n=== Example 5: Custom configuration ==="
# Create a client with custom configuration
custom_client = DurableSteps::Client.new(
  app_id: "custom-app",
  api_key: "custom-key",
  base_url: "https://api.example.com",
  timeout: 10 # 10 second timeout
)
puts "Custom client configured for: #{custom_client.base_url}"
