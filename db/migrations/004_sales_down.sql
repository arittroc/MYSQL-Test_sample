-- 004_sales_down.sql
-- Rolls back 004_sales.sql.
DROP TABLE IF EXISTS payments;
DROP TABLE IF EXISTS order_items;
DROP TABLE IF EXISTS orders;
