---
title: "Northline Trading MySQL sample database — epics and stories"
status: final
created: "2026-12-16"
updated: "2026-12-16"
sources:
  - "_bmad-output/planning-artifacts/prd.md"
  - "_bmad-output/planning-artifacts/architecture.md"
  - "_bmad-output/planning-artifacts/test-strategy.md"
  - "Legacy baseline: db/migrations/001–009, scripts/, db/tests/, docs/"
---

# Epics and stories

9 epics, 34 stories. Story IDs are permanent. Story sizes are relative estimates
(S/M/L), not time promises.

**Baseline note:** the legacy schema (migrations 001–009, seed, queries, tests,
docs) was built before BMad planning. Stories marked **baseline** close that existing
work against the new PRD; no baseline migration was edited. Stories marked **new**
add migrations 010/011, new tests or new report artifacts.

Every story follows this Definition of Done (DoD):
migration up and down tested (or not applicable for docs-only stories);
all tests pass via `./scripts/test.sh`; data dictionary regenerated when schema
changes; `rules/` updated; evidence recorded; story marked done in
`sprint-status.yaml`.

---

## E01 — Foundation (Docker, MySQL config, migration framework, secrets, CI)

Goal: a local MySQL 8.4 environment and a safe migration path for all later stories.

### E01-S1 — Docker Compose MySQL 8.4 on loopback
- **User story:** As an operator, I want MySQL 8.4 in Docker Compose on 127.0.0.1, so that the sample runs the same way on any machine with Docker.
- **Trace:** FR-13, NFR-02
- **Acceptance criteria:** Given `.env` has `MYSQL_ROOT_PASSWORD`, When `docker compose up -d` runs, Then a `mysql:8.4` container starts with a healthcheck, named volume and port bound to `127.0.0.1` only. (Not run on build machine: no Docker/WSL2.)
- **DB tasks / files:** `docker-compose.yml`; no migration.
- **Tests:** TC-E01-S1-01 file review of port, image, healthcheck; runtime check blocked (no Docker).
- **Size:** S · **Depends on:** none · **Status:** baseline (file written, not executed).

### E01-S2 — Migration runner with up/down and tracking
- **User story:** As a developer, I want numbered migrations tracked in `schema_migrations`, so that schema changes are repeatable and reversible.
- **Trace:** FR-13, NFR-04
- **Acceptance criteria:** Given migrations 001–009 exist, When `./scripts/migrate.sh` runs, Then each script applies once and records its version; When `./scripts/migrate.sh down 008` runs, Then the down script runs and the row is removed.
- **DB tasks / files:** `scripts/migrate.sh`, `scripts/lib.sh`; table `schema_migrations`.
- **Tests:** TC-E01-S2-01 `migration 008 down removes customers.loyalty_points`; TC-E01-S2-02 `migration 008 up backfills loyalty_points`.
- **Size:** M · **Depends on:** E01-S1 · **Status:** baseline (verified on local MySQL 8.4.8).

### E01-S3 — Env secrets template and local-host guard
- **User story:** As an operator, I want placeholders in `.env.example` and a local-host guard, so that no secret is committed and no remote database is touched.
- **Trace:** NFR-02, INV-7
- **Acceptance criteria:** Given `.env` is absent from `git ls-files`, When scripts run, Then they refuse a non-local `MYSQL_HOST` and read passwords from environment or `.env` via `MYSQL_PWD`.
- **DB tasks / files:** `.env.example`, `.gitignore`, `scripts/lib.sh`.
- **Tests:** TC-E01-S3-01 `git status --short` does not list `.env`; TC-E01-S3-02 file review of host guard.
- **Size:** S · **Depends on:** E01-S2 · **Status:** baseline.

### E01-S4 — CI workflow file
- **User story:** As a maintainer, I want a GitHub Actions workflow, so that CI can run migrations, seed and tests on MySQL 8.4.
- **Trace:** FR-13, NFR-04
- **Acceptance criteria:** Given the workflow file exists, When it runs on GitHub, Then it starts a `mysql:8.4` service and runs `migrate.sh`, `seed.sh`, `test.sh`. (Not run: no push from build machine.)
- **DB tasks / files:** `.github/workflows/ci.yml`.
- **Tests:** TC-E01-S4-01 file review; runtime check blocked (not pushed).
- **Size:** S · **Depends on:** E01-S2 · **Status:** baseline (file written, not executed).

---

## E02 — Core master data

Goal: customers, catalogue, suppliers, people and lookup tables with database-enforced rules.

### E02-S1 — Customers and addresses
- **User story:** As a sales coordinator, I want customer and address records with valid types and unique codes, so that orders point to clean master data.
- **Trace:** FR-01, NFR-01, INV-4
- **Acceptance criteria:** Given a business customer without a company name, When inserted, Then CHECK 3819 rejects it. Given a duplicate customer code or email, When inserted, Then UNIQUE 1062 rejects it. Given deleting a customer with addresses, Then addresses cascade.
- **DB tasks / files:** `db/migrations/002_customers.sql` (tables `customers`, `customer_addresses`).
- **Tests:** TC-E02-S1-01 `CHECK: business customer needs a company name`; TC-E02-S1-02 `seed: ...` linkage checks in `test_02`.
- **Size:** M · **Depends on:** E01-S2 · **Status:** baseline.

### E02-S2 — Catalogue, suppliers and sourcing links
- **User story:** As a catalogue owner, I want categories, products with JSON attributes and soft delete, and supplier links, so that the catalogue is reusable and history-safe.
- **Trace:** FR-01, NFR-01, INV-4
- **Acceptance criteria:** Given a negative `unit_price`, When inserted, Then CHECK 3819 rejects it. Given a duplicate SKU, Then UNIQUE 1062 rejects it. Given the same product-supplier pair twice, Then UNIQUE prevents it.
- **DB tasks / files:** `db/migrations/003_catalog_inventory.sql` (tables `product_categories`, `products`, `suppliers`, `product_suppliers`).
- **Tests:** TC-E02-S2-01 `CHECK: products.unit_price rejects a negative price`; TC-E02-S2-02 `UNIQUE: duplicate product SKU is rejected`; TC-E02-S2-03 `seed: product attributes are valid JSON`.
- **Size:** M · **Depends on:** E01-S2 · **Status:** baseline.

### E02-S3 — People, lookups and code sequences
- **User story:** As an operations lead, I want departments, employees, status lookups and an order counter, so that orders have valid statuses and sales reps.
- **Trace:** FR-01, FR-05, NFR-01
- **Acceptance criteria:** Given 5 order statuses, 4 payment statuses and 4 payment methods, When the seed check runs, Then counts match. Given an employee with termination before hire, Then CHECK rejects it.
- **DB tasks / files:** `db/migrations/001_foundation.sql` (tables `departments`, `employees`, `code_sequences`, `order_statuses`, `payment_statuses`, `payment_methods`).
- **Tests:** TC-E02-S3-01 `seed: five order statuses exist`; TC-E02-S3-02 `seed: four payment statuses and four payment methods exist`.
- **Size:** M · **Depends on:** E01-S2 · **Status:** baseline.

### E02-S4 — Catalogue state rule (discontinued implies inactive)
- **User story:** As a catalogue owner, I want the database to reject a discontinued product marked active, so that active lists cannot show retired items.
- **Trace:** FR-07, NFR-01, INV-1
- **Acceptance criteria:** Given a product with `discontinued_at` set and `is_active = 1`, When inserted or updated, Then CHECK 3819 rejects it. Given existing seed rows, When the constraint is added, Then no row violates it.
- **DB tasks / migrations:** new `db/migrations/011_catalogue_state_integrity.sql` adding `chk_products_discontinued_inactive`, plus `_down.sql`; header cites `-- Story E2-S4 | FR-07, NFR-01`.
- **Tests:** TC-E02-S4-01 `CHECK: discontinued product must be inactive`; TC-E02-S4-02 down/up migration run recorded in evidence.
- **Size:** S · **Depends on:** E02-S2 · **Status:** new (Sprint 1).

---

## E03 — Inventory and warehouses

Goal: correct stock per warehouse and product, blocked negative stock, low-stock reporting.

### E03-S1 — Warehouses and inventory
- **User story:** As a warehouse supervisor, I want one stock row per warehouse and product, so that stock counts stay unambiguous.
- **Trace:** FR-02, NFR-01, INV-2
- **Acceptance criteria:** Given duplicate `(warehouse_id, product_id)`, Then UNIQUE rejects it. Given negative `quantity_on_hand`, Then CHECK 3819 rejects it. Given the small seed, Then inventory rows equal warehouses × products.
- **DB tasks / files:** `db/migrations/003_catalog_inventory.sql` (tables `warehouses`, `inventory`).
- **Tests:** TC-E03-S1-01 `seed: inventory has one row per warehouse and product`; TC-E03-S1-02 `seed: no inventory row has negative stock`.
- **Size:** S · **Depends on:** E02-S2 · **Status:** baseline.

### E03-S2 — Negative-stock trigger
- **User story:** As a warehouse supervisor, I want a clear error when stock would go negative, so that mistakes are easy to diagnose.
- **Trace:** FR-02, NFR-01
- **Acceptance criteria:** Given an inventory update to -1, When it runs, Then it fails with error 45010 and the row is unchanged.
- **DB tasks / files:** `db/migrations/006_programmability.sql` (`trg_inventory_block_negative`).
- **Tests:** TC-E03-S2-01 `trigger: negative inventory update raises error 45010`; TC-E03-S2-02 `trigger: inventory row is unchanged after the blocked update`.
- **Size:** S · **Depends on:** E03-S1 · **Status:** baseline.

### E03-S3 — Low-stock view and reorder query
- **User story:** As a warehouse supervisor, I want a low-stock list and a reorder priority query, so that I know what to reorder first.
- **Trace:** FR-02, FR-08, FR-09
- **Acceptance criteria:** Given the seeded data, When `v_low_stock` is queried, Then every row has `quantity_on_hand <= reorder_level` and includes only active products. When `q09_reorder_priority.sql` runs, Then it exits 0.
- **DB tasks / files:** `006_programmability.sql` (`v_low_stock`); `db/queries/q09_reorder_priority.sql`.
- **Tests:** TC-E03-S3-01 `view: v_low_stock only contains rows at or below reorder level`; TC-E03-S3-02 `query q09_reorder_priority.sql runs`.
- **Size:** S · **Depends on:** E03-S1, E07-S1 · **Status:** baseline.

---

## E04 — Order-to-cash

Goal: atomic order placement and cancellation, payment records, and order lifecycle integrity.

### E04-S1 — Orders, order items and payments
- **User story:** As a sales coordinator, I want orders with generated line totals and payments, so that order money is always consistent with its lines.
- **Trace:** FR-03, FR-05, NFR-01, INV-1
- **Acceptance criteria:** Given quantity 0, discount 150 or negative price, Then CHECK 3819 rejects. Given 3 × 10.00 with 10% discount, Then `line_total = 27.00`. Given the same product twice in one order, Then UNIQUE 1062 rejects. Given an unknown customer, Then FK 1452 rejects.
- **DB tasks / files:** `db/migrations/004_sales.sql` (tables `orders`, `order_items`, `payments`).
- **Tests:** TC-E04-S1-01..05 in `test_01_constraints.sql` (quantity, discount, unit price, FK, generated total, duplicate product).
- **Size:** L · **Depends on:** E02, E03 · **Status:** baseline.

### E04-S2 — Atomic order placement (`sp_place_order`)
- **User story:** As a sales coordinator, I want to place an order in one transaction, so that stock and order data never disagree.
- **Trace:** FR-03, NFR-01, INV-2
- **Acceptance criteria:** Given enough stock, When `CALL sp_place_order` runs, Then one pending order with the requested warehouse is created, stock decreases per line, and lines use catalogue price. Given insufficient stock, Then error 45001 and no order or stock change. Given empty items, unknown customer or duplicate product, Then 45002/45003.
- **DB tasks / files:** `006_programmability.sql` (`sp_place_order`).
- **Tests:** TC-E04-S2-01..09 in `test_04_procedures.sql` (id, number, one order, status/warehouse, stock, lines, 45001 rollback, 45002, 45003, duplicate).
- **Size:** L · **Depends on:** E04-S1 · **Status:** baseline.

### E04-S3 — Atomic order cancellation (`sp_cancel_order`)
- **User story:** As a sales coordinator, I want to cancel a pending or confirmed order, so that stock returns to the same warehouse and the order is closed.
- **Trace:** FR-04, NFR-01
- **Acceptance criteria:** Given a pending order, When cancelled, Then each line quantity returns to the order's warehouse, status becomes `cancelled`, `cancelled_at` is set, an audit row exists and the restored line count is returned. Given a second cancel, Then 45006. Given an unknown order, Then 45005.
- **DB tasks / files:** `006_programmability.sql` (`sp_cancel_order`).
- **Tests:** TC-E04-S3-01..06 in `test_04_procedures.sql`.
- **Size:** M · **Depends on:** E04-S2, E04-S4 · **Status:** baseline.

### E04-S4 — Order lifecycle integrity (migration 010)
- **User story:** As a finance reviewer, I want the database to reject an order that is cancelled without a cancellation time, or has a required date before its order date, so that lifecycle data is always complete.
- **Trace:** FR-07, NFR-01, INV-3
- **Acceptance criteria:**
  - Given status `cancelled` and `cancelled_at` NULL, When an order is inserted or updated, Then trigger raises 45011.
  - Given status not `cancelled` and `cancelled_at` NOT NULL, When an order is updated or inserted, Then trigger raises 45011.
  - Given `required_date` before `DATE(order_date)`, When inserted, Then CHECK 3819 rejects it.
  - Given the seeded data, When migration 010 is applied, Then all rows satisfy the rules.
- **DB tasks / migrations:** new `db/migrations/010_order_lifecycle_integrity.sql` (CHECK `chk_orders_required_date`, triggers `trg_orders_cancelled_at_bi`, `trg_orders_cancelled_at_bu` error 45011) and `_down.sql`; header cites `-- Story E4-S4 | FR-07, NFR-01`.
- **Tests:** TC-E04-S4-01..04 in `test_06_story_integrity.sql`; down/up run in sprint evidence.
- **Size:** M · **Depends on:** E04-S1, E04-S3, E05-S2 · **Status:** new (Sprint 1).

---

## E05 — Integrity and audit

Goal: history triggers, a clean deterministic seed, and a SQL assertion test suite.

### E05-S1 — Price history trigger
- **User story:** As a catalogue owner, I want every unit price change recorded, so that price history does not depend on application code.
- **Trace:** FR-06, NFR-01
- **Acceptance criteria:** Given a price change on product 2, Then one `price_history` row with old price, new price and `changed_by` exists. Given an update without a price change, Then no new row.
- **DB tasks / files:** `005_audit.sql` (`price_history`), `006_programmability.sql` (`trg_products_price_history`).
- **Tests:** TC-E05-S1-01..03 in `test_03_triggers.sql`.
- **Size:** S · **Depends on:** E02-S2, E04-S1 · **Status:** baseline.

### E05-S2 — Order status audit trigger
- **User story:** As a finance reviewer, I want every order status change logged with old and new values, so that status history can be audited.
- **Trace:** FR-06, NFR-01
- **Acceptance criteria:** Given a status change pending → confirmed, Then one `audit_log` row has JSON old/new status codes and `changed_by`. Given a notes-only update, Then no new audit row.
- **DB tasks / files:** `005_audit.sql` (`audit_log`), `006_programmability.sql` (`trg_orders_audit_status`).
- **Tests:** TC-E05-S2-01..02 in `test_03_triggers.sql`.
- **Size:** S · **Depends on:** E04-S1, E02-S3 · **Status:** baseline.

### E05-S3 — Seed integrity assertions (including cancelled_at)
- **User story:** As a tester, I want seed integrity assertions, so that broken seed data fails the suite.
- **Trace:** FR-11, NFR-07
- **Acceptance criteria:** Given the small seed, Then every order has items, no negative stock, unique codes and references, valid JSON, loyalty points match completed revenue / 10, counter ahead of max order id, and every cancelled order has `cancelled_at`.
- **DB tasks / files:** `db/seed/generate_seed.py`, `db/tests/test_02_seed_integrity.sql`.
- **Tests:** TC-E05-S3-01..14 in `test_02_seed_integrity.sql` (14 assertions including cancelled_at).
- **Size:** M · **Depends on:** E04-S4, E09-S1 · **Status:** baseline + fix (cancelled_at set and asserted).

### E05-S4 — Story integrity tests for new rules
- **User story:** As a tester, I want negative tests for the new integrity rules, so that a regression is noticed immediately.
- **Trace:** FR-07, FR-12, NFR-01
- **Acceptance criteria:** Given the new rules in 010 and 011, When tests run, Then each rule has a failing-input assertion with the expected MySQL error number (45011 or 3819).
- **DB tasks / files:** new `db/tests/test_06_story_integrity.sql`.
- **Tests:** TC-E05-S4-01..05 (`test_06_story_integrity.sql`).
- **Size:** S · **Depends on:** E02-S4, E04-S4 · **Status:** new (Sprint 1).

---

## E06 — Security and access control

Goal: least-privilege roles and accounts, with denial tests.

### E06-S1 — Roles and grants migration
- **User story:** As a security reviewer, I want three roles with exact grants, so that write, read and report access are separated.
- **Trace:** FR-10, NFR-02, INV-5
- **Acceptance criteria:** Given the database, Then `app_rw` has DML and procedure execute, `app_ro` has SELECT only, `report_ro` has SELECT on six views only, and no role has DDL or GRANT OPTION.
- **DB tasks / files:** `db/migrations/009_access_control.sql`.
- **Tests:** TC-E06-S1-01 drift query lists roles; TC-E06-S1-02 `SHOW GRANTS` review (permission assertions).
- **Size:** S · **Depends on:** E04, E07-S1 · **Status:** baseline.

### E06-S2 — Accounts, passwords and definer views
- **User story:** As an operator, I want accounts created from `.env` passwords and views running as definer, so that `report_ro` needs no table rights.
- **Trace:** FR-10, NFR-02
- **Acceptance criteria:** Given `.env`, When `setup_users.sh` runs, Then three users exist with their default role; views are `SQL SECURITY DEFINER`.
- **DB tasks / files:** `scripts/setup_users.sh`, `006_programmability.sql` views.
- **Tests:** TC-E06-S2-01 `views: all 6 views use SQL SECURITY DEFINER`.
- **Size:** S · **Depends on:** E06-S1 · **Status:** baseline.

### E06-S3 — Permission denial tests
- **User story:** As a security reviewer, I want tests that prove denials, so that a grant change cannot silently widen access.
- **Trace:** FR-10, FR-12, NFR-02
- **Acceptance criteria:** Given each app account, When it runs an allowed statement, Then it succeeds; When it runs a denied statement, Then MySQL returns non-zero. `report_ro` cannot read base tables or call procedures; `app_ro` cannot write; `app_rw` cannot DROP/ALTER/CREATE/GRANT.
- **DB tasks / files:** `scripts/test.sh` permission block.
- **Tests:** TC-E06-S3-01..23 (23 permission assertions in `test.sh`).
- **Size:** M · **Depends on:** E06-S2 · **Status:** baseline.

---

## E07 — Reporting layer

Goal: six views, loyalty migration, twelve analytical queries, data dictionary and ER diagram.

### E07-S1 — Six reporting views
- **User story:** As a finance reviewer, I want six reporting views, so that common questions need no ad-hoc joins.
- **Trace:** FR-08
- **Acceptance criteria:** Given the seeded data, Then exactly 6 views exist; `v_order_summary` totals match order items; balances equal total minus paid; lifetime value equals completed revenue; margins equal price minus cost; supplier product counts sum to links.
- **DB tasks / files:** `006_programmability.sql`.
- **Tests:** TC-E07-S1-01..10 in `test_05_views.sql`.
- **Size:** M · **Depends on:** E04-S1 · **Status:** baseline.

### E07-S2 — Loyalty points migration and rollback
- **User story:** As a marketing lead, I want loyalty points backfilled and exposed in the customer value view, so that repeat buyers can be recognised.
- **Trace:** FR-01, FR-08, FR-13
- **Acceptance criteria:** Given existing customers, When 008 runs, Then points equal `FLOOR(completed revenue / 10)` with NOT NULL, DEFAULT 0 and CHECK >= 0; the view exposes `loyalty_points`. When down runs, Then the view returns to the 006 definition and the column is dropped; re-running up restores the same total.
- **DB tasks / files:** `008_customer_loyalty_points.sql`, `008_customer_loyalty_points_down.sql`, test `customers.loyalty_points rejects a negative value`.
- **Tests:** TC-E07-S2-01..03 (CHECK 3819, migration down, migration up same total).
- **Size:** M · **Depends on:** E07-S1 · **Status:** baseline.

### E07-S3 — Twelve analytical queries
- **User story:** As a finance reviewer, I want analytical queries for revenue, products, categories, reorder, reps and receivables, so that common decisions have ready SQL.
- **Trace:** FR-09
- **Acceptance criteria:** Given the seeded database, When each of the 12 query files runs, Then it exits 0; at least 10 files exist.
- **DB tasks / files:** `db/queries/q01`–`q12`.
- **Tests:** TC-E07-S3-01..13 (12 query runs + file count in `test.sh`).
- **Size:** M · **Depends on:** E07-S1 · **Status:** baseline.

### E07-S4 — Data dictionary and ER diagram
- **User story:** As a reviewer, I want a generated data dictionary and an ER diagram, so that the schema is readable without opening every migration.
- **Trace:** FR-14, NFR-04
- **Acceptance criteria:** Given the live database, When `./scripts/generate_data_dictionary.sh` runs, Then it writes the dictionary from `information_schema` with table, view, routine and trigger counts; the ER diagram exists as Mermaid and SVG.
- **DB tasks / files:** `scripts/generate_data_dictionary.py`, `scripts/export_er_diagram.sh`, `docs/er-diagram.md`, `docs/er-diagram.svg`.
- **Tests:** TC-E07-S4-01 generator output counts; TC-E07-S4-02 SVG export.
- **Size:** M · **Depends on:** E07-S1 · **Status:** baseline (regenerated after 010/011 in Sprint 2).

---

## E08 — Performance and indexing

Goal: real measured query-plan evidence on the large seed.

### E08-S1 — Large seed profile
- **User story:** As a performance tester, I want a deterministic ~50,000-order seed, so that index changes can be measured on a larger dataset.
- **Trace:** FR-11, NFR-03
- **Acceptance criteria:** Given `--large`, When `./scripts/seed.sh --large` runs, Then it loads 50,000 orders and 125,532 items (recorded count) with fixed seed.
- **DB tasks / files:** `db/seed/generate_seed.py` profile `large`.
- **Tests:** TC-E08-S1-01 seed output row counts and load time recorded in `rules/06-status.md`.
- **Size:** S · **Depends on:** E09-S1 · **Status:** baseline.

### E08-S2 — Indexes migration 007
- **User story:** As a database owner, I want composite and covering indexes that match measured queries, so that reads improve without duplicate indexes.
- **Trace:** FR-09, NFR-03
- **Acceptance criteria:** Given migration 007, Then `idx_orders_customer_date`, `idx_orders_status_date` and `idx_order_items_product_covering` exist and single-column FK indexes are dropped; migration down restores them.
- **DB tasks / files:** `007_performance_indexes.sql`, `_down.sql`.
- **Tests:** TC-E08-S2-01 down/up verified during measurement (recorded in `docs/performance.md`).
- **Size:** S · **Depends on:** E04-S1, E08-S1 · **Status:** baseline.

### E08-S3 — Real EXPLAIN ANALYZE before/after evidence
- **User story:** As a reviewer, I want real before/after query plans for three queries, so that I can see the index effect.
- **Trace:** NFR-03, NFR-07
- **Acceptance criteria:** Given the large seed, When the three queries run before and after 007, Then real plans are recorded: Q1 sort removed; Q2 status+date range scan reads fewer rows; Q3 uses a covering index.
- **DB tasks / files:** `docs/performance.md`; queries in the doc.
- **Tests:** TC-E08-S3-01..03 recorded EXPLAIN ANALYZE output.
- **Size:** M · **Depends on:** E08-S2 · **Status:** baseline (measured on local MySQL 8.4.8; not re-run in this sprint).

---

## E09 — Quality, docs and handover

Goal: deterministic seed, backup/restore, test runner, docs and the client report.

### E09-S1 — Deterministic seed generator
- **User story:** As a tester, I want a fixed-seed generator with small and large profiles, so that tests and demos are repeatable without real PII.
- **Trace:** FR-11, NFR-07
- **Acceptance criteria:** Given seed `424242`, When the generator runs twice, Then both outputs have the same SHA-256; emails use `.example`; cancelled orders carry `cancelled_at`.
- **DB tasks / files:** `db/seed/generate_seed.py`, `scripts/seed.sh`.
- **Tests:** TC-E09-S1-01 two-run SHA-256; TC-E09-S1-02 `seed: every cancelled order has cancelled_at set`.
- **Size:** L · **Depends on:** E02–E05 schema · **Status:** baseline (cancelled_at fix verified).

### E09-S2 — Backup and restore with restore test
- **User story:** As an operator, I want a logical backup and a tested restore, so that data can be recovered.
- **Trace:** FR-12, NFR-06
- **Acceptance criteria:** Given a populated database, When `backup.sh` and `restore.sh --target bmad_restore_test --yes` run, Then the dump exists, restore exits 0, row counts match per table, and 6 views, 2 procedures and 5 triggers are restored (5 triggers after Sprint 1).
- **DB tasks / files:** `scripts/backup.sh`, `scripts/restore.sh`, test block in `scripts/test.sh` (update expected trigger count from 3 to 5 in Sprint 1).
- **Tests:** TC-E09-S2-01..06 backup/restore assertions in `test.sh`.
- **Size:** M · **Depends on:** E05-S4 · **Status:** baseline + update (trigger count).

### E09-S3 — SQL test runner
- **User story:** As a developer, I want one command that runs all SQL and shell checks, so that no story is marked done without proof.
- **Trace:** FR-12, NFR-01
- **Acceptance criteria:** Given a seeded database, When `./scripts/test.sh` runs, Then it prints one line per assertion and a summary, and exits non-zero if any assertion fails.
- **DB tasks / files:** `scripts/test.sh`.
- **Tests:** TC-E09-S3-01 full suite run output recorded.
- **Size:** M · **Depends on:** E05-S4 · **Status:** baseline + update (new assertions included).

### E09-S4 — README, rules and comparison notes
- **User story:** As a reviewer or next agent, I want README, rules and MySQL notes that match reality, so that I can continue the work.
- **Trace:** FR-14, NFR-04, NFR-05, NFR-08
- **Acceptance criteria:** Given the repo, Then `rules/03-architecture.md` matches `information_schema`; README quickstart and limitations are accurate; `docs/mysql-vs-postgresql-sqlite.md` marks unverified claims.
- **DB tasks / files:** `README.md`, `rules/`, `docs/design-decisions.md`, `docs/mysql-vs-postgresql-sqlite.md`.
- **Tests:** TC-E09-S4-01 drift query; TC-E09-S4-02 read-through.
- **Size:** M · **Depends on:** all · **Status:** updated each sprint.

### E09-S5 — Client report package
- **User story:** As Arittro, I want a client-facing report, slide outline, evidence log and traceability matrix, so that I can present the work and convert it to slides.
- **Trace:** FR-16, NFR-07
- **Acceptance criteria:** Given the finished work, Then `docs/client-report/` contains `report.md`, `slides-outline.md` (30 slides + appendix, required fields), `evidence.md` (source command per number), `traceability-matrix.md` (verified against `information_schema`) and `assets/` diagrams; assumptions are flagged; process is described honestly.
- **DB tasks / files:** `docs/client-report/*`.
- **Tests:** TC-E09-S5-01 evidence command check; TC-E09-S5-02 traceability check; TC-E09-S5-03 slide field check.
- **Size:** L · **Depends on:** all · **Status:** new (Sprint 3).
