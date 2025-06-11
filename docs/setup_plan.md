# DurableSteps — Project Setup Plan

This document details the step-by-step activities required to bootstrap the DurableSteps gem and sample host application in alignment with the overall technical direction laid out in `tech_plan.md`.

## Progress Checklist

### Phase 0 – Repository Bootstrap
- [x] Gem skeleton created  
- [x] Gemspec dependencies added  
- [x] Configuration object implemented  
- [x] `Procfile.dev` added

### Phase 1 – Database, Solid Stack & Environment
- [x] PostgreSQL `database.yml` configured for all envs  
- [x] `bin/setup` script implemented  
- [x] Solid Queue / Solid Cache / Solid Cable initialisers added  
- [x] Rails 8 defaults & ActiveJob continuations enabled  
- [x] Tailwind CSS installed via `cssbundling-rails`

### Phase 2 – Test & Sample Host App Scaffold
- [x] RSpec installed and configured  
- [x] Dummy Rails host app generated in `spec/dummy` (root app serves as host)  
- [x] Engine & Solid Stack migrations in place  
- [x] End-to-end smoke test passing

### Phase 3 – CI/CD
- [ ] GitHub Actions CI workflow (`ci.yml`) added  
- [ ] Gem release workflow (`release.yml`) added

### Phase 4 – Example Content
- [ ] `HelloWorldFunction` example implemented  
- [ ] `durable_steps:demo_event` rake task created  
- [ ] README quick-start section updated

### Phase 5 – Documentation & Developer Ergonomics
- [ ] Yard documentation task configured  
- [ ] RuboCop & Standard linting tasks configured  
- [ ] Conventional commits template & semantic-release notes configured

---

## Phase 0 – Repository Bootstrap (Week 0)

1. **Gem skeleton**  
   • Add `lib/durable_steps.rb`, `lib/durable_steps/version.rb`, and `durable_steps/engine.rb`.  
   • Configure autoload paths for `app/models`, `app/jobs`, `app/controllers`, and `app/functions`.
2. **Gemspec**  
   • Runtime deps: `rails (>= 8.0.0)`, `solid_queue`, `solid_cache`, `solid_cable`, `thor`.  
   • Development deps: `rspec-rails`, `standard`, `yard`, `rubocop-rails`.  
   • No explicit version pins—rely on the lockfile.
3. **Configuration object**  
   • Provide `DurableSteps.configure` DSL mirroring keys from §5 of the tech plan.
4. **Process management**  
   • Add `Procfile.dev` for Overmind/Foreman:
   ```procfile
   web:    bin/rails server
   queue:  bin/rails solid_queue:work
   cable:  bin/rails solid_cable:serve
   ```

---

## Phase 1 – Database, Solid Stack & Environment (Week 0)

1. **Database**  
   • Configure `config/database.yml` for PostgreSQL in **all** environments (dev/test/CI).  
   • Provide `bin/setup` to create, migrate, and seed the database.
2. **Solid Stack initialisers**  
   • `config/initializers/solid_queue.rb` — default concurrency & Prometheus exporter.  
   • `config/initializers/solid_cache.rb` — namespace `durable_steps`.  
   • `config/initializers/solid_cable.rb` — mount Action Cable at `/cable`.
3. **Rails 8 preview features**  
   • `config.load_defaults 8.0`.  
   • Enable `config.active_job.continuations = true`.
4. **Tailwind CSS**  
   • Install via `cssbundling-rails` to support future Hotwire UI.

---

## Phase 2 – Test & Sample Host App Scaffold (Week 0)

1. **RSpec setup**  
   • Run `rails g rspec:install`; enable system tests with Capybara + Hotwire.
2. **Dummy Rails app**  
   • Generate `spec/dummy` host app and mount the engine.
3. **Migrations**  
   • Copy engine migrations (e.g., `create_events`) and Solid Stack migrations into the dummy app.
4. **End-to-end smoke test**  
   • Scenario: POST test event → `RouterJob` → `RunFunctionJob` → assert DB rows & rendered page content.

---

## Phase 3 – CI/CD (Week 0)

1. **Continuous Integration**  
   • GitHub Actions workflow `.github/workflows/ci.yml` with matrix:
     - Ruby 3.2 & 3.3
     - PostgreSQL 15 & 16
   • Steps: checkout → `setup-ruby` → `bundle install` → `bin/rails db:prepare` → `bundle exec rspec`.
2. **Gem release pipeline**  
   • `.github/workflows/release.yml` builds & pushes the gem on tagged releases, authenticated via `GEM_HOST_API_KEY`.

---

## Phase 4 – Example Content (Week 1)

1. **Example function**  
   • `HelloWorldFunction` in `spec/dummy/app/functions` using the Flowstone-style DSL.
2. **Demo data task**  
   • `rake durable_steps:demo_event` seeds a sample event for local testing.
3. **README quick-start**  
   • Document: clone → `bin/setup` → `bin/dev` → POST sample event → observe Live Timeline UI.

---

## Phase 5 – Documentation & Developer Ergonomics (Week 1)

1. **API docs**  
   • Generate Yard documentation via `rake yard`.
2. **Linting & style**  
   • Configure RuboCop-Rails + Standard; expose `bin/lint` rake task.
3. **Conventional commits**  
   • Provide commit message template and semantic-release notes configuration.

---

## Deliverables by End of Phase 1

- Gem skeleton committed with green `bundle exec rake spec`.  
- PostgreSQL-backed Solid Queue/Cache/Cable processes run locally via `bin/dev`.  
- GitHub Actions CI passing on default branch.  
- Dummy host app boots and passes the end-to-end smoke test.

---

### Next Steps After Plan Approval

1. Execute **Phase 0–1** tasks in the codebase.  
2. Open initial PR titled "Bootstrap DurableSteps (Phase 0–1)".  
3. Upon merge, proceed with **Phase 2–3**, followed by **Phase 4–5**.

---

*Last updated: 2025-06-11* 