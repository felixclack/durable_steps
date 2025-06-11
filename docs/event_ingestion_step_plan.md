# Event Ingestion — Implementation Plan

> Component **4.2 Event API Engine** from `tech_plan.md`

## Objective
Build a minimal, production-ready HTTP endpoint that receives JSON events, verifies authenticity & schema, deduplicates by `event_id`, persists to the `events` table, and enqueues downstream routing via `RouterJob`.

## Scope
* Rails-8 API-only controller inside the Durable Steps engine
* PostgreSQL-backed `events` table (SQLite supported for dev/tests)
* Solid Queue fan-out trigger (`RouterJob.perform_later`) on successful insert
* API key authentication (HMAC header)
* JSON Schema validation (dry-schema)
* Idempotency guarantee on `event_id`
* RSpec contract & integration tests

## Responsibilities & Flow
1. **Request hits** `POST /e/:app_id` with headers: `X-DurableSteps-Key`, `Content-Type: application/json`.
2. **Auth layer** checks `X-DurableSteps-Key` against configured `api_key`.
3. **Payload validation** via JSON-Schema (v7) compiled with `dry-schema`.
4. **Deduplication**: Attempt insert with unique index on `[app_id, event_id]`; on violation, respond `202 Accepted`.
5. **Persist event row** (`events` table) with raw payload, headers, received timestamp.
6. **Enqueue** `RouterJob` (`solid_queue` backend) for async routing to functions.
7. **Respond** `201 Created` with `{ "id": <db_id> }`.

## Database Model (`events`)
| Column            | Type      | Notes                                  |
| ----------------- | --------- | -------------------------------------- |
| id (PK)           | bigint    | auto-increment                         |
| app_id            | string    | Partition key                          |
| event_id          | string    | Source-supplied UUID; unique per app   |
| name              | string    | Event type e.g. `order/created`        |
| payload           | jsonb     | Raw body                               |
| headers           | jsonb     | Request headers (debugging)            |
| received_at       | datetime  | `Time.current`                         |
| created_at/upd_at | datetime  | Standard                               |

Indexes: `(app_id, event_id) UNIQUE`, `(name)`.

## API Contract (v0)
```
POST /e/:app_id
X-DurableSteps-Key: <api_key>
Content-Type: application/json
{
  "id":   "evt_123",          // event_id (string, required)
  "name": "order/created",    // event name (string, required)
  "data": { ... }              // arbitrary JSON (object, required)
}
```
Responses
* `201 Created` – `{ "id": 456 }` (DB id)
* `202 Accepted` – Duplicate event: `{ "status": "duplicate" }`
* `400 Bad Request` – JSON/schema error
* `401 Unauthorized` – Invalid API key

## Non-Goals
* No batching (will be added post-MVP)
* No per-app rate limiting (handled by Flow-Control Policy later)

## Checklist

### Foundation
- [ ] Add `events` migration & model with validations
- [ ] Create unique index on `[app_id, event_id]`
- [ ] Insert sample fixture data

### HTTP Layer
- [ ] Mount `DurableSteps::EventsController` at `/e/:app_id`
- [ ] Implement `create` action with `before_action :authenticate!`
- [ ] Return correct status codes & JSON body

### AuthN/Z
- [ ] Add `DurableSteps.configuration.api_key`
- [ ] Implement constant-time comparison for `X-DurableSteps-Key`
- [ ] Add spec for auth failure & success paths

### Validation
- [ ] Define JSON Schema file under `app/schemas/event_v0.json`
- [ ] Integrate `dry-schema` validation service
- [ ] Handle validation errors → `400` response

### Persistence
- [ ] Insert event row inside transaction
- [ ] Rescue unique-violation error → respond `202 Accepted`

### Routing Hook
- [ ] Enqueue `RouterJob.perform_later(event)` after commit
- [ ] Write spec ensuring job enqueued once per unique event

### Instrumentation & Logging
- [ ] Log structured payload (`event_id`, `app_id`, `name`)
- [ ] Emit ActiveSupport notification `durable_steps.event_ingested`

### Testing
- [ ] RSpec request specs covering happy path & edge cases
- [ ] FactoryBot factory for `:event`
- [ ] Database cleaner setup for parallel tests

### Documentation
- [ ] Update `README.md` Quick Start with curl example
- [ ] Publish JSON Schema reference in `docs/api_schema.md`

### CI
- [ ] Add workflow job running `rspec spec/controllers/events_controller_spec.rb`
- [ ] Add RuboCop check for new files

### Done
- [ ] Demo: `rails server`, POST sample event, verify DB row & queued job

---

Once every checkbox is complete, **Component 4.2** is considered delivered and ready for integration with the Router.