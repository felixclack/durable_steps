class EventRouterJob < ApplicationJob
  queue_as :default

  def perform(event)
    Rails.logger.tagged("EventRouter", event_id: event.event_id) do
      Rails.logger.info "Routing event: #{event.name}"

      # Find all functions that are triggered by this event
      matching_functions = find_matching_functions(event.name)

      if matching_functions.empty?
        Rails.logger.warn "No functions registered for event: #{event.name}"
        event.complete!
        return
      end

      # Enqueue a RunFunctionJob for each matching function
      matching_functions.each do |function_class|
        Rails.logger.info "Dispatching to function: #{function_class.name}"

        run_id = "#{event.event_id}-#{function_class.name}-#{SecureRandom.hex(4)}"

        RunFunctionJob.perform_later(
          function_class.name,
          event: event.data.merge("event_id" => event.event_id, "event_name" => event.name),
          run_id: run_id
        )
      end

      event.complete!
    end
  rescue => e
    Rails.logger.error "Failed to route event #{event.event_id}: #{e.message}"
    Rails.logger.error e.backtrace.join("\n")

    event.fail!("Routing failed: #{e.message}")

    # Retry failed events
    if event.retryable?
      self.class.set(wait: calculate_retry_delay(event.retry_count)).perform_later(event)
    end
  end

  private

  def find_matching_functions(event_name)
    # Find all classes that include DurableSteps::Function
    matching_functions = []

    ObjectSpace.each_object(Class) do |klass|
      # Check if this class includes DurableSteps::Function
      next unless klass.included_modules.include?(DurableSteps::Function)

      # Skip anonymous classes (created in tests)
      next if klass.name.nil?

      # Check if this function is triggered by the event
      triggers = klass._triggers || {}

      if triggers[:event]
        # Support wildcards in event names
        event_pattern = triggers[:event].gsub("*", ".*")
        if event_name.match?(/\A#{event_pattern}\z/)
          matching_functions << klass
        end
      end
    end

    matching_functions
  end

  def calculate_retry_delay(retry_count)
    # Exponential backoff: 5s, 25s, 125s
    (5**retry_count).seconds
  end
end
