---
title: "Northline Trading MySQL sample database — product brief"
template: brief
status: final
created: "2026-12-16"
updated: "2026-12-16"
sources:
  - "Client brief given to Arittro Chowdhury: MySQL database sample for a business of 50–200 employees"
  - "rules/01-project-brief.md (legacy baseline brief)"
  - "Legacy baseline schema: db/migrations/001–009"
---

# Northline Trading MySQL sample database — product brief

## Executive summary

This is a portfolio sample of a MySQL 8.4 database for a fictional trading company,
"Northline Trading". The sample shows schema design, integrity rules, stored
procedures, triggers, reporting views, least-privilege access, deterministic
synthetic data, automated tests, measured index tuning, backup and restore, and
handover documentation.

The sample exists so a prospective freelance Client can judge Arittro Chowdhury's
MySQL work. It is not client work, not production software, and has no production
traffic or load figures. The Client has not sent designs yet. Every statement about
the Client's needs is an assumption in `assumptions-log.md`.

The work was planned with the BMad Method (version 7.2.1) and the Test Architect
module (4.10.3). BMad personas are AI role prompts run by one AI coding agent under
Arittro Chowdhury's direction. Arittro is Product Owner and lead developer.

## Problem

Arittro's public database experience is mainly PostgreSQL and SQLite. His MySQL
project experience is limited. A prospective Client asked to see a MySQL sample
before hiring for a MySQL database project. Without a real, runnable sample, the
Client cannot see how Arittro designs schemas, enforces rules in the database, tests
changes and measures performance on MySQL.

The legacy baseline (`db/migrations/001`–`009`) already contains a working schema and
tests. It was built quickly before this BMad planning. It has planning documents, but
it was not derived from a product brief, PRD, architecture or story backlog. That
makes the "why" behind some choices hard to audit.

## Solution

Keep the working baseline and run a full BMad planning cycle around it:

1. Write a product brief, PRD, data-focused architecture, test strategy, epics and
   stories, readiness gate and sprint plan.
2. Compare the new requirements with the legacy baseline in a gap analysis.
3. Change the schema only through new numbered migrations that cite the story and
   requirement IDs.
4. Re-run the real test suite, regenerate the data dictionary, verify the
   traceability matrix against `information_schema`.
5. Produce a client-facing report, a slide outline, an evidence log and diagrams.

## What makes it different

- The schema is derived from planning artifacts and traced back to numbered
  requirements and tests, not designed ad hoc.
- Every number in the client report comes from a command that was run, from
  `git log`, or from `information_schema`.
- The work is honest about gaps: Docker Compose and GitHub Actions CI could not run
  on the build machine, MySQL experience is limited, and the Client's designs are
  not available yet.

Alternatives considered: a new schema built from scratch after planning (rejected:
it would discard applied migrations and working evidence), or only writing more
docs around the baseline (rejected: no traceable link between requirements, stories
and schema objects).

## Who it serves

Primary reader: **the Client**, a prospective freelance buyer who wants to review a
MySQL sample before hiring. The Client already has database designs that have not
been shared yet.

Secondary readers: Arittro as Product Owner and lead developer, and any AI agent or
developer who continues the work from `rules/`.

Fictional personas used for requirements (assumptions, not real people):

| Persona | Role | Main interest | Status |
|---|---|---|---|
| Priya S. | Sales coordinator (fictional, assumed) | Place and cancel orders quickly | Assumption A-04 |
| Rohan M. | Warehouse supervisor (fictional, assumed) | Correct stock and low-stock list | Assumption A-03 |
| Meera K. | Finance / management reviewer (fictional, assumed) | Revenue, receivables and margin reports | Assumption A-12 |

## Success criteria

| ID | Success measure | How it is checked |
|---|---|---|
| SC-1 | All MUST items in the PRD are implemented and traced to schema objects and tests | Traceability matrix verified against `information_schema` |
| SC-2 | Full SQL test suite passes against real MySQL 8.4 | `./scripts/test.sh` exits 0; count recorded in `rules/06-status.md` |
| SC-3 | Every new migration has an up and a down path that was run | Command output in `sprint-*.md` and `docs/client-report/evidence.md` |
| SC-4 | Every number in the client report has a source command | `docs/client-report/evidence.md` |
| SC-5 | Report is honest about limits and the real BMad process | Read `docs/client-report/report.md` |

These are pass/fail sample measures. No business metrics, revenue targets or
production load targets are invented.

## Scope

In scope:

- Planning artifacts (brief, PRD, architecture, test strategy, epics/stories,
  readiness gate, sprint plan, sprint reviews and retrospectives).
- Gap analysis between the new PRD/architecture and the legacy baseline.
- New migrations derived from stories, with tests.
- Existing database areas verified through stories: master data, inventory,
  order-to-cash, integrity, security, reporting, performance evidence, quality and
  documentation.
- Client-facing report, slide outline, evidence log, traceability matrix and
  diagrams.

Out of scope:

- Application code, ORMs, web UI or APIs.
- Production hosting, replication, high availability, capacity planning.
- Real customer data, real PII, real credentials.
- Benchmarking other database engines.
- Client designs that have not been received (handled later through the intake
  process).
- A low-stock `EVENT` snapshot (COULD item, deferred).

## Vision

When the Client sends her designs, the same traceable process (intake, gap analysis,
new numbered migrations, tests, sign-off checkpoints) can adapt this sample to her
real requirements without losing her intent or breaking existing data.
