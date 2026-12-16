-- test_05_views.sql
-- The six reporting views: existence, definer security, row counts and math
-- consistency against the base tables.

CALL bmad_trading.test_assert_true(
  'views: exactly 6 reporting views exist in bmad_trading',
  (SELECT COUNT(*) FROM information_schema.views WHERE table_schema = 'bmad_trading') = 6, NULL
);
CALL bmad_trading.test_assert_true(
  'views: all 6 views use SQL SECURITY DEFINER',
  (SELECT COUNT(*) FROM information_schema.views
   WHERE table_schema = 'bmad_trading' AND security_type = 'DEFINER') = 6, NULL
);

CALL bmad_trading.test_assert_true('view: v_order_summary has rows', (SELECT COUNT(*) FROM v_order_summary) > 0, NULL);
CALL bmad_trading.test_assert_true('view: v_low_stock has rows', (SELECT COUNT(*) FROM v_low_stock) > 0, NULL);
CALL bmad_trading.test_assert_true('view: v_monthly_sales has rows', (SELECT COUNT(*) FROM v_monthly_sales) > 0, NULL);
CALL bmad_trading.test_assert_true('view: v_customer_lifetime_value has rows', (SELECT COUNT(*) FROM v_customer_lifetime_value) > 0, NULL);
CALL bmad_trading.test_assert_true('view: v_product_margin has rows', (SELECT COUNT(*) FROM v_product_margin) > 0, NULL);
CALL bmad_trading.test_assert_true('view: v_supplier_catalog has rows', (SELECT COUNT(*) FROM v_supplier_catalog) > 0, NULL);

CALL bmad_trading.test_assert_true(
  'view: v_order_summary order_total matches SUM(order_items.line_total)',
  (SELECT order_total FROM v_order_summary WHERE order_id = 1)
    = (SELECT SUM(line_total) FROM order_items WHERE order_id = 1), NULL
);
CALL bmad_trading.test_assert_true(
  'view: v_order_summary balance_due = order_total - paid_amount',
  NOT EXISTS (SELECT 1 FROM v_order_summary WHERE balance_due <> order_total - paid_amount), NULL
);
CALL bmad_trading.test_assert_true(
  'view: v_order_summary row count equals orders row count',
  (SELECT COUNT(*) FROM v_order_summary) = (SELECT COUNT(*) FROM orders), NULL
);
CALL bmad_trading.test_assert_true(
  'view: v_low_stock only contains rows at or below reorder level',
  NOT EXISTS (SELECT 1 FROM v_low_stock WHERE quantity_on_hand > reorder_level), NULL
);
CALL bmad_trading.test_assert_true(
  'view: v_monthly_sales revenue equals sum of non-cancelled line totals',
  (SELECT SUM(revenue) FROM v_monthly_sales) =
  (SELECT SUM(oi.line_total)
   FROM orders o
   JOIN order_statuses os ON os.id = o.status_id AND os.code <> 'cancelled'
   JOIN order_items oi ON oi.order_id = o.id), NULL
);
CALL bmad_trading.test_assert_true(
  'view: v_customer_lifetime_value exposes loyalty_points and matches completed revenue',
  (SELECT COUNT(*) FROM information_schema.columns
   WHERE table_schema = 'bmad_trading' AND table_name = 'v_customer_lifetime_value'
     AND column_name = 'loyalty_points') = 1
  AND (SELECT SUM(lifetime_revenue) FROM v_customer_lifetime_value)
    = (SELECT SUM(completed_revenue) FROM v_monthly_sales), NULL
);
CALL bmad_trading.test_assert_true(
  'view: v_customer_lifetime_value has no zero or negative order counts',
  NOT EXISTS (SELECT 1 FROM v_customer_lifetime_value WHERE completed_order_count < 1), NULL
);
CALL bmad_trading.test_assert_true(
  'view: v_product_margin margin_amount = unit_price - cost_price',
  NOT EXISTS (SELECT 1 FROM v_product_margin WHERE margin_amount <> unit_price - cost_price), NULL
);
CALL bmad_trading.test_assert_true(
  'view: v_supplier_catalog product counts sum to product_suppliers rows',
  (SELECT SUM(product_count) FROM v_supplier_catalog) = (SELECT COUNT(*) FROM product_suppliers), NULL
);
