# frozen_string_literal: true

module DurableSteps
  module CLI
    class Functions < Base
      desc "list", "List all registered functions"
      def list
        load_environment

        functions = find_all_functions

        if functions.empty?
          say "No functions found.", :yellow
          say "Functions must include DurableSteps::Function to be registered."
          return
        end

        say "Registered Functions", :bold
        say "-" * 60

        functions.each do |function_class|
          say "\n#{function_class.name}", :green
          say "  ID: #{function_class._function_id || "Not set"}"

          triggers = function_class._triggers || {}
          if triggers[:event]
            say "  Triggers on: #{triggers[:event]}"
          end

          if function_class._concurrency_options.any?
            opts = function_class._concurrency_options
            say "  Concurrency: key=#{opts[:key]}, limit=#{opts[:limit]}"
          end

          if function_class._throttle_options.any?
            opts = function_class._throttle_options
            say "  Throttle: limit=#{opts[:limit]}, period=#{opts[:period]}"
          end

          steps = function_class._steps || []
          if steps.any?
            say "  Steps: #{steps.map { |s| s[:name] }.join(", ")}"
          end
        end
      end

      desc "execute FUNCTION_NAME", "Execute a function directly with test data"
      option :event, type: :hash, default: {}, desc: "Event data to pass to function"
      option :run_id, type: :string, desc: "Run ID (defaults to random UUID)"
      def execute(function_name)
        load_environment

        # Find the function class
        function_class = function_name.constantize

        unless function_class.included_modules.include?(DurableSteps::Function)
          say "#{function_name} does not include DurableSteps::Function", :red
          exit 1
        end

        run_id = options[:run_id] || SecureRandom.uuid
        event_data = options[:event]

        say "Running #{function_name}...", :yellow
        say "Run ID: #{run_id}"
        say "Event data: #{format_json(event_data)}"
        say "-" * 60

        # Execute the function
        RunFunctionJob.perform_now(
          function_name,
          event: event_data,
          run_id: run_id
        )

        say "\nFunction completed successfully!", :green
      rescue NameError
        say "Function not found: #{function_name}", :red
        say "Make sure the function class exists and is loaded."
        exit 1
      rescue => e
        handle_error(e)
      end

      desc "test FUNCTION_NAME EVENT_NAME", "Test which functions would be triggered by an event"
      def test(function_name = nil, event_name = nil)
        load_environment

        if function_name && event_name.nil?
          # If only one argument, treat it as event name
          event_name = function_name
          function_name = nil
        end

        functions = find_all_functions

        if function_name
          functions = functions.select { |f| f.name == function_name }
        end

        if event_name
          matching = functions.select do |f|
            triggers = f._triggers || {}
            if triggers[:event]
              pattern = triggers[:event].gsub("*", ".*")
              event_name.match?(/\A#{pattern}\z/)
            end
          end

          say "Functions that would be triggered by '#{event_name}':", :bold

          if matching.empty?
            say "None", :yellow
          else
            matching.each do |f|
              say "  - #{f.name} (triggers on: #{f._triggers[:event]})", :green
            end
          end
        else
          say "Please provide an event name to test.", :red
          exit 1
        end
      end

      private

      def find_all_functions
        # Ensure all function files are loaded
        Dir[Rails.root.join("app/functions/**/*.rb")].each { |f| require f }

        # Find all classes that include DurableSteps::Function
        ObjectSpace.each_object(Class).select do |klass|
          klass.included_modules.include?(DurableSteps::Function) && klass.name
        end.sort_by(&:name)
      end
    end
  end
end
