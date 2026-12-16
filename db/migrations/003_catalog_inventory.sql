-- 003_catalog_inventory.sql
-- Product catalogue, suppliers, warehouses and stock per warehouse.
-- Reversible by 003_catalog_inventory_down.sql.

-- Self-referencing tree. parent_id NULL means a top-level category.
CREATE TABLE product_categories (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  parent_id BIGINT UNSIGNED NULL,
  name VARCHAR(80) NOT NULL,
  slug VARCHAR(100) NOT NULL,
  description VARCHAR(255) NULL,
  is_active TINYINT(1) NOT NULL DEFAULT 1,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_product_categories_slug (slug),
  KEY idx_product_categories_parent_id (parent_id),
  CONSTRAINT fk_product_categories_parent FOREIGN KEY (parent_id)
    REFERENCES product_categories (id) ON DELETE RESTRICT ON UPDATE RESTRICT,
  CONSTRAINT chk_product_categories_is_active CHECK (is_active IN (0, 1))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci
  COMMENT='Category tree for the product catalogue';

-- Products are soft-deleted with discontinued_at, never hard-deleted: order lines keep
-- pointing at the product so history stays readable. attributes is JSON because
-- per-product facts (colour, pack size, voltage) differ by category and are displayed,
-- not filtered in hot queries. Money is DECIMAL, never FLOAT.
CREATE TABLE products (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  sku VARCHAR(24) NOT NULL,
  name VARCHAR(150) NOT NULL,
  category_id BIGINT UNSIGNED NOT NULL,
  description TEXT NULL,
  unit_price DECIMAL(12, 2) NOT NULL,
  cost_price DECIMAL(12, 2) NOT NULL,
  attributes JSON NULL,
  is_active TINYINT(1) NOT NULL DEFAULT 1,
  discontinued_at DATETIME NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_products_sku (sku),
  KEY idx_products_category_id (category_id),
  CONSTRAINT fk_products_category FOREIGN KEY (category_id)
    REFERENCES product_categories (id) ON DELETE RESTRICT ON UPDATE RESTRICT,
  CONSTRAINT chk_products_unit_price CHECK (unit_price >= 0),
  CONSTRAINT chk_products_cost_price CHECK (cost_price >= 0),
  CONSTRAINT chk_products_is_active CHECK (is_active IN (0, 1))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci
  COMMENT='Sellable products; soft delete via discontinued_at; JSON attributes for variable facts';

CREATE TABLE suppliers (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  supplier_code VARCHAR(12) NOT NULL,
  company_name VARCHAR(150) NOT NULL,
  contact_name VARCHAR(120) NOT NULL,
  email VARCHAR(150) NOT NULL,
  phone VARCHAR(30) NULL,
  city VARCHAR(80) NOT NULL,
  country CHAR(2) NOT NULL DEFAULT 'IN',
  is_active TINYINT(1) NOT NULL DEFAULT 1,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_suppliers_supplier_code (supplier_code),
  UNIQUE KEY uq_suppliers_email (email),
  CONSTRAINT chk_suppliers_is_active CHECK (is_active IN (0, 1))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci
  COMMENT='Vendor master data';

-- M:N between products and suppliers with relationship data (price, lead time).
-- UNIQUE (product_id, supplier_id) prevents duplicate links.
CREATE TABLE product_suppliers (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  product_id BIGINT UNSIGNED NOT NULL,
  supplier_id BIGINT UNSIGNED NOT NULL,
  supplier_sku VARCHAR(30) NOT NULL,
  supplier_price DECIMAL(12, 2) NOT NULL,
  lead_time_days SMALLINT UNSIGNED NOT NULL,
  is_preferred TINYINT(1) NOT NULL DEFAULT 0,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_product_suppliers_product_supplier (product_id, supplier_id),
  KEY idx_product_suppliers_supplier_id (supplier_id),
  CONSTRAINT fk_product_suppliers_product FOREIGN KEY (product_id)
    REFERENCES products (id) ON DELETE CASCADE ON UPDATE RESTRICT,
  CONSTRAINT fk_product_suppliers_supplier FOREIGN KEY (supplier_id)
    REFERENCES suppliers (id) ON DELETE RESTRICT ON UPDATE RESTRICT,
  CONSTRAINT chk_product_suppliers_price CHECK (supplier_price >= 0),
  CONSTRAINT chk_product_suppliers_lead_time CHECK (lead_time_days > 0),
  CONSTRAINT chk_product_suppliers_is_preferred CHECK (is_preferred IN (0, 1))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci
  COMMENT='Which suppliers can supply which products, with price and lead time';

CREATE TABLE warehouses (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  code VARCHAR(8) NOT NULL,
  name VARCHAR(100) NOT NULL,
  city VARCHAR(80) NOT NULL,
  state VARCHAR(80) NOT NULL,
  address_line VARCHAR(150) NOT NULL,
  is_active TINYINT(1) NOT NULL DEFAULT 1,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_warehouses_code (code),
  CONSTRAINT chk_warehouses_is_active CHECK (is_active IN (0, 1))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci
  COMMENT='Physical warehouse locations';

-- Stock is one row per (warehouse, product). quantity_on_hand is checked >= 0 here
-- and also guarded by trg_inventory_block_negative for a clear error message.
CREATE TABLE inventory (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  warehouse_id BIGINT UNSIGNED NOT NULL,
  product_id BIGINT UNSIGNED NOT NULL,
  quantity_on_hand INT NOT NULL DEFAULT 0,
  reorder_level INT UNSIGNED NOT NULL DEFAULT 10,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_inventory_warehouse_product (warehouse_id, product_id),
  KEY idx_inventory_product_id (product_id),
  CONSTRAINT fk_inventory_warehouse FOREIGN KEY (warehouse_id)
    REFERENCES warehouses (id) ON DELETE RESTRICT ON UPDATE RESTRICT,
  CONSTRAINT fk_inventory_product FOREIGN KEY (product_id)
    REFERENCES products (id) ON DELETE RESTRICT ON UPDATE RESTRICT,
  CONSTRAINT chk_inventory_quantity_non_negative CHECK (quantity_on_hand >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci
  COMMENT='Stock on hand per warehouse and product; one row per pair';
