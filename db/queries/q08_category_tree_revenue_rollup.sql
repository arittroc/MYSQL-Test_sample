-- Q08. How does completed revenue roll up from leaf categories to top-level categories?
-- Technique: recursive CTE walks each category up to its top-level parent; a window
-- SUM(SUM(...)) OVER () then turns the totals into percentage shares.
WITH RECURSIVE category_tree AS (
  SELECT id, name AS root_name
  FROM product_categories
  WHERE parent_id IS NULL
  UNION ALL
  SELECT c.id, ct.root_name
  FROM product_categories c
  JOIN category_tree ct ON c.parent_id = ct.id
),
category_sales AS (
  SELECT p.category_id, SUM(oi.line_total) AS revenue
  FROM order_items oi
  JOIN orders o ON o.id = oi.order_id
  JOIN order_statuses os ON os.id = o.status_id AND os.code = 'completed'
  JOIN products p ON p.id = oi.product_id
  GROUP BY p.category_id
),
root_sales AS (
  SELECT ct.root_name, COALESCE(SUM(cs.revenue), 0) AS revenue
  FROM category_tree ct
  LEFT JOIN category_sales cs ON cs.category_id = ct.id
  GROUP BY ct.root_name
)
SELECT
  root_name,
  revenue,
  ROUND(revenue / NULLIF(SUM(revenue) OVER (), 0) * 100, 2) AS share_percent
FROM root_sales
ORDER BY revenue DESC;
