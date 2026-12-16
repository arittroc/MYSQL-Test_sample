---
title: "Northline Trading MySQL sample database — test strategy and risk assessment"
workflow: bmad-tea-test-design (adapted)
status: final
created: "2026-12-16"
updated: "2026-12-16"
author: "Murat (BMad Test Architect persona), run by AI agent under Arittro Chowdhury's direction"
sources:
  - "_bmad-output/planning-artifacts/prd.md"
  - "_bmad-output/planning-artifacts/architecture.md"
  - "_bmad-output/planning-artifacts/epics-and-stories.md"
---

# Test strategy and risk assessment

**Scope:** system-level test design for the MySQL 8.4 sample database.
**Adaptation:** TEA's template targets application test stacks (Playwright, Pact, API).
This project has no UI or application code. Tests are SQL assertions run by
`scripts/test.sh` plus shell checks for permissions, backup/restore and migration
rollback. Effort hours from the TEA template are omitted because no time estimates
are given or invented. Priority uses TEA's P0–P3 scale.

## Risk assessment

Scores are design judgements (probability × impact, each 1–3), not measurements.

| Risk ID | Category | Description | P | I | Score | Priority | Mitigation | Evidence / test |
|---|---|---|---|---|---|---|---|---|
| R-001 | DATA | Order placed partly when stock is short (partial write) | 2 | 3 | 6 | P0 | Transaction + `SELECT ... FOR UPDATE` + rollback handler | `test_04_procedures.sql` 45001 rollback assertions |
| R-002 | DATA | Cancel restores stock to the wrong warehouse or twice | 2 | 3 | 6 | P0 | Store `orders.warehouse_id`; lock order; allow pending/confirmed only | `test_04`: restore stock, 45006 second cancel |
| R-003 | SEC | Report account reads base tables or writes; app account runs DDL | 2 | 3 | 6 | P0 | Three roles, view-only grants, `SQL SECURITY DEFINER` views | 23 permission assertions in `test.sh` |
| R-004 | DATA | Cancelled order has no `cancelled_at`; discontinued product stays active | 3 | 2 | 6 | P0 | New triggers 45011 and CHECK constraint (migrations 010, 011) | `test_06_story_integrity.sql` |
| R-005 | DATA | Money rounding or header/line drift | 1 | 3 | 3 | P1 | DECIMAL, generated `line_total`, no header totals | `test_01`: generated column; `test_05`: totals math |
| R-006 | DATA | Duplicate codes, SKUs, order numbers or payment references | 2 | 2 | 4 | P1 | UNIQUE constraints | `test_01`: duplicate SKU; `test_02`: unique order numbers/references |
| R-007 | OPS | Backup cannot be restored or loses objects | 2 | 2 | 4 | P1 | Restore test inside `test.sh` into scratch schema | `test.sh`: 6 backup/restore assertions |
| R-008 | PERF | Index changes do not change access path, or add unused indexes | 2 | 2 | 4 | P1 | Real `EXPLAIN ANALYZE` before/after on large seed | `docs/performance.md`; migration 007 |
| R-009 | DATA | Negative stock written directly (bypassing procedures) | 1 | 3 | 3 | P1 | CHECK + BEFORE UPDATE trigger 45010 | `test_03`: error 45010 |
| R-010 | DATA | Audit or price history missing when data changes | 2 | 2 | 4 | P1 | AFTER UPDATE triggers | `test_03`: history and audit rows |
| R-011 | DATA | Seed changes between runs or contains cancelled orders without a date | 2 | 2 | 4 | P1 | Fixed seed, `.example` emails, cancelled_at assertion | `test_02`; SHA-256 check in `06-status.md` |
| R-012 | OPS | Extension does not run on the Client's machine | 2 | 2 | 4 | P2 | Docker Compose + CI files; local MySQL fallback; quickstart | Docker/CI are **not run** on the build machine (accepted gap) |
| R-013 | BUS | Client needs differ from assumptions | 2 | 2 | 4 | P2 | Assumptions log; gap analysis and new migrations when designs arrive | `assumptions-log.md` |
| R-014 | DATA | Migration down script fails or loses data silently | 1 | 2 | 2 | P2 | Down script per migration; test 008 down/up and 010/011 down/up | `test.sh` 008; evidence log 010/011 |
| R-015 | DATA | Index/constraint drift between docs and live database | 2 | 1 | 2 | P3 | Drift query, generated data dictionary, traceability check | `rules/06-status.md` drift query |

## NFR planning and evidence

| NFR | Threshold / rule | Risk | Planned validation | Evidence expected |
|---|---|---|---|---|
| NFR-01 Integrity | Every constraint has a negative test; suite passes 100% | R-001, R-004, R-005, R-006, R-009, R-010 | SQL assertions with expected MySQL error numbers | `test.sh` output, `rules/06-status.md` |
| NFR-02 Security | No write or base-table read for `report_ro`; no DDL for `app_rw` | R-003 | Shell assertions as each app user | `test.sh` permission block |
| NFR-03 Performance | For three queries: sort removed, scan rows reduced, table lookup removed | R-008 | `EXPLAIN ANALYZE` on 50k-order seed before/after 007 | `docs/performance.md` |
| NFR-04 Maintainability | Docs match `information_schema` | R-015 | Drift query + regenerated dictionary | `rules/06-status.md`, `docs/data-dictionary.md` |
| NFR-05 Portability | Unverified engine claims are marked | – | Document review | `docs/mysql-vs-postgresql-sqlite.md` |
| NFR-06 Backup/recovery | Restore row counts and objects match source | R-007 | Backup then restore into scratch schema | `test.sh` backup block |
| NFR-07 Determinism/honesty | Identical seed hash; every report number has a source | R-011, R-013 | Two generator runs; evidence log review | `evidence.md` |
| NFR-08 Handover | New agent can run and verify | R-012 | Read `rules/06-status.md` HANDOFF and run commands | HANDOFF section |

**Unknown thresholds:** no production load or latency targets exist. Performance
evidence is local single-machine measurement only.

## Test coverage plan

All existing tests live in `db/tests/test_01`–`test_06` and `scripts/test.sh`.
Test case IDs are the assertion names in the suite output.

### P0 (critical)

| Requirement | Level | Risk link | Test location | Notes |
|---|---|---|---|---|
| FR-03, NFR-01 | Integration (SQL procedure) | R-001 | `test_04_procedures.sql` | Happy path, stock decrement, 45001 rollback, 45002/45003 errors |
| FR-04, NFR-01 | Integration (SQL procedure) | R-002 | `test_04_procedures.sql` | Stock restore, cancelled status, audit row, 45005/45006 |
| FR-10, NFR-02 | Integration (accounts/grants) | R-003 | `scripts/test.sh` | 23 permission assertions for 3 users |
| FR-07, NFR-01 | Integration (constraints/triggers) | R-004 | `test_06_story_integrity.sql` | Error 45011 both directions; 3819 for dates and discontinued state |
| FR-02, FR-06, NFR-01 | Integration (SQL triggers) | R-009, R-010 | `test_03_triggers.sql` | 45010, price history, audit log |
| FR-12, NFR-06 | Integration (backup/restore) | R-007 | `scripts/test.sh` | Dump, restore, row counts, views, procedures, triggers |

### P1 (high)

| Requirement | Level | Risk link | Test location | Notes |
|---|---|---|---|---|
| FR-01, NFR-01 | Integration (schema) | R-005, R-006 | `test_01_constraints.sql` | CHECK 3819, UNIQUE 1062, FK 1452, generated column |
| FR-05, FR-11 | Integration (seed) | R-005, R-006, R-011 | `test_02_seed_integrity.sql` | Status lookups, orphans, JSON, loyalty, cancelled_at, counter |
| FR-08 | Integration (views) | R-005 | `test_05_views.sql` | Existence, definer security, math consistency |
| FR-09 | Integration (queries) | – | `scripts/test.sh` | All 12 query files run with exit 0 |
| FR-13 | Integration (migration) | R-014 | `scripts/test.sh` | 008 down removes column; up backfills same total |
| FR-14 | Integration (docs) | R-015 | drift query, dictionary generation | Matches `information_schema` |

### P2 (medium)

| Requirement | Level | Risk link | Test location | Notes |
|---|---|---|---|---|
| NFR-03 | Integration (query plans) | R-008 | `docs/performance.md` | Manual before/after EXPLAIN ANALYZE on large seed |
| FR-13 | Deployment | R-012 | Docker/CI files | Written, not executed on build machine |
| NFR-07 | Process | R-011 | seed SHA-256 check | Two runs with same seed |

### P3 (low)

| Requirement | Level | Risk link | Test location | Notes |
|---|---|---|---|---|
| FR-15 | Event | – | Not started | Deferred COULD item |
| NFR-08 | Documentation | – | Read-through | HANDOFF commands verified earlier |

## Entry and exit criteria

Entry: MySQL 8.4 reachable locally; `.env` present with passwords; migrations
applied; seed loaded (test runner refuses an empty database).

Exit (quality gate):
- All assertions pass and the suite exits 0.
- Permission denials pass for all three accounts.
- Backup/restore comparison passes.
- Migration 008 down/up passes; new migrations 010/011 down/up tested and recorded.
- No open P0 gap; Docker/CI gap is documented, not hidden.
- Data dictionary regenerated; traceability matrix verified against the database.

## Execution strategy

- **Every change / commit:** run `./scripts/test.sh` (SQL assertions, queries,
  migration rollback, permissions, backup/restore).
- **Before / after index work:** run the three queries with `EXPLAIN ANALYZE` on the
  large seed and record the output.
- **At handover:** run the drift query and regenerate the dictionary.
- No nightly or weekly suites exist for a local sample database.
