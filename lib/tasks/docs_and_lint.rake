require "yard"

# Generate API documentation with Yard
YARD::Rake::YardocTask.new(:yard) do |t|
  t.options = [ "--output-dir", "doc/api" ]
end

namespace :lint do
  desc "Run StandardRB linter"
  task :standard do
    sh "bundle exec standardrb"
  end

  desc "Run RuboCop linter"
  task :rubocop do
    sh "bundle exec rubocop"
  end
end

# Shortcut task
desc "Run all linters (Standard + RuboCop)"
task lint: [ "lint:standard", "lint:rubocop" ]
