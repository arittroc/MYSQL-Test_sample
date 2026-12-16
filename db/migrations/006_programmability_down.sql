-- 006_programmability_down.sql
-- Rolls back 006_programmability.sql.
DROP TRIGGER IF EXISTS trg_inventory_block_negative;
DROP TRIGGER IF EXISTS trg_orders_audit_status;
DROP TRIGGER IF EXISTS trg_products_price_history;
DROP PROCEDURE IF EXISTS sp_cancel_order;
DROP PROCEDURE IF EXISTS sp_place_order;
DROP VIEW IF EXISTS v_supplier_catalog;
DROP VIEW IF EXISTS v_product_margin;
DROP VIEW IF EXISTS v_customer_lifetime_value;
DROP VIEW IF EXISTS v_monthly_sales;
DROP VIEW IF EXISTS v_low_stock;
DROP VIEW IF EXISTS v_order_summary;
