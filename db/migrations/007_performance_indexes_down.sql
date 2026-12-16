-- 007_performance_indexes_down.sql
-- Rolls back 007_performance_indexes.sql: restores the single-column FK indexes
-- first, then drops the composite/covering indexes.
ALTER TABLE order_items
  ADD INDEX idx_order_items_product_id (product_id),
  DROP INDEX idx_order_items_product_covering;

ALTER TABLE orders
  ADD INDEX idx_orders_status_id (status_id),
  DROP INDEX idx_orders_status_date;

ALTER TABLE orders
  ADD INDEX idx_orders_customer_id (customer_id),
  DROP INDEX idx_orders_customer_date;
