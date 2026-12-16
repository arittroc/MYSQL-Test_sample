# rules/ — index for humans and AI agents

This folder is the single source of truth for this repository.

## Project in five lines

1. A portfolio-quality MySQL 8.4 sample database for a fictional ~100-employee trading company.
2. Two warehouses, ~100 customers, a product catalogue, orders, payments, stock and audit history.
3. It shows schema design, views, stored procedures, triggers, roles, tests and real EXPLAIN evidence.
4. It is an honest sample built to demonstrate skills. It is not client work and not production software.
5. Every claim here has a command and a result in `06-status.md`.

## Read order for agents

| Order | File | What it tells you |
|---|---|---|
| 1 | `00-agent-rules.md` | How you must work in this repo |
| 2 | `01-project-brief.md` | Why the project exists, scope, client intake |
| 3 | `02-tech-stack.md` | Tools, versions, commands |
| 4 | `03-architecture.md` | What exists and how it fits together |
| 5 | `04-db-conventions.md` | Naming, types, constraints, migration checklist |
| 6 | `05-plan.md` | Phases, MUST/SHOULD/COULD checkboxes, backlog |
| 7 | `06-status.md` | Live status, evidence, row counts, HANDOFF |
| 8 | `07-decisions.md` | ADR log: why each choice was made |
| 9 | `08-client-requirements.md` | Only exists when the Client sends designs |
| 10 | `09-bmad-process.md` | Installed BMad version, personas, workflows, outputs and process rules |

## Run everything (short form)

```bash
./scripts/up.sh        # start MySQL 8.4 in Docker, wait for health
./scripts/migrate.sh   # apply migrations + create least-privilege users
./scripts/seed.sh      # deterministic synthetic data (default profile)
./scripts/test.sh      # full SQL test suite, exits non-zero on failure
```

Reset, backup and restore:

```bash
./scripts/reset.sh             # DESTRUCTIVE, local container only: drop volume, rebuild, reseed
./scripts/backup.sh            # mysqldump --single-transaction into backups/
./scripts/restore.sh <file>    # restore into the local container
```

Full details, environment variables and the Docker-free verification path are in `02-tech-stack.md`.
