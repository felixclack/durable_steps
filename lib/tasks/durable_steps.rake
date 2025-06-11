namespace :durable_steps do
  desc "Send a demo event and run HelloWorldFunction inline"
  task demo_event: :environment do
    payload = { "message" => "HelloWorld" }
    puts "\n==> Dispatching demo event to HelloWorldFunction…"
    HelloWorldFunction.run(payload)
    puts "Done. Check your logs for the greeting!"
  end
end
