#!/usr/bin/env bash
# DESTRUCTIVE local reset: drop the project database on the local server, then
# migrate and seed again. The only supported way to drop the database.
# Usage: ./scripts/reset.sh [--yes] [--large]
set -euo pipefail
source "$(dirname "$0")/lib.sh"

confirm="no"
profile_arg=""
for arg in "$@"; do
  case "$arg" in
    --yes) confirm="yes" ;;
    --large) profile_arg="--large" ;;
    *) echo "Unknown argument: $arg" >&2; exit 1 ;;
  esac
done

ensure_mysql_answers

# Extra guard: refuse anything except the local loopback server.
if [ "$MYSQL_HOST" != "127.0.0.1" ] && [ "$MYSQL_HOST" != "localhost" ]; then
  echo "reset.sh only runs against the local server." >&2
  exit 1
fi

if [ "$confirm" != "yes" ] && [ "${RESET_CONFIRM:-}" != "yes" ]; then
  echo "This will DROP database '$MYSQL_DATABASE' on $MYSQL_HOST:$MYSQL_HOST_PORT and rebuild it."
  read -r -p "Type YES to continue: " reply
  if [ "$reply" != "YES" ]; then
    echo "Aborted."
    exit 1
  fi
fi

# Drop application accounts too, so passwords and grants are rebuilt cleanly.
mysql_root -e "
SET FOREIGN_KEY_CHECKS = 0;
DROP USER IF EXISTS 'app_rw_user'@'%', 'app_ro_user'@'%', 'report_ro_user'@'%';
DROP DATABASE IF EXISTS \`$MYSQL_DATABASE\`;
SET FOREIGN_KEY_CHECKS = 1;"

"$ROOT_DIR/scripts/migrate.sh" up
if [ -n "$profile_arg" ]; then
  "$ROOT_DIR/scripts/seed.sh" "$profile_arg"
else
  "$ROOT_DIR/scripts/seed.sh"
fi
echo "Reset complete."
