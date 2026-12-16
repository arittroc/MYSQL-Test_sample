-- 010_order_lifecycle_integrity.sql
-- Story E4-S4 | FR-07, NFR-01, INV-3
-- Adds two order lifecycle rules to the schema:
--   1. orders.required_date must not be before the date part of order_date (CHECK).
--   2. cancelled_at must be set if and only if the order status is 'cancelled'.
--      CHECK cannot read the order_statuses lookup table, so two triggers enforce
--      the rule (BEFORE INSERT and BEFORE UPDATE) with error 45011.
-- Reversible by 010_order_lifecycle_integrity_down.sql.
-- Depends on 001_foundation (order_statuses), 004_sales (orders).

ALTER TABLE orders
  ADD CONSTRAINT chk_orders_required_date
  CHECK (required_date IS NULL OR required_date >= DATE(order_date));

DELIMITER $$

CREATE TRIGGER trg_orders_cancelled_at_bi
BEFORE INSERT ON orders
FOR EACH ROW
BEGIN
  DECLARE v_is_cancelled TINYINT DEFAULT 0;
  SELECT COUNT(*) INTO v_is_cancelled
  FROM order_statuses
  WHERE id = NEW.status_id AND code = 'cancelled';

  IF v_is_cancelled = 1 AND NEW.cancelled_at IS NULL THEN
    SIGNAL SQLSTATE '45000'
      SET MYSQL_ERRNO = 45011,
          MESSAGE_TEXT = 'Cancelled order requires cancelled_at';
  END IF;
  IF v_is_cancelled = 0 AND NEW.cancelled_at IS NOT NULL THEN
    SIGNAL SQLSTATE '45000'
      SET MYSQL_ERRNO = 45011,
          MESSAGE_TEXT = 'Only a cancelled order may set cancelled_at';
  END IF;
END$$

CREATE TRIGGER trg_orders_cancelled_at_bu
BEFORE UPDATE ON orders
FOR EACH ROW
BEGIN
  DECLARE v_is_cancelled TINYINT DEFAULT 0;
  SELECT COUNT(*) INTO v_is_cancelled
  FROM order_statuses
  WHERE id = NEW.status_id AND code = 'cancelled';

  IF v_is_cancelled = 1 AND NEW.cancelled_at IS NULL THEN
    SIGNAL SQLSTATE '45000'
      SET MYSQL_ERRNO = 45011,
          MESSAGE_TEXT = 'Cancelled order requires cancelled_at';
  END IF;
  IF v_is_cancelled = 0 AND NEW.cancelled_at IS NOT NULL THEN
    SIGNAL SQLSTATE '45000'
      SET MYSQL_ERRNO = 45011,
          MESSAGE_TEXT = 'Only a cancelled order may set cancelled_at';
  END IF;
END$$

DELIMITER ;
