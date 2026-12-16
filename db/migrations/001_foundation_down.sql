-- 001_foundation_down.sql
-- Rolls back 001_foundation.sql. Child tables are dropped before parent tables.
DROP TABLE IF EXISTS code_sequences;
DROP TABLE IF EXISTS employees;
DROP TABLE IF EXISTS departments;
DROP TABLE IF EXISTS order_statuses;
DROP TABLE IF EXISTS payment_statuses;
DROP TABLE IF EXISTS payment_methods;
