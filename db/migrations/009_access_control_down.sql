-- 009_access_control_down.sql
-- Rolls back 009_access_control.sql. Fails if accounts still hold these roles;
-- scripts/reset.sh drops those accounts in a full reset.
DROP ROLE IF EXISTS 'app_rw', 'app_ro', 'report_ro';
