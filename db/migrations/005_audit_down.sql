-- 005_audit_down.sql
-- Rolls back 005_audit.sql.
DROP TABLE IF EXISTS audit_log;
DROP TABLE IF EXISTS price_history;
