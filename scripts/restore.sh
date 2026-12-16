#!/usr/bin/env bash
# Restore a dump created by scripts/backup.sh into the local server.
# Usage: ./scripts/restore.sh backups/<file>.sql [--target DB] [--yes]
# Without --yes it asks for confirmation because the target database is dropped first.
set -euo pipefail
source "$(dirname "$0")/lib.sh"

file=""
target="$MYSQL_DATABASE"
confirm="no"
while [ $# -gt 0 ]; do
  case "$1" in
    --target) target="$2"; shift 2 ;;
    --yes) confirm="yes"; shift ;;
    -*) echo "Unknown option: $1" >&2; exit 1 ;;
    *) file="$1"; shift ;;
  esac
done

if [ -z "$file" ] || [ ! -f "$file" ]; then
  echo "Usage: $0 <dump.sql> [--target DB] [--yes]" >&2
  echo "Dump file not found: ${file:-<none>}" >&2
  exit 1
fi

# Only simple database names are allowed (prevents SQL injection via --target).
case "$target" in
  *[!A-Za-z0-9_]*|'') echo "Invalid target database name: $target" >&2; exit 1 ;;
esac

# Extra guard: local server only.
case "$MYSQL_HOST" in
  127.0.0.1|localhost) ;;
  *) echo "restore.sh only runs against the local server." >&2; exit 1 ;;
esac

require_var MYSQL_ROOT_PASSWORD
ensure_mysql_answers

if [ "$confirm" != "yes" ] && [ "${RESET_CONFIRM:-}" != "yes" ]; then
  echo "This will DROP database '$target' on $MYSQL_HOST:$MYSQL_HOST_PORT and load $file."
  read -r -p "Type YES to continue: " reply
  if [ "$reply" != "YES" ]; then
    echo "Aborted."
    exit 1
  fi
fi

mysql_root -e "DROP DATABASE IF EXISTS \`$target\`; CREATE DATABASE \`$target\` CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;"
mysql_root "$target" < "$file"

# Restoring over the application database: refresh accounts/roles grants.
if [ "$target" = "$MYSQL_DATABASE" ] && [ -x "$ROOT_DIR/scripts/setup_users.sh" ]; then
  "$ROOT_DIR/scripts/setup_users.sh" >/dev/null
fi

echo "Restored $file into $target."
