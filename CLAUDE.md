# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

Durable Steps is a Rails-native, durable workflow engine powered by Rails 8's Solid Stack (Solid Queue, Solid Cache, and Solid Cable). It enables building resilient workflows that can survive crashes and resume from their last completed step.

## Development Commands

### Setup and Running
```bash
bin/setup              # Install dependencies, prepare database
bin/dev               # Start full stack (web + Solid Queue + Solid Cable)
bin/rails server      # Start just the web server
bin/jobs              # Start job processor separately
```

### Testing
```bash
bundle exec rspec                           # Run full test suite
bundle exec rspec spec/path/to/test_spec.rb # Run specific test file
bundle exec rspec spec/path/to/test_spec.rb:42 # Run specific test at line 42
```

### Code Quality
```bash
bin/lint                # Run StandardRB linter (preferred)
bundle exec standardrb  # Alternative StandardRB command
bin/brakeman           # Security analysis
```

### Demo Workflow
```bash
# With running worker (requires bin/dev in separate terminal)
bin/rails durable_steps:demo_event

# Inline execution without worker
bin/rails runner 'HelloWorldDemo.run'
```

## Architecture Overview

### Core Components

1. **DurableSteps::Function** (`lib/durable_steps/function.rb`)
   - Base module providing DSL for defining workflow functions
   - Key features: event triggers, concurrency control, rate limiting, step memoization
   - Functions are defined with `function_id`, `on_event`, and `step` blocks

2. **DurableSteps::Context** (`lib/durable_steps/context.rb`)
   - Carries event data through workflow execution
   - Manages step memoization via MemoStore

3. **DurableSteps::MemoStore** (`lib/durable_steps/memo_store.rb`)
   - Persists step results using Rails.cache
   - Enables crash recovery by storing intermediate results

4. **RunFunctionJob** (`app/jobs/run_function_job.rb`)
   - ActiveJob that executes functions durably
   - Applies flow control policies before execution
   - Handles retries with exponential backoff

### Flow Control System

- **FlowControlPolicy** (`app/models/flow_control_policy.rb`): Evaluates concurrency and throttling rules
- **FlowControlCounter** (`app/models/flow_control_counter.rb`): Tracks execution metrics in PostgreSQL

### Database Architecture

Uses multiple PostgreSQL schemas:
- Main application schema
- `queue` schema for Solid Queue
- `cache` schema for Solid Cache  
- `cable` schema for Solid Cable

### Key Design Patterns

1. **Step Memoization**: Each step in a function can be memoized to avoid re-execution on retries
2. **Event-Driven**: Functions are triggered by events with specific types
3. **Crash Recovery**: Functions automatically resume from the last completed step after crashes
4. **Flow Control**: Built-in concurrency limiting and rate throttling per function

## Testing Approach

- Framework: RSpec Rails
- Test database is automatically managed
- Integration tests simulate crashes and verify recovery
- Use `rails_helper` for Rails-specific tests, `spec_helper` for unit tests

## Important Notes

- This is a Rails 8 application using the new Solid Stack
- Linting is handled by StandardRB (zero-config RuboCop wrapper)
- The project includes a working example in `app/functions/hello_world_function.rb`
- Flow control policies can be configured per function for concurrency and rate limiting