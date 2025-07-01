# frozen_string_literal: true

module DurableSteps
  module CLI
    class Events < Base
      desc "send NAME", "Send an event"
      option :data, type: :hash, default: {}, desc: "Event data as key:value pairs"
      option :id, type: :string, desc: "Event ID (for deduplication)"
      option :app_id, type: :string, desc: "Override app ID"
      def send(name)
        response = client.send_event(
          name: name,
          data: options[:data],
          id: options[:id]
        )

        say "Event sent successfully!", :green
        say "Event ID: #{response.dig("event", "id")}"
        say "Status: #{response.dig("event", "status")}"

        if options[:verbose]
          say "\nFull response:"
          say format_json(response)
        end
      rescue DurableSteps::Client::Error => e
        handle_error(e)
      end

      desc "list", "List recent events"
      option :limit, type: :numeric, default: 10, desc: "Number of events to show"
      option :status, type: :string, desc: "Filter by status (pending, processing, completed, failed)"
      def list
        load_environment

        scope = Event.recent.limit(options[:limit])
        scope = scope.where(status: options[:status]) if options[:status]

        events = scope.all

        if events.empty?
          say "No events found.", :yellow
          return
        end

        # Table header
        say "Event ID                             Name                      Status       Received At"
        say "-" * 100

        events.each do |event|
          color = case event.status
          when "completed" then :green
          when "failed" then :red
          when "processing" then :yellow
          else :white
          end

          say format(
            "%-36s %-25s %-12s %s",
            event.event_id,
            event.name.truncate(25),
            event.status,
            format_time(event.received_at)
          ), color
        end
      end

      desc "show EVENT_ID", "Show details of a specific event"
      def show(event_id)
        load_environment

        event = Event.find_by(event_id: event_id)

        unless event
          say "Event not found: #{event_id}", :red
          exit 1
        end

        say "Event Details", :bold
        say "-" * 40
        say "Event ID: #{event.event_id}"
        say "Name: #{event.name}"
        say "Status: #{event.status}"
        say "App ID: #{event.app_id || "N/A"}"
        say "Received: #{format_time(event.received_at)}"
        say "Created: #{format_time(event.created_at)}"
        say "Updated: #{format_time(event.updated_at)}"

        if event.failed?
          say "\nError:", :red
          say event.error_message
          say "Retry count: #{event.retry_count}"
        end

        say "\nData:", :bold
        say format_json(event.data)
      end

      desc "replay EVENT_ID", "Replay an event"
      def replay(event_id)
        load_environment

        event = Event.find_by(event_id: event_id)

        unless event
          say "Event not found: #{event_id}", :red
          exit 1
        end

        say "Replaying event: #{event.name} (#{event.event_id})", :yellow

        # Reset status and process again
        event.update!(status: "pending", error_message: nil)
        event.process!

        say "Event replayed successfully!", :green
      rescue => e
        handle_error(e)
      end
    end
  end
end
