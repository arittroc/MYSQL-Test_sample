-- 011_catalogue_state_integrity.sql
-- Story E2-S4 | FR-07, NFR-01
-- A discontinued product must not be marked active, so the soft-delete date and
-- the active flag cannot disagree. Reversible by
-- 011_catalogue_state_integrity_down.sql. Depends on 003_catalog_inventory.

ALTER TABLE products
  ADD CONSTRAINT chk_products_discontinued_inactive
  CHECK (discontinued_at IS NULL OR is_active = 0);
