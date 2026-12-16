# 06 — Status (LIVE document)

Last updated: 2026-12-16

## Feature status

| Feature | Status | Evidence (command -> result) | Date |
|---|---|---|---|
| `rules/` folder and pointer files | done | 9 files in `rules/`, `AGENTS.md`, `CLAUDE.md`; drift check below | 2026-12-16 |
| MySQL 8.4 local install (build machine) | done | `C:/mysql84/bin/mysqld --version` -> `8.4.8`; `mysqladmin ... ping` -> `mysqld is alive`; `SELECT VERSION()` -> `8.4.8` | 2026-12-16 |
| Schema migrations 001–005 | done | `./scripts/migrate.sh up` -> apply 001..005; 19 app tables + `schema_migrations` in `information_schema` | 2026-12-16 |
| Migration 006 programmability (6 views, 2 procedures, 3 triggers) | done | `./scripts/migrate.sh up` 006 applied; drift query lists 6 views, 2 procedures, 3 triggers | 2026-12-16 |
| Migration 007 performance indexes | done | `./scripts/migrate.sh up 007` -> applied; `SHOW INDEX` plans in `docs/performance.md`; down/up verified during measurement | 2026-12-16 |
| Migration 008 loyalty points + rollback | done | test `migration 008 down removes customers.loyalty_points` PASS; `migration 008 up backfills loyalty_points (same total as before)` PASS | 2026-12-16 |
| Migration 009 access control (roles + grants) | done | drift query lists roles `app_rw`, `app_ro`, `report_ro` and users `app_rw_user`, `app_ro_user`, `report_ro_user` | 2026-12-16 |
| Docker Compose | **blocked (not run here)** | file written (`docker-compose.yml`); `docker` command not found on build machine; no WSL2. NOT executed. | 2026-12-16 |
| Migration runner up/down | done | `./scripts/migrate.sh up`, `down 008`, `up 008` exit 0; output above | 2026-12-16 |
| Seed generator (small profile) | done | `./scripts/seed.sh` -> 3,000 orders, 7,648 items; SHA-256 of two runs `--seed 424242` identical: `7ad73d7c8e7420e2a4b412b9ce09b0c06cd9769ef34dd77b4684bea1ea9ec1cc` | 2026-12-16 |
| Seed generator (large profile) | done | `./scripts/seed.sh --large` -> 50,000 orders, 125,532 items, 500 customers, 120 products in ~20 s (`time`) | 2026-12-16 |
| `sp_place_order` | done | `db/tests/test_04_procedures.sql`: happy path, 45001 insufficient stock rollback, 45002 empty/duplicate items, 45003 unknown customer — all PASS | 2026-12-16 |
| `sp_cancel_order` | done | `db/tests/test_04_procedures.sql`: restores stock, status cancelled, audit row, 45006 twice, 45005 unknown order — all PASS | 2026-12-16 |
| Triggers (3) | done | `db/tests/test_03_triggers.sql`: price history row, no row on non-price update, audit row with old/new JSON, 45010 negative stock — all PASS | 2026-12-16 |
| Views (6) | done | `db/tests/test_05_views.sql`: 17 assertions incl. 6 views, DEFINER security, totals math — all PASS | 2026-12-16 |
| Analytical queries (12) | done | `scripts/test.sh`: 12 `query qNN runs` PASS + `db/queries has at least 10 query files` PASS | 2026-12-16 |
| Roles / grants / least-privilege users | done | `scripts/test.sh`: 6 `report_ro` read PASS, 5 denial PASS; `app_ro` 2 read PASS, 4 denial PASS; `app_rw` 1 DML transaction PASS, 4 DDL/GRANT denial PASS, procedures via `app_rw_user` PASS (23 permission assertions) | 2026-12-16 |
| SQL tests (`./scripts/test.sh`) | done | `Tests: 112  passed: 112  failed: 0` / `TEST SUITE PASSED` | 2026-12-16 |
| Performance evidence | done | real `EXPLAIN ANALYZE` before/after in `docs/performance.md` (Q1 sort removed; Q2 32,443 -> 8,319 rows, ~154 -> ~115 ms; Q3 covering index, ~2.07 -> ~0.75 ms) | 2026-12-16 |
| Backup / restore | done | `scripts/test.sh`: `backup.sh creates a dump file` PASS, `restore.sh restores the dump into bmad_restore_test` PASS, row counts match PASS, 6 views PASS, 2 procedures PASS, 3 triggers PASS (6 assertions) | 2026-12-16 |
| Data dictionary | done | `./scripts/generate_data_dictionary.sh` -> `Wrote docs/data-dictionary.md (20 tables, 6 views, 2 routines, 3 triggers)` (20 includes `schema_migrations`) | 2026-12-16 |
| ER diagram + SVG export | done | `docs/er-diagram.md`; SVG 376 KB saved from kroki.io (`docs/er-diagram.svg`); mermaid.ink returned HTTP 503 | 2026-12-16 |
| README and docs | done | `README.md`, `docs/design-decisions.md`, `docs/adapting-to-client-designs.md`, `docs/mysql-vs-postgresql-sqlite.md`, `docs/performance.md` | 2026-12-16 |
| GitHub Actions CI | **written, not run** | `.github/workflows/ci.yml` exists; NOT executed on GitHub (no push) | 2026-12-16 |
| EVENT low-stock snapshot (COULD) | not started | backlog item | - |

## Environment note

- Docker Desktop is not installed on the build machine and WSL2 is not available.
- UAC elevation for the Windows service `MySQL84` was blocked (prompt not approved), so MySQL 8.4.8 runs as a background user process:
  `C:/mysql84/bin/mysqld.exe --defaults-file=C:/mysql84/my.ini --console` (datadir `C:/mysql84/data`, `bind-address=127.0.0.1`, port `3306`).
- `C:/mysql84/bin` was added to the **user** PATH (not the machine PATH). Existing shells need `export MYSQL_CLIENT=/c/mysql84/bin/mysql.exe MYSQLDUMP=/c/mysql84/bin/mysqldump.exe` until a new shell starts.
- Credentials generated for this machine are stored only in the git-ignored `.env` at the repo root. `.env.example` has placeholders only.
- Everything below was run against that local MySQL 8.4.8. The Docker path was NOT run.

## Known issues and limitations

- Docker Compose and the CI workflow are unverified on this machine (no Docker/WSL2, no GitHub push).
- The MySQL process is not a Windows service; it stops on logout/reboot and must be started again manually.
- One warehouse per order; split shipments out of scope.
- Audit log records database account (`CURRENT_USER()`), not an application user id.
- Price history tracks `unit_price` only.
- Views are `SQL SECURITY DEFINER` (deliberate; needs grant review when adding views).
- COULD item "EVENT for low-stock snapshots" not implemented.
- Money is INR by convention; no multi-currency.
- `test.sh` helper procedures are created in `bmad_trading` during the run and dropped before the backup test / at exit, so the schema has only its 2 real procedures afterwards (verified by drift query and restore test).

## Last full verification

Date: 2026-12-16, after `./scripts/reset.sh --yes` (small profile), environment:
`export MYSQL_CLIENT=/c/mysql84/bin/mysql.exe MYSQLDUMP=/c/mysql84/bin/mysqldump.exe`.

| Check | Command | Result |
|---|---|---|
| Migrations + users + seed | `./scripts/reset.sh --yes` | exit 0; applied 001–009, `Users ready: app_rw_user, app_ro_user, report_ro_user.`, seed loaded |
| Full test suite | `./scripts/test.sh` | exit 0; `Tests: 112  passed: 112  failed: 0` / `TEST SUITE PASSED` |
| Drift check | `information_schema` query (below) | tables/views/procedures/triggers/roles/migrations match `03-architecture.md` |
| Seed determinism | two runs of `python db/seed/generate_seed.py --profile small --seed 424242` | identical SHA-256 `7ad73d7c...9ec1cc` |
| Data dictionary | `./scripts/generate_data_dictionary.sh` | `20 tables, 6 views, 2 routines, 3 triggers` |
| ER SVG | `./scripts/export_er_diagram.sh` (kroki.io) | `docs/er-diagram.svg` 384,215 bytes, starts with `<svg` |

Drift check query (run as root; result matches the objects in `03-architecture.md`):

```sql
SELECT 'TABLES' AS kind, GROUP_CONCAT(table_name ORDER BY table_name SEPARATOR ', ') AS objects
FROM information_schema.tables
WHERE table_schema = 'bmad_trading' AND table_type = 'BASE TABLE' AND table_name <> 'schema_migrations'
UNION ALL
SELECT 'VIEWS', GROUP_CONCAT(table_name ORDER BY table_name SEPARATOR ', ')
FROM information_schema.views WHERE table_schema = 'bmad_trading'
UNION ALL
SELECT 'PROCEDURES', GROUP_CONCAT(routine_name ORDER BY routine_name SEPARATOR ', ')
FROM information_schema.routines WHERE routine_schema = 'bmad_trading' AND routine_type = 'PROCEDURE'
UNION ALL
SELECT 'TRIGGERS', GROUP_CONCAT(trigger_name ORDER BY trigger_name SEPARATOR ', ')
FROM information_schema.triggers WHERE trigger_schema = 'bmad_trading'
UNION ALL
SELECT 'ROLES', GROUP_CONCAT(CONCAT(user, '@', host) ORDER BY user SEPARATOR ', ')
FROM mysql.user
WHERE user IN ('app_rw', 'app_ro', 'report_ro', 'app_rw_user', 'app_ro_user', 'report_ro_user')
UNION ALL
SELECT 'MIGRATIONS', GROUP_CONCAT(name ORDER BY version SEPARATOR ', ')
FROM schema_migrations;
```

Drift check result (exact objects in `bmad_trading`):

```text
TABLES      audit_log, code_sequences, customer_addresses, customers, departments, employees,
            inventory, order_items, order_statuses, orders, payment_methods, payment_statuses,
            payments, price_history, product_categories, product_suppliers, products, suppliers, warehouses
VIEWS       v_customer_lifetime_value, v_low_stock, v_monthly_sales, v_order_summary, v_product_margin, v_supplier_catalog
PROCEDURES  sp_cancel_order, sp_place_order
TRIGGERS    trg_inventory_block_negative, trg_orders_audit_status, trg_products_price_history
ROLES       app_ro@%, app_ro_user@%, app_rw@%, app_rw_user@%, report_ro@%, report_ro_user@%
MIGRATIONS  001_foundation.sql, 002_customers.sql, 003_catalog_inventory.sql, 004_sales.sql,
            005_audit.sql, 006_programmability.sql, 007_performance_indexes.sql,
            008_customer_loyalty_points.sql, 009_access_control.sql
```

Row counts per table, small profile (seed `424242`):

| Table | Rows | Table | Rows |
|---|---|---|---|
| departments | 6 | orders | 3,000 |
| employees | 100 | order_items | 7,648 |
| customers | 120 | payments | 3,046 |
| customer_addresses | 265 | price_history | 30 |
| product_categories | 18 | audit_log | 7,099 |
| products | 60 | code_sequences | 1 |
| suppliers | 15 | order_statuses | 5 |
| product_suppliers | 133 | payment_statuses | 4 |
| warehouses | 2 | payment_methods | 4 |
| inventory | 120 | | |

Large profile row counts (for `docs/performance.md`): orders 50,000; order_items 125,532;
payments 50,695; customers 500; products 120; inventory 240; audit_log 117,503; price_history 28.

## HANDOFF

**Last done (2026-12-16):** added a seed integrity assertion that every cancelled order
has `cancelled_at` set (test count now 112).
Review pass: set `cancelled_at` on seeded cancelled orders,
marked `scripts/*.sh` executable in git, fixed the unset `PYTHON` variable in
`export_er_diagram.sh`, removed duplicate local-host guards and a no-op transaction,
made the data dictionary use `MYSQL_DATABASE` and correct time wording, and fixed
doc mismatches (INR not USD, assertion counts, index name, drift-check query).
Before that: completed all MUST and SHOULD items and two COULD items (CI file,
`--large` seed). Implemented schema 001–005, programmability 006, indexes 007, loyalty 008,
roles 009; seed generator; 6 views, 2 procedures, 3 triggers, 12 queries; 112-assertion test
suite; measured backfill of `docs/performance.md`; backup/restore + restore test; data
dictionary generator; ER diagram + SVG export via kroki.io; README and docs; `rules/` updated
to match `information_schema`.

**Exact next steps in priority order:**

1. On a machine with Docker: `cp .env.example .env`, set passwords, run
   `./scripts/up.sh && ./scripts/migrate.sh && ./scripts/seed.sh && ./scripts/test.sh`.
   Record the result in the table above and tick the Docker Compose line in `05-plan.md`.
2. Push to GitHub and confirm `.github/workflows/ci.yml` passes; fix any runner differences
   (for example the mysql client package name) and record the run URL here.
3. Optional COULD: add migration 010 for `low_stock_snapshots` + scheduled `EVENT`, with a
   down script and a test.
4. When the client's designs arrive, follow `01-project-brief.md` intake and
   `docs/adapting-to-client-designs.md`.

**Blockers:** none for the sample itself. Docker/WSL2 absent on the build machine; GitHub
push not done.

**Gotchas:**

- MySQL is a background process: after a reboot run
  `C:/mysql84/bin/mysqld --defaults-file=C:/mysql84/my.ini` (or use Docker).
- In an old Git Bash shell set `MYSQL_CLIENT=/c/mysql84/bin/mysql.exe` and
  `MYSQLDUMP=/c/mysql84/bin/mysqldump.exe`; a new shell gets them from the user PATH.
- `db/seed/build/` and `backups/` are generated and git-ignored.
- Never edit applied migrations; add the next number (`010`).
- `test.sh` needs `.env` passwords; it refuses to run on an empty database.
- On Windows, `mysql -N -B` output ends with `\r`; scripts strip it with `tr -d '\r'`.
- mermaid.ink returned 503 during the build; `export_er_diagram.sh` uses kroki.io.

**Commands to run first to verify the environment:**

```bash
export MYSQL_CLIENT=/c/mysql84/bin/mysql.exe MYSQLDUMP=/c/mysql84/bin/mysqldump.exe   # only if mysql is not on PATH
C:/mysql84/bin/mysqladmin.exe --protocol=TCP -h 127.0.0.1 -P 3306 -u root -p ping       # enter root password from .env
git status --short
./scripts/test.sh
```
