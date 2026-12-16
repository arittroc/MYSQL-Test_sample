# 00 — Agent rules

These rules apply to every AI agent and every human who changes this repository.

## Must follow

- [ ] Read all files in `rules/` in order (`rules/README.md` gives the order) before you change anything.
- [ ] Never claim work is done without evidence. Evidence = exact command + observed result.
- [ ] Never tick a checkbox in `05-plan.md` without recording the command you ran and its result in `06-status.md`.
- [ ] Run `./scripts/test.sh` and see it pass before every commit. Paste the pass count in the commit body or in `06-status.md`.
- [ ] Make small commits with clear messages, one phase or one change per commit.
- [ ] Never edit a migration that has already been applied. Add a new numbered migration with an `_down` script.
- [ ] No destructive commands (`docker compose down -v`, `DROP DATABASE`, `DROP TABLE` outside down-scripts) except through `scripts/reset.sh`, and only against the local container (host `127.0.0.1`).
- [ ] Never commit secrets. `.env` is git-ignored; `.env.example` holds placeholders only.
- [ ] Never connect to a non-local database (host must be `127.0.0.1` or `localhost`).
- [ ] Update `05-plan.md` and `06-status.md` at the end of every session, including the HANDOFF section.
- [ ] Keep `03-architecture.md` equal to reality. If a table, view, procedure, trigger, role or script is not in the database/files, do not describe it as implemented.
- [ ] Use synthetic data only. Never add real names, emails, companies or phone numbers.

## Must not

- Add application code, ORMs or frameworks. This is a database project.
- Describe planned work as implemented.
- Invent EXPLAIN output, timings, row counts or benchmarks. Record only real output.
- Copy Sakila, Northwind, classicmodels or tutorial schemas.
- Leave `TODO`, `TBD` or `lorem ipsum` in final deliverables.

## Definition of done for a task

A task is done only when all of these are true:

1. The files exist and match `03-architecture.md`.
2. `./scripts/test.sh` passes against local MySQL 8.4 (record pass count).
3. New behaviour has at least one assertion in `db/tests/` or an evidence line in `06-status.md`.
4. `05-plan.md`, `06-status.md` and `07-decisions.md` are updated.
5. A commit exists with a clear message.

## When the environment is not Docker

Docker is the supported path. If the machine has no Docker (for example a Windows box without WSL2), you may verify with a local MySQL 8.4 server on `127.0.0.1`, using the same scripts with `MYSQL_HOST` and `MYSQL_HOST_PORT` overrides. Record this gap honestly in `06-status.md`. Never claim Docker was run if it was not.

## Session start checklist

```bash
git log --oneline -5          # what happened last
cat rules/06-status.md        # read HANDOFF first
docker info                   # is Docker available?
./scripts/test.sh             # current baseline before changes
```
