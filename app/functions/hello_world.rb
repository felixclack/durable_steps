class HelloWorld
  include DurableSteps::Function

  id "hello_world"
  triggers event: "hello.world"

  step :say_hi do |ctx|
    # Keep track of how many times the step actually executed so our integration
    # test can verify exactly-once semantics.
    counter_key = "executions_#{ctx.run_id}"
    Rails.cache.increment(counter_key, 1, initial: 0)

    "Hello, world!"
  end
end