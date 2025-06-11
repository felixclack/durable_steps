# frozen_string_literal: true

module DurableSteps
  class Engine < ::Rails::Engine
    isolate_namespace DurableSteps

    # Autoload application directories inside the host app when this engine is
    # used standalone (i.e., this repository acts as both engine and host app).
    config.autoload_paths << root.join("app", "models")
    config.autoload_paths << root.join("app", "jobs")
    config.autoload_paths << root.join("app", "controllers")
    config.autoload_paths << root.join("app", "functions")

    # Ensure that Solid* migrations can be copied to dummy host during testing.
    initializer "durable_steps.append_migrations" do |app|
      unless app.root.to_s.match?(root.to_s)
        config.paths["db/migrate"].expanded.each do |expanded_path|
          app.config.paths["db/migrate"] << expanded_path
        end
      end
    end
  end
end
