#!/usr/bin/env bash
# Apply or roll back numbered migrations.
# Usage:
#   ./scripts/migrate.sh up          apply all pending up scripts
#   ./scripts/migrate.sh up 008      apply only migration 008
#   ./scripts/migrate.sh down 008    run 008_customer_loyalty_points_down.sql and untrack it
set -euo pipefail
source "$(dirname "$0")/lib.sh"
MIG_DIR="$ROOT_DIR/db/migrations"

cmd="${1:-up}"
arg="${2:-}"

ensure_mysql_answers
ensure_database

mysql_root "$MYSQL_DATABASE" -e "
CREATE TABLE IF NOT EXISTS schema_migrations (
  version CHAR(3) NOT NULL,
  name VARCHAR(200) NOT NULL,
  applied_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (version)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci
  COMMENT='Tracks applied migrations; scripts/migrate.sh maintains it';"

is_applied() {
  local v="$1"
  [ -n "$(mysql_root "$MYSQL_DATABASE" -N -B -e "SELECT 1 FROM schema_migrations WHERE version='$v'")" ]
}

apply_up() {
  local file="$1" version name
  version="$(basename "$file" | cut -c1-3)"
  name="$(basename "$file")"
  if is_applied "$version"; then
    echo "skip   $name (already applied)"
    return 0
  fi
  echo "apply  $name"
  mysql_root "$MYSQL_DATABASE" < "$file"
  mysql_root "$MYSQL_DATABASE" -e \
    "INSERT INTO schema_migrations (version, name) VALUES ('$version', '$name');"
}

apply_down() {
  local version="$1" file
  file="$(ls "$MIG_DIR/${version}"_*_down.sql 2>/dev/null | head -1 || true)"
  if [ -z "$file" ]; then
    echo "No down script found for migration $version." >&2
    exit 1
  fi
  if ! is_applied "$version"; then
    echo "Migration $version is not applied; nothing to roll back."
    return 0
  fi
  echo "revert $(basename "$file")"
  mysql_root "$MYSQL_DATABASE" < "$file"
  mysql_root "$MYSQL_DATABASE" -e "DELETE FROM schema_migrations WHERE version='$version';"
}

case "$cmd" in
  up)
    for file in "$MIG_DIR"/[0-9][0-9][0-9]_*.sql; do
      case "$file" in *_down.sql) continue ;; esac
      if [ -n "$arg" ] && [ "$(basename "$file" | cut -c1-3)" != "$arg" ]; then
        continue
      fi
      apply_up "$file"
    done
    # Roles and users are created after the schema so grants can reference tables.
    if [ -x "$ROOT_DIR/scripts/setup_users.sh" ]; then
      "$ROOT_DIR/scripts/setup_users.sh"
    fi
    ;;
  down)
    if [ -z "$arg" ]; then
      echo "Usage: $0 down NNN" >&2
      exit 1
    fi
    apply_down "$arg"
    ;;
  *)
    echo "Usage: $0 [up [NNN] | down NNN]" >&2
    exit 1
    ;;
esac

echo "migrate.sh $cmd done."
