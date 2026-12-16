-- Q05. How did completed revenue change month over month?
-- Technique: LAG() window function reads the previous month on the same row.
-- The first month has NULL growth because there is no previous month.
WITH monthly AS (
  SELECT DATE_FORMAT(o.order_date, '%Y-%m') AS sales_month, SUM(oi.line_total) AS revenue
  FROM orders o
  JOIN order_statuses os ON os.id = o.status_id AND os.code = 'completed'
  JOIN order_items oi ON oi.order_id = o.id
  GROUP BY DATE_FORMAT(o.order_date, '%Y-%m')
),
growth AS (
  SELECT
    sales_month,
    revenue,
    LAG(revenue) OVER (ORDER BY sales_month) AS previous_month_revenue
  FROM monthly
)
SELECT
  sales_month,
  revenue,
  previous_month_revenue,
  CASE
    WHEN previous_month_revenue IS NULL OR previous_month_revenue = 0 THEN NULL
    ELSE ROUND((revenue - previous_month_revenue) / previous_month_revenue * 100, 2)
  END AS mom_growth_percent
FROM growth
ORDER BY sales_month;
