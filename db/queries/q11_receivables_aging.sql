-- Q11. How much money is outstanding on non-cancelled orders, by age?
-- Technique: CTE + conditional aggregation + window share. The as-of date is fixed
-- at 2026-12-16 so results are repeatable. balance_due = order total - paid payments.
WITH order_totals AS (
  SELECT
    o.id AS order_id,
    o.order_date,
    SUM(oi.line_total) AS order_total
  FROM orders o
  JOIN order_statuses os ON os.id = o.status_id AND os.code <> 'cancelled'
  JOIN order_items oi ON oi.order_id = o.id
  GROUP BY o.id, o.order_date
),
paid AS (
  SELECT p.order_id, SUM(p.amount) AS paid_amount
  FROM payments p
  JOIN payment_statuses ps ON ps.id = p.payment_status_id AND ps.code = 'paid'
  GROUP BY p.order_id
),
balances AS (
  SELECT
    ot.order_id,
    ot.order_date,
    ot.order_total - COALESCE(pd.paid_amount, 0) AS balance_due
  FROM order_totals ot
  LEFT JOIN paid pd ON pd.order_id = ot.order_id
),
aged AS (
  SELECT
    balance_due,
    CASE
      WHEN DATEDIFF('2026-12-16', DATE(order_date)) <= 30 THEN '0-30 days'
      WHEN DATEDIFF('2026-12-16', DATE(order_date)) <= 60 THEN '31-60 days'
      WHEN DATEDIFF('2026-12-16', DATE(order_date)) <= 90 THEN '61-90 days'
      ELSE '90+ days'
    END AS age_bucket
  FROM balances
  WHERE balance_due > 0
)
SELECT
  age_bucket,
  COUNT(*) AS orders_with_balance,
  SUM(balance_due) AS balance_due,
  ROUND(SUM(balance_due) / SUM(SUM(balance_due)) OVER () * 100, 2) AS share_percent
FROM aged
GROUP BY age_bucket
ORDER BY FIELD(age_bucket, '0-30 days', '31-60 days', '61-90 days', '90+ days');
