#!/usr/bin/env bash
# Logical backup of the local database to backups/<db>_<timestamp>.sql.
# --single-transaction gives a consistent InnoDB snapshot without locking writers.
set -euo pipefail
source "$(dirname "$0")/lib.sh"

require_var MYSQL_ROOT_PASSWORD
ensure_mysql_answers

mkdir -p "$ROOT_DIR/backups"
stamp="$(date +%Y%m%d_%H%M%S)"
file="$ROOT_DIR/backups/${MYSQL_DATABASE}_${stamp}.sql"

MYSQL_PWD="$MYSQL_ROOT_PASSWORD" "$MYSQLDUMP" --protocol=TCP \
  -h "$MYSQL_HOST" -P "$MYSQL_HOST_PORT" -u root \
  --single-transaction --routines --triggers --events \
  --set-gtid-purged=OFF --default-character-set=utf8mb4 \
  "$MYSQL_DATABASE" > "$file"

echo "Backup written to $file"
echo "Size: $(wc -c < "$file") bytes"
echo "$file"
