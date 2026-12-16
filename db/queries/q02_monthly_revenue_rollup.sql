-- Q02. What is completed revenue per year, per month, and in total?
-- Technique: GROUP BY ... WITH ROLLUP. Rows with a NULL month are year totals;
-- the row with NULL year and month is the grand total.
SELECT
  YEAR(o.order_date) AS year_no,
  MONTH(o.order_date) AS month_no,
  COUNT(DISTINCT o.id) AS completed_orders,
  SUM(oi.line_total) AS revenue
FROM orders o
JOIN order_statuses os ON os.id = o.status_id AND os.code = 'completed'
JOIN order_items oi ON oi.order_id = o.id
GROUP BY year_no, month_no WITH ROLLUP;
