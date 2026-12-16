---
title: "Northline Trading MySQL sample database — PRD"
template: prd
status: final
created: "2026-12-16"
updated: "2026-12-16"
sources:
  - "_bmad-output/planning-artifacts/product-brief.md"
  - "_bmad-output/planning-artifacts/assumptions-log.md"
  - "rules/01-project-brief.md"
---

# Northline Trading MySQL sample database — PRD

> **Note on format.** BMad Method 7.2.1 normally puts numbered requirements in epic
> tickets and forbids `FR`/`REQ` IDs in the PRD. This project's mission requires
> numbered `FR-xx` and `NFR-xx` in the PRD, so they are included here. This
> deviation is recorded in `implementation-readiness.md`.

## Table of Contents

1. Problem and users
2. OKRs and success measures
3. Functional requirements
4. Non-functional requirements
5. Scope and non-goals
6. Invariants
7. Shared nouns and seams
8. Journeys
9. Capabilities matrix
10. Epic map
11. Reporting needs
12. Acceptance criteria
13. Deferred decisions and risks

## Problem and users

A prospective freelance Client wants to see Arittro Chowdhury's MySQL work before
hiring for a MySQL database project. Arittro's stronger areas are PostgreSQL and
SQLite; his MySQL project experience is limited. The Client has existing database
designs but has not shared them.

This PRD defines a fictional trading company ("Northline Trading", about 100
employees, two warehouses, INR) as a sample database. The Client is never named.
Every statement about her needs is an assumption in `assumptions-log.md`.

Users of the database (fictional personas, all assumptions):

- **Sales coordinator**: places orders, cancels orders, checks stock availability.
- **Warehouse supervisor**: keeps stock accurate and reviews low-stock items.
- **Finance reviewer**: reads revenue, receivables, margin and supplier reports.
- **Business owner / Client**: reads summary reports and judges whether the design
  fits a real trading business.

Non-users: no external shoppers, no mobile app, no public web interface.

## OKRs and success measures

These are quality outcomes for the sample, not business revenue targets.

| ID | Measure | Baseline | Passable | Good | Excellent | How measured | Epics |
|---|---|---|---|---|---|---|---|
| OKR-1 | Database integrity rules enforced and tested | Baseline 112 assertions pass (legacy) | All existing assertions still pass | New story assertions pass too; 100% suite pass | Every MUST rule has a negative test | `./scripts/test.sh`; results table | E2, E4, E5, E6 |
| OKR-2 | Traceable requirements | No requirement-to-schema matrix | Matrix covers all MUST FR/NFR | Matrix verified against `information_schema` | Zero drift at handover | Traceability query + matrix review | E9 |
| OKR-3 | Real local performance evidence | 3 queries measured on 50k orders (legacy, `docs/performance.md`) | Evidence recorded for 3 queries | Plans show intended access path change | Same evidence reproducible on large seed | `EXPLAIN ANALYZE` before/after | E7, E8 |
| OKR-4 | Backup and restore proof | Restore test exists | Restore into scratch schema works | Row counts and object counts match | Repeatable command recorded | `./scripts/test.sh` backup block | E9 |
| OKR-5 | Honest handover | Legacy docs only | Report and rules match current database | Every number has source command | Another agent can continue without this chat | Read-through + drift query | E9 |

Counter-metrics: do not claim production MySQL experience, client work, production
use, invented benchmarks or invented dates. Do not report an assertion as passing
without running it.

## Functional requirements

Priority uses MoSCoW. Status at planning time: "baseline" means the legacy schema
already implements it and it must be verified; "gap" means a new story must add it.

| ID | Requirement | Priority | Baseline or gap | Primary epics |
|---|---|---|---|---|
| FR-01 | Store customers (business and retail), customer addresses, employees, departments, suppliers, product categories and products with natural keys. | Must | Baseline (001–003) | E2 |
| FR-02 | Hold stock per warehouse and product, prevent negative stock, and report low stock. | Must | Baseline (003, 006) | E3 |
| FR-03 | Place an order in one transaction with one warehouse, catalogue prices, unique order number and stock decrement. | Must | Baseline (004, 006) | E4 |
| FR-04 | Cancel a pending or confirmed order, restore its stock to the same warehouse, set `cancelled_at`, and refuse a second cancel. | Must | Baseline (006) | E4 |
| FR-05 | Record payments against orders with lookup method and status and a unique reference. | Must | Baseline (001, 004) | E4 |
| FR-06 | Record price history when `products.unit_price` changes and audit each order status change. | Must | Baseline (005, 006) | E5 |
| FR-07 | Enforce order lifecycle consistency (`cancelled_at` set exactly when status is cancelled; `required_date` not before `order_date`) and catalogue state consistency (discontinued product is inactive). | Must | **Gap** (new migrations 010, 011) | E2, E4 |
| FR-08 | Provide six reporting views: order summary, low stock, monthly sales, customer lifetime value, product margin, supplier catalogue. | Must | Baseline (006, 008) | E7 |
| FR-09 | Provide at least 12 analytical queries using CTEs and window functions. | Must | Baseline (`db/queries/q01`–`q12`) | E7 |
| FR-10 | Enforce least privilege with roles `app_rw`, `app_ro`, `report_ro` and separate accounts; `report_ro` reads views only; applications never use root. | Must | Baseline (006, 009, `setup_users.sh`) | E6 |
| FR-11 | Generate deterministic synthetic seed data with a fixed seed and small/large profiles; no real PII. | Must | Baseline (`generate_seed.py`) | E9 |
| FR-12 | Provide a SQL assertion test suite, backup script and restore script with a restore test. | Must | Baseline (`test.sh`, `test_*.sql`, backup/restore) | E9 |
| FR-13 | Track migrations with up and down scripts and `schema_migrations`. | Should | Baseline (`migrate.sh`, 001–009) | E1 |
| FR-14 | Generate a data dictionary from `information_schema` and keep an ER diagram. | Should | Baseline | E7, E9 |
| FR-15 | Provide a scheduled low-stock snapshot `EVENT`. | Could | **Deferred** (not started) | Backlog |
| FR-16 | Provide a client-facing report with slide outline, assumptions log, evidence log, traceability matrix and diagrams. | Must (for this engagement) | **Gap** | E9 |

## Non-functional requirements

| ID | Requirement | Priority | Verification |
|---|---|---|---|
| NFR-01 | Integrity: money uses `DECIMAL(12,2)` (line totals `DECIMAL(14,2)`); PK, FK, UNIQUE and named CHECK constraints enforce rules; `ONLY_FULL_GROUP_BY` stays on; every rule has a negative test. | Must | `db/tests/test_01`–`test_06`, `test.sh` |
| NFR-02 | Security: least-privilege roles; no root for application accounts; no secrets in git; `.env` ignored; MySQL bound to `127.0.0.1`; `report_ro` has no base-table rights. | Must | permission assertions, `git status`, Docker/compose file review |
| NFR-03 | Performance (measured locally only): on the 50k-order seed, show real `EXPLAIN ANALYZE` before and after migration 007 for three queries; remove a sort for one customer's latest orders, narrow a status+date scan, and make a product-total query covering. No production capacity claim. | Must | `docs/performance.md`, `git log` |
| NFR-04 | Maintainability: every schema change is a new numbered migration with a down script; `rules/03-architecture.md` and data dictionary match `information_schema`; files stay small and readable. | Must | drift query in `rules/06-status.md`, `test.sh` |
| NFR-05 | Portability: use standard MySQL 8.4 SQL/DDL; document MySQL vs PostgreSQL/SQLite differences and mark unverified engine claims. | Should | `docs/mysql-vs-postgresql-sqlite.md` |
| NFR-06 | Backup and recovery: logical dump with `--single-transaction`; restore into a scratch schema with equal row counts and object counts. | Must | backup/restore block in `test.sh` |
| NFR-07 | Determinism and honesty: fixed seed gives identical output; every number in the report has a source command; planned work is labelled planned; no invented people, quotes, dates or metrics. | Must | seed hash check, `docs/client-report/evidence.md` |
| NFR-08 | Usability of handover: a new agent can read `rules/` and run the project from a clean checkout with Docker or local MySQL 8.4. | Should | README quickstart, `rules/06-status.md` HANDOFF |

## Scope and non-goals

In scope (this delivery):

- The 19 application tables plus `schema_migrations`, six views, two stored
  procedures, five triggers after the new stories, three roles, seed generator,
  queries, tests, backup/restore, docs and the client report.
- New migrations 010 and 011 for the two integrity gaps.

Later (with trigger): client designs → gap analysis → new migrations; low-stock
snapshot `EVENT`; per-application accounts; application actor id in `audit_log`.

Never in this sample: application code, ORMs, UI, APIs, production hosting,
replication, real data, real credentials, or claims of production MySQL experience.

## Invariants

- **INV-1 — Money is exact:** Money columns shall use `DECIMAL`; order totals shall be derived from `order_items`.
- **INV-2 — Stock never negative:** IF a stock update would make `quantity_on_hand` negative, THEN the database shall reject it.
- **INV-3 — Cancelled means dated:** An order with status `cancelled` shall have `cancelled_at`, and a non-cancelled order shall have `cancelled_at` NULL.
- **INV-4 — No duplicate business keys:** Customer codes, SKUs, order numbers and payment references shall be unique.
- **INV-5 — Least privilege:** Application accounts shall never have DDL rights; `report_ro` shall not read base tables.
- **INV-6 — Migrations are append-only:** Applied migrations shall never be edited; each new migration shall have a down script.
- **INV-7 — No secrets:** Real passwords shall not be stored in tracked files.
- **INV-8 — Evidence only:** Every number in client-facing documents shall come from a command that was run.

## Shared nouns and seams

| Noun | Meaning | Main states | Owner |
|---|---|---|---|
| Customer | Business or retail buyer | active / inactive | E2 |
| Product | Sellable catalogue item | active / discontinued | E2 |
| Stock | Quantity of one product in one warehouse | on hand / low stock | E3 |
| Order | Sale header fulfilled by one warehouse | pending, confirmed, shipped, completed, cancelled | E4 |
| Payment | Money received against an order | pending, paid, failed, refunded | E4 |
| Audit record | Status or price change history | append-only | E5 |

Seams: none outside the database. The future application (out of scope) connects
only through the least-privilege accounts and the two stored procedures.

## Journeys

- **UJ-1 Place an order (E4):** Sales coordinator picks a customer, warehouse and
  products → `sp_place_order` locks stock, writes the order and lines, reduces stock.
- **UJ-2 Cancel an order (E4):** Sales coordinator cancels a pending/confirmed order
  → stock returns to the same warehouse, `cancelled_at` is set, audit row is written.
- **UJ-3 Review low stock and reorder (E3, E7):** Warehouse supervisor reads
  `v_low_stock` and `q09_reorder_priority`.
- **UJ-4 Review sales and receivables (E7):** Finance reviewer reads monthly sales,
  customer lifetime value and receivables aging queries.
- **UJ-5 Back up and restore (E9):** Operator runs `backup.sh`, then `restore.sh`
  into a scratch schema and compares counts.

## Capabilities matrix

| ID | Capability | Owning epics | OKRs moved |
|---|---|---|---|
| CAP-1 | Runnable local MySQL 8.4 environment and migration framework | E1 | OKR-1, OKR-5 |
| CAP-2 | Master data for customers, catalogue and people | E2 | OKR-1 |
| CAP-3 | Warehouse stock control | E3 | OKR-1 |
| CAP-4 | Atomic order placement, cancellation and payments | E4 | OKR-1 |
| CAP-5 | Integrity rules and audit history | E5, E2, E4 | OKR-1 |
| CAP-6 | Least-privilege access control | E6 | OKR-1 |
| CAP-7 | Reporting views and analytical queries | E7 | OKR-1, OKR-3 |
| CAP-8 | Measured index performance | E8 | OKR-3 |
| CAP-9 | Tests, backup/restore, docs and client report | E9 | OKR-2, OKR-4, OKR-5 |

## Epic map

- **E01 Foundation** — local MySQL 8.4 via Docker Compose, migration runner,
  secrets setup, CI file. Moves OKR-1, OKR-5.
- **E02 Core master data** — customers, addresses, catalogue, suppliers, people,
  lookup tables, plus the new catalogue state rule. Moves OKR-1.
- **E03 Inventory and warehouses** — stock per warehouse, negative-stock guard,
  low-stock view and queries. Moves OKR-1.
- **E04 Order-to-cash** — orders, items, payments, place/cancel procedures, plus the
  new order lifecycle integrity rules. Moves OKR-1.
- **E05 Integrity and audit** — price history, audit log, seed integrity and
  constraint tests. Moves OKR-1.
- **E06 Security and access control** — roles, accounts, permission tests. Moves
  OKR-1.
- **E07 Reporting layer** — six views, loyalty migration, 12 queries, dictionary/ER.
  Moves OKR-1, OKR-3.
- **E08 Performance and indexing** — large seed, indexes 007, real EXPLAIN evidence.
  Moves OKR-3.
- **E09 Quality, docs and handover** — seed generator, backup/restore, test runner,
  docs, client report. Moves OKR-2, OKR-4, OKR-5.

First epic: E01, because every other story needs the migration runner and local
database. The riskiest gap stories are E04-S4 and E02-S4 (new integrity rules).

## Reporting needs

- Order summary with totals, paid amount and balance due (`v_order_summary`).
- Low stock with shortage (`v_low_stock`).
- Monthly sales and completed revenue (`v_monthly_sales`).
- Customer lifetime value with loyalty points (`v_customer_lifetime_value`).
- Product margin (`v_product_margin`).
- Supplier catalogue scorecard (`v_supplier_catalog`).
- Ad hoc analysis: top customers, monthly rollup, running revenue, top products per
  category, month-over-month growth, above-average orders, never-sold products,
  category tree rollup, reorder priority, sales rep scorecard, receivables aging,
  top category per month.

## Acceptance criteria

Given a fresh local MySQL 8.4 database and `.env` filled from `.env.example`:

- When `./scripts/migrate.sh` runs, then migrations 001–011 apply and accounts are
  ready.
- When `./scripts/seed.sh` runs, then the small profile loads with 3,000 orders and
  deterministic content, and every cancelled order has `cancelled_at`.
- When a product row has `discontinued_at` set and `is_active = 1`, then the insert
  or update fails with CHECK error 3819.
- When an order is inserted or updated to `cancelled` without `cancelled_at`, or a
  non-cancelled order has `cancelled_at`, then the statement fails with error 45011.
- When an order has `required_date` before `order_date`, then the statement fails
  with CHECK error 3819.
- When `./scripts/test.sh` runs, then all assertions pass and the summary shows 0
  failed.
- When `./scripts/backup.sh` and `./scripts/restore.sh` run, then the restored
  schema has equal row counts and the same 6 views, 2 procedures and 5 triggers.
- When `report_ro_user` tries to read a base table or write, then MySQL denies it.

## Deferred decisions and risks

| ID | Decision or question | Owner / when | Handling |
|---|---|---|---|
| OQ-1 | Client's real domain, currency and status list | Client / after designs arrive | Gap analysis with new migrations |
| OQ-2 | Split-warehouse fulfilment | Client / later | Out of scope; one warehouse per order |
| OQ-3 | Online DDL lock limits on large tables | Client DBA / before go-live | Migration plan checkpoint |
| OQ-4 | Low-stock `EVENT` snapshot | Arittro / backlog | Deferred COULD item |
| OQ-5 | Actor identity in `audit_log` | Application design / later | Currently database account |

Risks: Docker/CI unverified on build machine (documented); MySQL experience is
limited and stated honestly; Client needs are assumptions until designs arrive.
