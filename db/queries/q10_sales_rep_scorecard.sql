-- Q10. How does each active sales rep rank on completed revenue?
-- Technique: LEFT JOINs keep reps with zero completed orders; RANK() orders them.
WITH rep_sales AS (
  SELECT
    e.id AS employee_id,
    CONCAT(e.first_name, ' ', e.last_name) AS rep_name,
    e.job_title,
    COUNT(DISTINCT CASE WHEN os.code = 'completed' THEN o.id END) AS completed_orders,
    COALESCE(SUM(oi.line_total), 0) AS revenue
  FROM employees e
  JOIN departments d ON d.id = e.department_id AND d.name = 'Sales'
  LEFT JOIN orders o ON o.sales_rep_id = e.id
  LEFT JOIN order_statuses os ON os.id = o.status_id
  LEFT JOIN order_items oi ON oi.order_id = o.id AND os.code = 'completed'
  WHERE e.is_active = 1
  GROUP BY e.id, rep_name, e.job_title
)
SELECT
  rep_name,
  job_title,
  completed_orders,
  revenue,
  RANK() OVER (ORDER BY revenue DESC) AS revenue_rank,
  ROUND(revenue / NULLIF(completed_orders, 0), 2) AS avg_order_value
FROM rep_sales
ORDER BY revenue_rank, rep_name;
