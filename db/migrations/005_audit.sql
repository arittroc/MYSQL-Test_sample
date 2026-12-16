-- 005_audit.sql
-- History tables: product price changes and order status audit trail.
-- Reversible by 005_audit_down.sql.

-- Populated by trg_products_price_history. changed_by is the database user that ran
-- the UPDATE, which is enough for a sample with a shared app account.
CREATE TABLE price_history (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  product_id BIGINT UNSIGNED NOT NULL,
  old_price DECIMAL(12, 2) NOT NULL,
  new_price DECIMAL(12, 2) NOT NULL,
  changed_by VARCHAR(100) NOT NULL,
  changed_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_price_history_product_changed (product_id, changed_at),
  CONSTRAINT fk_price_history_product FOREIGN KEY (product_id)
    REFERENCES products (id) ON DELETE CASCADE ON UPDATE RESTRICT,
  CONSTRAINT chk_price_history_old_price CHECK (old_price >= 0),
  CONSTRAINT chk_price_history_new_price CHECK (new_price >= 0),
  CONSTRAINT chk_price_history_changed CHECK (old_price <> new_price)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci
  COMMENT='One row per product unit_price change, written by trigger';

-- JSON snapshots keep the audit table generic across audited tables.
-- Index supports "show history of one record in time order".
CREATE TABLE audit_log (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  table_name VARCHAR(64) NOT NULL,
  record_id BIGINT UNSIGNED NOT NULL,
  action VARCHAR(20) NOT NULL,
  old_data JSON NULL,
  new_data JSON NULL,
  changed_by VARCHAR(100) NOT NULL,
  changed_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_audit_log_record (table_name, record_id, changed_at),
  CONSTRAINT chk_audit_log_action CHECK (action IN ('INSERT', 'UPDATE', 'DELETE'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci
  COMMENT='Generic audit trail with JSON before/after snapshots';
