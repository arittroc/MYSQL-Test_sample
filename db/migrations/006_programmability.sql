-- 006_programmability.sql
-- Six reporting views, two transactional stored procedures and three triggers.
-- Reversible by 006_programmability_down.sql. Depends on migrations 001-005.

-- ---------------------------------------------------------------------------
-- Views
-- Views are SQL SECURITY DEFINER (the MySQL default) so report_ro_user can read
-- reports without any privilege on the base tables.
-- ---------------------------------------------------------------------------

-- One row per order with money totals derived from order_items and paid amounts.
CREATE OR REPLACE VIEW v_order_summary AS
SELECT
  o.id AS order_id,
  o.order_number,
  o.order_date,
  c.id AS customer_id,
  c.customer_code,
  COALESCE(c.company_name, CONCAT(c.contact_first_name, ' ', c.contact_last_name)) AS customer_name,
  CONCAT(e.first_name, ' ', e.last_name) AS sales_rep_name,
  os.code AS status_code,
  os.label AS status_label,
  w.code AS warehouse_code,
  COALESCE(li.line_count, 0) AS line_count,
  COALESCE(li.units_ordered, 0) AS units_ordered,
  COALESCE(li.order_total, 0.00) AS order_total,
  COALESCE(pay.paid_amount, 0.00) AS paid_amount,
  COALESCE(li.order_total, 0.00) - COALESCE(pay.paid_amount, 0.00) AS balance_due
FROM orders o
JOIN customers c ON c.id = o.customer_id
JOIN order_statuses os ON os.id = o.status_id
JOIN warehouses w ON w.id = o.warehouse_id
LEFT JOIN employees e ON e.id = o.sales_rep_id
LEFT JOIN (
  SELECT order_id, COUNT(*) AS line_count, SUM(quantity) AS units_ordered,
         SUM(line_total) AS order_total
  FROM order_items
  GROUP BY order_id
) li ON li.order_id = o.id
LEFT JOIN (
  SELECT p.order_id, SUM(p.amount) AS paid_amount
  FROM payments p
  JOIN payment_statuses ps ON ps.id = p.payment_status_id AND ps.code = 'paid'
  GROUP BY p.order_id
) pay ON pay.order_id = o.id;

-- Active products whose stock is at or below the reorder level, worst shortage first.
CREATE OR REPLACE VIEW v_low_stock AS
SELECT
  i.id AS inventory_id,
  w.code AS warehouse_code,
  w.name AS warehouse_name,
  p.id AS product_id,
  p.sku,
  p.name AS product_name,
  pc.name AS category_name,
  i.quantity_on_hand,
  i.reorder_level,
  GREATEST(i.reorder_level - i.quantity_on_hand, 0) AS shortage,
  i.updated_at
FROM inventory i
JOIN warehouses w ON w.id = i.warehouse_id
JOIN products p ON p.id = i.product_id
JOIN product_categories pc ON pc.id = p.category_id
WHERE p.is_active = 1
  AND p.discontinued_at IS NULL
  AND i.quantity_on_hand <= i.reorder_level;

-- Monthly sales from non-cancelled orders. revenue = booked value (all open and closed
-- orders); completed_revenue = only completed orders. Cancelled orders are excluded.
CREATE OR REPLACE VIEW v_monthly_sales AS
SELECT
  DATE_FORMAT(o.order_date, '%Y-%m') AS sales_month,
  COUNT(DISTINCT o.id) AS order_count,
  SUM(oi.quantity) AS units_sold,
  SUM(oi.line_total) AS revenue,
  SUM(CASE WHEN os.code = 'completed' THEN oi.line_total ELSE 0.00 END) AS completed_revenue
FROM orders o
JOIN order_statuses os ON os.id = o.status_id AND os.code <> 'cancelled'
JOIN order_items oi ON oi.order_id = o.id
GROUP BY DATE_FORMAT(o.order_date, '%Y-%m');

-- Lifetime value per customer from completed orders only: open orders are not revenue
-- yet and cancelled orders never were.
CREATE OR REPLACE VIEW v_customer_lifetime_value AS
SELECT
  c.id AS customer_id,
  c.customer_code,
  c.customer_type,
  COALESCE(c.company_name, CONCAT(c.contact_first_name, ' ', c.contact_last_name)) AS customer_name,
  COUNT(o.id) AS completed_order_count,
  MIN(o.order_date) AS first_order_date,
  MAX(o.order_date) AS last_order_date,
  SUM(ot.order_total) AS lifetime_revenue,
  ROUND(SUM(ot.order_total) / COUNT(o.id), 2) AS avg_order_value
FROM customers c
JOIN orders o ON o.customer_id = c.id
JOIN order_statuses os ON os.id = o.status_id AND os.code = 'completed'
JOIN (
  SELECT order_id, SUM(line_total) AS order_total
  FROM order_items
  GROUP BY order_id
) ot ON ot.order_id = o.id
GROUP BY c.id;

-- Price, cost and margin per product. margin_percent is NULL when price is zero
-- instead of dividing by zero.
CREATE OR REPLACE VIEW v_product_margin AS
SELECT
  p.id AS product_id,
  p.sku,
  p.name AS product_name,
  pc.name AS category_name,
  p.unit_price,
  p.cost_price,
  ROUND(p.unit_price - p.cost_price, 2) AS margin_amount,
  CASE
    WHEN p.unit_price = 0 THEN NULL
    ELSE ROUND((p.unit_price - p.cost_price) / p.unit_price * 100, 2)
  END AS margin_percent,
  p.is_active,
  p.discontinued_at
FROM products p
JOIN product_categories pc ON pc.id = p.category_id;

-- Supplier scorecard: catalogue size, preferred links, average price and lead time.
CREATE OR REPLACE VIEW v_supplier_catalog AS
SELECT
  s.id AS supplier_id,
  s.supplier_code,
  s.company_name AS supplier_name,
  s.city,
  s.is_active,
  COUNT(ps.id) AS product_count,
  COALESCE(SUM(ps.is_preferred), 0) AS preferred_product_count,
  ROUND(AVG(ps.supplier_price), 2) AS avg_supplier_price,
  ROUND(AVG(ps.lead_time_days), 1) AS avg_lead_time_days
FROM suppliers s
LEFT JOIN product_suppliers ps ON ps.supplier_id = s.id
GROUP BY s.id;

-- ---------------------------------------------------------------------------
-- Triggers
-- ---------------------------------------------------------------------------

DELIMITER $$

-- Keep a price-change history row whenever a product's unit_price changes.
CREATE TRIGGER trg_products_price_history
AFTER UPDATE ON products
FOR EACH ROW
BEGIN
  IF NEW.unit_price <> OLD.unit_price THEN
    INSERT INTO price_history (product_id, old_price, new_price, changed_by)
    VALUES (OLD.id, OLD.unit_price, NEW.unit_price, CURRENT_USER());
  END IF;
END$$

-- Record every order status change with before/after status codes as JSON.
CREATE TRIGGER trg_orders_audit_status
AFTER UPDATE ON orders
FOR EACH ROW
BEGIN
  DECLARE v_old_code VARCHAR(20);
  DECLARE v_new_code VARCHAR(20);
  IF NEW.status_id <> OLD.status_id THEN
    SELECT code INTO v_old_code FROM order_statuses WHERE id = OLD.status_id;
    SELECT code INTO v_new_code FROM order_statuses WHERE id = NEW.status_id;
    INSERT INTO audit_log (table_name, record_id, action, old_data, new_data, changed_by)
    VALUES (
      'orders', NEW.id, 'UPDATE',
      JSON_OBJECT('status', v_old_code), JSON_OBJECT('status', v_new_code),
      CURRENT_USER()
    );
  END IF;
END$$

-- Give a clear error before the CHECK constraint fires when stock would go negative.
CREATE TRIGGER trg_inventory_block_negative
BEFORE UPDATE ON inventory
FOR EACH ROW
BEGIN
  IF NEW.quantity_on_hand < 0 THEN
    SIGNAL SQLSTATE '45000'
      SET MYSQL_ERRNO = 45010,
          MESSAGE_TEXT = 'Inventory quantity_on_hand cannot be negative';
  END IF;
END$$

-- ---------------------------------------------------------------------------
-- Stored procedures
-- Custom error numbers (SQLSTATE 45000):
--   45001 insufficient stock / missing inventory row
--   45002 invalid or empty items payload (or duplicate product lines)
--   45003 unknown inactive customer/warehouse/product/rep/address
--   45005 order not found (cancel)
--   45006 order cannot be cancelled in its current status
-- ---------------------------------------------------------------------------

-- Place an order atomically: lock stock rows, check them, write order + lines and
-- decrement stock. Any error rolls the whole transaction back.
CREATE PROCEDURE sp_place_order(
  IN p_customer_id BIGINT UNSIGNED,
  IN p_warehouse_id BIGINT UNSIGNED,
  IN p_sales_rep_id BIGINT UNSIGNED,
  IN p_items JSON,
  IN p_shipping_address_id BIGINT UNSIGNED,
  IN p_notes VARCHAR(500),
  OUT p_order_id BIGINT UNSIGNED,
  OUT p_order_number VARCHAR(24)
)
BEGIN
  DECLARE v_status_id BIGINT UNSIGNED;
  DECLARE v_seq INT UNSIGNED;
  DECLARE v_order_date DATETIME;
  DECLARE v_line_count INT;
  DECLARE v_idx INT DEFAULT 0;
  DECLARE v_product_id BIGINT UNSIGNED;
  DECLARE v_quantity INT;
  DECLARE v_available INT;
  DECLARE v_found TINYINT DEFAULT 1;
  DECLARE v_msg VARCHAR(128);

  -- Roll back on any SQL error (including our SIGNALs) and pass the error to the caller.
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;
  DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_found = 0;

  IF p_items IS NULL OR JSON_VALID(p_items) = 0
     OR JSON_TYPE(p_items) <> 'ARRAY' OR JSON_LENGTH(p_items) = 0 THEN
    SIGNAL SQLSTATE '45000'
      SET MYSQL_ERRNO = 45002, MESSAGE_TEXT = 'p_items must be a non-empty JSON array';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM customers WHERE id = p_customer_id AND is_active = 1) THEN
    SIGNAL SQLSTATE '45000'
      SET MYSQL_ERRNO = 45003, MESSAGE_TEXT = 'Customer not found or inactive';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM warehouses WHERE id = p_warehouse_id AND is_active = 1) THEN
    SIGNAL SQLSTATE '45000'
      SET MYSQL_ERRNO = 45003, MESSAGE_TEXT = 'Warehouse not found or inactive';
  END IF;

  IF p_sales_rep_id IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM employees WHERE id = p_sales_rep_id) THEN
    SIGNAL SQLSTATE '45000'
      SET MYSQL_ERRNO = 45003, MESSAGE_TEXT = 'Sales rep not found';
  END IF;

  IF p_shipping_address_id IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM customer_addresses
                     WHERE id = p_shipping_address_id AND customer_id = p_customer_id) THEN
    SIGNAL SQLSTATE '45000'
      SET MYSQL_ERRNO = 45003, MESSAGE_TEXT = 'Shipping address does not belong to the customer';
  END IF;

  START TRANSACTION;

  -- Order number: lock the counter row so two concurrent calls cannot get the same number.
  SELECT next_value INTO v_seq FROM code_sequences WHERE name = 'order' FOR UPDATE;
  UPDATE code_sequences SET next_value = next_value + 1 WHERE name = 'order';
  SET v_order_date = NOW();
  SET p_order_number = CONCAT('ORD-', DATE_FORMAT(v_order_date, '%Y%m'), '-', LPAD(v_seq, 6, '0'));

  SELECT id INTO v_status_id FROM order_statuses WHERE code = 'pending';

  INSERT INTO orders (order_number, customer_id, sales_rep_id, status_id, warehouse_id,
                      shipping_address_id, order_date, notes)
  VALUES (p_order_number, p_customer_id, p_sales_rep_id, v_status_id, p_warehouse_id,
          p_shipping_address_id, v_order_date, p_notes);
  SET p_order_id = LAST_INSERT_ID();

  -- Lock and update one line at a time. Locking inventory rows with FOR UPDATE makes a
  -- second concurrent order wait until this transaction commits or rolls back.
  SET v_line_count = JSON_LENGTH(p_items);
  WHILE v_idx < v_line_count DO
    SET v_product_id = CAST(JSON_UNQUOTE(JSON_EXTRACT(p_items, CONCAT('$[', v_idx, '].product_id'))) AS UNSIGNED);
    SET v_quantity = CAST(JSON_UNQUOTE(JSON_EXTRACT(p_items, CONCAT('$[', v_idx, '].quantity'))) AS SIGNED);

    IF v_product_id IS NULL OR v_quantity IS NULL OR v_quantity <= 0 THEN
      SIGNAL SQLSTATE '45000'
        SET MYSQL_ERRNO = 45002, MESSAGE_TEXT = 'Each item needs product_id and a quantity greater than 0';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM products
                   WHERE id = v_product_id AND is_active = 1 AND discontinued_at IS NULL) THEN
      SIGNAL SQLSTATE '45000'
        SET MYSQL_ERRNO = 45003, MESSAGE_TEXT = 'Product not found or not active';
    END IF;

    IF EXISTS (SELECT 1 FROM order_items WHERE order_id = p_order_id AND product_id = v_product_id) THEN
      SIGNAL SQLSTATE '45000'
        SET MYSQL_ERRNO = 45002, MESSAGE_TEXT = 'Duplicate product_id in p_items';
    END IF;

    SET v_found = 1;
    SELECT quantity_on_hand INTO v_available
    FROM inventory
    WHERE warehouse_id = p_warehouse_id AND product_id = v_product_id
    FOR UPDATE;
    IF v_found = 0 THEN
      -- SIGNAL accepts a variable, not an expression, so build the message first.
      SET v_msg = CONCAT('No inventory row for product ', v_product_id, ' in warehouse ', p_warehouse_id);
      SIGNAL SQLSTATE '45000'
        SET MYSQL_ERRNO = 45001, MESSAGE_TEXT = v_msg;
    END IF;

    IF v_available < v_quantity THEN
      SET v_msg = CONCAT('Insufficient stock for product ', v_product_id,
                         ': requested ', v_quantity, ', available ', v_available);
      SIGNAL SQLSTATE '45000'
        SET MYSQL_ERRNO = 45001, MESSAGE_TEXT = v_msg;
    END IF;

    UPDATE inventory
    SET quantity_on_hand = quantity_on_hand - v_quantity
    WHERE warehouse_id = p_warehouse_id AND product_id = v_product_id;

    -- Price comes from the catalogue at placement time; callers cannot pass a price.
    INSERT INTO order_items (order_id, product_id, quantity, unit_price)
    SELECT p_order_id, p.id, v_quantity, p.unit_price
    FROM products p
    WHERE p.id = v_product_id;

    SET v_idx = v_idx + 1;
  END WHILE;

  COMMIT;
END$$

-- Cancel a pending/confirmed order, restore its stock to the order's warehouse and
-- close the order. The status change is written to audit_log by the trigger.
CREATE PROCEDURE sp_cancel_order(
  IN p_order_id BIGINT UNSIGNED,
  OUT p_restored_lines INT
)
BEGIN
  DECLARE v_status_code VARCHAR(20);
  DECLARE v_warehouse_id BIGINT UNSIGNED;
  DECLARE v_found TINYINT DEFAULT 1;
  DECLARE v_msg VARCHAR(128);

  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;
  DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_found = 0;

  START TRANSACTION;

  -- Lock the order row so two concurrent cancels cannot both restore stock.
  SET v_found = 1;
  SELECT os.code, o.warehouse_id
    INTO v_status_code, v_warehouse_id
  FROM orders o
  JOIN order_statuses os ON os.id = o.status_id
  WHERE o.id = p_order_id
  FOR UPDATE;

  IF v_found = 0 THEN
    SIGNAL SQLSTATE '45000'
      SET MYSQL_ERRNO = 45005, MESSAGE_TEXT = 'Order not found';
  END IF;

  IF v_status_code NOT IN ('pending', 'confirmed') THEN
    SET v_msg = CONCAT('Order cannot be cancelled from status ', v_status_code);
    SIGNAL SQLSTATE '45000'
      SET MYSQL_ERRNO = 45006, MESSAGE_TEXT = v_msg;
  END IF;

  SELECT COUNT(*) INTO p_restored_lines FROM order_items WHERE order_id = p_order_id;

  UPDATE inventory i
  JOIN order_items oi ON oi.product_id = i.product_id
  SET i.quantity_on_hand = i.quantity_on_hand + oi.quantity
  WHERE i.warehouse_id = v_warehouse_id AND oi.order_id = p_order_id;

  UPDATE orders
  SET status_id = (SELECT id FROM order_statuses WHERE code = 'cancelled'),
      cancelled_at = NOW()
  WHERE id = p_order_id;

  COMMIT;
END$$

DELIMITER ;
