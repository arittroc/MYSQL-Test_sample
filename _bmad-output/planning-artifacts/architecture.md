---
title: "Northline Trading MySQL sample database — data architecture"
template: arch-spine
status: final
created: "2026-12-16"
updated: "2026-12-16"
sources:
  - "_bmad-output/planning-artifacts/prd.md"
  - "_bmad-output/planning-artifacts/product-brief.md"
  - "_bmad-output/planning-artifacts/assumptions-log.md"
  - "Legacy baseline: db/migrations/001–009, docs/design-decisions.md, rules/07-decisions.md"
---

# Northline Trading MySQL sample database — data architecture

> **State:** this document describes the target after the planned stories. The legacy
> baseline already provides most objects (migrations 001–009). New migrations 010
> and 011 are **planned** here and were implemented in Sprint 1 (see
> `rules/03-architecture.md` for the live state).

## Context and inherited invariants

Inputs: [PRD](prd.md) (FR-01–FR-16, NFR-01–NFR-08, INV-1–INV-8) and
[product brief](product-brief.md). The system is a single relational database with
no application code. The database is the product.

The Client's designs are not available (assumption A-06). This architecture is
therefore modular by domain so a future gap analysis can rename, add or adapt
objects through new migrations.

## Design paradigm and boundaries

- **Paradigm:** relational OLTP schema with database-enforced integrity, a small
  programmability layer (views, procedures, triggers) and read-only reporting.
- **Boundaries:** one MySQL 8.4 database `bmad_trading`, accessed through three
  least-privilege accounts. There is no application layer in scope.
- **Dependency direction:** tables → constraints/triggers → procedures and views →
  roles and grants → scripts/tests/docs. Nothing in the database calls an external
  system.
- **Seed and scripts:** Python generates plain SQL seed; the `mysql` client loads it.
  Shell scripts run migrations, tests, backup and restore. Root is used only by
  admin scripts; it is not an application account.

```mermaid
flowchart LR
  M["MySQL 8.4 (bmad_trading)"] --> V["6 reporting views"]
  M --> P["2 stored procedures"]
  M --> T["Triggers (3 baseline + 2 planned)"]
  R["report_ro_user"] -->|SELECT views only| V
  A["app_ro_user"] -->|SELECT tables and views| M
  W["app_rw_user"] -->|DML + CALL procedures| P
  S["scripts (root, local only)"] -->|migrations, seed, tests, backup, restore| M
```

## Coupling radar

No cross-epic async events, caches or queues exist. Cross-cutting rules that all
epics share:

- Numbered migrations are the only way to change schema.
- Integrity is enforced in the database, not in future application code.
- Reporting reads views and queries; it never writes.
- Every rule needs a negative test and evidence in `rules/06-status.md`.

## Logical model by domain

| Domain | Tables | Purpose |
|---|---|---|
| People | `departments`, `employees`, `code_sequences` | Staff, sales reps, managers, document counters |
| Customers | `customers`, `customer_addresses` | Business and retail buyers and their addresses |
| Catalogue | `product_categories`, `products`, `suppliers`, `product_suppliers` | Category tree, sellable items, vendors, sourcing links |
| Inventory | `warehouses`, `inventory` | Two warehouses, stock per warehouse and product |
| Sales | `orders`, `order_items`, `payments` | Order header, lines, payments |
| Lookups | `order_statuses`, `payment_statuses`, `payment_methods` | Controlled status and method codes (no ENUM) |
| Audit | `price_history`, `audit_log` | Price change history and order status audit trail |
| Tracker | `schema_migrations` | Applied migration versions |

19 application tables + 1 tracker. No new tables are required by the PRD.

### ER diagram

```mermaid
erDiagram
  departments ||--o{ employees : "has"
  employees |o--o{ employees : "manages"
  employees |o--o{ orders : "sells"
  customers ||--o{ customer_addresses : "has"
  customers ||--o{ orders : "places"
  customer_addresses |o--o{ orders : "ships to"
  product_categories |o--o{ product_categories : "parent of"
  product_categories ||--o{ products : "classifies"
  products ||--o{ product_suppliers : "sourced via"
  suppliers ||--o{ product_suppliers : "supplies"
  warehouses ||--o{ inventory : "stores"
  products ||--o{ inventory : "stocked as"
  warehouses ||--o{ orders : "fulfils"
  orders ||--o{ order_items : "contains"
  products ||--o{ order_items : "ordered as"
  order_statuses ||--o{ orders : "status of"
  orders ||--o{ payments : "paid by"
  payment_methods ||--o{ payments : "uses"
  payment_statuses ||--o{ payments : "has"
  products ||--o{ price_history : "price changes"
```

The full attribute list is in `docs/er-diagram.md` and `docs/data-dictionary.md`.

## Physical decisions

- **DBMS:** MySQL 8.4 LTS, InnoDB, `utf8mb4`, `utf8mb4_0900_ai_ci`. Local
  verification used MySQL 8.4.8; Docker image is `mysql:8.4`.
- **Keys:** `BIGINT UNSIGNED AUTO_INCREMENT` surrogate PK on every table except
  `code_sequences` (natural PK `name`). Business keys are separate `UNIQUE` columns
  (`customer_code`, `sku`, `order_number`, `employee_code`, `supplier_code`,
  `reference`, `slug`).
- **Money:** `DECIMAL(12,2)`; `order_items.line_total` is
  `DECIMAL(14,2) GENERATED ALWAYS AS (...) STORED`. Never FLOAT.
- **Lookup tables vs ENUM:** lookup tables with FK (statuses, payment methods)
  because adding a value is an INSERT and FKs enforce valid codes.
- **JSON:** only `products.attributes` for per-category display facts; no hot-path
  filtering on JSON.
- **Soft delete:** only `products.discontinued_at`; order history stays resolvable.
  New rule: a discontinued product must have `is_active = 0`.
- **Timestamps:** `DATETIME` with `CURRENT_TIMESTAMP` (no implicit time-zone
  conversion). The convention is UTC; server time is recorded honestly in the data
  dictionary.
- **Totals:** no stored order header totals; totals are aggregated from lines.

## Integrity strategy

| Rule | Mechanism | Where |
|---|---|---|
| Valid customer type and business company name | CHECK | `002_customers.sql` |
| Unique customer code, email, SKU, order number, payment reference | UNIQUE | `002`–`004` |
| Money non-negative, quantity > 0, discount 0–100 | CHECK | `003`, `004`, `008` |
| Stock never negative | CHECK + BEFORE UPDATE trigger (`45010`) | `003`, `006` |
| Referential actions | Explicit FK `ON DELETE` / `ON UPDATE` | `001`–`005` |
| Price history on price change | AFTER UPDATE trigger | `006` |
| Order status audit trail | AFTER UPDATE trigger with JSON | `006` |
| Required date not before order date | CHECK (planned, new) | `010_order_lifecycle_integrity.sql` |
| `cancelled_at` set exactly when status is cancelled | BEFORE INSERT and BEFORE UPDATE triggers, error `45011` (planned, new) | `010_order_lifecycle_integrity.sql` |
| Discontinued product must be inactive | CHECK (planned, new) | `011_catalogue_state_integrity.sql` |

MySQL CHECK constraints cannot read another table. Rules that need a lookup code
(`cancelled`) use triggers. The planned order lifecycle guards check the status id
through `order_statuses` inside the trigger.

## Programmability layer

**Views (6, `SQL SECURITY DEFINER`):** `v_order_summary`, `v_low_stock`,
`v_monthly_sales`, `v_customer_lifetime_value`, `v_product_margin`,
`v_supplier_catalog`. `v_customer_lifetime_value` is refreshed by migration 008 to
expose `loyalty_points`.

**Stored procedures (2):**

- `sp_place_order`: validates customer, warehouse, sales rep, address and items;
  starts a transaction; locks the `code_sequences` row for the order number; inserts
  the order; for each line validates the product and active state, locks the
  inventory row with `SELECT ... FOR UPDATE`, checks stock, decrements stock, inserts
  the line at catalogue price. Errors 45001 (stock/missing inventory), 45002 (bad or
  duplicate items), 45003 (unknown/inactive master row). EXIT handler rolls back and
  resignals.
- `sp_cancel_order`: locks the order row; accepts only `pending` or `confirmed`;
  restores each line quantity to `orders.warehouse_id` stock; sets status
  `cancelled` and `cancelled_at`; returns restored line count. Errors 45005 (not
  found), 45006 (wrong status).

**Triggers (3 baseline + 2 planned = 5):** price history, order status audit,
negative stock guard, plus `trg_orders_cancelled_at_bi` and
`trg_orders_cancelled_at_bu` (error 45011).

**Analytical queries (12):** `db/queries/q01`–`q12` using CTEs, window functions,
recursive CTE, ROLLUP and anti-join.

## Roles and security model

| Privilege | `app_rw` | `app_ro` | `report_ro` |
|---|---|---|---|
| SELECT base tables | yes | yes | no |
| SELECT 6 views | yes | yes | yes |
| INSERT/UPDATE/DELETE tables | yes | no | no |
| EXECUTE procedures | yes | no | no |
| DDL / GRANT OPTION | no | no | no |

Accounts: `app_rw_user`, `app_ro_user`, `report_ro_user` created at `'%'` with
passwords from `.env` (needed for host-to-container port mapping; the port is bound
to `127.0.0.1` only). Scripts pass passwords with `MYSQL_PWD`. `.env` is git-ignored.
Root is used only by admin scripts and refuses to connect to a non-local host.

## Migration strategy

- Numbered files `db/migrations/NNN_description.sql` plus
  `NNN_description_down.sql`.
- `schema_migrations(version, name, applied_at)` tracks applied migrations.
- Never edit an applied migration. New story work adds a new number.
- Migration header cites `-- Story E4-S4 | FR-07, NFR-01` style IDs for new work
  (baseline migrations carry legacy comments only and are not rewritten).
- Gap analysis (baseline vs this PRD):

| PRD requirement | Baseline state | Gap | Action |
|---|---|---|---|
| FR-07 order lifecycle consistency | Schema allows cancelled order without `cancelled_at` and `required_date` before `order_date` | Rules missing at DB level | New migration 010 (E4-S4) |
| FR-07 catalogue state consistency | Schema allows discontinued product with `is_active = 1` | Rule missing | New migration 011 (E2-S4) |
| FR-16 client report | No client-facing report, slides, evidence or traceability matrix | Whole deliverable missing | E9-S5 |
| FR-15 low-stock EVENT | Not present | Could item | Deferred, not in this sprint plan |
| All other FR/NFR | Present in 001–009, scripts, tests, docs | Verify and trace | Stories E1–E9 |

## Seed strategy

`db/seed/generate_seed.py` (Python 3 + Faker, `en_IN`) with fixed seed `424242`.
Profiles: small (3,000 orders, 7,648 order items), large (50,000 orders, 125,532
items). Output is plain SQL in `db/seed/build/` (git-ignored). Seed truncates data
tables (not lookups), loads deterministic rows, sets `code_sequences` ahead of max
order id, and recomputes `loyalty_points`. Cancelled seed orders now include
`cancelled_at` (tested). Data is synthetic; emails use `.example` domains.

## Test strategy (summary; full plan in `test-strategy.md`)

- SQL assertion files `db/tests/test_01`–`test_06`, run by `scripts/test.sh` as root
  with helper procedures in `bmad_trading` and results in `bmad_test.results`.
- Covers schema counts, constraints (errors 3819/1062/1452), generated columns,
  seed integrity, triggers (45010, planned 45011), procedures (45001–45006),
  views, queries, migration 008 down/up, permission denials for three users, backup
  and restore into `bmad_restore_test`.
- Exit code is non-zero if any assertion fails.

## DevOps

- `docker-compose.yml`: `mysql:8.4`, healthcheck, named volume, `127.0.0.1` port.
  Not executed on the build machine (no Docker/WSL2).
- `.github/workflows/ci.yml`: Ubuntu runner + `mysql:8.4` service, runs migrate,
  seed, test. Written, not run (no push).
- Local verification: official MySQL 8.4.8 Windows archive at `C:/mysql84`, user
  background process on `127.0.0.1:3306`.
- Backup: `mysqldump --single-transaction --routines --triggers --events`.
- Restore: `restore.sh <file> [--target DB] [--yes]`; tested into scratch schema.

## Invariants and decisions (ADRs)

### AD-1 — MySQL 8.4 LTS is the target
- **Binds:** all
- **Prevents:** version-specific SQL that fails on the agreed LTS line
- **Rule:** Use MySQL 8.4 LTS features only (CHECK enforced, roles, CTEs, window functions).
- **Why:** Current LTS line; matches the Client's likely hosting; Docker image `mysql:8.4`.

### AD-2 — Raw numbered SQL migrations, not an ORM or framework
- **Binds:** all
- **Prevents:** hidden schema state and framework lock-in
- **Rule:** Every schema change is a numbered SQL file with a down script tracked in `schema_migrations`.
- **Why:** The deliverable is SQL; no application code is in scope.

### AD-3 — Surrogate keys plus separate UNIQUE business keys
- **Binds:** E2, E3, E4
- **Prevents:** wide or changing FK targets
- **Rule:** Every table uses `BIGINT UNSIGNED AUTO_INCREMENT` PK; business codes are UNIQUE columns.
- **Why:** Stable FKs and readable codes (`CUST-00001`, `SKU-00001`).

### AD-4 — Lookup tables instead of ENUM
- **Binds:** E2, E4
- **Prevents:** schema change for every new status
- **Rule:** Statuses and methods live in lookup tables referenced by FK.
- **Why:** Values are data; FKs enforce validity.

### AD-5 — DECIMAL money and generated line totals
- **Binds:** E2, E4
- **Prevents:** floating-point rounding errors and header/line mismatch
- **Rule:** Money columns use `DECIMAL`; `line_total` is a stored generated column; totals are not stored on `orders`.
- **Why:** Exact arithmetic and one formula source of truth.

### AD-6 — Integrity rules live in the database
- **Binds:** E2, E3, E4, E5
- **Prevents:** rules depending on future application code
- **Rule:** CHECK, FK, UNIQUE and triggers enforce domain rules; every rule has a negative test.
- **Why:** Client can rely on the database alone.

### AD-7 — Order lifecycle consistency is enforced by triggers 010
- **Binds:** E4
- **Prevents:** cancelled orders without `cancelled_at` and non-cancelled orders with it
- **Rule:** `cancelled_at` is set if and only if status is `cancelled`; error 45011 otherwise; `required_date >= DATE(order_date)`.
- **Why:** The seed bug fixed in the baseline review showed the schema allowed this state.
- **Options considered:** CHECK only (cannot read `order_statuses` code); generated column (still cannot compare lookup); trigger (chosen).

### AD-8 — Discontinued products must be inactive, enforced by CHECK 011
- **Binds:** E2
- **Prevents:** a discontinued product shown as active
- **Rule:** `discontinued_at IS NULL OR is_active = 0`.
- **Why:** Soft-delete and active flag cannot disagree.
- **Options considered:** leave to procedure/application (rejected: no application); trigger (CHECK is simpler and deterministic).

### AD-9 — Stored procedures for order placement and cancellation
- **Binds:** E4
- **Prevents:** overselling and inconsistent stock restoration
- **Rule:** `sp_place_order` and `sp_cancel_order` run in one transaction with row locks; `orders.warehouse_id` records the fulfilling warehouse.
- **Why:** Atomic business operations usable by any client.

### AD-10 — Views are `SQL SECURITY DEFINER`, with three roles
- **Binds:** E6, E7
- **Prevents:** report users needing base-table access; application accounts getting DDL
- **Rule:** `report_ro` reads six views only; `app_ro` reads; `app_rw` writes and calls procedures; no role has DDL.
- **Why:** Least privilege proven by tests.

### AD-11 — Deterministic synthetic seed with fixed seed
- **Binds:** E5, E9
- **Prevents:** unrepeatable tests and real PII leakage
- **Rule:** Seed is generated by Python + Faker with seed `424242`; output is plain SQL; emails use `.example`.
- **Why:** Repeatable data with valid FKs across all tables.

### AD-12 — Indexes from measured evidence, not guesses
- **Binds:** E8
- **Prevents:** unused indexes and duplication
- **Rule:** Only indexes supported by real `EXPLAIN ANALYZE` on the large seed are added (007); composite indexes replace single-column FK indexes.
- **Why:** Keeps write cost down and documents the reason.

### AD-13 — Backup and restore are tested every run
- **Binds:** E9
- **Prevents:** an untested backup path
- **Rule:** `test.sh` runs backup and restores into `bmad_restore_test`, then compares row and object counts.
- **Why:** An untested backup is not a backup.

### AD-14 — Root only for admin scripts; local host only
- **Binds:** all
- **Prevents:** accidental remote destructive actions and secret exposure
- **Rule:** Scripts refuse non-local `MYSQL_HOST`; accounts use `.env` passwords via `MYSQL_PWD`; `.env` is git-ignored.
- **Why:** Safety and secret hygiene.

### AD-15 — New work uses new migrations; legacy baseline stays untouched
- **Binds:** all
- **Prevents:** losing applied migration history and verified evidence
- **Rule:** Migrations 001–009 are the legacy baseline; new rules go into 010 and later.
- **Why:** Preserves traceability and respects the append-only migration rule.

## Consistency conventions

| Concern | Convention |
|---|---|
| Table names | plural snake_case |
| Columns | singular snake_case; FK `<singular_table>_id` |
| PK | `id BIGINT UNSIGNED AUTO_INCREMENT` (except `code_sequences.name`) |
| Money | `DECIMAL(12,2)`; line totals `DECIMAL(14,2)` |
| Timestamps | `DATETIME`, UTC by convention |
| Checks | `chk_<table>_<rule>`; indexes `idx_<table>_<cols>` / `uq_<table>_<cols>` |
| Errors | Procedures 45001–45006; triggers 45010 (stock), 45011 (order lifecycle) |
| Migration header | `-- <file name>`, purpose, reversibility, dependencies; new work cites `-- Story ... | FR-.., NFR-..` |

## Stack

| Name | Version | Source |
|---|---|---|
| MySQL Server | 8.4.8 local; Docker image `mysql:8.4` | `SELECT VERSION()`; `docker-compose.yml` |
| Python | 3.14.0 | `python --version` |
| Faker | 40.28.1 | `python -c "import faker; print(faker.VERSION)"` |
| Bash + mysql client | Git Bash on Windows; mysql 8.4.8 | `mysql --version` |
| BMad Method | 7.2.1 (Core Tools 7.2.1, TEA 4.10.3) | `bmad-method --version`, `skills-lock.json` |

## Structural seed and operations

- Repository map: `db/migrations`, `db/seed`, `db/queries`, `db/tests`, `scripts`,
  `docs`, `rules`, `_bmad-output`, `.github/workflows`, `.agents/skills`.
- Seed order: `migrate.sh` -> `seed.sh` -> `test.sh`. Reset is destructive and local
  only (`reset.sh`).
- Backup files go to git-ignored `backups/`. Seed SQL goes to git-ignored
  `db/seed/build/`.
- Verification gates: full test suite passes; drift query matches
  `information_schema`; data dictionary regenerated; traceability matrix checked.

## Contract index

| Contract | Status | Owning epic | Canonical path |
|---|---|---|---|
| Schema migrations | implemented (001–009) + planned (010–011) | E1–E5 | `db/migrations/` |
| Seed SQL interface | implemented | E9 | `db/seed/generate_seed.py` |
| Procedure error codes | implemented | E4 | `db/migrations/006_programmability.sql` |
| Role grants | implemented | E6 | `db/migrations/009_access_control.sql`, `scripts/setup_users.sh` |
| Client report package | planned | E9 | `docs/client-report/` |

## Capability map

| Epic | Main location | Governing decisions |
|---|---|---|
| E01 Foundation | `docker-compose.yml`, `scripts/` | AD-2, AD-14, AD-15 |
| E02 Master data | `db/migrations/001`–`003`, `011` | AD-3, AD-4, AD-5, AD-8 |
| E03 Inventory | `db/migrations/003`, `006` | AD-6, AD-9 |
| E04 Order-to-cash | `db/migrations/004`, `006`, `010` | AD-5, AD-7, AD-9 |
| E05 Integrity/audit | `db/migrations/005`, `006` | AD-6, AD-7 |
| E06 Security | `db/migrations/006`, `009`, `scripts/setup_users.sh` | AD-10, AD-14 |
| E07 Reporting | `db/migrations/006`, `008`, `db/queries/` | AD-10 |
| E08 Performance | `db/migrations/007`, `docs/performance.md` | AD-12 |
| E09 Quality/docs | `scripts/`, `db/tests/`, `docs/` | AD-11, AD-13 |

## Explicitly deferred decisions

| Deferred item | Owning epic | Revisit trigger |
|---|---|---|
| Low-stock snapshot `EVENT` | Backlog | Client asks for stock history |
| Split-warehouse orders | Future | Client designs show multi-warehouse lines |
| Actor id in `audit_log` | Future application | Application user model exists |
| Per-application accounts | Future | Application deployment |
| Online DDL lock limits | Migration plan | Production-like data volume |

## Open questions

- OQ-1: Client's real domain, currency and status list (Client; before gap analysis).
- OQ-3: Acceptable migration window on large tables (Client; before go-live).
