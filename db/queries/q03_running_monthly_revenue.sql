-- Q03. How does non-cancelled revenue accumulate month by month?
-- Technique: window function SUM() OVER (ORDER BY ...) for a running total.
WITH monthly AS (
  SELECT DATE_FORMAT(o.order_date, '%Y-%m') AS sales_month, SUM(oi.line_total) AS revenue
  FROM orders o
  JOIN order_statuses os ON os.id = o.status_id AND os.code <> 'cancelled'
  JOIN order_items oi ON oi.order_id = o.id
  GROUP BY DATE_FORMAT(o.order_date, '%Y-%m')
)
SELECT
  sales_month,
  revenue,
  SUM(revenue) OVER (ORDER BY sales_month) AS running_revenue
FROM monthly
ORDER BY sales_month;
