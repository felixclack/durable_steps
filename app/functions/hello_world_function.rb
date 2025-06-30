class HelloWorldFunction
  include DurableSteps::Function

  id "hello_world"
  triggers event: "hello.world"

  step :say_hi do |ctx|
    # Keep track of how many times the step actually executed so our integration
    # test can verify exactly-once semantics.
    counter_key = "executions_#{ctx.run_id}"
    current_count = Rails.cache.read(counter_key) || 0
    Rails.cache.write(counter_key, current_count + 1)

    "Hello, world!"
  end
end
