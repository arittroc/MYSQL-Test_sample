-- 008_customer_loyalty_points.sql
-- Adds customers.loyalty_points safely to a populated table in three steps:
--   1. ADD COLUMN nullable (no long lock on existing rows, old application keeps working),
--   2. backfill from completed orders (1 point per 10 INR of completed line totals),
--   3. tighten to NOT NULL DEFAULT 0 plus a CHECK.
-- Then refreshes v_customer_lifetime_value so the report includes the new column.
-- Reversible by 008_customer_loyalty_points_down.sql (which loses point values).
-- Depends on 002_customers, 004_sales, 001_foundation (order_statuses), 006_programmability.

-- Step 1: nullable column, no constraint yet.
ALTER TABLE customers
  ADD COLUMN loyalty_points INT NULL AFTER is_active;

-- Step 2: backfill existing customers from their completed orders.
UPDATE customers c
JOIN (
  SELECT o.customer_id, FLOOR(SUM(oi.line_total) / 10) AS points
  FROM orders o
  JOIN order_statuses os ON os.id = o.status_id AND os.code = 'completed'
  JOIN order_items oi ON oi.order_id = o.id
  GROUP BY o.customer_id
) t ON t.customer_id = c.id
SET c.loyalty_points = t.points;

-- Customers without completed orders start at zero.
UPDATE customers SET loyalty_points = 0 WHERE loyalty_points IS NULL;

-- Step 3: now that every row has a value, enforce NOT NULL, DEFAULT and CHECK.
ALTER TABLE customers
  MODIFY COLUMN loyalty_points INT NOT NULL DEFAULT 0,
  ADD CONSTRAINT chk_customers_loyalty_points CHECK (loyalty_points >= 0);

-- Expose the new column to the reporting view (same definition as 006 plus loyalty_points).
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
  ROUND(SUM(ot.order_total) / COUNT(o.id), 2) AS avg_order_value,
  c.loyalty_points
FROM customers c
JOIN orders o ON o.customer_id = c.id
JOIN order_statuses os ON os.id = o.status_id AND os.code = 'completed'
JOIN (
  SELECT order_id, SUM(line_total) AS order_total
  FROM order_items
  GROUP BY order_id
) ot ON ot.order_id = o.id
GROUP BY c.id;
