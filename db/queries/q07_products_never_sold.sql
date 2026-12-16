-- Q07. Which products have never appeared on any order?
-- Technique: NOT EXISTS anti-join. Useful before a catalogue cleanup.
SELECT
  p.sku,
  p.name AS product_name,
  pc.name AS category_name,
  p.unit_price,
  p.is_active
FROM products p
JOIN product_categories pc ON pc.id = p.category_id
WHERE NOT EXISTS (
  SELECT 1 FROM order_items oi WHERE oi.product_id = p.id
)
ORDER BY p.sku;
