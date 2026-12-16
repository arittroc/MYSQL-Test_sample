-- Q06. Which completed orders are larger than that customer's average order?
-- Technique: window AVG() OVER (PARTITION BY customer_id) compared with each order.
WITH order_totals AS (
  SELECT
    o.id AS order_id,
    o.order_number,
    o.customer_id,
    o.order_date,
    SUM(oi.line_total) AS order_total
  FROM orders o
  JOIN order_statuses os ON os.id = o.status_id AND os.code = 'completed'
  JOIN order_items oi ON oi.order_id = o.id
  GROUP BY o.id, o.order_number, o.customer_id, o.order_date
),
with_customer_avg AS (
  SELECT
    ot.*,
    AVG(order_total) OVER (PARTITION BY customer_id) AS customer_avg_order
  FROM order_totals ot
)
SELECT
  c.customer_code,
  w.order_number,
  w.order_date,
  w.order_total,
  ROUND(w.customer_avg_order, 2) AS customer_avg_order
FROM with_customer_avg w
JOIN customers c ON c.id = w.customer_id
WHERE w.order_total > w.customer_avg_order
ORDER BY w.order_total DESC
LIMIT 20;
