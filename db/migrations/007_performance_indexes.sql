-- 007_performance_indexes.sql
-- Composite and covering indexes chosen from EXPLAIN ANALYZE evidence on the
-- large seed (50,000 orders). Before/after output is recorded in docs/performance.md.
-- Each new composite starts with the foreign-key column, so it also satisfies
-- InnoDB's FK index requirement and the old single-column index can be dropped.
-- Reversible by 007_performance_indexes_down.sql.

-- Q1: one customer's order history ordered by date, and customer history reports.
ALTER TABLE orders
  ADD INDEX idx_orders_customer_date (customer_id, order_date),
  DROP INDEX idx_orders_customer_id;

-- Q2: completed orders in a date range (status filter + date range + month sort).
ALTER TABLE orders
  ADD INDEX idx_orders_status_date (status_id, order_date),
  DROP INDEX idx_orders_status_id;

-- Q3: totals for one product. The trailing columns make the index covering, so the
-- query reads only the index and not the order_items rows.
ALTER TABLE order_items
  ADD INDEX idx_order_items_product_covering (product_id, order_id, quantity, line_total),
  DROP INDEX idx_order_items_product_id;
