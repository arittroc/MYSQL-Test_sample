# 05 — Plan

Tick an item only with evidence in `06-status.md` (command + result).

## Phases

| Phase | Scope | State |
|---|---|---|
| 0 | Plan, `rules/`, `AGENTS.md`, `CLAUDE.md`, git init, commit | in progress |
| 1 | Schema SQL (001–005), `docker-compose.yml`, `.env.example`, CI file | not started |
| 2 | Seed generator + seed data | not started |
| 3 | Programmability (006: views, procedures, triggers), roles (009) | not started |
| 4 | Tests, indexes (007), loyalty migration (008), performance evidence | not started |
| 5 | Docs, README, data dictionary, ER export, backup/restore, polish | not started |

## MUST

- [ ] Schema: PK/FK, CHECK, UNIQUE, DECIMAL money, utf8mb4, generated column, timestamps, lookups, JSON, soft delete
- [ ] Docker Compose: MySQL 8.4, healthcheck, named volume, 127.0.0.1 binding
- [ ] `.env.example` placeholders, `.env` git-ignored
- [ ] Deterministic synthetic seed data (fixed seed)
- [ ] ER diagram (Mermaid + exported SVG/PNG)
- [ ] Data dictionary generated from `information_schema`
- [ ] 6 views
- [ ] 2 stored procedures (`sp_place_order`, `sp_cancel_order`)
- [ ] 3 triggers (price history, order status audit, block negative stock)
- [ ] 3 roles + least-privilege users; permission tests prove `report_ro` cannot write and `app_rw` cannot DROP
- [ ] SQL test suite runnable by `scripts/test.sh`
- [ ] README with reviewer tour, quickstart, limits, author
- [ ] Full `rules/` folder, kept accurate
- [ ] 10+ analytical queries with explanations
- [ ] AGENTS.md and CLAUDE.md

## SHOULD

- [ ] `docs/performance.md` with real EXPLAIN/EXPLAIN ANALYZE before/after indexes
- [ ] Migration 008 customer loyalty points + rollback script
- [ ] `docs/mysql-vs-postgresql-sqlite.md`
- [ ] `docs/adapting-to-client-designs.md`
- [ ] Backup (`mysqldump --single-transaction`) and restore scripts with restore test

## COULD

- [ ] GitHub Actions CI workflow
- [ ] EVENT for low-stock snapshots
- [ ] `--large` seed profile (~50k orders)

## Backlog

- Client designs not received yet; see `01-project-brief.md` intake process.
- Docker path cannot be executed on the build machine (no Docker/WSL2); verify on a Docker host and record evidence.

## Evidence rule

Every ticked box needs a matching row in `06-status.md` with the exact command and observed result.
