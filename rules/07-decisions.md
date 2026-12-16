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

- **Date:** 2026-12-16 (planned)
- **Decision:** ADD COLUMN nullable -> UPDATE backfill -> MODIFY NOT NULL DEFAULT 0 + CHECK.
- **Reason:** A single ALTER with backfill would lock and fail on existing rows; three steps are safe on a live table and reversible.
- **Alternatives:** Single ALTER (not safe on populated tables with a CHECK).
- **Consequences:** Down script drops the CHECK then the column; points are lost on rollback.
