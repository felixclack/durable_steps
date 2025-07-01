class CrashRecoveryDemoFunction
  include DurableSteps::Function

  id "crash-recovery-demo"
  triggers event: "demo.crash_recovery"

  step :download_data do |ctx|
    Rails.logger.info "[CrashRecoveryDemo] Downloading data..."
    sleep 1 # Simulate time-consuming operation
    {
      records: 1000,
      source: "api.example.com",
      downloaded_at: Time.current
    }
  end

  step :process_data do |ctx|
    data = ctx.fetch(:download_data)
    Rails.logger.info "[CrashRecoveryDemo] Processing #{data[:records]} records..."
    sleep 1 # Simulate processing time
    
    # Simulate a crash if requested in event data
    if ctx.event[:crash_at_step] == "process_data"
      raise "Simulated crash during data processing!"
    end
    
    {
      processed: data[:records],
      errors: 0,
      processed_at: Time.current
    }
  end

  step :save_results do |ctx|
    processing_result = ctx.fetch(:process_data)
    Rails.logger.info "[CrashRecoveryDemo] Saving results..."
    sleep 1 # Simulate save time
    
    # Simulate a crash if requested in event data
    if ctx.event[:crash_at_step] == "save_results"
      raise "Simulated crash during save!"
    end
    
    {
      saved: true,
      location: "database",
      total_processed: processing_result[:processed],
      saved_at: Time.current
    }
  end

  step :send_notification do |ctx|
    save_result = ctx.fetch(:save_results)
    Rails.logger.info "[CrashRecoveryDemo] Sending notification..."
    
    notification_message = "Processing complete! Processed #{save_result[:total_processed]} records"
    Rails.logger.info "[CrashRecoveryDemo] Notification: #{notification_message}"
    
    {
      notification_sent: true,
      message: notification_message,
      sent_at: Time.current
    }
  end
end