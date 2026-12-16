-- test_02_seed_integrity.sql
-- Sanity checks on the seeded data: reference rows, orphan-free relationships,
-- deterministic invariants and the loyalty points formula.

CALL bmad_trading.test_assert_true(
  'seed: five order statuses exist',
  (SELECT COUNT(*) FROM order_statuses) = 5, NULL
);
CALL bmad_trading.test_assert_true(
  'seed: four payment statuses and four payment methods exist',
  (SELECT COUNT(*) FROM payment_statuses) = 4 AND (SELECT COUNT(*) FROM payment_methods) = 4, NULL
);
CALL bmad_trading.test_assert_true(
  'seed: at least 3,000 orders and 100 employees exist',
  (SELECT COUNT(*) FROM orders) >= 3000 AND (SELECT COUNT(*) FROM employees) >= 100, NULL
);
CALL bmad_trading.test_assert_true(
  'seed: every order has at least one order item',
  NOT EXISTS (SELECT 1 FROM orders o LEFT JOIN order_items oi ON oi.order_id = o.id WHERE oi.id IS NULL),
  NULL
);
CALL bmad_trading.test_assert_true(
  'seed: no inventory row has negative stock',
  NOT EXISTS (SELECT 1 FROM inventory WHERE quantity_on_hand < 0), NULL
);
CALL bmad_trading.test_assert_true(
  'seed: order numbers are unique',
  (SELECT COUNT(*) FROM orders) = (SELECT COUNT(DISTINCT order_number) FROM orders), NULL
);
CALL bmad_trading.test_assert_true(
  'seed: payment references are unique',
  (SELECT COUNT(*) FROM payments WHERE reference IS NOT NULL)
    = (SELECT COUNT(DISTINCT reference) FROM payments WHERE reference IS NOT NULL),
  NULL
);
CALL bmad_trading.test_assert_true(
  'seed: inventory has one row per warehouse and product',
  (SELECT COUNT(*) FROM inventory) = (SELECT COUNT(*) FROM warehouses) * (SELECT COUNT(*) FROM products),
  NULL
);
CALL bmad_trading.test_assert_true(
  'seed: every product has at least one supplier link',
  NOT EXISTS (SELECT 1 FROM products p LEFT JOIN product_suppliers ps ON ps.product_id = p.id WHERE ps.id IS NULL),
  NULL
);
CALL bmad_trading.test_assert_true(
  'seed: product attributes are valid JSON',
  NOT EXISTS (SELECT 1 FROM products WHERE attributes IS NOT NULL AND JSON_VALID(attributes) = 0), NULL
);
CALL bmad_trading.test_assert_true(
  'seed: price_history rows always change the price',
  NOT EXISTS (SELECT 1 FROM price_history WHERE old_price = new_price), NULL
);
CALL bmad_trading.test_assert_true(
  'seed: customers.loyalty_points equals FLOOR(completed lifetime revenue / 10)',
  NOT EXISTS (
    SELECT 1
    FROM customers c
    JOIN v_customer_lifetime_value v ON v.customer_id = c.id
    WHERE c.loyalty_points <> FLOOR(v.lifetime_revenue / 10)
  ),
  NULL
);
CALL bmad_trading.test_assert_true(
  'seed: order counter is ahead of every existing order',
  (SELECT next_value FROM code_sequences WHERE name = 'order') > (SELECT MAX(id) FROM orders),
  NULL
);
CALL bmad_trading.test_assert_true(
  'seed: every cancelled order has cancelled_at set',
  NOT EXISTS (
    SELECT 1
    FROM orders o
    JOIN order_statuses os ON os.id = o.status_id
    WHERE os.code = 'cancelled' AND o.cancelled_at IS NULL
  ),
  NULL
);
