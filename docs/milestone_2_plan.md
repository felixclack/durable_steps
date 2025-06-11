# Milestone 2 Plan — DSL + RunFunctionJob MVP

> **Parent epic:** Project "Durable Steps" (see `docs/tech_plan.md`)
>
> **Time-box:** Week 2 (5 dev days)
>
> **Success criterion:** A demo `Function` class with a single `step` executes end-to-end via `RunFunctionJob`, persisting progress with ActiveJob continuations so that the job can be killed and resumed without repeating already-completed steps.

---

## 1  Objectives

1. Ship a minimal but functional `DurableSteps::Function` DSL that developers can subclass.
2. Implement `RunFunctionJob` that executes one-step functions durably using ActiveJob::Continuable + Solid Queue.
3. Provide an example function (`HelloWorld`) and a rake task/CLI to trigger it from an event so stakeholders can see a full happy-path run.
4. Establish the first integration test harness (RSpec) to verify exactly-once semantics across restarts.

---

## 2  Scope

### In-scope

* DSL macros:
  * `id` – unique identifier for the function (string)
  * `triggers` – accepts `event:` keyword for now (future: cron, schedule, etc.)
  * `step` – defines a continuable method segment
* Runtime primitives:
  * `DurableSteps::Context` object handed to every step (`ctx`)
  * `RunFunctionJob` with `continuable def execute_steps` skeleton
  * Basic event struct stored in the job arguments
* Persistence:
  * Use Solid Cache to memoise step results (single step only)
* Structured logging:
  * Emit `run_id` and `step_id` via `ActiveSupport::TaggedLogging` for every job and step message
* Autoload paths & engine wiring so that `app/functions/*.rb` is eager-loaded in dev/test.
* RSpec integration spec exercising:
  1. Send test event → router enqueues `RunFunctionJob`
  2. Job executes, persists result, signals completion
  3. When forced to `raise` halfway and retried, second run starts after the step boundary.

### Out-of-scope

* Multiple steps & branching
* Concurrency/throttle macros
* Dev UI, CLI replay, scheduler

---

## 3  Deliverables

| # | Artefact | Owner |
| - | -------- | ----- |
| 1 | `lib/durable_steps/function.rb` (DSL) | DSL Agent |
| 2 | `app/jobs/run_function_job.rb` | Runtime Agent |
| 3 | `lib/durable_steps/context.rb` | Runtime Agent |
| 4 | Example `app/functions/hello_world.rb` | DSL Agent |
| 5 | RSpec: `spec/integration/hello_world_spec.rb` | Test Agent |
| 6 | Docs: README snippet demonstrating usage | Docs Agent |
| 7 | Structured logging initializer (`config/initializers/durable_steps_logging.rb`) | Runtime Agent |

---

## 4  Work-breakdown & Estimates

| Day | Task | Detail |
| --- | ---- | ------ |
| Mon AM | DSL spike | Build `id`, `triggers`, `step` macros; write unit tests |
| Mon PM | Context object | Provide `event`, `memoize`, placeholder helpers |
| Tue | `RunFunctionJob` skeleton | Implement `perform`, `execute_steps`, continuable boundary |
| Wed | Solid Cache integration | Store/restore single step result |
| Thu AM | Example function + router stub | Hard-code trigger mapping for demo |
| Thu PM | End-to-end integration spec | Use `ActiveJob::TestAdapter` with Solid Queue |
| Fri | Structured logging & docs | Add tagged logging, update README/demo instructions |

> Estimates are conservative; spare cycles will be spent on spike for multiple-step support.

---

## 5  Acceptance Criteria

* [x] Running `bin/rails runner 'HelloWorldDemo.run'` completes successfully and prints the step result.
* [x] Killing the job mid-execution and rerunning resumes after the completed step (verified in logs/spec).
* [x] `bundle exec rspec spec/integration/hello_world_spec.rb` is green.
* [x] No RuboCop or Standard violations.
* [x] Logs include `run_id` and `step_id` fields for each step execution (verified in spec).

---

## 6  Risks & Mitigations

| Risk | Mitigation |
| ---- | ---------- |
| ActiveJob::Continuable API changes between rails-main and rails-8 RC | Pin against SHA, wrap calls behind adapter class |
| Cache miss / corruption causing step re-run | Write integration spec that deliberately purges cache mid-flow |
| DSL macro edge-cases (inheritance, anonymous classes) | Keep implementation minimal; add guard rails + warnings |

## 7  Decisions

1. Router → function mapping will follow **convention over configuration** (autoload + reflection).
2. This milestone will ship **structured logs** (`run_id`, `step_id`) using tagged logging.
3. **Sorbet** type-checking will *not* be integrated at this stage.

---

## 8  Next Steps after Milestone 2

* Add multi-step execution with automatic continuations (Milestone 3)
* Introduce concurrency/throttle controls (Milestone 4)
* Build scheduler primitives for cron & sleep (Milestone 5) 