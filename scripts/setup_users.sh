#!/usr/bin/env bash
# Create or refresh the three least-privilege application accounts.
# Passwords come from .env / environment variables, never from source code.
set -euo pipefail
source "$(dirname "$0")/lib.sh"

require_var APP_RW_PASSWORD
require_var APP_RO_PASSWORD
require_var REPORT_RO_PASSWORD
ensure_mysql_answers
ensure_database

# Escape single quotes so a password with an apostrophe cannot break the SQL.
esc() { printf "%s" "$1" | sed "s/'/''/g"; }
RW="$(esc "$APP_RW_PASSWORD")"
RO="$(esc "$APP_RO_PASSWORD")"
REP="$(esc "$REPORT_RO_PASSWORD")"

mysql_root <<SQL
-- Least-privilege accounts. Host '%' is needed because connections from the host
-- reach the container through the Docker port mapping; the port is published on
-- 127.0.0.1 only. Passwords are always reset to the value in .env.
CREATE USER IF NOT EXISTS 'app_rw_user'@'%' IDENTIFIED BY '${RW}';
ALTER USER 'app_rw_user'@'%' IDENTIFIED BY '${RW}';
CREATE USER IF NOT EXISTS 'app_ro_user'@'%' IDENTIFIED BY '${RO}';
ALTER USER 'app_ro_user'@'%' IDENTIFIED BY '${RO}';
CREATE USER IF NOT EXISTS 'report_ro_user'@'%' IDENTIFIED BY '${REP}';
ALTER USER 'report_ro_user'@'%' IDENTIFIED BY '${REP}';

-- Each account gets exactly one role, active by default from login.
GRANT 'app_rw' TO 'app_rw_user'@'%';
SET DEFAULT ROLE 'app_rw' TO 'app_rw_user'@'%';
GRANT 'app_ro' TO 'app_ro_user'@'%';
SET DEFAULT ROLE 'app_ro' TO 'app_ro_user'@'%';
GRANT 'report_ro' TO 'report_ro_user'@'%';
SET DEFAULT ROLE 'report_ro' TO 'report_ro_user'@'%';
SQL

echo "Users ready: app_rw_user, app_ro_user, report_ro_user."
