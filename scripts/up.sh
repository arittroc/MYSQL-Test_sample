#!/usr/bin/env bash
# Start MySQL 8.4 with Docker Compose and wait until it is healthy.
set -euo pipefail
source "$(dirname "$0")/lib.sh"
require_var MYSQL_ROOT_PASSWORD

if ! command -v docker >/dev/null 2>&1; then
  echo "Docker is not installed on this machine, so the container cannot be started." >&2
  echo "If a local MySQL 8.4 server is already running on $MYSQL_HOST:$MYSQL_HOST_PORT, skip this script and run ./scripts/migrate.sh." >&2
  exit 1
fi

docker compose -f "$ROOT_DIR/docker-compose.yml" up -d

echo "Waiting for container bmad-mysql to become healthy..."
for _ in $(seq 1 60); do
  status="$(docker inspect --format '{{.State.Health.Status}}' bmad-mysql 2>/dev/null || echo starting)"
  if [ "$status" = "healthy" ]; then
    echo "MySQL is healthy on 127.0.0.1:${MYSQL_HOST_PORT}."
    exit 0
  fi
  sleep 2
done

echo "MySQL did not become healthy in time. Recent logs:" >&2
docker compose -f "$ROOT_DIR/docker-compose.yml" logs --tail=50 mysql >&2 || true
exit 1
