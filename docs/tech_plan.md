## Tech Plan (Markdown) — *Project “Durable Steps”*

*Rails-8-native event-driven workflow engine inspired by Inngest*

---

### 1. Objectives

1. **Provide durable, resumable, exactly-once workflows on top of vanilla Rails 8.**
2. **Exploit the new “Solid” libraries** (Solid Queue, Solid Cache, Solid Cable) and **ActiveJob Continuations** so no Redis/Sidekiq is needed. ([github.com][1], [github.com][2], [reddit.com][3])
3. Ship as a **Ruby gem + Rails engine** that can be run locally (`rails server`) or hosted.

---

### 2. Architecture at a Glance

| Layer           | Rails 8 primitive                  | Responsibility                                             |
| --------------- | ---------------------------------- | ---------------------------------------------------------- |
| Event API       | Rails API-only controller          | Receive JSON events, validate, store in `events` table     |
| Router          | `EventRouterJob` (AJ)              | Fan events into **RunFunctionJob** instances               |
| Durable runtime | **ActiveJob + Solid Queue**        | Each function run = one job segmented by **Continuations** |
| Step state      | **Solid Cache**                    | Memoise step results; hydrate on resume                    |
| Scheduling      | Solid Queue delayed/recurring jobs | `step.sleep_until`, cron events                            |
| Realtime UI     | Hotwire + **Solid Cable**          | Live timeline of runs/steps                                |
| CLI             | Thor wrapper                       | `flowstone dev`, `flowstone replay`, etc.                  |

---

### 3. Key Design Decisions

| Decision                                        | Rationale                                                                                             |
| ----------------------------------------------- | ----------------------------------------------------------------------------------------------------- |
| **ActiveJob Continuations** for step boundaries | Gives automatic checkpoint & resume semantics without custom tables ([reddit.com][3])                 |
| **Solid Queue** as the only queue backend       | Runs from the same DB, supports delay, concurrency keys, priorities, recurring jobs ([github.com][1]) |
| **Solid Cache** for memoisation                 | Removes Redis/Memcached; large, SSD-backed cache for step results ([github.com][2])                   |
| **Solid Cable** for dev UI                      | No separate ActionCable Redis instance needed                                                         |
| PostgreSQL first                                | Solid Stack is optimised for PG; SQLite supported for dev                                             |

---

### 4. Component Breakdown & Agent Tasks

| #    | Component                   | Owner (Agent)         | Key Deliverables                                                             |
| ---- | --------------------------- | --------------------- | ---------------------------------------------------------------------------- |
| 4.1  | **DurableSteps::Client** (gem) | *SDK Agent*           | `send_event(name:, data:, id:)` with HTTP fallback                           |
| 4.2  | **Event API Engine**        | *API Agent*           | `POST /e/:key` endpoint, JSON schema validation, dedup by `event_id`         |
| 4.3  | **Function DSL**            | *DSL Agent*           | Macros: `id`, `triggers`, `concurrency`, `throttle`, `step` (continuable)    |
| 4.4  | **RunFunctionJob**          | *Runtime Agent*       | Job template using `continuable def execute_steps…` with Solid Queue options |
| 4.5  | **RouterJob**               | *Router Agent*        | Match events to subscribed functions; enqueue `RunFunctionJob`               |
| 4.6  | **Flow-Control Policy**     | *Policy Agent*        | Evaluate throttle / rate-limit; re-enqueue with `enqueue_at` if blocked      |
| 4.7  | **Scheduler**               | *Scheduler Agent*     | Cron & wake-ups via Solid Queue recurring jobs                               |
| 4.8  | **Dev UI**                  | *UI Agent*            | Hotwire dashboard streaming via Solid Cable; replay button                   |
| 4.9  | **CLI**                     | *CLI Agent*           | `flowstone dev`, `flowstone replay EVENT_ID`                                 |
| 4.10 | **Observability**           | *Observability Agent* | Structured logging, timeline queries, error aggregation                      |

---

### 5. Interfaces & Examples

```ruby
# config/initializers/flowstone.rb
DurableSteps.configure do |c|
  c.app_id   = "acme-store"
  c.api_key  = ENV["FLOWSTONE_KEY"]
end
```

```ruby
# app/functions/sync_systems.rb
class SyncSystems
  include DurableSteps::Function

  id        "sync-systems"
  triggers  event: "auto/sync.request"
  concurrency key: "event.data.account_id", limit: 2
  throttle  limit: 3, period: 1.minute

  step "get_data" do |ctx|
    External.fetch(ctx.event["account_id"])
  end

  step "save" do |ctx, data|
    Account.upsert_all(data)
  end
end
```

Behind the scenes each `step` compiles to a **continuation segment** inside `RunFunctionJob`. If the process crashes after `get_data`, Solid Queue re-enqueues the job at `save`, and `ctx.memoize` pulls the stored return value from Solid Cache. ([github.com][1], [github.com][2])

---

### 6. Implementation Phases (2-month track)

| Wk | Milestone                   | Success Criteria                                                  |
| -- | --------------------------- | ----------------------------------------------------------------- |
| 0  | Project bootstrapped        | Gem skeleton, CI, Thor scaffolding                                |
| 1  | Event ingestion live        | Events land in DB; CLI can `send_event`                           |
| 2  | DSL + RunFunctionJob MVP    | First function runs end-to-end with one step                      |
| 3  | Continuations & memoisation | Job restarts at step boundaries; Solid Cache stores return values |
| 4  | Flow-control & concurrency  | Tests show throttle + concurrency keys enforced                   |
| 5  | Scheduler & cron events     | `step.sleep_until` and `cron/**` events working                   |
| 6  | Hotwire Dev UI              | Live timeline, job log stream                                     |
| 7  | Replay + CLI polish         | `durable_steps replay` reproduces run locally                         |
| 8  | Public gem release          | README, examples, semver 0.1.0 on RubyGems                        |

---

### 7. Risk Register & Mitigations

| Risk                               | Impact              | Mitigation                                  |
| ---------------------------------- | ------------------- | ------------------------------------------- |
| ActiveJob Continuations immaturity | Workflow corruption | Feature flag; integration tests nightly     |
| DB contention under high load      | Latency             | Row-level advisory locks, PG partitioning   |
| Cache table growth                 | Storage bloat       | Solid Cache TTL + weekly prune rake task    |
| Unknown edge-cases in Solid Queue  | Job loss            | Dual-write telemetry; early load-test suite |

---

### 8. Monitoring & Observability

* **SQL metrics** via pg\_stat\_statements.
* **Job metrics** from Solid Queue’s built-in Prometheus exporter.
* **Log correlation**: inject `run_id` into `ActiveSupport::Logger`.
* **UI**: LiveStepTimeline channel over Solid Cable.

---

### 9. Definition of Done

1. Developer can `rails server`, send a test event, watch steps execute, kill the server, restart, and see job resume.
2. cron-style function fires on schedule.
3. `flowstone replay <event_id>` re-runs a past event deterministically.
4. No Redis/Sidekiq process required; PostgreSQL is the only infra.
5. All critical code paths have integration tests with PG + SQLite adapters.

---

### 10. Next Steps for the Agent

```txt
1. clone github.com/acme/flowstone
2. run ./bin/setup
3. implement 4.2 Event API endpoint
4. write contract tests in spec/event_ingest_spec.rb
5. open PR labelled “component/ingest”
```

---

**End of plan — happy building!**

[1]: https://github.com/rails/solid_queue?utm_source=chatgpt.com "rails/solid_queue: Database-backed Active Job backend - GitHub"
[2]: https://github.com/rails/solid_cache?utm_source=chatgpt.com "rails/solid_cache: A database-backed ActiveSupport::Cache - GitHub"
[3]: https://www.reddit.com/r/rails/comments/1l78nm9/activejobcontinuable_merged_to_rails_for_jobs/?utm_source=chatgpt.com "ActiveJob::Continuable merged to Rails, for jobs that can be ... - Reddit"
