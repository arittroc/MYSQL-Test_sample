# 05 — Plan

Tick an item only with evidence in `06-status.md` (command + result).
Last updated: 2026-12-16.

## Phases

| Phase | Scope | State |
|---|---|---|
| 0 | Plan, `rules/`, `AGENTS.md`, `CLAUDE.md`, git init, commit | done |
| 1 | Schema SQL (001–005), `docker-compose.yml`, `.env.example`, CI file | done (Docker/CI files not run, see below) |
| 2 | Seed generator + seed data | done |
| 3 | Programmability (006: views, procedures, triggers), roles (009) | done |
| 4 | Tests, indexes (007), loyalty migration (008), performance evidence | done |
| 5 | Docs, README, data dictionary, ER export, backup/restore, polish | done |

## MUST

- [x] Schema: PK/FK, CHECK, UNIQUE, DECIMAL money, utf8mb4, generated column, timestamps, lookups, JSON, soft delete — evidence: `06-status.md` rows "Schema migrations 001–005", tests `schema: 19 application tables exist`, `schema: order_items.line_total is a STORED generated column`, `schema: tables use utf8mb4 and InnoDB`
- [x] Docker Compose file: MySQL 8.4, healthcheck, named volume, 127.0.0.1 binding — file present; **not executed on build machine (no Docker)**; see `06-status.md` "Docker Compose"
- [x] `.env.example` placeholders, `.env` git-ignored — evidence: `.gitignore` has `.env`; `git status --short` does not list `.env`
- [x] Deterministic synthetic seed data (fixed seed) — evidence: `06-status.md` "Seed generator"; identical SHA-256 for two generator runs
- [x] ER diagram (Mermaid + exported SVG) — evidence: `docs/er-diagram.md`, `docs/er-diagram.svg` (376 KB, exported via kroki.io)
- [x] Data dictionary generated from `information_schema` — evidence: `./scripts/generate_data_dictionary.sh` wrote `docs/data-dictionary.md` (20 tables incl. tracker, 6 views, 2 routines, 3 triggers)
- [x] 6 views — evidence: `views: exactly 6 reporting views exist in bmad_trading` (PASS)
- [x] 2 stored procedures (`sp_place_order`, `sp_cancel_order`) — evidence: `db/tests/test_04_procedures.sql` assertions + `procedures` drift check
- [x] 3 triggers (price history, order status audit, block negative stock) — evidence: `db/tests/test_03_triggers.sql` assertions (PASS)
- [x] 3 roles + least-privilege users; permission tests prove `report_ro` cannot write and `app_rw` cannot DROP — evidence: 27 permission assertions in `scripts/test.sh` (all PASS)
- [x] SQL test suite runnable by `scripts/test.sh` — evidence: `Tests: 111  passed: 111  failed: 0`, `TEST SUITE PASSED`
- [x] README with reviewer tour, quickstart, limits, author — evidence: `README.md`
- [x] Full `rules/` folder, kept accurate — evidence: drift check in `06-status.md`
- [x] 10+ analytical queries with explanations — evidence: 12 files `db/queries/q01`–`q12`, 12 query assertions PASS
- [x] AGENTS.md and CLAUDE.md — files in repo root

## SHOULD

- [x] `docs/performance.md` with real EXPLAIN/EXPLAIN ANALYZE before/after indexes — evidence: 3 queries measured on large seed before and after migration 007; raw output in `docs/performance.md`
- [x] Migration 008 customer loyalty points + rollback script — evidence: test `migration 008 down removes customers.loyalty_points` (PASS), `migration 008 up backfills loyalty_points (same total as before)` (PASS)
- [x] `docs/mysql-vs-postgresql-sqlite.md` — verified MySQL behaviours marked; other engines marked not run
- [x] `docs/adapting-to-client-designs.md` — process, gap-analysis template, sign-off checkpoints
- [x] Backup (`mysqldump --single-transaction`) and restore scripts with restore test — evidence: 5 backup/restore assertions in `scripts/test.sh` (PASS)

## COULD

- [ ] GitHub Actions CI workflow runs green on GitHub — workflow file `.github/workflows/ci.yml` is written (with client install, service container, migrate + seed + test) but **not executed** (no push from build machine). Not ticked.
- [ ] EVENT for low-stock snapshots — **not started** (backlog; `event_scheduler=ON` is set in Docker Compose and local `my.ini` so it can be added later).
- [x] `--large` seed profile (~50k orders) — evidence: `./scripts/seed.sh --large` loaded 50,000 orders and 125,532 order items in ~20 s; used for `docs/performance.md`.

## Backlog

1. Run `./scripts/up.sh` on a machine with Docker and record the result in `06-status.md`.
2. Push to GitHub and confirm the CI workflow passes; fix any runner differences.
3. Optional: add `EVENT ev_low_stock_snapshot` + `low_stock_snapshots` table as migration 010 (COULD).
4. Client designs not received yet; follow the intake process in `01-project-brief.md` when they arrive.

## Evidence rule

Every ticked box has a matching row in `06-status.md` with the exact command and observed result.
