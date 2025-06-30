# frozen_string_literal: true

require "thor"
require_relative "../durable_steps"
require_relative "cli/base"
require_relative "cli/events"
require_relative "cli/functions"
require_relative "cli/server"

module DurableSteps
  module CLI
    class Main < Thor
      desc "version", "Display DurableSteps version"
      def version
        puts "DurableSteps v#{DurableSteps::VERSION}"
      end

      desc "events SUBCOMMAND ...ARGS", "Manage events"
      subcommand "events", Events

      desc "functions SUBCOMMAND ...ARGS", "Manage functions"
      subcommand "functions", Functions

      desc "server SUBCOMMAND ...ARGS", "Manage server"
      subcommand "server", Server

      desc "dev", "Start development server with all services"
      def dev
        say "Starting DurableSteps development server...", :green
        system("bin/dev")
      end

      desc "console", "Start an interactive console"
      def console
        require_relative "../../config/environment"
        require "irb"
        IRB.start
      end
    end
  end
end
