-- Q01. Who are the top 10 customers by completed revenue?
-- Technique: CTE + joins. Only completed orders count as revenue; open orders are
-- not earned yet and cancelled orders never were.
WITH completed AS (
  SELECT o.customer_id, COUNT(DISTINCT o.id) AS completed_orders, SUM(oi.line_total) AS revenue
  FROM orders o
  JOIN order_statuses os ON os.id = o.status_id AND os.code = 'completed'
  JOIN order_items oi ON oi.order_id = o.id
  GROUP BY o.customer_id
)
SELECT
  c.customer_code,
  COALESCE(c.company_name, CONCAT(c.contact_first_name, ' ', c.contact_last_name)) AS customer_name,
  c.customer_type,
  k.completed_orders,
  k.revenue
FROM completed k
JOIN customers c ON c.id = k.customer_id
ORDER BY k.revenue DESC, c.customer_code
LIMIT 10;
