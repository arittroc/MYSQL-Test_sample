-- 011_catalogue_state_integrity_down.sql
-- Rolls back 011_catalogue_state_integrity.sql (Story E2-S4).
ALTER TABLE products
  DROP CHECK chk_products_discontinued_inactive;
