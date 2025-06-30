require "securerandom"

module HelloWorldDemo
  module_function

  # Enqueue and wait for the HelloWorld function to complete when run via
  # `bin/rails runner 'HelloWorldDemo.run'`.
  def run(event_payload = {})
    run_id = SecureRandom.uuid

    puts "[HelloWorldDemo] Starting run_id=#{run_id}..."

    # Perform immediately in the foreground for demo purposes.
    RunFunctionJob.perform_now("HelloWorldFunction", event: event_payload, run_id: run_id)

    result = Rails.cache.read("durable_steps:#{run_id}:say_hi")
    puts "[HelloWorldDemo] Result: #{result}"

    result
  end
end
