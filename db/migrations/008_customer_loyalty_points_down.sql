-- 008_customer_loyalty_points_down.sql
-- Rolls back 008_customer_loyalty_points.sql. Loyalty point values are lost.
-- The view is first restored to its 006 definition so the column can be dropped.
CREATE OR REPLACE VIEW v_customer_lifetime_value AS
SELECT
  c.id AS customer_id,
  c.customer_code,
  c.customer_type,
  COALESCE(c.company_name, CONCAT(c.contact_first_name, ' ', c.contact_last_name)) AS customer_name,
  COUNT(o.id) AS completed_order_count,
  MIN(o.order_date) AS first_order_date,
  MAX(o.order_date) AS last_order_date,
  SUM(ot.order_total) AS lifetime_revenue,
  ROUND(SUM(ot.order_total) / COUNT(o.id), 2) AS avg_order_value
FROM customers c
JOIN orders o ON o.customer_id = c.id
JOIN order_statuses os ON os.id = o.status_id AND os.code = 'completed'
JOIN (
  SELECT order_id, SUM(line_total) AS order_total
  FROM order_items
  GROUP BY order_id
) ot ON ot.order_id = o.id
GROUP BY c.id;

ALTER TABLE customers
  DROP CHECK chk_customers_loyalty_points,
  DROP COLUMN loyalty_points;
