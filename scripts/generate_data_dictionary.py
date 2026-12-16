#!/usr/bin/env python3
"""Generate docs/data-dictionary.md from the live database (information_schema).

Why generate it: a hand-written dictionary drifts from the real schema. This script
reads the running MySQL 8.4 database with the mysql client (no extra Python driver)
and writes the Markdown file, so it always matches what is really deployed.

Usage: python scripts/generate_data_dictionary.py   (or ./scripts/generate_data_dictionary.sh)
"""

from __future__ import annotations

import os
import subprocess
from datetime import date
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DB = "bmad_trading"  # reset from MYSQL_DATABASE in main()


def load_env() -> None:
    env_file = ROOT / ".env"
    if not env_file.exists():
        return
    for line in env_file.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, value = line.split("=", 1)
        os.environ.setdefault(key.strip(), value.strip())


def query(sql: str) -> list[list[str]]:
    client = os.environ.get("MYSQL_CLIENT", "mysql")
    host = os.environ.get("MYSQL_HOST", "127.0.0.1")
    port = os.environ.get("MYSQL_HOST_PORT", "3306")
    env = os.environ.copy()
    env["MYSQL_PWD"] = os.environ["MYSQL_ROOT_PASSWORD"]
    cmd = [
        client, "--protocol=TCP", "-h", host, "-P", port, "-u", "root",
        "-N", "-B", "--default-character-set=utf8mb4", DB, "-e", sql,
    ]
    result = subprocess.run(cmd, env=env, capture_output=True, text=True, encoding="utf-8", check=True)
    rows = []
    for line in result.stdout.splitlines():
        rows.append([cell.strip() for cell in line.split("\t")])
    return rows


def clean(value: str) -> str:
    """Turn the mysql batch NULL marker and line breaks into Markdown-safe text."""
    if value in ("NULL", "\\N"):
        return ""
    return value.replace("|", "\\|").replace("\n", " ")


def main() -> None:
    global DB
    load_env()
    DB = os.environ.get("MYSQL_DATABASE", "bmad_trading")
    if not os.environ.get("MYSQL_ROOT_PASSWORD"):
        raise SystemExit("MYSQL_ROOT_PASSWORD is not set (create .env from .env.example).")

    tables = query(
        "SELECT table_name, table_comment FROM information_schema.tables "
        f"WHERE table_schema='{DB}' AND table_type='BASE TABLE' ORDER BY table_name"
    )
    columns = query(
        "SELECT table_name, column_name, column_type, is_nullable, column_default, extra, "
        "column_comment, generation_expression, column_key FROM information_schema.columns "
        f"WHERE table_schema='{DB}' ORDER BY table_name, ordinal_position"
    )
    constraints = query(
        "SELECT tc.table_name, tc.constraint_name, tc.constraint_type, "
        "COALESCE(GROUP_CONCAT(kcu.column_name ORDER BY kcu.ordinal_position SEPARATOR ', '), '') AS cols, "
        "COALESCE(cc.check_clause, '') AS check_clause "
        "FROM information_schema.table_constraints tc "
        "LEFT JOIN information_schema.key_column_usage kcu "
        "  ON kcu.constraint_schema = tc.constraint_schema AND kcu.table_name = tc.table_name "
        " AND kcu.constraint_name = tc.constraint_name "
        "LEFT JOIN information_schema.check_constraints cc "
        "  ON cc.constraint_schema = tc.constraint_schema AND cc.constraint_name = tc.constraint_name "
        f"WHERE tc.table_schema='{DB}' "
        "GROUP BY tc.table_name, tc.constraint_name, tc.constraint_type, cc.check_clause "
        "ORDER BY tc.table_name, FIELD(tc.constraint_type,'PRIMARY KEY','UNIQUE','FOREIGN KEY','CHECK'), tc.constraint_name"
    )
    indexes = query(
        "SELECT table_name, index_name, non_unique, "
        "GROUP_CONCAT(column_name ORDER BY seq_in_index SEPARATOR ', ') "
        f"FROM information_schema.statistics WHERE table_schema='{DB}' "
        "GROUP BY table_name, index_name, non_unique ORDER BY table_name, index_name"
    )
    views = query(
        f"SELECT table_name FROM information_schema.views WHERE table_schema='{DB}' ORDER BY table_name"
    )
    routines = query(
        "SELECT routine_type, routine_name FROM information_schema.routines "
        f"WHERE routine_schema='{DB}' ORDER BY routine_type, routine_name"
    )
    triggers = query(
        "SELECT trigger_name, event_object_table, action_timing, event_manipulation "
        f"FROM information_schema.triggers WHERE trigger_schema='{DB}' ORDER BY trigger_name"
    )
    migrations = query("SELECT version, name, applied_at FROM schema_migrations ORDER BY version")

    by_table = lambda rows, index=0: {key: [r for r in rows if r[index] == key] for key in {r[index] for r in rows}}
    cols_by_table = by_table(columns)
    cons_by_table = by_table(constraints)
    idx_by_table = by_table(indexes)

    out: list[str] = []
    out.append(f"# Data dictionary — `{DB}`")
    out.append("")
    out.append("Generated from `information_schema` by `scripts/generate_data_dictionary.py`. Do not edit by hand;")
    out.append("regenerate after any migration with `./scripts/generate_data_dictionary.sh`.")
    out.append("")
    out.append(f"- Database: `{DB}` (MySQL 8.4 LTS, InnoDB, utf8mb4)")
    out.append(f"- Generated: {date.today().isoformat()}")
    out.append(f"- Base tables: {len(tables)}; views: {len(views)}; routines: {len(routines)}; triggers: {len(triggers)}")
    out.append("")
    out.append("## Migration history")
    out.append("")
    out.append("| Version | Migration | Applied at (server time) |")
    out.append("|---|---|---|")
    for version, name, applied_at in migrations:
        out.append(f"| {version} | `{clean(name)}` | {clean(applied_at)} |")
    out.append("")
    out.append("## Tables")
    out.append("")
    for table_name, table_comment in tables:
        out.append(f"### `{table_name}`")
        out.append("")
        if clean(table_comment):
            out.append(f"{clean(table_comment)}")
            out.append("")
        out.append("| Column | Type | Null | Default | Extra | Key | Notes |")
        out.append("|---|---|---|---|---|---|---|")
        for _, column_name, column_type, is_nullable, default, extra, comment, gen_expr, key in cols_by_table.get(table_name, []):
            notes = clean(comment)
            if clean(gen_expr):
                notes = (notes + " " if notes else "") + f"Generated: `{clean(gen_expr)}`"
            out.append(
                f"| `{column_name}` | `{clean(column_type)}` | {is_nullable} | {clean(default) or '—'} | "
                f"{clean(extra) or '—'} | {clean(key) or '—'} | {notes or '—'} |"
            )
        out.append("")
        cons = cons_by_table.get(table_name, [])
        if cons:
            out.append("Constraints and indexes:")
            out.append("")
            for _, cname, ctype, ccols, check_clause in cons:
                detail = f"`{ccols}`" if ccols else (f"`{clean(check_clause)}`" if clean(check_clause) else "")
                out.append(f"- {ctype} `{cname}` {detail}".rstrip())
            for _, iname, non_unique, icols in idx_by_table.get(table_name, []):
                if iname == "PRIMARY" or any(c[1] == iname for c in cons):
                    continue
                kind = "INDEX" if non_unique == "1" else "UNIQUE INDEX"
                out.append(f"- {kind} `{iname}` (`{clean(icols)}`)")
            out.append("")
    out.append("## Views")
    out.append("")
    for (view_name,) in views:
        out.append(f"- `{view_name}` — see `db/migrations/006_programmability.sql` and `008_customer_loyalty_points.sql` for the SQL")
    out.append("")
    out.append("## Routines")
    out.append("")
    for routine_type, routine_name in routines:
        out.append(f"- {routine_type} `{routine_name}`")
    out.append("")
    out.append("## Triggers")
    out.append("")
    out.append("| Trigger | Table | Timing | Event |")
    out.append("|---|---|---|---|")
    for tname, ttable, timing, event in triggers:
        out.append(f"| `{tname}` | `{ttable}` | {timing} | {event} |")
    out.append("")

    target = ROOT / "docs" / "data-dictionary.md"
    target.write_text("\n".join(out), encoding="utf-8", newline="\n")
    print(f"Wrote {target} ({len(tables)} tables, {len(views)} views, {len(routines)} routines, {len(triggers)} triggers)")


if __name__ == "__main__":
    main()
