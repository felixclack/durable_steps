# frozen_string_literal: true

module DurableSteps
  module CLI
    class Server < Base
      desc "start", "Start the DurableSteps server"
      option :port, type: :numeric, default: 3000, desc: "Port to run on"
      option :workers, type: :boolean, default: true, desc: "Start background workers"
      def start
        say "Starting DurableSteps server on port #{options[:port]}...", :green

        if options[:workers]
          say "Starting with background workers enabled"
          exec "bin/dev"
        else
          say "Starting without background workers"
          exec "bin/rails server -p #{options[:port]}"
        end
      end

      desc "workers", "Start only the background workers"
      def workers
        say "Starting DurableSteps background workers...", :green
        exec "bin/jobs"
      end

      desc "status", "Check server status"
      def status
        begin
          response = client.ping
          if response
            say "Server is running ✓", :green
            say "Base URL: #{client.base_url}"
          else
            say "Server is not responding", :red
          end
        rescue => e
          say "Server is not responding: #{e.message}", :red
        end

        # Check if workers are running
        load_environment

        recent_job = Event.processing.where("updated_at > ?", 1.minute.ago).exists?
        if recent_job
          say "Workers appear to be active ✓", :green
        else
          say "No recent worker activity detected", :yellow
        end
      end

      desc "logs", "Tail server logs"
      option :lines, type: :numeric, default: 100, desc: "Number of lines to show"
      option :follow, type: :boolean, default: false, aliases: "-f", desc: "Follow log output"
      def logs
        log_file = Rails.root.join("log/development.log")

        unless File.exist?(log_file)
          say "Log file not found: #{log_file}", :red
          exit 1
        end

        if options[:follow]
          exec "tail -f -n #{options[:lines]} #{log_file}"
        else
          exec "tail -n #{options[:lines]} #{log_file}"
        end
      end

      desc "stats", "Show server statistics"
      def stats
        load_environment

        say "DurableSteps Statistics", :bold
        say "=" * 40

        # Event stats
        total_events = Event.count
        say "\nEvents:"
        say "  Total: #{total_events}"
        Event::VALID_STATUSES.each do |status|
          count = Event.where(status: status).count
          percentage = (total_events > 0) ? (count.to_f / total_events * 100).round(1) : 0
          say "  #{status.capitalize}: #{count} (#{percentage}%)"
        end

        # Recent activity
        say "\nRecent Activity (last 24 hours):"
        recent_events = Event.where("created_at > ?", 24.hours.ago).count
        say "  Events received: #{recent_events}"

        # Flow control stats
        if FlowControlCounter.exists?
          say "\nFlow Control:"
          active_counters = FlowControlCounter.where("updated_at > ?", 1.hour.ago).count
          say "  Active counters: #{active_counters}"
        end

        # Top event types
        say "\nTop Event Types:"
        Event.group(:name).order("count_all DESC").limit(5).count.each do |name, count|
          say "  #{name}: #{count}"
        end
      end
    end
  end
end
