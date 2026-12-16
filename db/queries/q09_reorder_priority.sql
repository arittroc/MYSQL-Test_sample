-- Q09. Which low-stock items need reordering first, based on recent sales speed?
-- Technique: CTE + LEFT JOIN + scalar arithmetic. The as-of date is fixed at
-- 2026-12-16 so results are repeatable; stock_cover_days = stock / average daily
-- units sold in the previous 90 days. NULL cover means no sales in that window.
WITH sold_90d AS (
  SELECT oi.product_id, SUM(oi.quantity) AS units_90d
  FROM order_items oi
  JOIN orders o ON o.id = oi.order_id
  JOIN order_statuses os ON os.id = o.status_id AND os.code <> 'cancelled'
  WHERE o.order_date >= '2026-09-18' AND o.order_date < '2026-12-17'
  GROUP BY oi.product_id
)
SELECT
  w.code AS warehouse_code,
  p.sku,
  p.name AS product_name,
  i.quantity_on_hand,
  i.reorder_level,
  COALESCE(s.units_90d, 0) AS units_sold_90d,
  ROUND(COALESCE(s.units_90d, 0) / 90, 2) AS avg_daily_units,
  CASE
    WHEN COALESCE(s.units_90d, 0) = 0 THEN NULL
    ELSE ROUND(i.quantity_on_hand / (s.units_90d / 90), 1)
  END AS stock_cover_days
FROM inventory i
JOIN warehouses w ON w.id = i.warehouse_id
JOIN products p ON p.id = i.product_id
LEFT JOIN sold_90d s ON s.product_id = i.product_id
WHERE p.is_active = 1
  AND p.discontinued_at IS NULL
  AND i.quantity_on_hand <= i.reorder_level
ORDER BY
  (CASE WHEN COALESCE(s.units_90d, 0) = 0 THEN 1 ELSE 0 END),
  (CASE WHEN COALESCE(s.units_90d, 0) = 0 THEN NULL
        ELSE i.quantity_on_hand / (s.units_90d / 90) END) ASC,
  w.code,
  p.sku;
