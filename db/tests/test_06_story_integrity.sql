-- test_06_story_integrity.sql
-- Story E5-S4 | FR-07, FR-12, NFR-01
-- Negative tests for the rules added by migrations 010 (Story E4-S4) and 011 (Story E2-S4).
-- The scratch order is removed at the end; failed statements leave no rows.

-- ---------- migration 010: required_date >= order_date ----------
CALL bmad_trading.test_expect_error(
  'CHECK: orders.required_date cannot be before order_date',
  'INSERT INTO orders (order_number, customer_id, status_id, warehouse_id, order_date, required_date) VALUES (''__TEST-DATE-01'', 1, 1, 1, ''2026-01-10 10:00:00'', ''2026-01-09'')',
  3819
);

-- ---------- migration 010: cancelled_at matches cancelled status ----------
DELETE FROM orders WHERE order_number = '__TEST-LIFE-01';
INSERT INTO orders (order_number, customer_id, status_id, warehouse_id, notes)
VALUES ('__TEST-LIFE-01', 1, 1, 1, '__AUTOTEST__');
SET @life_order_id = LAST_INSERT_ID();

CALL bmad_trading.test_expect_error(
  'trigger: inserting a cancelled order without cancelled_at raises error 45011',
  'INSERT INTO orders (order_number, customer_id, status_id, warehouse_id) VALUES (''__TEST-LIFE-02'', 1, 5, 1)',
  45011
);
CALL bmad_trading.test_expect_error(
  'trigger: changing status to cancelled without cancelled_at raises error 45011',
  'UPDATE orders SET status_id = 5 WHERE id = @life_order_id',
  45011
);
CALL bmad_trading.test_expect_error(
  'trigger: setting cancelled_at on a non-cancelled order raises error 45011',
  'UPDATE orders SET cancelled_at = NOW() WHERE id = @life_order_id',
  45011
);

-- A valid cancellation sets both fields in one statement and must succeed.
UPDATE orders SET status_id = 5, cancelled_at = NOW() WHERE id = @life_order_id;
CALL bmad_trading.test_assert_true(
  'trigger: status cancelled with cancelled_at together is accepted',
  (SELECT COUNT(*) FROM orders o JOIN order_statuses os ON os.id = o.status_id
   WHERE o.id = @life_order_id AND os.code = 'cancelled' AND o.cancelled_at IS NOT NULL) = 1,
  NULL
);

-- Cleanup: remove the scratch order and the audit row written by the trigger.
DELETE FROM audit_log WHERE table_name = 'orders' AND record_id = @life_order_id;
DELETE FROM orders WHERE id = @life_order_id;

-- ---------- migration 011: discontinued product must be inactive ----------
CALL bmad_trading.test_expect_error(
  'CHECK: a discontinued product cannot have is_active = 1',
  'INSERT INTO products (sku, name, category_id, unit_price, cost_price, is_active, discontinued_at) VALUES (''__TEST-DISC'', ''Discontinued active item'', 7, 10.00, 5.00, 1, ''2026-01-01 00:00:00'')',
  3819
);
