---
title: "Sprint plan — Northline Trading MySQL sample database"
status: final
created: "2026-12-16"
updated: "2026-12-16"
planning_role: "Sofia (bmad-agent-po), because BMad 7.2.1 has no Scrum Master persona"
timebox: "One working session per sprint (chosen by Arittro in Step 1 intake)"
---

# Sprint plan

Three timeboxed sprints. The actual start and end timestamps are taken from
`git log` at the end of each sprint and written into the sprint review and
`rules/06-status.md`. No calendar dates, velocity or person-hours are invented.

## Sprint 1 — Integrity gaps and baseline verification

**Goal:** close the two integrity gaps found by the gap analysis through new
migrations 010 and 011, prove them with negative tests, and keep the whole suite
green.

**Selected stories:** E04-S4, E02-S4, E05-S4, E05-S3, E09-S2, E09-S3, E01-S2.

**Exit criteria:**
- Migration 010 (order lifecycle integrity) and 011 (catalogue state integrity)
  apply up and roll back down on real MySQL 8.4.8; output recorded.
- `db/tests/test_06_story_integrity.sql` adds assertions for the new rules.
- `scripts/test.sh` expects 5 triggers in the restore test.
- Full suite passes with 0 failed; data dictionary regenerated; rules updated.

## Sprint 2 — Reporting, access, performance and baseline verification

**Goal:** verify every baseline MUST area (master data, inventory, orders,
triggers, security, reporting, indexes) against the new PRD and record evidence;
produce the TEA traceability artifact.

**Selected stories:** E01-S1, E01-S4, E02-S1, E02-S2, E02-S3, E03-S1, E03-S2,
E03-S3, E04-S1, E04-S2, E04-S3, E05-S1, E05-S2, E06-S1, E06-S2, E06-S3, E07-S1,
E07-S2, E07-S3, E07-S4, E08-S1, E08-S2, E08-S3.

**Exit criteria:**
- Drift query output matches `rules/03-architecture.md`.
- Permission checks, queries, views, migration 008 rollback and performance
  evidence are re-checked or referenced with commands.
- TEA trace artifact exists under `_bmad-output/test-artifacts/trace/`.
- Full suite passes; `rules/` updated.

## Sprint 3 — Quality, handover and client report

**Goal:** finish the handover package: traceability matrix verified against the
database, evidence log, diagrams and the client-facing report and slide outline.

**Selected stories:** E09-S1, E09-S4, E09-S5.

**Exit criteria:**
- `docs/client-report/` has `report.md`, `slides-outline.md` (30 slides +
  appendix, required fields), `evidence.md`, `traceability-matrix.md` and
  `assets/` diagrams.
- Traceability matrix verified against `information_schema`.
- Data dictionary regenerated, README and `rules/` updated with the real numbers.
- Full suite passes; final chat verification report delivered.
