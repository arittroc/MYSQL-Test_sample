# Implementation readiness gate

Date: 2026-12-16
Inputs: `product-brief.md`, `prd.md`, `architecture.md`, `test-strategy.md`,
`epics-and-stories.md`, `assumptions-log.md`, `rules/09-bmad-process.md`.

## Gate checklist

| Check | Verdict | Evidence |
|---|---|---|
| Brief, PRD, architecture and test strategy exist and are consistent | PASS | 9 epics, 34 stories; FR/NFR IDs match across PRD, architecture, stories and matrix plan |
| Legacy baseline vs PRD gap analysis done | PASS | `architecture.md` gap table: new gaps FR-07 (migrations 010, 011), FR-16 (report); FR-15 deferred |
| Every MUST FR/NFR has at least one story | PASS | Stories E01–E09 cover FR-01–FR-14, FR-16, NFR-01–NFR-08; FR-15 is Could and deferred |
| Every story has user story, traceability, Given/When/Then criteria, DB tasks, test cases, size, dependencies, DoD | PASS | `epics-and-stories.md` |
| Architecture decisions recorded | PASS | AD-1 to AD-15 in `architecture.md` |
| Test risks and quality gate recorded | PASS | `test-strategy.md` R-001–R-015, P0–P3 |
| Assumptions about the Client logged | PASS | `assumptions-log.md` A-01–A-14 |
| Sprint plan and sprint status file exist | PASS | `implementation-artifacts/sprint-plan.md`, `sprint-status.yaml` |
| Environment can run the tests | PASS | local MySQL 8.4.8 responds; `./scripts/test.sh` baseline passes (112/112 before Sprint 1) |
| Known process gaps recorded | PASS | no Scrum Master / create-story / dev-story workflow in BMad 7.2.1; closest real workflows used and listed in `rules/09-bmad-process.md` |

## Concerns found and how each was fixed

| ID | Concern | Fix | Result |
|---|---|---|---|
| C-01 | BMad v7 PRD template forbids `FR`/`REQ` IDs; the mission requires numbered FR/NFR in the PRD. | Kept numbered FR/NFR in `prd.md` as the mission requires and recorded the deviation here and in `rules/09-bmad-process.md`. | Closed (documented deviation). |
| C-02 | BMad 7.2.1 has no Scrum Master persona, no `create-story`, no `dev-story` and no `sprint-planning` skill. | Used closest real skills: Sofia PO story template for story creation, `bmad-build` for development, `bmad-code-review` for review, `bmad-retrospective` for retros, PO for sprint plan. Recorded in `rules/09-bmad-process.md`. | Closed. |
| C-03 | Legacy baseline predates BMad planning and already implements most schema objects. | Treated 001–009 as legacy baseline; added gap analysis; new work only through new migrations 010/011; stories marked baseline or new. | Closed. |
| C-04 | Schema allows cancelled orders without `cancelled_at` (seed bug fixed before, rule not enforced) and `required_date` before `order_date`; discontinued active products allowed. | New stories E04-S4 (migration 010 + triggers + CHECK) and E02-S4 (migration 011 + CHECK), with new tests in `test_06_story_integrity.sql`. | Closed (planned in Sprint 1; implemented and verified in Sprint 1). |
| C-05 | `scripts/test.sh` hard-codes 3 triggers in the backup test; migration 010 adds 2 triggers. | E09-S2 includes updating the expected trigger count to 5 and the docs/data dictionary. | Closed (Sprint 1). |
| C-06 | Docker Compose and GitHub Actions cannot run on the build machine (no Docker/WSL2, no push). | Kept local MySQL 8.4.8 as verification path; Docker/CI files stay delivered but marked "not executed". Not a blocker to start implementation because the scripts and SQL are verified on real MySQL 8.4.8. | Accepted limitation, tracked in `rules/06-status.md` and report. |
| C-07 | Client designs are not available. | All Client needs logged as assumptions A-01–A-14 with risk and validation; adaptation process documented. | Accepted limitation, tracked. |
| C-08 | Down scripts for 010/011 are not yet covered by `test.sh`. | Sprint 1 includes explicit down/up runs for 010 and 011 with output recorded in evidence; 008 down/up stays in `test.sh`. | Closed (Sprint 1). |

## Gate decision

**PASS** — implementation can start with Sprint 1. Residual environment and Client
assumption risks (C-06, C-07) are accepted, visible and not hidden.
