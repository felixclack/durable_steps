namespace :durable_steps do
  desc "Demonstrate crash recovery capability"
  task crash_recovery_demo: :environment do
    require Rails.root.join("app/functions/crash_recovery_demo_function")
    
    run_id = SecureRandom.uuid
    puts "\n🚀 Starting Crash Recovery Demo"
    puts "=" * 60
    puts "Run ID: #{run_id}"
    puts "This demo will simulate crashes and show automatic recovery.\n\n"
    
    # Step 1: Run until crash at process_data
    puts "Step 1: Simulating crash during data processing..."
    begin
      RunFunctionJob.perform_now(
        "CrashRecoveryDemoFunction",
        event: {crash_at_step: "process_data"},
        run_id: run_id
      )
    rescue => e
      puts "💥 Crashed as expected: #{e.message}"
    end
    
    # Show checkpoint status
    checkpoint = DurableSteps::Checkpoint.new(
      run_id: run_id,
      function_class: CrashRecoveryDemoFunction
    )
    puts "\n📊 Checkpoint Status:"
    puts "  - download_data: #{checkpoint.step_completed?('download_data') ? '✅ Completed' : '⏳ Pending'}"
    puts "  - process_data: #{checkpoint.step_completed?('process_data') ? '✅ Completed' : '⏳ Pending'}"
    puts "  - save_results: #{checkpoint.step_completed?('save_results') ? '✅ Completed' : '⏳ Pending'}"
    puts "  - send_notification: #{checkpoint.step_completed?('send_notification') ? '✅ Completed' : '⏳ Pending'}"
    
    # Step 2: Resume and crash at save_results
    puts "\n\nStep 2: Resuming execution, will crash during save..."
    sleep 2
    begin
      RunFunctionJob.perform_now(
        "CrashRecoveryDemoFunction",
        event: {crash_at_step: "save_results"},
        run_id: run_id
      )
    rescue => e
      puts "💥 Crashed again as expected: #{e.message}"
    end
    
    # Show updated checkpoint status
    checkpoint = DurableSteps::Checkpoint.new(
      run_id: run_id,
      function_class: CrashRecoveryDemoFunction
    )
    puts "\n📊 Updated Checkpoint Status:"
    puts "  - download_data: #{checkpoint.step_completed?('download_data') ? '✅ Completed' : '⏳ Pending'}"
    puts "  - process_data: #{checkpoint.step_completed?('process_data') ? '✅ Completed' : '⏳ Pending'}"
    puts "  - save_results: #{checkpoint.step_completed?('save_results') ? '✅ Completed' : '⏳ Pending'}"
    puts "  - send_notification: #{checkpoint.step_completed?('send_notification') ? '✅ Completed' : '⏳ Pending'}"
    
    # Step 3: Final resume to completion
    puts "\n\nStep 3: Final resume, should complete successfully..."
    sleep 2
    RunFunctionJob.perform_now(
      "CrashRecoveryDemoFunction",
      event: {},  # No crash this time
      run_id: run_id
    )
    
    # Show final status
    checkpoint = DurableSteps::Checkpoint.new(
      run_id: run_id,
      function_class: CrashRecoveryDemoFunction
    )
    puts "\n📊 Final Checkpoint Status:"
    puts "  - download_data: #{checkpoint.step_completed?('download_data') ? '✅ Completed' : '⏳ Pending'}"
    puts "  - process_data: #{checkpoint.step_completed?('process_data') ? '✅ Completed' : '⏳ Pending'}"
    puts "  - save_results: #{checkpoint.step_completed?('save_results') ? '✅ Completed' : '⏳ Pending'}"
    puts "  - send_notification: #{checkpoint.step_completed?('send_notification') ? '✅ Completed' : '⏳ Pending'}"
    
    puts "\n✨ Demo Complete!"
    puts "Despite multiple crashes, the function completed successfully"
    puts "by resuming from the last checkpoint each time."
    puts "\n🔍 Key Observations:"
    puts "  1. Each step was executed exactly once"
    puts "  2. Results were preserved across crashes"
    puts "  3. The function resumed from where it left off"
    puts "=" * 60
  end
end