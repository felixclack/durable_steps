## Milestone 3 — Continuations & Memoisation

### Objective
Ship durable step boundaries using ActiveJob Continuations and Solid Cache, enabling crash-safe resume and result memoisation.

### Success Criteria
1. A running function resumes at the next step after a process crash/requeue.
2. Step return values are persisted in Solid Cache and reused on resume.
3. Integration test suite passes on both PostgreSQL and SQLite.
4. No new infrastructure dependencies beyond PostgreSQL.
5. Telemetry logs include `run_id` and step index for correlation.

### Background
ActiveJob Continuations (Rails 8) allow a job to segment its execution into resumable chunks. By coupling each `step` DSL call with a continuation boundary and storing the step's return value in Solid Cache, we gain *exactly-once* semantics without bespoke state tables.

### Technical Approach
1. **Continuation Wrapper**
   • Generate a unique continuation key per function run + step index.  
   • Use `continuable def execute_steps(...)` in `RunFunctionJob`.

2. **Memoisation Layer**
   • Implement `DurableSteps::MemoStore` backed by Solid Cache.  
   • Provide `ctx.memoize(key) { … }` helper for internal DSL use.

3. **DSL Compilation**
   • Enhance the Function DSL generator so each `step` expands to:
     ```ruby
     ctx.memoize(:step_name) do
       continuation do
         # original block body
       end
     end
     ```

4. **Resumption Algorithm**
   • On job restart, probe `MemoStore` for each step; skip execution if value present.  
   • Resume execution at the first uncached step.

5. **Error Handling**
   • Exceptions inside a continuation bubble up, marking the job as failed.  
   • Provide `ctx.retry_after(seconds)` helper to re-enqueue via Solid Queue delay.

6. **Instrumentation**
   • Emit `ActiveSupport::Notifications` around step start/finish with duration & status.  
   • Log `run_id`, `function_id`, `step`, and `state` (running, skipped, resumed).

### Task Breakdown
| #   | Task                                                           | Owner (Agent)        | Est. |
|-----|----------------------------------------------------------------|----------------------|------|
| 3.1 | Spike: minimal continuation job with Solid Cache               | Runtime Agent        | 0.5d |
| 3.2 | Implement `MemoStore` abstraction + spec                       | Runtime Agent        | 1d   |
| 3.3 | Augment DSL code generator for `step` macro                    | DSL Agent            | 1d   |
| 3.4 | Extend `RunFunctionJob` for continuation boundaries            | Runtime Agent        | 1d   |
| 3.5 | Integration tests: crash mid-run, verify resume & memoisation  | QA                   | 1d   |
| 3.6 | Observability: notifications + structured logs                 | Observability Agent  | 0.5d |
| 3.7 | Docs & changelog update                                        | Docs Agent           | 0.5d |

### Progress Checklist
- [ ] 3.1 Spike: minimal continuation job with Solid Cache  
- [ ] 3.2 Implement `MemoStore` abstraction + spec  
- [ ] 3.3 Augment DSL code generator for `step` macro  
- [ ] 3.4 Extend `RunFunctionJob` for continuation boundaries  
- [ ] 3.5 Integration tests: crash mid-run, verify resume & memoisation  
- [ ] 3.6 Observability: notifications + structured logs  
- [ ] 3.7 Docs & changelog update

### Timeline
Total: **≈ 5 d** (Week 3 of roadmap). Buffer **2 d** for unforeseen issues.

### Risks & Mitigations
| Risk                                             | Impact          | Mitigation                                      |
|--------------------------------------------------|-----------------|-------------------------------------------------|
| Rails continuation API changes before GA         | Impl. churn     | Wrap API behind adapter, track upstream nightly |
| Solid Cache write latency under load             | Job lag         | Batch writes, add instrumentation & alerts      |
| MemoStore key explosion / cache table growth     | Storage bloat   | TTL 30 d + weekly prune Rake task               |

### Testing Strategy
• Unit tests for `MemoStore` read/write & TTL.  
• Integration tests simulating server kill between steps on both DB adapters.  
• Load test 10 k concurrent runs to validate cache integrity & resume logic.

### Deliverables
1. PR `feature/continuations-memoisation` merged to `main`.  
2. Green CI across Ruby 3.3, PG & SQLite matrix.  
3. Updated `docs/` & CHANGELOG.  
4. Demo script in README showcasing crash/resume scenario.

--- 