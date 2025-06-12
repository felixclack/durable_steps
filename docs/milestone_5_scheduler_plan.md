# Milestone 5 — Scheduler & Cron Implementation Plan

_Linked to section **6. Implementation Phases — Week 5** in `tech_plan.md`_

---

## 1. Goals

1. Provide a **generic scheduling engine** capable of:
   * Delaying the continuation of a running **step** via `step.sleep_until(timestamp)`.
   * Emitting **cron-style events** (e.g. `cron/0 5 * * *`) that can drive functions.
2. Rely **exclusively on Solid Queue**'s delayed & recurring jobs — no extra tables, no Redis.
3. Expose simple **DSL primitives** so users can declare time-based behaviour without boilerplate.
4. Ship with a **full test suite** (PostgreSQL + SQLite) demonstrating deterministic resume and event delivery.

Definition of Done (DOD):
* Any step may pause with `sleep_until` and is resumed exactly once on/after the requested time.
* A function declared with `triggers cron: "0 5 * * *"` receives the event daily at 05:00 server time.
* End-to-end tests pass on both adapters.

---

## 2. Architectural Overview

Component | Responsibility | Rails/Solid Primitive
---|---|---
`StepSleeper` | Calculates delay & re-enqueues current `RunFunctionJob` continuation. | `ActiveJob::Continuation` + `enqueue_at` (Solid Queue)
`CronEventJob` (recurring) | Emits synthetic `event` rows on cron schedule. | `SolidQueue::RecurringJob`
`DSL::SleepHelpers` | Adds `step.sleep_until` helper. | Ruby DSL macro
`DSL::CronTrigger` | Parses cron string → `CronEventJob` config. | Ruby DSL macro

---

## 3. Deliverables

1. `app/jobs/durable_steps/cron_event_job.rb`
2. `app/lib/durable_steps/step_sleeper.rb`
3. DSL extensions in `lib/durable_steps/function.rb`
4. Migration adding `cron_key` index to `events` (for fast lookup).
5. RSpec integration tests:
   * `spec/scheduler/sleep_until_spec.rb`
   * `spec/scheduler/cron_events_spec.rb`
6. Documentation snippet in `README.md`.

---

## 4. Detailed Task Breakdown (for the *Scheduler Agent*)

### A. Research & Spike (0.5 day)
1. Read Solid Queue documentation on `enqueue_at` & `RecurringJob`.
2. Verify cron parser gems available or roll simple parser (prefer `fugit`).

### B. Step Sleeper (1 day)
1. Create `StepSleeper` service:
   * Accepts `run_id`, `continuation_token`, `timestamp`.
   * Calculates delay (seconds) = `timestamp - Time.current` (clamp at 0).
   * Calls `MyJob.set(wait: delay).perform_later(token…)`.
2. Expose in DSL:
   ```ruby
   step "long_wait" do |ctx|
     ctx.sleep_until 2.hours.from_now
   end
   ```
3. Ensure idempotency: multiple calls coalesce to the earliest timestamp.

### C. Cron Event Publisher (1 day)
1. Create `CronEventJob` inheriting from `ApplicationJob` with `RecurringJob` DSL:
   ```ruby
   class CronEventJob < ApplicationJob
     queue_as :scheduler
     recurring cron: "*/5 * * * *" # to be overwritten per instance
     def perform(cron_key)
       DurableSteps::Events.create!(name: "cron/#{cron_key}")
     end
   end
   ```
2. Add initializer that, on boot, registers a `CronEventJob` for each unique cron string found in function descriptors.
3. Store mapping `cron_key` (slugged cron) → function list in memory/cache.

### D. DSL Extensions (0.5 day)
1. In `DurableSteps::Function`, add class-level `triggers cron: "…"` syntax.
2. Parse & persist the cron expression into `DurableSteps.config` for boot-time registration.

### E. Database & Performance (0.5 day)
1. Add `index events on name where name like 'cron/%'` (partial index) for quick look-up.
2. Verify Solid Queue advisory locks prevent duplicate enqueue.

### F. Testing (1 day)
1. **Sleep-until spec**: Define a dummy function, freeze time, run job, advance time, assert resume.
2. **Cron spec**: Boot test app, advance time by 1 hour in `Timecop`, ensure correct number of events.

### G. Docs & DX (0.5 day)
1. Update README with examples.
2. Add generator `rails g durable_steps:function MyCron --cron "0 * * * *"` (stretch).

### H. Code Review & QA (0.5 day)
1. Open PR labelled `component/scheduler`.
2. Pair review with Runtime Agent; run benchmark script.

---

## 5. Progress Checklist

- [ ] A. Research completed (docs links captured)
- [ ] B1. `StepSleeper` service class committed
- [ ] B2. DSL `sleep_until` helper exposed
- [ ] B3. Idempotency guard implemented
- [ ] C1. `CronEventJob` skeleton merged
- [ ] C2. Boot-time registration logic added
- [ ] D1. DSL `triggers cron:` available
- [ ] E1. DB index migration merged
- [ ] F1. `sleep_until_spec` green on PG & SQLite
- [ ] F2. `cron_events_spec` green on PG & SQLite
- [ ] G1. README examples updated
- [ ] H1. PR approved & merged into `main`

---

## 6. Timeline Estimate

Task | Effort | Owner
---|---|---
A | 0.5 d | Scheduler Agent
B | 1 d | Runtime Agent
C | 1 d | Scheduler Agent
D | 0.5 d | DSL Agent
E | 0.5 d | API Agent
F | 1 d | Test Agent
G | 0.5 d | UI Agent
H | 0.5 d | Lead Engineer
**Total** | **5.5 dev-days** (≃ Week 5 budget) |

---

Happy scheduling! 🚀 