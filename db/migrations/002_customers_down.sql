-- 002_customers_down.sql
-- Rolls back 002_customers.sql.
DROP TABLE IF EXISTS customer_addresses;
DROP TABLE IF EXISTS customers;
