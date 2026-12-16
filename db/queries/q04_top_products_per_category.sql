-- Q04. What are the top 3 products by completed revenue in each category?
-- Technique: ROW_NUMBER() OVER (PARTITION BY category ORDER BY revenue DESC),
-- filtered in an outer query (window functions cannot be used in WHERE directly).
WITH product_sales AS (
  SELECT
    p.id AS product_id,
    p.name AS product_name,
    p.category_id,
    SUM(oi.quantity) AS units_sold,
    SUM(oi.line_total) AS revenue
  FROM order_items oi
  JOIN orders o ON o.id = oi.order_id
  JOIN order_statuses os ON os.id = o.status_id AND os.code = 'completed'
  JOIN products p ON p.id = oi.product_id
  GROUP BY p.id, p.name, p.category_id
),
ranked AS (
  SELECT
    pc.name AS category_name,
    ps.product_name,
    ps.units_sold,
    ps.revenue,
    ROW_NUMBER() OVER (PARTITION BY ps.category_id ORDER BY ps.revenue DESC, ps.product_id) AS rn
  FROM product_sales ps
  JOIN product_categories pc ON pc.id = ps.category_id
)
SELECT category_name, rn AS category_rank, product_name, units_sold, revenue
FROM ranked
WHERE rn <= 3
ORDER BY category_name, category_rank;
