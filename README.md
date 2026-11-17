# Billetto Events Ingestion & Voting Application

A Ruby on Rails application built using Domain-Driven Design (DDD), CQRS, and Event Sourcing with [Rails Event Store](https://railseventstore.org/). The system ingests public events from the [Billetto API](https://api.billetto.com/reference/list-public-events), enforces [Clerk.com](https://clerk.com/) user authentication, processes votes through an explicit Command Bus and schema-validated domain `Fact`s, and projects read models into dedicated database tables.

---

## 1. Setup Instructions

### Prerequisites
* **Ruby**: 3.3+
* **PostgreSQL**: 14+
* **Bundler**: `gem install bundler`
* **Google Chrome**: Required for headless Selenium browser system tests

### Environment Variables
Create a `.env` file in the root directory:

```env
# Billetto API Configuration
BILLETTO_BASE_URL="[https://billetto.co.uk/api/v3/public/](https://billetto.co.uk/api/v3/public/)"
BILLETTO_API_KEY="your_billetto_api_key_id"
BILLETTO_API_SECRET="your_billetto_api_secret"

# Clerk Authentication Configuration
CLERK_PUBLISHABLE_KEY="pk_test_..."
CLERK_SECRET_KEY="sk_test_..."
```

### Installation & Initialization
```bash
# 1. Install dependencies
bundle install

# 2. Create database and run migrations (including Rails Event Store & Read Model tables)
bin/rails db:create
bin/rails db:migrate

# 3. Verify Zeitwerk autoloading across app/ and lib/
bin/rails zeitwerk:check

# 4. Ingest public events from the Billetto API
bin/rails billetto:sync_events

# 5. Start the Rails server
bin/rails server
```

Visit [http://localhost:3000](http://localhost:3000) to view the application.

---

## 2. Running the Test Suite

The RSpec test suite validates model constraints, Clerk authentication guards, Command Bus routing, domain `Fact` schema validation, multi-stream linking, read-model idempotency, historical projection rebuilding, and end-to-end browser flows.

```bash
# Run the complete test suite
bundle exec rspec

# Run individual architectural layers:
bundle exec rspec spec/lib/command/bus_spec.rb                 # Command Bus validation & routing
bundle exec rspec spec/lib/application_subscriptions_spec.rb  # Centralized Pub/Sub wiring
bundle exec rspec spec/domain/voting_spec.rb                  # Fact SCHEMA & stream_names
bundle exec rspec spec/domain/voting/service_spec.rb          # Stream linking & optimistic concurrency
bundle exec rspec spec/read_models/event_vote_summary_spec.rb # Read model, idempotency & rebuild
bundle exec rspec spec/requests/events_spec.rb                # Thin controller & Clerk auth flow
bundle exec rspec spec/system/voting_flow_spec.rb             # Headless browser E2E tests
```

---

## 3. Architecture & Design Choices (Feedback Addressed)

```
 [ EventsController ]  (Thin controller: parses params & dispatches commands)
          │
          ▼
   [ Command::Bus ]    (Validates command & wraps execution in DB transaction)
          │
          ▼
  [ Voting::Service ]  (Command Handler: checks per-user stream version)
          │
          ▼
  Publishes Domain Fact (Voting::EventUpvoted / Voting::EventDownvoted)
          │
          ├──► Primary Lock Stream: UserEventVote$<user_id>_<event_id> (expected_version: :none)
          ├──► Linked Aggregate Stream: EventVotes$<event_id>
          └──► Linked User Stream: UserVotes$<user_id>
          │
          ▼
[ ApplicationSubscriptions ] (Centralized Pub/Sub registry)
          │
          ▼
 [ EventVoteSummary ]  (Dedicated read-model table + ProcessedProjection idempotency)
```

### 1. Database Schema & Dedicated Read Models
* **Separation of Source Data and Projections:** Vote counts were decoupled from the core `events` table (which strictly stores Billetto event metadata) into a dedicated `event_vote_summaries` read-model table (`upvotes_count`, `downvotes_count`, `net_score`).
* **Historical Projection Rebuilding:** Because the event streams in Rails Event Store act as the single source of truth, the read model can be wiped and deterministically rebuilt at any time from historical domain events via:
  ```bash
  bin/rails projections:rebuild_vote_summaries
  ```

### 2. Command Bus & Thin Controllers
* **Command Pattern (`lib/command/`):** Controllers contain no business or persistence logic. `EventsController` instantiates typed command objects (`Voting::UpvoteEvent`, `Voting::DownvoteEvent`) and dispatches them to `Command::Bus`.
* **Transactional Boundaries:** `Command::Bus` validates command attributes (`ActiveModel::Validations`) and wraps execution inside an `ApplicationRecord.transaction` before delegating to the registered handler (`Voting::Service`).

### 3. Rails Event Store: Schema-Validated `Fact`s & Multi-Stream Linking
* **Strict Schema Enforcement (`app/domain/fact.rb`):** Domain events inherit from `Fact` (`Voting::EventUpvoted`, `Voting::EventDownvoted`) and define a `SCHEMA` constant enforced via `.strict` instantiation.
* **Multi-Stream Architecture:** Each `Fact` declares `#stream_names`, publishing to a primary stream (`EventVotes$<event_id>`) and linking to secondary user streams (`UserVotes$<user_id>`) for efficient per-event and per-user querying.

### 4. Centralized Pub/Sub (`lib/application_subscriptions.rb`)
* Event handler mappings are encapsulated inside their respective modules (`Voting.subscriptions`, `ReadModels.subscriptions`) and composed centrally in `ApplicationSubscriptions.handlers`, which is wired into `Rails.configuration.event_store` during application initialization.

### 5. Concurrency Control
* **Optimistic Concurrency on Stream Writes:** `Voting::Service` publishes to a per-user, per-event stream (`UserEventVote$<user_id>_<event_id>`) with `expected_version: :none`. If two concurrent requests from the same user arrive simultaneously, Rails Event Store raises `RubyEventStore::WrongExpectedEventVersion`, preventing duplicate votes at the storage level. * **Pessimistic Row Locking on Read Models:** `EventVoteSummary.call` acquires a database row-level lock (`summary.lock!`) inside a transaction before incrementing counters, preventing lost updates under concurrent voting traffic.  ### 6. Idempotency * **Projection Deduplication (`processed_projections`):** Before applying a `Fact` to `EventVoteSummary`, the projector checks and records the `(projection_name, event_id)` pair in `processed_projections` (backed by a unique composite database index). Re-delivering or replaying the same domain event is a guaranteed no-op. * **Idempotent API Sync (`billetto:sync_events`):** Billetto events are upserted by unique `external_id` so scheduled sync tasks never create duplicate event records.  ---  ## 4. Key Assumptions & Trade-offs  1. **One Vote Per User Per Event:** Enforced via the `UserEventVote$<user_id>_<event_id>` stream with `expected_version: :none`. Attempting a second vote raises `Voting::DuplicateVoteError`, which the controller rescues and surfaces as a user-facing flash alert.
2. **Synchronous vs. Asynchronous Projections:** Projections currently execute synchronously in-process so immediate page redirects reflect updated vote counts without polling. Because `EventVoteSummary` is already decoupled behind `ApplicationSubscriptions` and protected by `ProcessedProjection` idempotency, moving it to a background Sidekiq/ActiveJob worker requires only changing the subscription adapter.
3. **Authentication State:** User sessions are verified server-side via Clerk JWT session cookies (`ClerkAuthenticatable`), storing the verified Clerk user ID (`sub`) directly inside domain event payloads without maintaining a redundant local `users` table.