-- test_03_triggers.sql
-- Trigger behaviour: price history on price change, audit on order status change,
-- and the negative-stock guard. Everything is undone before COMMIT.

START TRANSACTION;

-- ---------- price history trigger ----------
SELECT COALESCE(MAX(id), 0) INTO @max_hist_id FROM price_history;
SELECT unit_price INTO @old_price FROM products WHERE id = 2;

UPDATE products SET unit_price = unit_price + 5.55 WHERE id = 2;

CALL bmad_trading.test_assert_true(
  'trigger: price change writes one price_history row',
  (SELECT COUNT(*) FROM price_history WHERE product_id = 2 AND id > @max_hist_id) = 1, NULL
);
CALL bmad_trading.test_assert_true(
  'trigger: price_history row has old price, new price and changed_by',
  (SELECT COUNT(*) FROM price_history
   WHERE product_id = 2 AND id > @max_hist_id
     AND old_price = @old_price
     AND new_price = @old_price + 5.55
     AND changed_by IS NOT NULL) = 1,
  NULL
);

UPDATE products SET is_active = is_active WHERE id = 2;
CALL bmad_trading.test_assert_true(
  'trigger: update without a price change writes no price_history row',
  (SELECT COUNT(*) FROM price_history WHERE product_id = 2 AND id > @max_hist_id) = 1, NULL
);

-- ---------- order status audit trigger ----------
INSERT INTO orders (order_number, customer_id, status_id, warehouse_id, notes)
VALUES ('__TEST-TRG-01', 1, 1, 1, '__AUTOTEST__');
SET @trg_order_id = LAST_INSERT_ID();

UPDATE orders SET status_id = 2 WHERE id = @trg_order_id;

CALL bmad_trading.test_assert_true(
  'trigger: status change writes audit_log with old and new status codes',
  (SELECT COUNT(*) FROM audit_log
   WHERE table_name = 'orders' AND record_id = @trg_order_id
     AND JSON_UNQUOTE(JSON_EXTRACT(old_data, '$.status')) = 'pending'
     AND JSON_UNQUOTE(JSON_EXTRACT(new_data, '$.status')) = 'confirmed'
     AND changed_by IS NOT NULL) = 1,
  NULL
);

UPDATE orders SET notes = 'note changed only' WHERE id = @trg_order_id;
CALL bmad_trading.test_assert_true(
  'trigger: update without a status change writes no audit row',
  (SELECT COUNT(*) FROM audit_log WHERE table_name = 'orders' AND record_id = @trg_order_id) = 1,
  NULL
);

-- ---------- negative stock trigger ----------
SELECT quantity_on_hand INTO @stock_before FROM inventory WHERE warehouse_id = 1 AND product_id = 3;

CALL bmad_trading.test_expect_error(
  'trigger: negative inventory update raises error 45010',
  'UPDATE inventory SET quantity_on_hand = -1 WHERE warehouse_id = 1 AND product_id = 3',
  45010
);
CALL bmad_trading.test_assert_true(
  'trigger: inventory row is unchanged after the blocked update',
  (SELECT quantity_on_hand FROM inventory WHERE warehouse_id = 1 AND product_id = 3) = @stock_before,
  NULL
);

-- Cleanup before COMMIT: remove scratch order, its audit rows, price-history rows,
-- and restore the product price.
DELETE FROM audit_log WHERE table_name = 'orders' AND record_id = @trg_order_id;
DELETE FROM orders WHERE id = @trg_order_id;
DELETE FROM price_history WHERE product_id = 2 AND id > @max_hist_id;
UPDATE products SET unit_price = @old_price WHERE id = 2;
DELETE FROM price_history WHERE product_id = 2 AND id > @max_hist_id;

COMMIT;
