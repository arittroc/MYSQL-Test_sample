#!/usr/bin/env bash
# Full SQL test suite: schema constraints, seed integrity, triggers, procedures,
# views, analytical queries, migration 008 rollback/reapply and role permissions.
# Prints one line per assertion and exits non-zero if anything fails.
set -euo pipefail
source "$(dirname "$0")/lib.sh"

require_var MYSQL_ROOT_PASSWORD
require_var APP_RW_PASSWORD
require_var APP_RO_PASSWORD
require_var REPORT_RO_PASSWORD
ensure_mysql_answers

seed_orders="$(mysql_root "$MYSQL_DATABASE" -N -B -e "SELECT COUNT(*) FROM orders" 2>/dev/null || echo 0)"
if [ "$seed_orders" -lt 1 ]; then
  echo "Database $MYSQL_DATABASE has no orders. Run ./scripts/migrate.sh and ./scripts/seed.sh first." >&2
  exit 1
fi

echo "== preparing test harness (schema bmad_test) =="
mysql_root -e "DROP DATABASE IF EXISTS bmad_test; CREATE DATABASE bmad_test CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;"
mysql_root bmad_test <<'SQL'
CREATE TABLE results (
  id INT UNSIGNED NOT NULL AUTO_INCREMENT,
  name VARCHAR(200) NOT NULL,
  passed TINYINT(1) NOT NULL,
  detail VARCHAR(500) NULL,
  PRIMARY KEY (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
SQL

# Helper procedures live in bmad_trading (not bmad_test) so unqualified table names in
# dynamic SQL resolve to the application database. They are dropped at the end of the run.
mysql_root bmad_trading <<'SQL'
DROP PROCEDURE IF EXISTS test_assert_true;
DROP PROCEDURE IF EXISTS test_expect_error;

DELIMITER $$
-- Records one named assertion in bmad_test.results. A NULL condition counts as a failure.
CREATE PROCEDURE test_assert_true(IN p_name VARCHAR(200), IN p_condition BOOLEAN, IN p_detail VARCHAR(500))
BEGIN
  INSERT INTO bmad_test.results (name, passed, detail)
  VALUES (p_name, IF(COALESCE(p_condition, FALSE), 1, 0), p_detail);
END$$

-- Runs p_sql and passes only if it fails with the expected MySQL error number
-- (pass NULL to accept any error).
CREATE PROCEDURE test_expect_error(IN p_name VARCHAR(200), IN p_sql TEXT, IN p_expected_errno INT)
BEGIN
  DECLARE v_failed TINYINT DEFAULT 0;
  DECLARE v_errno INT DEFAULT 0;
  DECLARE v_msg VARCHAR(500) DEFAULT '';
  DECLARE CONTINUE HANDLER FOR SQLEXCEPTION
  BEGIN
    GET DIAGNOSTICS CONDITION 1 v_errno = MYSQL_ERRNO, v_msg = MESSAGE_TEXT;
    SET v_failed = 1;
  END;
  SET @bmad_sql = p_sql;
  -- PREPARE reuses the name, so no DEALLOCATE is needed (and after an error the
  -- statement may already be gone, which would hide the real error number).
  PREPARE bmad_stmt FROM @bmad_sql;
  EXECUTE bmad_stmt;
  INSERT INTO bmad_test.results (name, passed, detail)
  VALUES (
    p_name,
    IF(v_failed = 1 AND (p_expected_errno IS NULL OR v_errno = p_expected_errno), 1, 0),
    IF(v_failed = 1,
       CONCAT('error ', v_errno, ': ', v_msg),
       'statement succeeded unexpectedly')
  );
END$$
DELIMITER ;
SQL

esc() { printf "%s" "$1" | sed "s/'/''/g"; }

record() { # name ok(0|1) detail
  local name="$1" ok="$2" detail="${3:-}"
  mysql_root bmad_test -e "INSERT INTO results (name, passed, detail) VALUES ('$(esc "$name")', $ok, '$(esc "$detail")');"
}

# expect_user_fail <name> <user> <pass> <sql>
expect_user_fail() {
  local name="$1" user="$2" pass="$3" sql="$4" out rc=0
  out="$(mysql_user "$user" "$pass" "$MYSQL_DATABASE" -e "$sql" 2>&1)" || rc=$?
  if [ "$rc" -ne 0 ]; then
    record "$name" 1 "$(printf '%s' "$out" | head -1)"
  else
    record "$name" 0 "statement succeeded but should have been denied"
  fi
}

# expect_user_ok <name> <user> <pass> <sql>
expect_user_ok() {
  local name="$1" user="$2" pass="$3" sql="$4" out rc=0
  out="$(mysql_user "$user" "$pass" "$MYSQL_DATABASE" -N -B -e "$sql" 2>&1)" || rc=$?
  if [ "$rc" -eq 0 ]; then
    record "$name" 1 "exit 0, output: $(printf '%s' "$out" | head -1)"
  else
    record "$name" 0 "$(printf '%s' "$out" | head -1)"
  fi
}

echo "== SQL test files =="
for file in "$ROOT_DIR"/db/tests/test_*.sql; do
  echo "   $(basename "$file")"
  if ! mysql_root "$MYSQL_DATABASE" --force < "$file"; then
    record "file $(basename "$file") ran without unexpected error" 0 "mysql client reported an error"
  fi
done

# Helper procedures were only needed for the SQL test files; drop them now so the
# backup test dumps a clean schema with only the two real procedures.
mysql_root bmad_trading -e "DROP PROCEDURE IF EXISTS test_expect_error; DROP PROCEDURE IF EXISTS test_assert_true;" >/dev/null 2>&1 || true

echo "== analytical query files (db/queries) =="
query_count=0
for file in "$ROOT_DIR"/db/queries/q*.sql; do
  [ -e "$file" ] || continue
  query_count=$((query_count + 1))
  if mysql_root "$MYSQL_DATABASE" < "$file" >/dev/null 2>&1; then
    record "query $(basename "$file") runs" 1 "exit 0"
  else
    record "query $(basename "$file") runs" 0 "query failed"
  fi
done
record "db/queries has at least 10 query files" "$([ "$query_count" -ge 10 ] && echo 1 || echo 0)" "found $query_count files"

echo "== migration 008 rollback and reapply on seeded data =="
points_before="$(mysql_root "$MYSQL_DATABASE" -N -B -e "SELECT COALESCE(SUM(loyalty_points),0) FROM customers")"
if "$ROOT_DIR/scripts/migrate.sh" down 008 >/dev/null 2>&1; then
  cols_after_down="$(mysql_root "$MYSQL_DATABASE" -N -B -e "SELECT COUNT(*) FROM information_schema.columns WHERE table_schema='$MYSQL_DATABASE' AND table_name='customers' AND column_name='loyalty_points'")"
  record "migration 008 down removes customers.loyalty_points" "$([ "$cols_after_down" = "0" ] && echo 1 || echo 0)" "column count: $cols_after_down"
else
  record "migration 008 down runs" 0 "migrate.sh down 008 failed"
fi
if "$ROOT_DIR/scripts/migrate.sh" up 008 >/dev/null 2>&1; then
  points_after="$(mysql_root "$MYSQL_DATABASE" -N -B -e "SELECT COALESCE(SUM(loyalty_points),0) FROM customers")"
  record "migration 008 up backfills loyalty_points (same total as before)" \
    "$([ "$points_before" = "$points_after" ] && [ "$points_after" -gt 0 ] && echo 1 || echo 0)" \
    "points before=$points_before after=$points_after"
else
  record "migration 008 up runs" 0 "migrate.sh up 008 failed"
fi

echo "== least-privilege permission tests =="
# report_ro: reads views only.
for view in v_order_summary v_low_stock v_monthly_sales v_customer_lifetime_value v_product_margin v_supplier_catalog; do
  expect_user_ok "report_ro can SELECT $view" report_ro_user "$REPORT_RO_PASSWORD" "SELECT COUNT(*) FROM $view;"
done
expect_user_fail "report_ro cannot INSERT into customers" report_ro_user "$REPORT_RO_PASSWORD" \
  "INSERT INTO customers (customer_code, customer_type, contact_first_name, contact_last_name, email) VALUES ('X','retail','A','B','x@example.com');"
expect_user_fail "report_ro cannot UPDATE orders" report_ro_user "$REPORT_RO_PASSWORD" "UPDATE orders SET notes='x' WHERE id=1;"
expect_user_fail "report_ro cannot DELETE from customers" report_ro_user "$REPORT_RO_PASSWORD" "DELETE FROM customers WHERE id=1;"
expect_user_fail "report_ro cannot SELECT base table customers" report_ro_user "$REPORT_RO_PASSWORD" "SELECT COUNT(*) FROM customers;"
expect_user_fail "report_ro cannot call sp_place_order" report_ro_user "$REPORT_RO_PASSWORD" \
  "CALL sp_place_order(1,1,7,JSON_ARRAY(JSON_OBJECT('product_id',1,'quantity',1)),NULL,NULL,@o,@n);"

# app_ro: reads everything, writes nothing.
expect_user_ok "app_ro can SELECT orders" app_ro_user "$APP_RO_PASSWORD" "SELECT COUNT(*) FROM orders;"
expect_user_ok "app_ro can SELECT v_order_summary" app_ro_user "$APP_RO_PASSWORD" "SELECT COUNT(*) FROM v_order_summary;"
expect_user_fail "app_ro cannot INSERT into departments" app_ro_user "$APP_RO_PASSWORD" \
  "INSERT INTO departments (name, location) VALUES ('__ro_test__','X');"
expect_user_fail "app_ro cannot UPDATE products" app_ro_user "$APP_RO_PASSWORD" "UPDATE products SET unit_price=1 WHERE id=1;"
expect_user_fail "app_ro cannot DELETE from orders" app_ro_user "$APP_RO_PASSWORD" "DELETE FROM orders WHERE id=1;"
expect_user_fail "app_ro cannot call sp_place_order" app_ro_user "$APP_RO_PASSWORD" \
  "CALL sp_place_order(1,1,7,JSON_ARRAY(JSON_OBJECT('product_id',1,'quantity',1)),NULL,NULL,@o,@n);"

# app_rw: reads/writes DML and runs procedures, but cannot change schema.
expect_user_ok "app_rw can INSERT/UPDATE/DELETE inside a rolled-back transaction" app_rw_user "$APP_RW_PASSWORD" \
  "START TRANSACTION; INSERT INTO departments (name, location) VALUES ('__rw_perm_test__','X'); UPDATE departments SET location='Y' WHERE name='__rw_perm_test__'; DELETE FROM departments WHERE name='__rw_perm_test__'; ROLLBACK;"
expect_user_fail "app_rw cannot DROP TABLE" app_rw_user "$APP_RW_PASSWORD" "DROP TABLE customers;"
expect_user_fail "app_rw cannot ALTER TABLE" app_rw_user "$APP_RW_PASSWORD" "ALTER TABLE customers ADD COLUMN x INT;"
expect_user_fail "app_rw cannot CREATE TABLE" app_rw_user "$APP_RW_PASSWORD" "CREATE TABLE __rw_t (id INT);"
expect_user_fail "app_rw cannot GRANT privileges" app_rw_user "$APP_RW_PASSWORD" "GRANT ALL ON bmad_trading.* TO 'app_ro_user'@'%';"

# app_rw end-to-end through the procedures, then clean up as root.
rw_out="$(mysql_user app_rw_user "$APP_RW_PASSWORD" "$MYSQL_DATABASE" -N -B -e \
  "SET @oid := NULL; SET @onum := NULL; SET @lines := NULL;
   CALL sp_place_order(1, 1, 7, JSON_ARRAY(JSON_OBJECT('product_id', 2, 'quantity', 1)), NULL, '__PERM_TEST__', @oid, @onum);
   CALL sp_cancel_order(@oid, @lines);
   SELECT @oid;" 2>&1)" && rw_rc=0 || rw_rc=$?
if [ "$rw_rc" -eq 0 ] && [ -n "$rw_out" ]; then
  record "app_rw can CALL sp_place_order and sp_cancel_order" 1 "order id $rw_out placed and cancelled"
  mysql_root "$MYSQL_DATABASE" -e "DELETE FROM audit_log WHERE table_name='orders' AND record_id=$rw_out; DELETE FROM orders WHERE id=$rw_out;" >/dev/null 2>&1 || true
else
  record "app_rw can CALL sp_place_order and sp_cancel_order" 0 "$rw_out"
fi

echo "== backup and restore test =="
backup_out="$("$ROOT_DIR/scripts/backup.sh" 2>/dev/null || true)"
backup_file="$(printf '%s\n' "$backup_out" | tail -1)"
if [ -n "$backup_file" ] && [ -f "$backup_file" ]; then
  record "backup.sh creates a dump file" 1 "$(basename "$backup_file"), $(wc -c < "$backup_file") bytes"
else
  record "backup.sh creates a dump file" 0 "no dump file produced"
  backup_file=""
fi
if [ -n "$backup_file" ] && "$ROOT_DIR/scripts/restore.sh" "$backup_file" --target bmad_restore_test --yes >/dev/null 2>&1; then
  record "restore.sh restores the dump into bmad_restore_test" 1 "exit 0"
  mismatch=0
  tables_checked=0
  for t in $(mysql_root "$MYSQL_DATABASE" -N -B -e "SELECT table_name FROM information_schema.tables WHERE table_schema='$MYSQL_DATABASE' AND table_type='BASE TABLE' ORDER BY table_name" | tr -d '\r'); do
    tables_checked=$((tables_checked + 1))
    a="$(mysql_root "$MYSQL_DATABASE" -N -B -e "SELECT COUNT(*) FROM \`$t\`" | tr -d '\r')"
    b="$(mysql_root bmad_restore_test -N -B -e "SELECT COUNT(*) FROM \`$t\`" | tr -d '\r')"
    [ "$a" = "$b" ] || mismatch=$((mismatch + 1))
  done
  record "restored row counts match the source tables" "$([ "$mismatch" = "0" ] && [ "$tables_checked" -gt 0 ] && echo 1 || echo 0)" "$tables_checked tables compared, $mismatch mismatches"
  views_src="$(mysql_root "$MYSQL_DATABASE" -N -B -e "SELECT COUNT(*) FROM information_schema.views WHERE table_schema='$MYSQL_DATABASE'")"
  views_dst="$(mysql_root bmad_restore_test -N -B -e "SELECT COUNT(*) FROM information_schema.views WHERE table_schema='bmad_restore_test'")"
  record "restored dump keeps all 6 views" "$([ "$views_src" = "$views_dst" ] && [ "$views_src" = "6" ] && echo 1 || echo 0)" "source=$views_src restored=$views_dst"
  procs_src="$(mysql_root "$MYSQL_DATABASE" -N -B -e "SELECT COUNT(*) FROM information_schema.routines WHERE routine_schema='$MYSQL_DATABASE' AND routine_type='PROCEDURE'")"
  procs_dst="$(mysql_root bmad_restore_test -N -B -e "SELECT COUNT(*) FROM information_schema.routines WHERE routine_schema='bmad_restore_test' AND routine_type='PROCEDURE'")"
  record "restored dump keeps both stored procedures" "$([ "$procs_src" = "$procs_dst" ] && [ "$procs_src" = "2" ] && echo 1 || echo 0)" "source=$procs_src restored=$procs_dst"
  trg_src="$(mysql_root "$MYSQL_DATABASE" -N -B -e "SELECT COUNT(*) FROM information_schema.triggers WHERE trigger_schema='$MYSQL_DATABASE'")"
  trg_dst="$(mysql_root bmad_restore_test -N -B -e "SELECT COUNT(*) FROM information_schema.triggers WHERE trigger_schema='bmad_restore_test'")"
  record "restored dump keeps all 5 triggers" "$([ "$trg_src" = "$trg_dst" ] && [ "$trg_src" = "5" ] && echo 1 || echo 0)" "source=$trg_src restored=$trg_dst"
else
  record "restore.sh restores the dump into bmad_restore_test" 0 "restore failed"
fi
mysql_root -e "DROP DATABASE IF EXISTS bmad_restore_test;" >/dev/null 2>&1 || true

echo "== results =="
mysql_root bmad_test -N -B -e \
  "SELECT CONCAT(IF(passed=1,'PASS','FAIL'), '  ', name, IF(passed=1,'', CONCAT('  -- ', COALESCE(detail,'')))) FROM results ORDER BY id;"
total="$(mysql_root bmad_test -N -B -e "SELECT COUNT(*) FROM results;")"
passed="$(mysql_root bmad_test -N -B -e "SELECT COALESCE(SUM(passed),0) FROM results;")"
failed=$((total - passed))
echo "----------------------------------------"
echo "Tests: $total  passed: $passed  failed: $failed"
# Remove the test-only helper procedures so bmad_trading holds only its own objects.
mysql_root bmad_trading -e "DROP PROCEDURE IF EXISTS test_expect_error; DROP PROCEDURE IF EXISTS test_assert_true;" >/dev/null 2>&1 || true

if [ "$failed" -ne 0 ] || [ "$total" -eq 0 ]; then
  echo "TEST SUITE FAILED"
  exit 1
fi
echo "TEST SUITE PASSED"
