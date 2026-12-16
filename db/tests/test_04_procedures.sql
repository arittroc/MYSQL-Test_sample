-- test_04_procedures.sql
-- sp_place_order and sp_cancel_order: happy paths, stock accounting, error codes,
-- rollback on insufficient stock and audit output. The test order is removed at the end.

-- Safety cleanup from an interrupted earlier run (only rows this test creates).
DELETE al FROM audit_log al
JOIN orders o ON o.id = al.record_id AND al.table_name = 'orders'
WHERE o.notes = '__AUTOTEST__';
DELETE FROM orders WHERE notes = '__AUTOTEST__';

START TRANSACTION;
COMMIT;

-- Snapshot starting state (products 5 and 6 in warehouse 1).
SELECT quantity_on_hand INTO @s5 FROM inventory WHERE warehouse_id = 1 AND product_id = 5;
SELECT quantity_on_hand INTO @s6 FROM inventory WHERE warehouse_id = 1 AND product_id = 6;
SELECT unit_price INTO @p5 FROM products WHERE id = 5;
SELECT COUNT(*) INTO @orders_before FROM orders;

-- Happy path: 2 x product 5 and 1 x product 6 from warehouse 1.
CALL sp_place_order(
  1, 1, 7,
  JSON_ARRAY(JSON_OBJECT('product_id', 5, 'quantity', 2), JSON_OBJECT('product_id', 6, 'quantity', 1)),
  NULL, '__AUTOTEST__', @order_id, @order_number
);

CALL bmad_trading.test_assert_true('sp_place_order: returns an order id', @order_id IS NOT NULL AND @order_id > 0, NULL);
CALL bmad_trading.test_assert_true(
  'sp_place_order: returns order number ORD-YYYYMM-NNNNNN',
  @order_number REGEXP '^ORD-[0-9]{6}-[0-9]{6}$', @order_number
);
CALL bmad_trading.test_assert_true(
  'sp_place_order: creates exactly one order row',
  (SELECT COUNT(*) FROM orders) = @orders_before + 1, NULL
);
CALL bmad_trading.test_assert_true(
  'sp_place_order: order starts as pending in the requested warehouse',
  (SELECT os.code FROM orders o JOIN order_statuses os ON os.id = o.status_id WHERE o.id = @order_id) = 'pending'
  AND (SELECT warehouse_id FROM orders WHERE id = @order_id) = 1, NULL
);
CALL bmad_trading.test_assert_true(
  'sp_place_order: decrements stock for each line',
  (SELECT quantity_on_hand FROM inventory WHERE warehouse_id = 1 AND product_id = 5) = @s5 - 2
  AND (SELECT quantity_on_hand FROM inventory WHERE warehouse_id = 1 AND product_id = 6) = @s6 - 1, NULL
);
CALL bmad_trading.test_assert_true(
  'sp_place_order: writes 2 lines at catalogue price with generated totals',
  (SELECT COUNT(*) FROM order_items WHERE order_id = @order_id) = 2
  AND (SELECT unit_price FROM order_items WHERE order_id = @order_id AND product_id = 5) = @p5
  AND (SELECT line_total FROM order_items WHERE order_id = @order_id AND product_id = 5) = ROUND(@p5 * 2, 2), NULL
);

-- Insufficient stock: whole order must roll back (no new order, no stock change).
CALL bmad_trading.test_expect_error(
  'sp_place_order: insufficient stock raises error 45001',
  'CALL sp_place_order(1, 1, 7, JSON_ARRAY(JSON_OBJECT(''product_id'', 5, ''quantity'', 1000000)), NULL, ''__AUTOTEST__'', @err_id, @err_num)',
  45001
);
CALL bmad_trading.test_assert_true(
  'sp_place_order: failed order leaves order count and stock unchanged',
  (SELECT COUNT(*) FROM orders) = @orders_before + 1
  AND (SELECT COUNT(*) FROM orders WHERE notes = '__AUTOTEST__') = 1
  AND (SELECT quantity_on_hand FROM inventory WHERE warehouse_id = 1 AND product_id = 5) = @s5 - 2, NULL
);

CALL bmad_trading.test_expect_error(
  'sp_place_order: empty items JSON raises error 45002',
  'CALL sp_place_order(1, 1, 7, JSON_ARRAY(), NULL, ''__AUTOTEST__'', @err_id, @err_num)',
  45002
);
CALL bmad_trading.test_expect_error(
  'sp_place_order: unknown customer raises error 45003',
  'CALL sp_place_order(999999, 1, 7, JSON_ARRAY(JSON_OBJECT(''product_id'', 5, ''quantity'', 1)), NULL, ''__AUTOTEST__'', @err_id, @err_num)',
  45003
);
CALL bmad_trading.test_expect_error(
  'sp_place_order: duplicate product line raises error 45002',
  'CALL sp_place_order(1, 1, 7, JSON_ARRAY(JSON_OBJECT(''product_id'', 5, ''quantity'', 1), JSON_OBJECT(''product_id'', 5, ''quantity'', 1)), NULL, ''__AUTOTEST__'', @err_id, @err_num)',
  45002
);

-- Cancel: stock returns to warehouse 1 and status becomes cancelled with audit trail.
CALL sp_cancel_order(@order_id, @restored_lines);

CALL bmad_trading.test_assert_true(
  'sp_cancel_order: reports the number of restored lines',
  @restored_lines = 2, CAST(@restored_lines AS CHAR)
);
CALL bmad_trading.test_assert_true(
  'sp_cancel_order: restores stock for every line',
  (SELECT quantity_on_hand FROM inventory WHERE warehouse_id = 1 AND product_id = 5) = @s5
  AND (SELECT quantity_on_hand FROM inventory WHERE warehouse_id = 1 AND product_id = 6) = @s6, NULL
);
CALL bmad_trading.test_assert_true(
  'sp_cancel_order: sets status cancelled and cancelled_at',
  (SELECT os.code FROM orders o JOIN order_statuses os ON os.id = o.status_id WHERE o.id = @order_id) = 'cancelled'
  AND (SELECT cancelled_at FROM orders WHERE id = @order_id) IS NOT NULL, NULL
);
CALL bmad_trading.test_assert_true(
  'sp_cancel_order: audit trigger records the cancelled status',
  (SELECT COUNT(*) FROM audit_log
   WHERE table_name = 'orders' AND record_id = @order_id
     AND JSON_UNQUOTE(JSON_EXTRACT(new_data, '$.status')) = 'cancelled') = 1, NULL
);

CALL bmad_trading.test_expect_error(
  'sp_cancel_order: cancelling twice raises error 45006',
  'CALL sp_cancel_order(@order_id, @err_lines)',
  45006
);
CALL bmad_trading.test_expect_error(
  'sp_cancel_order: unknown order raises error 45005',
  'CALL sp_cancel_order(999999999, @err_lines)',
  45005
);

-- Cleanup: remove the test order and its audit rows so repeated runs stay clean.
DELETE FROM audit_log WHERE table_name = 'orders' AND record_id = @order_id;
DELETE FROM orders WHERE id = @order_id;
