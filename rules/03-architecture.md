# 03 — Architecture

> **State: implemented and verified on real MySQL 8.4.8 on 2026-12-16.** The objects below match `information_schema` in the running database (see `06-status.md` for the drift-check query and output). `06-status.md` holds the live status and evidence. Docker Compose and the GitHub Actions workflow are delivered files but were not executed on the build machine (no Docker/WSL2); see `06-status.md`.

## 1. System overview

```mermaid
flowchart LR
  subgraph Host["Local machine (loopback only)"]
    subgraph Docker["Docker Compose"]
      DB["MySQL 8.4 LTS container<br/>InnoDB, utf8mb4<br/>port 3306 bound to 127.0.0.1"]
      VOL[("Named volume<br/>mysql_data")]
      DB --- VOL
    end
    SCR["scripts/*.sh"]
    MIG["db/migrations/*.sql<br/>up + down"]
    SEED["db/seed/generate_seed.py<br/>Python + Faker, fixed seed"]
    QRY["db/queries/*.sql<br/>analytical queries"]
    TST["db/tests/*.sql + scripts/test.sh"]
    DOC["docs/ + rules/"]
  end
  SCR -->|"docker compose up / healthcheck"| DB
  MIG -->|"mysql client as root"| DB
  SEED -->|"deterministic SQL"| DB
  TST -->|"SQL assertions as root + app users"| DB
  QRY -->|"read-only queries"| DB
  DB -->|"information_schema"| DOC
  GH["GitHub Actions CI<br/>mysql:8.4 service"] --> TST
```

## 2. Repository map

| Path | Purpose |
|---|---|
| `README.md` | Portfolio entry point, reviewer tour, quickstart, limits |
| `AGENTS.md`, `CLAUDE.md` | Pointer to `rules/` for AI agents |
| `rules/` | Single source of truth for agents and humans |
| `docker-compose.yml` | MySQL 8.4 service, healthcheck, named volume, loopback port |
| `.env.example` | Placeholder environment variables (copy to `.env`) |
| `db/migrations/` | Numbered `NNN_*.sql` up scripts and `_down.sql` rollbacks |
| `db/seed/` | `generate_seed.py` (deterministic generator), generated SQL in `build/` (git-ignored) |
| `db/queries/` | 12 analytical queries with plain-English explanations |
| `db/tests/` | SQL test files run by `scripts/test.sh` |
| `scripts/` | `lib.sh`, `up.sh`, `migrate.sh`, `setup_users.sh`, `seed.sh`, `test.sh`, `backup.sh`, `restore.sh`, `reset.sh`, `generate_data_dictionary.sh`, `export_er_diagram.sh` |
| `docs/` | ER diagram, data dictionary, design decisions, performance, adaptation guide, MySQL notes |
| `.github/workflows/ci.yml` | CI: start `mysql:8.4`, migrate, seed, test |
| `backups/` | Local dumps (git-ignored) |

## 3. Data model

Conventions: `snake_case`, surrogate `BIGINT UNSIGNED AUTO_INCREMENT` PK `id`, natural keys as separate `UNIQUE` columns, explicit FK actions, named CHECKs, `DECIMAL(12,2)` money, `DATETIME` timestamps. Full rules in `04-db-conventions.md`.

### Customers domain

| Table | Purpose | Key rules |
|---|---|---|
| `customers` | Businesses and retail buyers | `customer_code` UNIQUE, `email` UNIQUE, `customer_type` CHECK (`business`/`retail`), business rows need `company_name`, `loyalty_points` (added by 008) `INT NOT NULL DEFAULT 0 CHECK >= 0` |
| `customer_addresses` | Billing and shipping addresses per customer | FK `customer_id` ON DELETE CASCADE (address has no meaning without its customer) |

### Catalogue domain

| Table | Purpose | Key rules |
|---|---|---|
| `product_categories` | Self-referencing category tree | `slug` UNIQUE, FK `parent_id` ON DELETE RESTRICT |
| `products` | Sellable items | `sku` UNIQUE, `unit_price`/`cost_price` `DECIMAL(12,2) CHECK >= 0`, `attributes` JSON for variable product facts, `discontinued_at` soft delete, `is_active` |
| `suppliers` | Vendor master | `supplier_code` UNIQUE, `email` UNIQUE |
| `product_suppliers` | M:N between products and suppliers | UNIQUE (`product_id`, `supplier_id`); delete product → CASCADE, delete supplier → RESTRICT |

### Inventory domain

| Table | Purpose | Key rules |
|---|---|---|
| `warehouses` | Two physical warehouses | `code` UNIQUE |
| `inventory` | Stock per warehouse and product | UNIQUE (`warehouse_id`, `product_id`), `quantity_on_hand CHECK >= 0`, `reorder_level`; trigger blocks negative stock |

### Sales domain

| Table | Purpose | Key rules |
|---|---|---|
| `orders` | Order header | `order_number` UNIQUE, FK customer/sales rep/status/warehouse/shipping address, totals NOT stored (computed from `order_items`), `cancelled_at`; `warehouse_id` records the fulfilling warehouse so cancellation restores stock in the right place |
| `order_items` | Order lines | FK `order_id` ON DELETE CASCADE, UNIQUE (`order_id`, `product_id`), `quantity > 0 CHECK`, `unit_price >= 0 CHECK`, `discount_percent` 0–100, `line_total` generated STORED column = `ROUND(quantity * unit_price * (1 - discount_percent/100), 2)` |
| `payments` | Payments against orders | `amount CHECK > 0`, FKs to lookup tables, `reference` UNIQUE |

### People domain

| Table | Purpose | Key rules |
|---|---|---|
| `departments` | Company departments | `name` UNIQUE |
| `employees` | Staff, sales reps, managers | `employee_code` UNIQUE, `email` UNIQUE, FK `department_id` RESTRICT, FK `manager_id` self SET NULL, CHECK `termination_date >= hire_date` |
| `code_sequences` | Transactional number generator | `orders` numbers are taken with `SELECT ... FOR UPDATE` so concurrent calls cannot collide |

### Audit domain

| Table | Purpose | Key rules |
|---|---|---|
| `price_history` | One row per product price change | Written by `trg_products_price_history`; FK product CASCADE |
| `audit_log` | Who changed an order's status and when | Written by `trg_orders_audit_status`; JSON old/new snapshots; index (`table_name`, `record_id`, `changed_at`) |

### Lookup tables

`order_statuses` (`pending`, `confirmed`, `shipped`, `completed`, `cancelled`), `payment_statuses` (`pending`, `paid`, `failed`, `refunded`), `payment_methods` (`card`, `bank_transfer`, `cash`, `upi`). Each has `id`, `code` UNIQUE, `label`, `description`. Trade-off vs ENUM is in `07-decisions.md`.

### Relationships

| Parent | Child | Cardinality | FK action |
|---|---|---|---|
| departments | employees | 1 : N | RESTRICT / RESTRICT |
| employees | employees (manager) | 1 : N (optional) | SET NULL / RESTRICT |
| employees | orders (sales rep) | 1 : N (optional) | SET NULL / RESTRICT |
| customers | customer_addresses | 1 : N | CASCADE / RESTRICT |
| customers | orders | 1 : N | RESTRICT / RESTRICT |
| warehouses | orders | 1 : N | RESTRICT / RESTRICT |
| customer_addresses | orders (shipping address) | 1 : N (optional) | SET NULL / RESTRICT |
| product_categories | product_categories (parent) | 1 : N (optional) | RESTRICT / RESTRICT |
| product_categories | products | 1 : N | RESTRICT / RESTRICT |
| products | product_suppliers | 1 : N | CASCADE / RESTRICT |
| suppliers | product_suppliers | 1 : N | RESTRICT / RESTRICT |
| warehouses | inventory | 1 : N | RESTRICT / RESTRICT |
| products | inventory | 1 : N | RESTRICT / RESTRICT |
| orders | order_items | 1 : N | CASCADE / RESTRICT |
| products | order_items | 1 : N | RESTRICT / RESTRICT |
| orders | payments | 1 : N | RESTRICT / RESTRICT |
| products | price_history | 1 : N | CASCADE / RESTRICT |
| order_statuses / payment_statuses / payment_methods | orders / payments / payments | 1 : N | RESTRICT / RESTRICT |

## 4. Programmability layer

### Stored procedures

| Name | Inputs | Outputs | Rule enforced | Errors |
|---|---|---|---|---|
| `sp_place_order` | `p_customer_id BIGINT`, `p_warehouse_id BIGINT`, `p_sales_rep_id BIGINT` (nullable), `p_items JSON` (`[{"product_id":1,"quantity":2}]`), `p_shipping_address_id BIGINT` (nullable), `p_notes VARCHAR(500)` (nullable) | `p_order_id BIGINT`, `p_order_number VARCHAR(24)` | One transaction: locks `inventory` rows `SELECT ... FOR UPDATE`, checks every line has enough stock, takes the next order number with `FOR UPDATE`, inserts order and items at current `products.unit_price`, decrements stock. Any error rolls back. | `45001` insufficient stock or missing inventory row, `45002` invalid/empty items or duplicate product line, `45003` unknown/inactive customer, warehouse, product, sales rep, or shipping address not owned by the customer |
| `sp_cancel_order` | `p_order_id BIGINT` | Row counts returned: restored lines | Locks the order row; only `pending` or `confirmed` orders can be cancelled; adds each line quantity back to the order's warehouse inventory; sets status `cancelled`, `cancelled_at = NOW()`. Idempotent guard: second call fails. | `45005` order not found, `45006` order cannot be cancelled in its current status |

### Triggers

| Name | Table / timing | Rule | Error |
|---|---|---|---|
| `trg_products_price_history` | `products` AFTER UPDATE | When `unit_price` changes, insert old and new price into `price_history` with `CURRENT_USER()` | none |
| `trg_orders_audit_status` | `orders` AFTER UPDATE | When `status_id` changes, insert `audit_log` row with JSON snapshots of old/new status code | none |
| `trg_inventory_block_negative` | `inventory` BEFORE UPDATE | If `NEW.quantity_on_hand < 0`, block the update with a clear message (in addition to the CHECK constraint) | `45010` |

### Views (all `SQL SECURITY DEFINER` so `report_ro_user` needs no base-table rights)

| Name | Rows | Columns (summary) |
|---|---|---|
| `v_order_summary` | One row per order | order id/number/date, customer, sales rep, status code, item count, total amount, paid amount, balance |
| `v_low_stock` | Inventory rows at or below `reorder_level` | warehouse, product sku/name, quantity, reorder level, shortage |
| `v_monthly_sales` | One row per calendar month | month, order count, units sold, revenue (non-cancelled orders) |
| `v_customer_lifetime_value` | One row per customer with completed orders | customer code/name, completed order count, first/last order, lifetime revenue, average order value, `loyalty_points` (added by migration 008) |
| `v_product_margin` | One row per product | sku, name, category, price, cost, margin amount, margin percent |
| `v_supplier_catalog` | One row per supplier | supplier code/name, product count, preferred count, average supplier price, average lead time |

### Analytical queries (`db/queries/`)

12 files `q01_*.sql` … `q12_*.sql`. Each starts with a comment that says what question it answers in plain English and which SQL feature it shows: joins, CTE, window functions (`RANK`, `LAG`, running total), subqueries (`EXISTS`, scalar), `ROLLUP`, recursive CTE.

## 5. Security model

### Roles and privileges

| Privilege | `app_rw` | `app_ro` | `report_ro` |
|---|---|---|---|
| SELECT on tables | yes (all) | yes (all) | no |
| SELECT on the 6 views | yes | yes | yes |
| INSERT/UPDATE/DELETE on tables | yes (all) | no | no |
| EXECUTE `sp_place_order`, `sp_cancel_order` | yes | no | no |
| CREATE / ALTER / DROP / INDEX / TRIGGER | no | no | no |
| GRANT OPTION | no | no | no |

Users: `app_rw_user`, `app_ro_user`, `report_ro_user`, each created at `'%'` (needed for host→container port mapping) with a password from `.env`, and granted its role as default. `root` is used only by `migrate.sh`, `setup_users.sh`, `backup.sh`, `restore.sh` and `reset.sh`.

### Secrets

Passwords come from environment variables or `.env` (git-ignored). `.env.example` has placeholders only. Scripts pass passwords to the client through `MYSQL_PWD` so they do not show in process arguments.

### Network exposure

- Docker: `ports: "127.0.0.1:${MYSQL_HOST_PORT:-3306}:3306"` — loopback only.
- MySQL: `bind-address=127.0.0.1` for the local Windows install used during verification.
- Scripts refuse to run against a non-local `MYSQL_HOST`.

## 6. Migration strategy

- Files: `db/migrations/NNN_description.sql` (up) and `NNN_description_down.sql` (down).
- `scripts/migrate.sh` creates `schema_migrations(version PK, name, applied_at)` and runs pending up scripts in order. `migrate.sh down NNN` runs the down script and deletes the row.
- Applied migrations are never edited. Schema changes add a new number.
- Idempotence: seed-related DML uses upserts; DDL is applied once via tracking.
- Planned migrations:

| # | File | Up | Down |
|---|---|---|---|
| 001 | `001_foundation.sql` | departments, employees, code_sequences, 3 lookup tables | drop in reverse order |
| 002 | `002_customers.sql` | customers, customer_addresses | drop |
| 003 | `003_catalog_inventory.sql` | product_categories, products, suppliers, product_suppliers, warehouses, inventory | drop |
| 004 | `004_sales.sql` | orders, order_items, payments | drop |
| 005 | `005_audit.sql` | price_history, audit_log | drop |
| 006 | `006_programmability.sql` | 6 views, 2 procedures, 3 triggers | drop triggers, procedures, views |
| 007 | `007_performance_indexes.sql` | composite/covering indexes chosen from EXPLAIN evidence: `idx_orders_customer_date`, `idx_orders_status_date`, `idx_order_items_product_covering`; drops the replaced single-column FK indexes | add back single-column indexes, drop composites |
| 008 | `008_customer_loyalty_points.sql` | add nullable `loyalty_points`, backfill from completed orders, tighten to NOT NULL DEFAULT 0 + CHECK, refresh `v_customer_lifetime_value` to expose it | restore the 006 view, drop CHECK and column |
| 009 | `009_access_control.sql` | roles `app_rw`, `app_ro`, `report_ro` + GRANTs | drop roles |

## 7. Seed pipeline

`db/seed/generate_seed.py` uses Python 3 + Faker with a seeded `random.Random(SEED)` and `Faker.seed_instance(SEED)`. It writes plain SQL (`db/seed/build/seed_<profile>.sql`, git-ignored) with explicit column lists and deterministic literal values. `scripts/seed.sh` pipes that file into the mysql client after truncating the data tables. Seed depends on migration 008 (`customers.loyalty_points`) and fails fast with a clear message if it is missing.

| Profile | Customers | Products | Suppliers | Orders | Order items (measured) | Load time on build machine |
|---|---|---|---|---|---|---|
| `small` (default) | 120 | 60 | 15 | 3,000 | 7,648 | a few seconds |
| `large` (`--large`) | 500 | 120 | 30 | 50,000 | 125,532 | ~20 s |

Determinism evidence: two runs of the generator with `--seed 424242` produced identical SHA-256 hashes (recorded in `06-status.md`). Justification: Python gives deterministic, readable generation and referentially valid foreign keys; pure SQL would be longer and harder to keep consistent.

## 8. Test strategy

- `scripts/test.sh` creates schema `bmad_test` with a `results` table and creates temporary helper procedures `test_assert_true(name, condition, detail)` and `test_expect_error(name, sql, expected_errno)` in `bmad_trading` (created there so unqualified table names in dynamic SQL resolve to the application database). The helpers are dropped before the backup test and at exit. The runner executes each `db/tests/test_*.sql` as root, runs all 12 query files, rolls migration 008 down and up, runs permission checks as the three app users, runs backup + restore into scratch schema `bmad_restore_test` and compares tables, views, procedures and triggers, prints one line per assertion and a summary, and exits non-zero on any failure. Current count: 111 assertions.
- What is tested: schema object counts, utf8mb4/InnoDB, CHECK/UNIQUE/FK violations with expected error numbers, generated column, seed integrity, triggers (price history, audit, negative stock guard 45010), both procedures (happy path, error codes 45001/45002/45003/45005/45006, rollback, cancel restores stock, audit row), all 6 views and their math, all 12 query files run, 008 rollback/reapply preserves point totals, role restrictions, backup/restore fidelity.
- Adding a test: add `db/tests/test_<area>.sql` using `CALL bmad_trading.test_assert_true(name, condition, detail)` or `CALL bmad_trading.test_expect_error(name, sql, expected_errno)`; the runner picks up all `test_*.sql` files automatically.

## 9. Performance approach and index rationale

- Measured on the large seed (50k orders): Q1 customer 14 order history, Q2 completed revenue Jan–Jun 2026, Q3 totals for product 7. Real before/after plans are in `docs/performance.md`.
- `idx_orders_customer_date (customer_id, order_date)` removes the sort for latest-orders-per-customer (Q1: separate `Sort` step gone, backward index scan stops after 10 rows).
- `idx_orders_status_date (status_id, order_date)` turns Q2 into a covering index range scan reading 8,319 rows instead of 32,443 (measured ~154 ms → ~115 ms).
- `idx_order_items_product_covering (product_id, order_id, quantity, line_total)` makes Q3 a covering index lookup (1,047 table lookups removed; measured ~2.07 ms → ~0.75 ms).
- Each composite starts with the FK column, so InnoDB's FK index requirement stays satisfied and the old single-column index is dropped (no duplicate indexes).
- Avoid over-indexing: no standalone `order_date` index (no measured query needs it), no indexes on low-selectivity flags.

## 10. Backup, restore and CI

- `scripts/backup.sh`: `mysqldump --single-transaction --routines --triggers --events --set-gtid-purged=OFF --default-character-set=utf8mb4` to `backups/bmad_trading_<timestamp>.sql` (git-ignored).
- `scripts/restore.sh <file> [--target DB] [--yes]`: drops and recreates the target database on the local server, loads the dump, and refreshes users when the target is `bmad_trading`. Tested by `scripts/test.sh` into scratch schema `bmad_restore_test`: all base tables have equal row counts, 6 views, 2 procedures and 3 triggers are restored (4 backup/restore assertions pass).
- CI (`.github/workflows/ci.yml`): `ubuntu-latest`, `mysql:8.4` service container, installs Python + Faker + mysql client, runs `migrate.sh`, `seed.sh`, `test.sh`. Written but not yet executed on GitHub (no push from the build machine).

## 11. Extension recipes

- **Add a table:** add `NNN_*.sql` + `_down.sql`, use conventions in `04-db-conventions.md`, add tests, update this file and `docs/er-diagram.md`, regenerate the data dictionary, run `test.sh`.
- **Add a migration:** next free number, idempotence noted in header, down script, evidence in `06-status.md`.
- **Add a view or procedure:** put it in a new migration (never edit 006), grant the right privilege in a new migration if app roles need it, add a test.
- **Adapt to a client's designs:** follow `01-project-brief.md` intake, create `rules/08-client-requirements.md`, gap analysis, migrations, sign-off checkpoints.

## 12. Key design decisions (summary; full ADR in `07-decisions.md`)

| Decision | Trade-off |
|---|---|
| Surrogate PK + UNIQUE natural key | Extra column and index, but stable FK targets and readable codes |
| Lookup tables instead of ENUM | One more join, but statuses are data, not schema |
| Orders store no totals | Totals always match lines; reporting pays a small aggregation cost |
| Generated `line_total` | One formula source of truth; minor write cost |
| Soft delete only on `products.discontinued_at` | Keeps order history; active lists must filter it |
| JSON only on `products.attributes` | Flexible per-product facts; not searched heavily |
| `SQL SECURITY DEFINER` views | `report_ro` can read reports without table access; DBAs must review definers |
| `orders.warehouse_id` stored on the header | Cancellation restores the right warehouse; one warehouse per order |
| Composite indexes replace single-column FK indexes | Composites satisfy InnoDB FK index needs and serve measured queries without duplicates |
