class HelloWorldFunction
  include DurableSteps::Function

  id "hello-world"
  triggers event: "demo/hello"

  step "say_hello" do |ctx|
    Rails.logger.info("[HelloWorldFunction] Hello event received: #{ctx.event.inspect}")
    "Hello from DurableSteps!"
  end
end
