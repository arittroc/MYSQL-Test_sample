#!/usr/bin/env bash
# Shared helpers for all scripts. Source this file; do not run it directly.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export ROOT_DIR

# Load .env, but never override variables already set by the caller.
if [ -f "$ROOT_DIR/.env" ]; then
  while IFS='=' read -r key value || [ -n "${key:-}" ]; do
    key="${key%$'\r'}"
    value="${value%$'\r'}"
    case "$key" in ''|\#*) continue ;; esac
    if [ -z "${!key:-}" ]; then
      export "$key=$value"
    fi
  done < "$ROOT_DIR/.env"
fi

MYSQL_DATABASE="${MYSQL_DATABASE:-bmad_trading}"
MYSQL_HOST="${MYSQL_HOST:-127.0.0.1}"
MYSQL_HOST_PORT="${MYSQL_HOST_PORT:-3306}"
MYSQL_CLIENT="${MYSQL_CLIENT:-mysql}"
MYSQLDUMP="${MYSQLDUMP:-mysqldump}"
PYTHON="${PYTHON:-python}"

# Safety rule: this project only ever talks to a local database.
case "$MYSQL_HOST" in
  127.0.0.1|localhost) ;;
  *) echo "Refusing to run: MYSQL_HOST=$MYSQL_HOST is not local (127.0.0.1 or localhost)." >&2; exit 1 ;;
esac

require_var() {
  local name="$1"
  if [ -z "${!name:-}" ]; then
    echo "Missing required variable $name. Copy .env.example to .env and fill it in." >&2
    exit 1
  fi
}

mysql_root() {
  require_var MYSQL_ROOT_PASSWORD
  MYSQL_PWD="$MYSQL_ROOT_PASSWORD" "$MYSQL_CLIENT" --protocol=TCP \
    -h "$MYSQL_HOST" -P "$MYSQL_HOST_PORT" -u root \
    --default-character-set=utf8mb4 "$@"
}

# mysql_user <user> <password> <mysql args...>
mysql_user() {
  local user="$1" pass="$2"
  shift 2
  MYSQL_PWD="$pass" "$MYSQL_CLIENT" --protocol=TCP \
    -h "$MYSQL_HOST" -P "$MYSQL_HOST_PORT" -u "$user" \
    --default-character-set=utf8mb4 "$@"
}

# ensure_database: create the database if it does not exist yet.
ensure_database() {
  mysql_root -e "CREATE DATABASE IF NOT EXISTS \`$MYSQL_DATABASE\` CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;"
}

# ensure_local_mysql_running: quick TCP check with a clear message.
ensure_mysql_answers() {
  if ! mysql_root -e "SELECT 1;" >/dev/null 2>&1; then
    echo "Cannot connect to MySQL at $MYSQL_HOST:$MYSQL_HOST_PORT as root." >&2
    echo "Docker path: run ./scripts/up.sh first." >&2
    echo "Local Windows install path: start C:\\mysql84\\bin\\mysqld --defaults-file=C:\\mysql84\\my.ini" >&2
    exit 1
  fi
}
