-- 010_order_lifecycle_integrity_down.sql
-- Rolls back 010_order_lifecycle_integrity.sql (Story E4-S4).
DROP TRIGGER IF EXISTS trg_orders_cancelled_at_bu;
DROP TRIGGER IF EXISTS trg_orders_cancelled_at_bi;
ALTER TABLE orders
  DROP CHECK chk_orders_required_date;
