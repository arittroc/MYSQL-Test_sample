-- 004_sales.sql
-- Orders, order lines and payments.
-- Reversible by 004_sales_down.sql.

-- Orders store no money totals on purpose: totals are always aggregated from
-- order_items so the header can never disagree with its lines.
-- No order is hard-deleted in normal use; RESTRICT on customer and status protects history.
CREATE TABLE orders (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  order_number VARCHAR(24) NOT NULL,
  customer_id BIGINT UNSIGNED NOT NULL,
  sales_rep_id BIGINT UNSIGNED NULL,
  status_id BIGINT UNSIGNED NOT NULL,
  -- The order is fulfilled from one warehouse; stored so cancellation restores stock
  -- to the same warehouse and reports can split sales by warehouse.
  warehouse_id BIGINT UNSIGNED NOT NULL,
  shipping_address_id BIGINT UNSIGNED NULL,
  order_date DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  required_date DATE NULL,
  notes VARCHAR(500) NULL,
  cancelled_at DATETIME NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_orders_order_number (order_number),
  KEY idx_orders_customer_id (customer_id),
  KEY idx_orders_sales_rep_id (sales_rep_id),
  KEY idx_orders_status_id (status_id),
  KEY idx_orders_warehouse_id (warehouse_id),
  KEY idx_orders_shipping_address_id (shipping_address_id),
  CONSTRAINT fk_orders_warehouse FOREIGN KEY (warehouse_id)
    REFERENCES warehouses (id) ON DELETE RESTRICT ON UPDATE RESTRICT,
  CONSTRAINT fk_orders_customer FOREIGN KEY (customer_id)
    REFERENCES customers (id) ON DELETE RESTRICT ON UPDATE RESTRICT,
  CONSTRAINT fk_orders_sales_rep FOREIGN KEY (sales_rep_id)
    REFERENCES employees (id) ON DELETE SET NULL ON UPDATE RESTRICT,
  CONSTRAINT fk_orders_status FOREIGN KEY (status_id)
    REFERENCES order_statuses (id) ON DELETE RESTRICT ON UPDATE RESTRICT,
  CONSTRAINT fk_orders_shipping_address FOREIGN KEY (shipping_address_id)
    REFERENCES customer_addresses (id) ON DELETE SET NULL ON UPDATE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci
  COMMENT='Order header; totals are derived from order_items, not stored';

-- line_total is a generated stored column so the line-total formula exists once
-- (in the schema) and cannot drift between writers.
CREATE TABLE order_items (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  order_id BIGINT UNSIGNED NOT NULL,
  product_id BIGINT UNSIGNED NOT NULL,
  quantity INT UNSIGNED NOT NULL,
  unit_price DECIMAL(12, 2) NOT NULL,
  discount_percent DECIMAL(5, 2) NOT NULL DEFAULT 0.00,
  line_total DECIMAL(14, 2) GENERATED ALWAYS AS
    (ROUND(quantity * unit_price * (1 - discount_percent / 100), 2)) STORED,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_order_items_order_product (order_id, product_id),
  KEY idx_order_items_product_id (product_id),
  CONSTRAINT fk_order_items_order FOREIGN KEY (order_id)
    REFERENCES orders (id) ON DELETE CASCADE ON UPDATE RESTRICT,
  CONSTRAINT fk_order_items_product FOREIGN KEY (product_id)
    REFERENCES products (id) ON DELETE RESTRICT ON UPDATE RESTRICT,
  CONSTRAINT chk_order_items_quantity CHECK (quantity > 0),
  CONSTRAINT chk_order_items_unit_price CHECK (unit_price >= 0),
  CONSTRAINT chk_order_items_discount CHECK (discount_percent >= 0 AND discount_percent <= 100)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci
  COMMENT='Order lines; line_total is a stored generated column';

-- Payments are kept even if an order is cancelled (refund trail), so the order FK is RESTRICT.
CREATE TABLE payments (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  order_id BIGINT UNSIGNED NOT NULL,
  payment_method_id BIGINT UNSIGNED NOT NULL,
  payment_status_id BIGINT UNSIGNED NOT NULL,
  amount DECIMAL(12, 2) NOT NULL,
  reference VARCHAR(40) NULL,
  paid_at DATETIME NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_payments_reference (reference),
  KEY idx_payments_order_id (order_id),
  KEY idx_payments_method_id (payment_method_id),
  KEY idx_payments_status_id (payment_status_id),
  CONSTRAINT fk_payments_order FOREIGN KEY (order_id)
    REFERENCES orders (id) ON DELETE RESTRICT ON UPDATE RESTRICT,
  CONSTRAINT fk_payments_method FOREIGN KEY (payment_method_id)
    REFERENCES payment_methods (id) ON DELETE RESTRICT ON UPDATE RESTRICT,
  CONSTRAINT fk_payments_status FOREIGN KEY (payment_status_id)
    REFERENCES payment_statuses (id) ON DELETE RESTRICT ON UPDATE RESTRICT,
  CONSTRAINT chk_payments_amount CHECK (amount > 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci
  COMMENT='Payments received against orders';
