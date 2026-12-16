# 07 — Decisions (ADR log)

Format: date, decision, reason, alternatives considered, consequences.

## ADR-001 — MySQL 8.4 LTS via Docker Compose; local MySQL 8.4.8 for verification on the build machine

- **Date:** 2026-12-16
- **Decision:** Ship `docker-compose.yml` with `mysql:8.4` bound to `127.0.0.1`. On the build machine, verify with the official MySQL 8.4.8 Windows archive at `C:\mysql84` because Docker and WSL2 are absent and UAC elevation was blocked.
- **Reason:** 8.4 is the LTS line and has enforced CHECK constraints, roles, CTEs, window functions. The local archive gives real MySQL 8.4 evidence instead of untested SQL.
- **Alternatives:** MySQL 8.0 (older), MariaDB (different product), mock/SQLite (would not test MySQL behaviour).
- **Consequences:** Docker path is unverified on this machine and is marked so in `06-status.md`. The local MySQL process is not a Windows service and must be restarted manually after reboot.

## ADR-002 — Seed generator in Python 3 + Faker with a fixed seed

- **Date:** 2026-12-16
- **Decision:** `db/seed/generate_seed.py` generates plain SQL using `random.seed()` and `Faker.seed()`.
- **Reason:** Deterministic, readable, easy to keep foreign keys valid across 20 tables and multiple size profiles. One extra dev dependency (Faker) only.
- **Alternatives:** Pure SQL seed (long, repetitive, hard to vary), static CSV dumps (less flexible), Node script (no benefit).
- **Consequences:** Python 3 + Faker required to regenerate seed SQL.

## ADR-003 — Lookup tables instead of ENUM for statuses

- **Date:** 2026-12-16
- **Decision:** `order_statuses`, `payment_statuses`, `payment_methods` are tables referenced by FK.
- **Reason:** Values can be added with INSERT; FKs guarantee valid codes; portable and self-documenting.
- **Alternatives:** ENUM (needs ALTER TABLE to add a value, MySQL-specific), VARCHAR + application validation (no DB enforcement).
- **Consequences:** Reports join one more small table; those joins are cheap with lookup PKs.

## ADR-004 — Surrogate primary keys plus separate UNIQUE natural keys

- **Date:** 2026-12-16
- **Decision:** Every table uses `id BIGINT UNSIGNED AUTO_INCREMENT`; business codes (`customer_code`, `sku`, `order_number`, ...) are separate UNIQUE columns.
- **Reason:** Stable, narrow FK targets; business codes can change without touching children; codes stay readable in exports.
- **Alternatives:** Natural keys as PK (wide FKs, painful when a code changes).
- **Consequences:** One extra unique index per natural key.

## ADR-005 — Orders do not store totals; `order_items.line_total` is a generated column

- **Date:** 2026-12-16
- **Decision:** Order totals are always aggregated from `order_items`; each line total is `GENERATED ALWAYS AS (ROUND(quantity * unit_price * (1 - discount_percent / 100), 2)) STORED`.
- **Reason:** Avoids header totals disagreeing with lines; the formula lives in one place.
- **Alternatives:** Stored header `total_amount` maintained by triggers (faster reads, more moving parts and drift risk).
- **Consequences:** Reporting views and queries aggregate items; acceptable at this data size.

## ADR-006 — Soft delete only where history needs it

- **Date:** 2026-12-16
- **Decision:** Only `products` has soft-delete semantics (`discontinued_at`). Other tables use hard rows guarded by FK actions (RESTRICT/CASCADE/SET NULL).
- **Reason:** Historical order lines point to products; a product that is no longer sold must stay resolvable. Customers and employees are deactivated with `is_active` (not deleted) and orders block deletion by FK RESTRICT.
- **Alternatives:** Soft delete everywhere (every query needs a filter, unique keys get awkward).
- **Consequences:** Product lists must filter `discontinued_at IS NULL` when showing the active catalogue.

## ADR-007 — One JSON column: `products.attributes`

- **Date:** 2026-12-16
- **Decision:** Per-product variable facts (colour, wattage, pack size, ...) go in `products.attributes JSON`.
- **Reason:** These facts differ per category and are shown, not filtered in hot paths. A JSON column avoids an EAV table.
- **Alternatives:** EAV attribute tables (more joins, complex constraints), many nullable columns (sparse and ugly).
- **Consequences:** Values are not strongly typed or constrained by the database; a future reporting need that filters on an attribute should get a promoted column with an index.

## ADR-008 — `DATETIME` timestamps, UTC by convention

- **Date:** 2026-12-16
- **Decision:** Use `DATETIME DEFAULT CURRENT_TIMESTAMP` (and `ON UPDATE` where mutable) instead of `TIMESTAMP`.
- **Reason:** No 2038 limit, no implicit session-time-zone conversion.
- **Alternatives:** `TIMESTAMP` (automatic UTC conversion, smaller, but range-limited).
- **Consequences:** The application and seed keep values in UTC; display localisation is a reporting concern.

## ADR-009 — Migration 008 adds `loyalty_points` in three safe steps

- **Date:** 2026-12-16
- **Decision:** ADD COLUMN nullable -> UPDATE backfill -> MODIFY NOT NULL DEFAULT 0 + CHECK. Then `CREATE OR REPLACE VIEW v_customer_lifetime_value` to expose `loyalty_points`.
- **Reason:** A single ALTER with backfill would lock and fail on existing rows; three steps are safe on a live table and reversible. The view is refreshed in 008 because 006 runs before the column exists.
- **Alternatives:** Single ALTER (not safe on populated tables with a CHECK); putting `loyalty_points` in the 006 view (fails on fresh install because the column does not exist yet — first attempt failed with error 1054).
- **Consequences:** The 008 down script first restores the 006 view definition, then drops the CHECK and the column; point values are lost on rollback. Tested: down removes the column, up backfills identical totals.

## ADR-010 — `orders.warehouse_id` stored on the order header

- **Date:** 2026-12-16
- **Decision:** Add `warehouse_id BIGINT UNSIGNED NOT NULL` with FK to `warehouses` (RESTRICT) and index. `sp_place_order` records it; `sp_cancel_order` reads it to restore stock to the same warehouse.
- **Reason:** Cancellation found no warehouse to restore stock to without it. One warehouse per order matches the simple fulfilment model of the sample.
- **Alternatives:** Derive the warehouse from inventory movements (no movement table exists); allow multiple warehouses per order (extra allocation logic, out of scope).
- **Consequences:** Migration 004 was corrected before release and the local database was rebuilt via `scripts/reset.sh --yes`; split shipments would need a new design.

## ADR-011 — Test helper procedures live in `bmad_trading` during a test run

- **Date:** 2026-12-16
- **Decision:** `scripts/test.sh` creates `test_assert_true` and `test_expect_error` in `bmad_trading`, stores results in `bmad_test.results`, and drops the helpers before the backup test and at exit.
- **Reason:** Prepared statements inside a procedure resolve unqualified table names against the procedure's own database (first attempt with helpers in `bmad_test` failed with error 1146). Creating them in `bmad_trading` lets test SQL keep normal unqualified names.
- **Alternatives:** Qualify every table name in every test SQL string (noisy); put helpers in `bmad_test` and prefix all names (same noise).
- **Consequences:** A crash mid-run can leave the two helper procedures behind; the drift check and restore test then see 4 procedures. Re-running `test.sh` drops and recreates them; after a clean run only the 2 real procedures remain.

## ADR-012 — Backup with `mysqldump --single-transaction`; restore drops and recreates the target

- **Date:** 2026-12-16
- **Decision:** `backup.sh` uses `--single-transaction --routines --triggers --events --set-gtid-purged=OFF`. `restore.sh` requires `--target` (default app DB), validates the name, drops and recreates the target, loads the dump, and refreshes users when restoring over the app DB.
- **Reason:** Consistent InnoDB snapshot without blocking writers; full restore is predictable and testable.
- **Alternatives:** `mysqlpump`/`mydumper` (not bundled), incremental backups (out of scope).
- **Consequences:** Restoring over the app DB is destructive and asks for confirmation unless `--yes`. Dump files are git-ignored. Tested into `bmad_restore_test` with equal row counts, views, procedures and triggers.

## ADR-013 — ER diagram exported with kroki.io

- **Date:** 2026-12-16
- **Decision:** `scripts/export_er_diagram.sh` deflates and base64-encodes the Mermaid block from `docs/er-diagram.md` and fetches an SVG from kroki.io.
- **Reason:** mermaid.ink returned HTTP 503 during the build; kroki.io returned a valid SVG from the same Mermaid source, and it needs no local Chromium install.
- **Alternatives:** `@mermaid-js/mermaid-cli` (large Puppeteer download), mermaid.ink (unavailable at the time).
- **Consequences:** Regenerating the SVG needs network access; the Markdown/Mermaid source stays the source of truth.

## ADR-014 — Local MySQL 8.4.8 user process instead of Docker on the build machine

- **Date:** 2026-12-16
- **Decision:** Install the official MySQL 8.4.8 Windows archive at `C:/mysql84` with `my.ini` (127.0.0.1, port 3306, utf8mb4, mysqlx off, event_scheduler on). UAC elevation for the Windows service was blocked, so it runs as a user background process and `C:/mysql84/bin` is on the user PATH. `.env` at repo root holds generated local credentials (git-ignored).
- **Reason:** Real MySQL 8.4 verification was a hard requirement and Docker/WSL2 were unavailable.
- **Alternatives:** Docker Desktop (not installed, needs WSL2/reboot), no verification (breaks rule 1), MariaDB (different product).
- **Consequences:** Verified SQL and scripts against real MySQL 8.4.8; Docker Compose path remains unverified on this machine. MySQL must be started manually after a reboot.

## ADR-015 — Test the restore path inside the normal suite

- **Date:** 2026-12-16
- **Decision:** `scripts/test.sh` runs `backup.sh`, restores into scratch schema `bmad_restore_test`, compares row counts per base table plus view/procedure/trigger counts, then drops the scratch schema.
- **Reason:** A backup script that is never restored from is not proven. Running it in the suite keeps it honest on every run.
- **Alternatives:** Separate manual restore check (easy to skip).
- **Consequences:** Test time grows by a few seconds; a `backups/` dump file is created on each run (git-ignored).
