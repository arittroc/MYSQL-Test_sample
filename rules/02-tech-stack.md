# 02 — Tech stack and commands

## Tools

| Tool | Version used | Why chosen | Alternatives considered and rejected |
|---|---|---|---|
| MySQL Server | 8.4.8 LTS (Docker image `mysql:8.4`) | Current LTS; CHECK constraints, roles, CTEs, window functions, JSON, generated columns | MariaDB (not MySQL), MySQL 8.0 (older, not LTS line), 9.x innovation releases (not LTS) |
| Docker Compose | Compose spec file, v2 CLI | Reproducible local MySQL; healthcheck, named volume, loopback-only port | Native install (less reproducible), Podman (not installed) |
| Python | 3.14.0 | Seed generator with Faker; installed on the build machine | Pure SQL seed (harder to keep deterministic and readable); Node (no benefit) |
| Faker (Python) | 40.28.1 | Fixed-seed synthetic names, addresses, companies | Mimesis, hand-written lists |
| Bash + mysql client | Git Bash on Windows; mysql 8.4.8 client | Simple test runner with SQL assertions; no framework | pytest + pymysql (extra dependency), bats (extra tool) |
| Git + GitHub | git 2.56.0 | Version control, CI on GitHub Actions | None |
| Mermaid | Mermaid syntax in Markdown; exported SVG via mermaid.ink | ER diagram readable on GitHub, exportable image | mermaid-cli (needs Node + Chromium download) |

Not used on purpose: no application code, no ORM, no web framework.

## Environment variables (`.env`, git-ignored)

| Variable | Used by | Meaning |
|---|---|---|
| `MYSQL_DATABASE` | all scripts | Database name (`bmad_trading`) |
| `MYSQL_HOST_PORT` | docker-compose, scripts | Host port bound on `127.0.0.1` |
| `MYSQL_ROOT_PASSWORD` | container, migrations, user setup, backup | Root password (admin tasks only) |
| `APP_RW_PASSWORD` | user setup, tests | Password for `app_rw_user` |
| `APP_RO_PASSWORD` | user setup, tests | Password for `app_ro_user` |
| `REPORT_RO_PASSWORD` | user setup, tests | Password for `report_ro_user` |
| `SEED` | seed generator | Fixed random seed (default `424242`) |

Scripts read variables from the environment first, then `.env`, then defaults. Never put real secrets in `.env.example`.

Optional overrides for a non-Docker verification instance (same scripts, local server):

| Variable | Default | Meaning |
|---|---|---|
| `MYSQL_HOST` | `127.0.0.1` | Database host; must stay local |
| `MYSQL_HOST_PORT` | value of `MYSQL_HOST_PORT` | Port the scripts connect to |
| `MYSQL_CLIENT` | `mysql` on PATH | Full path to a mysql client binary |

## Commands

| Goal | Command |
|---|---|
| Start MySQL 8.4 | `./scripts/up.sh` |
| Stop (keeps data) | `docker compose stop` (or `docker compose down`, volume stays) |
| Apply migrations | `./scripts/migrate.sh` |
| Apply one migration up/down | `./scripts/migrate.sh up 008` / `./scripts/migrate.sh down 008` |
| Create/refresh roles and users | `./scripts/setup_users.sh` (also called by `migrate.sh`) |
| Seed default profile | `./scripts/seed.sh` |
| Seed large profile (~50k orders) | `./scripts/seed.sh --large` |
| Generate seed SQL only | `python db/seed/generate_seed.py --profile small --out db/seed/build/seed_small.sql` |
| Run all tests | `./scripts/test.sh` |
| Reset local container | `./scripts/reset.sh` |
| Backup | `./scripts/backup.sh` |
| Restore | `./scripts/restore.sh backups/<file>.sql` |
| Generate data dictionary | `./scripts/generate_data_dictionary.sh` |
| Regenerate ER diagram SVG | `./scripts/export_er_diagram.sh` |

## Build-machine note

The build machine for this repository had no Docker, no WSL2 and no MySQL client. Verification was done with the official MySQL 8.4.8 Windows archive in a temp folder, on `127.0.0.1:3307`. The Docker path is written to the same scripts and Compose file but is unverified on that machine; see `06-status.md` for exact evidence and limits.
