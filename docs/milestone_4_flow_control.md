# Milestone 4 — Flow-Control & Concurrency

> **Track:** 2-month roadmap ➜ Week 4 (see `tech_plan.md`)
> 
> *Ensure every Function run respects concurrency keys & throttle policies, with exhaustive tests verifying enforcement.*

---

## 1. Objectives

1. **Concurrency Keys:** Prevent > N simultaneous runs sharing the same key (e.g. `event.data.account_id`).
2. **Throttle / Rate-Limit:** Cap total invocations per key within a sliding window (`limit`, `period`).
3. **Back-Pressure Strategy:** When limits are hit, re-enqueue the run with exponential back-off (`retry_at`) instead of failing hard.
4. **Observability:** Structured logs + metrics exposing when & why runs are deferred.
5. **Test Coverage:** Unit & integration specs proving correctness under race conditions (SQLite & Postgres).

---

## 2. Success Criteria

| # | Scenario | Expected Behaviour |
| - | -------- | ------------------ |
| 1 | Three events with the same `account_id`; function declares `concurrency key: "account_id", limit: 2` | Third run is deferred until one of the first two completes |
| 2 | Five events in 1 min; function declares `throttle limit: 3, period: 1.minute` | 4th and 5th runs are delayed; next minute resets window |
| 3 | Limits respected across process restarts & after job crashes | Deferred runs resume when capacity frees |
| 4 | Dashboard shows *Blocked* status with reason `:concurrency` or `:throttle` | Realtime UI accurately reflects state |

---

## 3. Design Overview

```mermaid
flowchart TD;
  E(Event) --> R[RouterJob];
  R -->|enqueue| F[RunFunctionJob];
  F --> P{FlowControlPolicy};
  P --|allowed| F1[execute_steps];
  P --|blocked| B[re-enqueue\nsleep_until];
```

* **FlowControlPolicy** is a PORO evaluated at the very start of each `RunFunctionJob` execution. It inspects:
  * Redis-free counters stored in PostgreSQL (Solid Queue advisory locks & a `flow_control_counters` table).
  * Current timestamp vs `period` window.
* If **blocked**, the job calls `enqueue_at(retry_at)` and terminates early. `retry_at` uses exponential back-off: `base * 2^attempts`, capped at `period`.

### 3.1 Data Model

```plain
flow_control_counters
┌──────────┬─────────────┬───────────┬────────────┐
│ key_hash │ window_beg  │ in_flight │ completed  │
└──────────┴─────────────┴───────────┴────────────┘
```

* **key_hash** – 64-bit digest of the concurrency/throttle key.
* **window_beg** – start of rolling window (`period`).
* **in_flight** – current executes (`UPDATE … SET in_flight = in_flight + 1`).
* **completed** – count of finished runs inside window (used for throttle).

### 3.2 Locking Strategy

1. Acquire **PG advisory lock** on `key_hash` to serialize policy evaluation.
2. Read / mutate `flow_control_counters` row within the same transaction.
3. Release lock.

Guarantees atomicity without extra gems.

---

## 4. Implementation Steps

| Phase | Deliverable | Owner | Time |
| ----- | ----------- | ----- | ---- |
| 4.1 | Migration: `flow_control_counters` | Runtime Agent | 0.5 d |
| 4.2 | `FlowControlPolicy` PORO (`app/models/concerns`?) | Policy Agent | 1 d |
| 4.3 | Integrate into `RunFunctionJob#perform` (early-exit) | Runtime Agent | 0.5 d |
| 4.4 | DSL macros compile to policy options (`Function.meta`) | DSL Agent | 0.5 d |
| 4.5 | Exponential back-off helper (`DurableSteps::Backoff`) | Runtime Agent | 0.25 d |
| 4.6 | **Specs**
  * unit for policy logic
  * concurrency race using `parallel` gem
  * integration via `RouterJob` | QA Agent | 1 d |
| 4.7 | Dashboard UI badges & counters (future milestone) | — | — |

Total ≈ **3.75 dev-days**.

## Progress Checklist

- [ ] 4.1 Migration: `flow_control_counters`
- [ ] 4.2 `FlowControlPolicy` PORO
- [ ] 4.3 Integrate policy into `RunFunctionJob#perform`
- [ ] 4.4 DSL macros compile to policy options
- [ ] 4.5 Exponential back-off helper
- [ ] 4.6 Specs (unit, concurrency race, integration)
- [ ] 4.7 Dashboard UI badges & counters (future)

---

## 5. Detailed Tasks & Pointers

### 5.1 Migration

```ruby
class CreateFlowControlCounters < ActiveRecord::Migration[7.1]
  def change
    create_table :flow_control_counters, id: :bigint, primary_key: :key_hash do |t|
      t.datetime :window_beg, null: false
      t.integer  :in_flight,  null: false, default: 0
      t.integer  :completed,  null: false, default: 0
      t.timestamps
    end
  end
end
```

Add composite index on `(window_beg)` for pruning.

### 5.2 Policy Class (pseudo-code)

```ruby
class FlowControlPolicy
  def initialize(function:, key:)
    @function = function
    @key_hash = Zlib.crc32(key) # fast 32-bit, promote to 64-bit
  end

  def evaluate!
    with_advisory_lock do
      row = Counter.find_or_initialize_by(pk)
      refresh_window!(row)

      return :throttle if row.completed >= throttle_limit
      return :concurrency if row.in_flight >= concurrency_limit

      row.in_flight += 1; row.save!
      :allow
    end
  end

  def complete!
    Counter.where(pk).update_all("in_flight = in_flight - 1, completed = completed + 1")
  end
end
```

Hook `complete!` in `RunFunctionJob` `ensure` block.

### 5.3 DSL Hook

```ruby
class DurableSteps::DSL::Concurrency < Module
  def initialize(key:, limit:)
    define_method(:concurrency_config) { { key:, limit: } }
  end
end
```

Same pattern for `throttle`.

### 5.4 Back-Off Calculation

```ruby
retry_at = Time.current + [base * (2 ** attempts), period].min
```

Persist `attempts` in job arguments; Solid Queue handles `enqueue_at`.

---

## 6. Test Matrix

| DB | Ruby | Notes |
| -- | ---- | ----- |
| SQLite (in-memory) | 3.3 | fast unit |
| Postgres 15        | 3.3 | advisory locks, real transactions |

*Use RSpec `around` block to wrap concurrent threads submitting events.*

---

## 7. Observability

* **Log event** when policy blocks: `event: "flow_control.block", reason:, key:, run_id:`
* **Prometheus counter**: `flow_control_blocks_total{reason="concurrency"}`

---

## 8. Risks & Mitigations

| Risk | Mitigation |
| ---- | ---------- |
| High cardinality keys bloat counters table | Weekly prune job (window_beg < 2×period) |
| Advisory lock starvation | Use `try_advisory_lock` + timeout, then fall back to immediate defer |
| Clock drift across machines | Rely on DB `NOW()` |

---

## 9. Definition of Done

1. All success-criteria scenarios pass in CI.
2. Policy defers jobs instead of raising errors.
3. Migration green on PG & SQLite.
4. Structured log lines visible in `tail -f log/development.log`.
5. Code merged under PR label `component/flow_control`.

---

**End of Milestone 4 plan.** 