-- 009_access_control.sql
-- Roles and least-privilege grants. Accounts themselves (passwords from .env) are
-- created by scripts/setup_users.sh; this migration only defines what roles may do.
-- Reversible by 009_access_control_down.sql.

CREATE ROLE IF NOT EXISTS 'app_rw', 'app_ro', 'report_ro';

-- app_rw: read/write data and run the two business procedures. No DDL, no DROP.
GRANT SELECT, INSERT, UPDATE, DELETE ON bmad_trading.* TO 'app_rw';
GRANT EXECUTE ON PROCEDURE bmad_trading.sp_place_order TO 'app_rw';
GRANT EXECUTE ON PROCEDURE bmad_trading.sp_cancel_order TO 'app_rw';

-- app_ro: read every table and view, change nothing.
GRANT SELECT ON bmad_trading.* TO 'app_ro';

-- report_ro: read the six reporting views only. Views run as their definer (root),
-- so this role needs no rights on base tables and can never write.
GRANT SELECT ON bmad_trading.v_order_summary TO 'report_ro';
GRANT SELECT ON bmad_trading.v_low_stock TO 'report_ro';
GRANT SELECT ON bmad_trading.v_monthly_sales TO 'report_ro';
GRANT SELECT ON bmad_trading.v_customer_lifetime_value TO 'report_ro';
GRANT SELECT ON bmad_trading.v_product_margin TO 'report_ro';
GRANT SELECT ON bmad_trading.v_supplier_catalog TO 'report_ro';
