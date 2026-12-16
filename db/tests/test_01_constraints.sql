-- test_01_constraints.sql
-- Schema guarantees: CHECK, UNIQUE, FK, generated column and the loyalty constraint.
-- Runs in one transaction and removes its scratch order before COMMIT so assertions
-- recorded in bmad_test.results persist while no test data stays in bmad_trading.

START TRANSACTION;

CALL bmad_trading.test_assert_true(
  'schema: 19 application tables exist',
  (SELECT COUNT(*) FROM information_schema.tables
   WHERE table_schema = 'bmad_trading' AND table_type = 'BASE TABLE'
     AND table_name <> 'schema_migrations') = 19,
  NULL
);

CALL bmad_trading.test_assert_true(
  'schema: order_items.line_total is a STORED generated column',
  (SELECT COUNT(*) FROM information_schema.columns
   WHERE table_schema = 'bmad_trading' AND table_name = 'order_items'
     AND column_name = 'line_total' AND extra LIKE '%GENERATED%' AND extra LIKE '%STORED%'
     AND generation_expression IS NOT NULL) = 1,
  NULL
);

CALL bmad_trading.test_assert_true(
  'schema: tables use utf8mb4 and InnoDB',
  (SELECT COUNT(*) FROM information_schema.tables
   WHERE table_schema = 'bmad_trading' AND table_type = 'BASE TABLE'
     AND table_name <> 'schema_migrations'
     AND table_collation LIKE 'utf8mb4%' AND engine = 'InnoDB') = 19,
  NULL
);

CALL bmad_trading.test_expect_error(
  'CHECK: products.unit_price rejects a negative price',
  'INSERT INTO products (sku, name, category_id, unit_price, cost_price) VALUES (''__TEST-NEG'', ''Negative price item'', 7, -1.00, 1.00)',
  3819
);

CALL bmad_trading.test_expect_error(
  'UNIQUE: duplicate product SKU is rejected',
  'INSERT INTO products (sku, name, category_id, unit_price, cost_price) VALUES (''SKU-00001'', ''Duplicate SKU item'', 7, 10.00, 5.00)',
  1062
);

CALL bmad_trading.test_expect_error(
  'CHECK: business customer needs a company name',
  'INSERT INTO customers (customer_code, customer_type, contact_first_name, contact_last_name, email) VALUES (''__TEST-B'', ''business'', ''A'', ''B'', ''__test_b@customer.example'')',
  3819
);

-- Scratch order in the transaction so line checks have a parent row.
INSERT INTO orders (order_number, customer_id, status_id, warehouse_id, notes)
VALUES ('__TEST-ORD-01', 1, 1, 1, '__AUTOTEST__');
SET @test_order_id = LAST_INSERT_ID();

CALL bmad_trading.test_expect_error(
  'CHECK: order_items.quantity must be greater than 0',
  'INSERT INTO order_items (order_id, product_id, quantity, unit_price) VALUES (@test_order_id, 1, 0, 10.00)',
  3819
);

CALL bmad_trading.test_expect_error(
  'CHECK: order_items.discount_percent must be between 0 and 100',
  'INSERT INTO order_items (order_id, product_id, quantity, unit_price, discount_percent) VALUES (@test_order_id, 1, 1, 10.00, 150.00)',
  3819
);

CALL bmad_trading.test_expect_error(
  'CHECK: order_items.unit_price rejects a negative price',
  'INSERT INTO order_items (order_id, product_id, quantity, unit_price) VALUES (@test_order_id, 1, 1, -5.00)',
  3819
);

CALL bmad_trading.test_expect_error(
  'FK: order with an unknown customer is rejected',
  'INSERT INTO orders (order_number, customer_id, status_id, warehouse_id) VALUES (''__TEST-ORD-FK'', 999999, 1, 1)',
  1452
);

CALL bmad_trading.test_expect_error(
  'CHECK: customers.loyalty_points rejects a negative value',
  'UPDATE customers SET loyalty_points = -1 WHERE id = 1',
  3819
);

-- Generated column: 3 x 10.00 with 10% discount = 27.00.
INSERT INTO order_items (order_id, product_id, quantity, unit_price, discount_percent)
VALUES (@test_order_id, 1, 3, 10.00, 10.00);

CALL bmad_trading.test_assert_true(
  'generated: line_total = quantity * unit_price * (1 - discount/100)',
  (SELECT line_total FROM order_items WHERE order_id = @test_order_id AND product_id = 1) = 27.00,
  NULL
);

CALL bmad_trading.test_expect_error(
  'UNIQUE: same product twice in one order is rejected',
  'INSERT INTO order_items (order_id, product_id, quantity, unit_price) VALUES (@test_order_id, 1, 1, 10.00)',
  1062
);

-- Remove the scratch order (order_items cascade) before keeping the assertions.
DELETE FROM orders WHERE id = @test_order_id;
COMMIT;
