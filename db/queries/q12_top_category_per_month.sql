-- Q12. Which product category had the highest completed revenue each month?
-- Technique: RANK() OVER (PARTITION BY month ORDER BY revenue DESC), filtered to
-- rank 1 in an outer query. Ties (same revenue) both appear with rank 1.
WITH category_month AS (
  SELECT
    DATE_FORMAT(o.order_date, '%Y-%m') AS sales_month,
    pc.name AS category_name,
    SUM(oi.line_total) AS revenue
  FROM order_items oi
  JOIN orders o ON o.id = oi.order_id
  JOIN order_statuses os ON os.id = o.status_id AND os.code = 'completed'
  JOIN products p ON p.id = oi.product_id
  JOIN product_categories pc ON pc.id = p.category_id
  GROUP BY DATE_FORMAT(o.order_date, '%Y-%m'), pc.name
),
ranked AS (
  SELECT
    sales_month,
    category_name,
    revenue,
    RANK() OVER (PARTITION BY sales_month ORDER BY revenue DESC) AS rnk
  FROM category_month
)
SELECT sales_month, category_name AS top_category, revenue
FROM ranked
WHERE rnk = 1
ORDER BY sales_month;
