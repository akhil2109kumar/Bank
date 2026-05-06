# Bank API

A **Rails 8** JSON API for managing bank accounts: opening/closing accounts, deposits, withdrawals, transfers between accounts, and paginated transaction history. Amounts are stored in **minor units (cents)**; API consumers typically send decimal amounts in request bodies, which are converted to cents internally.

## Requirements

- **Ruby** 4.0 (see `.ruby-version`)
- **SQLite** 3 (via the `sqlite3` gem)
- **Bundler**

## Setup

```bash
bundle install
bin/rails db:prepare
bin/rails db:seed   # optional: loads demo users and API tokens
```

Development database files live under `storage/` (see `config/database.yml`).

## Run the app

```bash
bin/rails server
```

Default URL: `http://localhost:3000`.

## Authentication

All endpoints under `/accounts/me` require a valid API token:

```http
Authorization: Bearer <api_token>
```

Users are created via seeds or directly in the database; there is **no** public registration endpoint in this project. Seed users (after `db:seed`) include fixed tokens such as `token_alice_00000001`—see `db/seeds.rb`.

### Health check

| Method | Path | Auth |
|--------|------|------|
| `GET` | `/health` | None |

Returns `{ "status": "ok" }`.

---

## Account API

Base path: **`/accounts/me`**. Request bodies use **JSON**.

| Method | Path | Description |
|--------|------|-------------|
| `GET` | `/accounts/me` | Current account details (requires an existing account). |
| `POST` | `/accounts/me/open` | Open an account (`currency`, optional; default `INR`). |
| `POST` | `/accounts/me/close` | Close the account. |
| `POST` | `/accounts/me/deposit` | Deposit funds. |
| `POST` | `/accounts/me/withdraw` | Withdraw funds. |
| `POST` | `/accounts/me/transfer` | Transfer to another account by account number. |
| `GET` | `/accounts/me/transactions` | List transactions (cursor pagination). |

### Example: open account

```bash
curl -s -X POST http://localhost:3000/accounts/me/open \
  -H "Authorization: Bearer token_alice_00000001" \
  -H "Content-Type: application/json" \
  -d '{"currency":"INR"}'
```

### Deposit / withdraw / transfer

These actions expect JSON fields:

| Field | Meaning |
|-------|---------|
| `amount` | Decimal string or number (e.g. `"100.50"`) — converted to **cents**. |
| `currency` | ISO-style 3-letter code (must match the account’s currency). |
| `idempotency_key` | Client-supplied unique key for safe retries. |

**Transfer** additionally requires:

| Field | Meaning |
|-------|---------|
| `to_account_number` | Destination account number (e.g. `AC0123456789`). |

### Transactions list

`GET /accounts/me/transactions` supports:

| Query param | Meaning |
|-------------|---------|
| `cursor` | Optional. When set, returns rows with `id` less than this value (newest-first ordering). |
| `limit` | Page size (default 20, max 100). |

Response shape:

```json
{
  "data": [ /* transaction objects */ ],
  "has_more": true,
  "next_cursor": "123"
}
```

---

## Responses and errors

Success responses return resource JSON (presenters) with appropriate HTTP status (`200`, `201`, …).

Errors share this shape:

```json
{
  "error": {
    "code": "INSUFFICIENT_FUNDS",
    "message": "Insufficient funds"
  }
}
```

Common `code` values include: `UNAUTHORIZED`, `NOT_FOUND`, `ACCOUNT_CLOSED`, `INSUFFICIENT_FUNDS`, `INVALID_AMOUNT`, `CURRENCY_MISMATCH`, `DUPLICATE_REQUEST`, `VALIDATION_ERROR`, `BAD_REQUEST`. HTTP status codes follow `ApplicationController` mapping (e.g. `422` for many business errors, `409` for duplicate idempotency conflicts).

---

## Domain behavior (summary)

- **Balances** are stored as integer **cents**; presenters may expose human-readable decimal amounts.
- **Idempotency**: deposit, withdraw, and transfer use `idempotency_key` with database uniqueness so retries do not double-apply successful operations. Failed attempts may be recorded (see below); repeating the same key replays the same outcome where implemented.
- **Concurrency**: account updates use transactions and row locking (`Account.lock`) to reduce race conditions on balances.
- **Transfers**: two-phase locking orders accounts by id to limit deadlocks. A successful transfer creates a `Transfer` record and matching `transfer_out` / `transfer_in` transaction lines.
- **Transaction and transfer status**: ledger rows use `pending`, `completed`, or `failed`. Failed withdraws/transfers (e.g. insufficient funds) may persist **failed** records with `metadata.failure_reason` for audit and idempotent replay; list/filter UIs should treat **`completed`** as settled activity unless you explicitly include failures.

Service objects live under `app/services/account_operations/`.

---

## Testing

Uses **RSpec** (`rspec-rails`) and **DatabaseCleaner** so examples can use either a fast **transaction** rollback (default) or **truncation** for specs that use **concurrent threads** (tagged `:account_race`).

```bash
RAILS_ENV=test bin/rails db:test:prepare
bundle exec rspec
```

- **Request / service specs** — `spec/requests/`, `spec/services/`, helpers in `spec/support/`.
- **Race-oriented specs** — `spec/services/account_operations_concurrency_spec.rb` hammers withdraw/transfer from multiple threads and asserts balance invariants (requires truncation; see `spec/support/database_cleaner.rb`).

Concurrency tests best reflect **Postgres/MySQL** in production; **SQLite** still serializes writes heavily, so treat these as **smoke-level** stress checks rather than formal proofs.

---

## Configuration notes

- **Database**: SQLite paths are under `storage/` per environment (`config/database.yml`).
- **Host authorization**: In development/test, use `localhost` (or configure `config.hosts` for other hosts).

