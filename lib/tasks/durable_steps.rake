namespace :durable_steps do
  desc "Send a demo event and run HelloWorldFunction inline"
  task demo_event: :environment do
    payload = {"message" => "HelloWorld"}
    puts "\n==> Dispatching demo event to HelloWorldFunction…"
    # Ensure the function is loaded
    require Rails.root.join("app/functions/hello_world_function")
    HelloWorldFunction.run(payload)
    puts "Done. Check your logs for the greeting!"
  end
end
