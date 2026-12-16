# Adapting this design to a client's existing designs

The client has designs that I have not seen yet. This is the process I would follow
to move them onto MySQL without losing her intent or breaking existing data.

## 0. Before touching anything: capture the inputs

- Save the client's files unchanged under `docs/client/` (DDL, ER diagrams, spreadsheets, screenshots).
- Create `rules/08-client-requirements.md` with: source, date, contact, list of files,
  business rules she stated, open questions and decisions she has already made.
- Ask about volume (rows per table, growth per year), concurrency (who writes what),
  reporting needs, and any legacy report or integration that must keep working.

## 1. Review (read-only)

- Build an inventory of her entities, columns, keys, relationships and business rules.
- Note the source platform (MySQL 5.7, MariaDB, PostgreSQL, SQL Server, Access, spreadsheets)
  because syntax and behaviour differ.
- Mark every ambiguity as an open question instead of guessing.

## 2. Gap analysis against this schema

Fill a table like this and review it with her before writing SQL:

| Her item | Current equivalent | Gap | Proposed change | Risk |
|---|---|---|---|---|
| e.g. `tblCustomer` with `CustName` | `customers` (`company_name`, `contact_*`) | Naming + split of name fields | Rename/migrate with a view for old names | Low |
| e.g. status stored as free text | lookup tables + FK | Dirty data values | Map values, add lookup row or reject in review | Medium |
| e.g. money stored as `FLOAT` | `DECIMAL(12,2)` | Precision loss | Convert with explicit rounding rule, verify totals | High |

Classify each gap: rename, add column, add table, add constraint, behaviour change
(trigger/procedure), drop/merge. Anything that changes meaning needs her sign-off.

## 3. Naming and conventions

- Map her names to the conventions in `rules/04-db-conventions.md` (snake_case, plural
  tables, `id` PK, `<table>_id` FKs, natural keys UNIQUE).
- Keep a mapping table (old name -> new name) so legacy reports and her team can follow.
- Do not rename without a migration plan; prefer views or aliases when old names must keep working.

## 4. Constraints and business rules

- Convert her stated rules into CHECK constraints, UNIQUE constraints, FKs and triggers.
- For each rule write one test in `db/tests/` that fails if the rule is broken.
- Prefer database enforcement over "the application will check it"; document anything
  that cannot be enforced in MySQL 8.4 (for example, cross-table CHECKs need a trigger,
  and partial unique indexes are not supported).

## 5. Migration order

1. New numbered migrations only (never edit applied ones). One concern per migration.
2. Add nullable columns -> backfill in batches -> add constraints (pattern used by migration 008).
3. Create new tables first, then add FKs, then move data, then add NOT NULL/UNIQUE.
4. Keep a down script for every migration. Test up, down and up again on a copy.
5. For large tables agree a maintenance window and online DDL limits (lock time, row count).

## 6. Sign-off checkpoints

| Checkpoint | What the client reviews | Output |
|---|---|---|
| 1. Scope and questions | Open questions, volumes, rules | Written answers, `08-client-requirements.md` |
| 2. Data model | Gap analysis, ER diagram, naming map | Signed ER diagram / gap table |
| 3. Constraints and rules | List of constraints, triggers, procedures and error codes | Signed rule list |
| 4. Migration plan | Order of migrations, rollback plan, test window | Signed plan |
| 5. Verification | Test results, data comparison counts, backup/restore proof | Signed verification note |

## 7. Verification and handover

- Run the full test suite plus new tests for her rules; record commands and results in `rules/06-status.md`.
- Compare row counts and money totals before and after any data migration.
- Run a backup, restore into a scratch database and compare counts (same pattern as `scripts/test.sh`).
- Hand over: README update, data dictionary regenerated, ER diagram updated, rollback steps, open issues list.
