# 06 — Status (LIVE document)

Last updated: 2026-12-16

## Feature status

| Feature | Status | Evidence (command -> result) | Date |
|---|---|---|---|
| `rules/` folder and pointer files | in progress | files created in Phase 0 | 2026-12-16 |
| MySQL 8.4 local install (build machine) | done | `C:\mysql84\bin\mysqld --version` -> 8.4.8; `mysqladmin ... ping` -> `mysqld is alive` | 2026-12-16 |
| Schema migrations 001–005 | not started | - | - |
| Docker Compose | not started | - | - |
| Seed generator | not started | - | - |
| Views / procedures / triggers | not started | - | - |
| Roles / grants / users | not started | - | - |
| SQL tests | not started | - | - |
| Performance evidence | not started | - | - |
| Backup / restore | not started | - | - |
| Docs + README | not started | - | - |

## Environment note

Docker Desktop is not installed on the build machine and WSL2 is not available. UAC elevation for a Windows service was blocked, so MySQL 8.4.8 runs as a user process from `C:\mysql84` on `127.0.0.1:3306`, with `C:\mysql84\bin` added to the user PATH. Credentials are in `.env` (git-ignored). The Docker Compose path is delivered but unverified on this machine.

## Known issues and limitations

- Docker path not yet tested (no Docker on the build machine).
- `sp_place_order` uses one warehouse per order (simple and explainable; split shipments are out of scope).

## Last full verification

Not yet run.

## HANDOFF

**Last done:** installed MySQL 8.4.8 at `C:\mysql84`, saved root password to `.env`, wrote `.env.example`, `.gitignore`, `AGENTS.md`, `CLAUDE.md`, `rules/README.md`, `rules/00-agent-rules.md`, `rules/01-project-brief.md`, `rules/02-tech-stack.md`, `rules/03-architecture.md` (planned), `rules/04-db-conventions.md`, `rules/05-plan.md`, `rules/06-status.md`.

**Next steps in priority order:**

1. Commit Phase 0.
2. Phase 1: write `docker-compose.yml`, migrations 001–005, migration runner, verify against local MySQL.
3. Phase 2: seed generator and seed.
4. Phase 3: migration 006 programmability and 009 access control.
5. Phase 4: migration 007 indexes, 008 loyalty, tests, real EXPLAIN evidence.
6. Phase 5: docs, README, backup/restore, final `information_schema` drift check.

**Blockers:** Docker unavailable on this machine (use local MySQL 8.4.8 at `C:\mysql84`, already running).

**Gotchas:** MySQL runs as a background process, not a Windows service; if the machine restarts, start it with `C:\mysql84\bin\mysqld --defaults-file=C:\mysql84\my.ini`. Git Bash does not see the new user PATH until a new shell starts; use `C:/mysql84/bin/mysql.exe` or set `MYSQL_CLIENT`.

**Verify environment first:**

```bash
C:/mysql84/bin/mysqladmin.exe --protocol=TCP -h 127.0.0.1 -P 3306 -u root -p ping
./scripts/test.sh
```
