# frozen_string_literal: true

Gem::Specification.new do |spec|
  spec.name          = "durable_steps"
  spec.version       = DurableSteps::VERSION
  spec.authors       = [ "DurableSteps Team" ]
  spec.email         = [ "dev@example.com" ]

  spec.summary       = "Durable, resumable workflows built on Rails 8 Solid Stack"
  spec.homepage      = "https://github.com/your-org/durable_steps"
  spec.license       = "MIT"

  spec.files         = Dir["{app,config,lib}/**/*", "LICENSE", "README.md"].reject { |f| File.directory?(f) }
  spec.require_paths = [ "lib" ]

  spec.add_dependency "rails", ">= 8.0.0"
  spec.add_dependency "solid_queue"
  spec.add_dependency "solid_cache"
  spec.add_dependency "solid_cable"
  spec.add_dependency "thor"

  spec.add_development_dependency "rspec-rails"
  spec.add_development_dependency "standard"
  spec.add_development_dependency "yard"
  spec.add_development_dependency "rubocop-rails"
end
