# Data dictionary — `bmad_trading`

Generated from `information_schema` by `scripts/generate_data_dictionary.py`. Do not edit by hand;
regenerate after any migration with `./scripts/generate_data_dictionary.sh`.

- Database: `bmad_trading` (MySQL 8.4 LTS, InnoDB, utf8mb4)
- Generated: 2026-12-16
- Base tables: 20; views: 6; routines: 2; triggers: 5

## Migration history

| Version | Migration | Applied at (server time) |
|---|---|---|
| 001 | `001_foundation.sql` | 2026-12-16 16:02:59 |
| 002 | `002_customers.sql` | 2026-12-16 16:03:00 |
| 003 | `003_catalog_inventory.sql` | 2026-12-16 16:03:00 |
| 004 | `004_sales.sql` | 2026-12-16 16:03:01 |
| 005 | `005_audit.sql` | 2026-12-16 16:03:01 |
| 006 | `006_programmability.sql` | 2026-12-16 16:03:02 |
| 007 | `007_performance_indexes.sql` | 2026-12-16 16:03:02 |
| 008 | `008_customer_loyalty_points.sql` | 2026-12-16 16:20:04 |
| 009 | `009_access_control.sql` | 2026-12-16 16:03:03 |
| 010 | `010_order_lifecycle_integrity.sql` | 2026-12-16 16:20:37 |
| 011 | `011_catalogue_state_integrity.sql` | 2026-12-16 16:20:33 |

## Tables

### `audit_log`

Generic audit trail with JSON before/after snapshots

| Column | Type | Null | Default | Extra | Key | Notes |
|---|---|---|---|---|---|---|
| `id` | `bigint unsigned` | NO | — | auto_increment | PRI | — |
| `table_name` | `varchar(64)` | NO | — | — | MUL | — |
| `record_id` | `bigint unsigned` | NO | — | — | — | — |
| `action` | `varchar(20)` | NO | — | — | — | — |
| `old_data` | `json` | YES | — | — | — | — |
| `new_data` | `json` | YES | — | — | — | — |
| `changed_by` | `varchar(100)` | NO | — | — | — | — |
| `changed_at` | `datetime` | NO | CURRENT_TIMESTAMP | DEFAULT_GENERATED | — | — |

Constraints and indexes:

- PRIMARY KEY `PRIMARY` `id`
- CHECK `chk_audit_log_action` `(`action` in (_utf8mb4\\'INSERT\\',_utf8mb4\\'UPDATE\\',_utf8mb4\\'DELETE\\'))`
- INDEX `idx_audit_log_record` (`table_name, record_id, changed_at`)

### `code_sequences`

Named counters for human-readable document numbers

| Column | Type | Null | Default | Extra | Key | Notes |
|---|---|---|---|---|---|---|
| `name` | `varchar(40)` | NO | — | — | PRI | — |
| `next_value` | `int unsigned` | NO | — | — | — | — |
| `updated_at` | `datetime` | NO | CURRENT_TIMESTAMP | DEFAULT_GENERATED on update CURRENT_TIMESTAMP | — | — |

Constraints and indexes:

- PRIMARY KEY `PRIMARY` `name`
- CHECK `chk_code_sequences_next_value` `(`next_value` > 0)`

### `customer_addresses`

Billing and shipping addresses per customer

| Column | Type | Null | Default | Extra | Key | Notes |
|---|---|---|---|---|---|---|
| `id` | `bigint unsigned` | NO | — | auto_increment | PRI | — |
| `customer_id` | `bigint unsigned` | NO | — | — | MUL | — |
| `address_type` | `varchar(10)` | NO | — | — | — | — |
| `line1` | `varchar(150)` | NO | — | — | — | — |
| `line2` | `varchar(150)` | YES | — | — | — | — |
| `city` | `varchar(80)` | NO | — | — | — | — |
| `state` | `varchar(80)` | NO | — | — | — | — |
| `postal_code` | `varchar(12)` | NO | — | — | — | — |
| `country` | `char(2)` | NO | IN | — | — | — |
| `is_default` | `tinyint(1)` | NO | 0 | — | — | — |
| `created_at` | `datetime` | NO | CURRENT_TIMESTAMP | DEFAULT_GENERATED | — | — |
| `updated_at` | `datetime` | NO | CURRENT_TIMESTAMP | DEFAULT_GENERATED on update CURRENT_TIMESTAMP | — | — |

Constraints and indexes:

- PRIMARY KEY `PRIMARY` `id`
- FOREIGN KEY `fk_customer_addresses_customer` `customer_id`
- CHECK `chk_customer_addresses_is_default` `(`is_default` in (0,1))`
- CHECK `chk_customer_addresses_type` `(`address_type` in (_utf8mb4\\'billing\\',_utf8mb4\\'shipping\\'))`
- INDEX `idx_customer_addresses_customer_type` (`customer_id, address_type`)

### `customers`

Customers (business and retail); customer_code and email are natural keys

| Column | Type | Null | Default | Extra | Key | Notes |
|---|---|---|---|---|---|---|
| `id` | `bigint unsigned` | NO | — | auto_increment | PRI | — |
| `customer_code` | `varchar(12)` | NO | — | — | UNI | — |
| `customer_type` | `varchar(10)` | NO | — | — | — | — |
| `company_name` | `varchar(150)` | YES | — | — | — | — |
| `contact_first_name` | `varchar(60)` | NO | — | — | — | — |
| `contact_last_name` | `varchar(60)` | NO | — | — | — | — |
| `email` | `varchar(150)` | NO | — | — | UNI | — |
| `phone` | `varchar(30)` | YES | — | — | — | — |
| `is_active` | `tinyint(1)` | NO | 1 | — | — | — |
| `loyalty_points` | `int` | NO | 0 | — | — | — |
| `created_at` | `datetime` | NO | CURRENT_TIMESTAMP | DEFAULT_GENERATED | — | — |
| `updated_at` | `datetime` | NO | CURRENT_TIMESTAMP | DEFAULT_GENERATED on update CURRENT_TIMESTAMP | — | — |

Constraints and indexes:

- PRIMARY KEY `PRIMARY` `id`
- UNIQUE `uq_customers_customer_code` `customer_code`
- UNIQUE `uq_customers_email` `email`
- CHECK `chk_customers_business_name` `((`customer_type` <> _utf8mb4\\'business\\') or (`company_name` is not null))`
- CHECK `chk_customers_is_active` `(`is_active` in (0,1))`
- CHECK `chk_customers_loyalty_points` `(`loyalty_points` >= 0)`
- CHECK `chk_customers_type` `(`customer_type` in (_utf8mb4\\'business\\',_utf8mb4\\'retail\\'))`

### `departments`

Company departments; name is the natural key

| Column | Type | Null | Default | Extra | Key | Notes |
|---|---|---|---|---|---|---|
| `id` | `bigint unsigned` | NO | — | auto_increment | PRI | — |
| `name` | `varchar(80)` | NO | — | — | UNI | — |
| `location` | `varchar(80)` | NO | — | — | — | — |
| `created_at` | `datetime` | NO | CURRENT_TIMESTAMP | DEFAULT_GENERATED | — | — |
| `updated_at` | `datetime` | NO | CURRENT_TIMESTAMP | DEFAULT_GENERATED on update CURRENT_TIMESTAMP | — | — |

Constraints and indexes:

- PRIMARY KEY `PRIMARY` `id`
- UNIQUE `uq_departments_name` `name`

### `employees`

Staff records with self-referencing manager hierarchy

| Column | Type | Null | Default | Extra | Key | Notes |
|---|---|---|---|---|---|---|
| `id` | `bigint unsigned` | NO | — | auto_increment | PRI | — |
| `employee_code` | `varchar(12)` | NO | — | — | UNI | — |
| `first_name` | `varchar(60)` | NO | — | — | — | — |
| `last_name` | `varchar(60)` | NO | — | — | — | — |
| `email` | `varchar(150)` | NO | — | — | UNI | — |
| `department_id` | `bigint unsigned` | NO | — | — | MUL | — |
| `manager_id` | `bigint unsigned` | YES | — | — | MUL | — |
| `job_title` | `varchar(80)` | NO | — | — | — | — |
| `hire_date` | `date` | NO | — | — | — | — |
| `termination_date` | `date` | YES | — | — | — | — |
| `is_active` | `tinyint(1)` | NO | 1 | — | — | — |
| `created_at` | `datetime` | NO | CURRENT_TIMESTAMP | DEFAULT_GENERATED | — | — |
| `updated_at` | `datetime` | NO | CURRENT_TIMESTAMP | DEFAULT_GENERATED on update CURRENT_TIMESTAMP | — | — |

Constraints and indexes:

- PRIMARY KEY `PRIMARY` `id`
- UNIQUE `uq_employees_email` `email`
- UNIQUE `uq_employees_employee_code` `employee_code`
- FOREIGN KEY `fk_employees_department` `department_id`
- FOREIGN KEY `fk_employees_manager` `manager_id`
- CHECK `chk_employees_is_active` `(`is_active` in (0,1))`
- CHECK `chk_employees_termination_date` `((`termination_date` is null) or (`termination_date` >= `hire_date`))`
- INDEX `idx_employees_department_id` (`department_id`)
- INDEX `idx_employees_manager_id` (`manager_id`)

### `inventory`

Stock on hand per warehouse and product; one row per pair

| Column | Type | Null | Default | Extra | Key | Notes |
|---|---|---|---|---|---|---|
| `id` | `bigint unsigned` | NO | — | auto_increment | PRI | — |
| `warehouse_id` | `bigint unsigned` | NO | — | — | MUL | — |
| `product_id` | `bigint unsigned` | NO | — | — | MUL | — |
| `quantity_on_hand` | `int` | NO | 0 | — | — | — |
| `reorder_level` | `int unsigned` | NO | 10 | — | — | — |
| `updated_at` | `datetime` | NO | CURRENT_TIMESTAMP | DEFAULT_GENERATED on update CURRENT_TIMESTAMP | — | — |

Constraints and indexes:

- PRIMARY KEY `PRIMARY` `id`
- UNIQUE `uq_inventory_warehouse_product` `warehouse_id, product_id`
- FOREIGN KEY `fk_inventory_product` `product_id`
- FOREIGN KEY `fk_inventory_warehouse` `warehouse_id`
- CHECK `chk_inventory_quantity_non_negative` `(`quantity_on_hand` >= 0)`
- INDEX `idx_inventory_product_id` (`product_id`)

### `order_items`

Order lines; line_total is a stored generated column

| Column | Type | Null | Default | Extra | Key | Notes |
|---|---|---|---|---|---|---|
| `id` | `bigint unsigned` | NO | — | auto_increment | PRI | — |
| `order_id` | `bigint unsigned` | NO | — | — | MUL | — |
| `product_id` | `bigint unsigned` | NO | — | — | MUL | — |
| `quantity` | `int unsigned` | NO | — | — | — | — |
| `unit_price` | `decimal(12,2)` | NO | — | — | — | — |
| `discount_percent` | `decimal(5,2)` | NO | 0.00 | — | — | — |
| `line_total` | `decimal(14,2)` | YES | — | STORED GENERATED | — | Generated: `round(((`quantity` * `unit_price`) * (1 - (`discount_percent` / 100))),2)` |
| `created_at` | `datetime` | NO | CURRENT_TIMESTAMP | DEFAULT_GENERATED | — | — |

Constraints and indexes:

- PRIMARY KEY `PRIMARY` `id`
- UNIQUE `uq_order_items_order_product` `order_id, product_id`
- FOREIGN KEY `fk_order_items_order` `order_id`
- FOREIGN KEY `fk_order_items_product` `product_id`
- CHECK `chk_order_items_discount` `((`discount_percent` >= 0) and (`discount_percent` <= 100))`
- CHECK `chk_order_items_quantity` `(`quantity` > 0)`
- CHECK `chk_order_items_unit_price` `(`unit_price` >= 0)`
- INDEX `idx_order_items_product_covering` (`product_id, order_id, quantity, line_total`)

### `order_statuses`

Allowed order lifecycle states (pending, confirmed, shipped, completed, cancelled)

| Column | Type | Null | Default | Extra | Key | Notes |
|---|---|---|---|---|---|---|
| `id` | `bigint unsigned` | NO | — | auto_increment | PRI | — |
| `code` | `varchar(20)` | NO | — | — | UNI | — |
| `label` | `varchar(40)` | NO | — | — | — | — |
| `description` | `varchar(200)` | YES | — | — | — | — |
| `sort_order` | `smallint unsigned` | NO | 100 | — | — | — |

Constraints and indexes:

- PRIMARY KEY `PRIMARY` `id`
- UNIQUE `uq_order_statuses_code` `code`

### `orders`

Order header; totals are derived from order_items, not stored

| Column | Type | Null | Default | Extra | Key | Notes |
|---|---|---|---|---|---|---|
| `id` | `bigint unsigned` | NO | — | auto_increment | PRI | — |
| `order_number` | `varchar(24)` | NO | — | — | UNI | — |
| `customer_id` | `bigint unsigned` | NO | — | — | MUL | — |
| `sales_rep_id` | `bigint unsigned` | YES | — | — | MUL | — |
| `status_id` | `bigint unsigned` | NO | — | — | MUL | — |
| `warehouse_id` | `bigint unsigned` | NO | — | — | MUL | — |
| `shipping_address_id` | `bigint unsigned` | YES | — | — | MUL | — |
| `order_date` | `datetime` | NO | CURRENT_TIMESTAMP | DEFAULT_GENERATED | — | — |
| `required_date` | `date` | YES | — | — | — | — |
| `notes` | `varchar(500)` | YES | — | — | — | — |
| `cancelled_at` | `datetime` | YES | — | — | — | — |
| `created_at` | `datetime` | NO | CURRENT_TIMESTAMP | DEFAULT_GENERATED | — | — |
| `updated_at` | `datetime` | NO | CURRENT_TIMESTAMP | DEFAULT_GENERATED on update CURRENT_TIMESTAMP | — | — |

Constraints and indexes:

- PRIMARY KEY `PRIMARY` `id`
- UNIQUE `uq_orders_order_number` `order_number`
- FOREIGN KEY `fk_orders_customer` `customer_id`
- FOREIGN KEY `fk_orders_sales_rep` `sales_rep_id`
- FOREIGN KEY `fk_orders_shipping_address` `shipping_address_id`
- FOREIGN KEY `fk_orders_status` `status_id`
- FOREIGN KEY `fk_orders_warehouse` `warehouse_id`
- CHECK `chk_orders_required_date` `((`required_date` is null) or (`required_date` >= cast(`order_date` as date)))`
- INDEX `idx_orders_customer_date` (`customer_id, order_date`)
- INDEX `idx_orders_sales_rep_id` (`sales_rep_id`)
- INDEX `idx_orders_shipping_address_id` (`shipping_address_id`)
- INDEX `idx_orders_status_date` (`status_id, order_date`)
- INDEX `idx_orders_warehouse_id` (`warehouse_id`)

### `payment_methods`

Allowed payment methods

| Column | Type | Null | Default | Extra | Key | Notes |
|---|---|---|---|---|---|---|
| `id` | `bigint unsigned` | NO | — | auto_increment | PRI | — |
| `code` | `varchar(20)` | NO | — | — | UNI | — |
| `label` | `varchar(40)` | NO | — | — | — | — |
| `description` | `varchar(200)` | YES | — | — | — | — |

Constraints and indexes:

- PRIMARY KEY `PRIMARY` `id`
- UNIQUE `uq_payment_methods_code` `code`

### `payment_statuses`

Allowed payment states

| Column | Type | Null | Default | Extra | Key | Notes |
|---|---|---|---|---|---|---|
| `id` | `bigint unsigned` | NO | — | auto_increment | PRI | — |
| `code` | `varchar(20)` | NO | — | — | UNI | — |
| `label` | `varchar(40)` | NO | — | — | — | — |
| `description` | `varchar(200)` | YES | — | — | — | — |

Constraints and indexes:

- PRIMARY KEY `PRIMARY` `id`
- UNIQUE `uq_payment_statuses_code` `code`

### `payments`

Payments received against orders

| Column | Type | Null | Default | Extra | Key | Notes |
|---|---|---|---|---|---|---|
| `id` | `bigint unsigned` | NO | — | auto_increment | PRI | — |
| `order_id` | `bigint unsigned` | NO | — | — | MUL | — |
| `payment_method_id` | `bigint unsigned` | NO | — | — | MUL | — |
| `payment_status_id` | `bigint unsigned` | NO | — | — | MUL | — |
| `amount` | `decimal(12,2)` | NO | — | — | — | — |
| `reference` | `varchar(40)` | YES | — | — | UNI | — |
| `paid_at` | `datetime` | YES | — | — | — | — |
| `created_at` | `datetime` | NO | CURRENT_TIMESTAMP | DEFAULT_GENERATED | — | — |
| `updated_at` | `datetime` | NO | CURRENT_TIMESTAMP | DEFAULT_GENERATED on update CURRENT_TIMESTAMP | — | — |

Constraints and indexes:

- PRIMARY KEY `PRIMARY` `id`
- UNIQUE `uq_payments_reference` `reference`
- FOREIGN KEY `fk_payments_method` `payment_method_id`
- FOREIGN KEY `fk_payments_order` `order_id`
- FOREIGN KEY `fk_payments_status` `payment_status_id`
- CHECK `chk_payments_amount` `(`amount` > 0)`
- INDEX `idx_payments_method_id` (`payment_method_id`)
- INDEX `idx_payments_order_id` (`order_id`)
- INDEX `idx_payments_status_id` (`payment_status_id`)

### `price_history`

One row per product unit_price change, written by trigger

| Column | Type | Null | Default | Extra | Key | Notes |
|---|---|---|---|---|---|---|
| `id` | `bigint unsigned` | NO | — | auto_increment | PRI | — |
| `product_id` | `bigint unsigned` | NO | — | — | MUL | — |
| `old_price` | `decimal(12,2)` | NO | — | — | — | — |
| `new_price` | `decimal(12,2)` | NO | — | — | — | — |
| `changed_by` | `varchar(100)` | NO | — | — | — | — |
| `changed_at` | `datetime` | NO | CURRENT_TIMESTAMP | DEFAULT_GENERATED | — | — |

Constraints and indexes:

- PRIMARY KEY `PRIMARY` `id`
- FOREIGN KEY `fk_price_history_product` `product_id`
- CHECK `chk_price_history_changed` `(`old_price` <> `new_price`)`
- CHECK `chk_price_history_new_price` `(`new_price` >= 0)`
- CHECK `chk_price_history_old_price` `(`old_price` >= 0)`
- INDEX `idx_price_history_product_changed` (`product_id, changed_at`)

### `product_categories`

Category tree for the product catalogue

| Column | Type | Null | Default | Extra | Key | Notes |
|---|---|---|---|---|---|---|
| `id` | `bigint unsigned` | NO | — | auto_increment | PRI | — |
| `parent_id` | `bigint unsigned` | YES | — | — | MUL | — |
| `name` | `varchar(80)` | NO | — | — | — | — |
| `slug` | `varchar(100)` | NO | — | — | UNI | — |
| `description` | `varchar(255)` | YES | — | — | — | — |
| `is_active` | `tinyint(1)` | NO | 1 | — | — | — |
| `created_at` | `datetime` | NO | CURRENT_TIMESTAMP | DEFAULT_GENERATED | — | — |
| `updated_at` | `datetime` | NO | CURRENT_TIMESTAMP | DEFAULT_GENERATED on update CURRENT_TIMESTAMP | — | — |

Constraints and indexes:

- PRIMARY KEY `PRIMARY` `id`
- UNIQUE `uq_product_categories_slug` `slug`
- FOREIGN KEY `fk_product_categories_parent` `parent_id`
- CHECK `chk_product_categories_is_active` `(`is_active` in (0,1))`
- INDEX `idx_product_categories_parent_id` (`parent_id`)

### `product_suppliers`

Which suppliers can supply which products, with price and lead time

| Column | Type | Null | Default | Extra | Key | Notes |
|---|---|---|---|---|---|---|
| `id` | `bigint unsigned` | NO | — | auto_increment | PRI | — |
| `product_id` | `bigint unsigned` | NO | — | — | MUL | — |
| `supplier_id` | `bigint unsigned` | NO | — | — | MUL | — |
| `supplier_sku` | `varchar(30)` | NO | — | — | — | — |
| `supplier_price` | `decimal(12,2)` | NO | — | — | — | — |
| `lead_time_days` | `smallint unsigned` | NO | — | — | — | — |
| `is_preferred` | `tinyint(1)` | NO | 0 | — | — | — |
| `created_at` | `datetime` | NO | CURRENT_TIMESTAMP | DEFAULT_GENERATED | — | — |
| `updated_at` | `datetime` | NO | CURRENT_TIMESTAMP | DEFAULT_GENERATED on update CURRENT_TIMESTAMP | — | — |

Constraints and indexes:

- PRIMARY KEY `PRIMARY` `id`
- UNIQUE `uq_product_suppliers_product_supplier` `product_id, supplier_id`
- FOREIGN KEY `fk_product_suppliers_product` `product_id`
- FOREIGN KEY `fk_product_suppliers_supplier` `supplier_id`
- CHECK `chk_product_suppliers_is_preferred` `(`is_preferred` in (0,1))`
- CHECK `chk_product_suppliers_lead_time` `(`lead_time_days` > 0)`
- CHECK `chk_product_suppliers_price` `(`supplier_price` >= 0)`
- INDEX `idx_product_suppliers_supplier_id` (`supplier_id`)

### `products`

Sellable products; soft delete via discontinued_at; JSON attributes for variable facts

| Column | Type | Null | Default | Extra | Key | Notes |
|---|---|---|---|---|---|---|
| `id` | `bigint unsigned` | NO | — | auto_increment | PRI | — |
| `sku` | `varchar(24)` | NO | — | — | UNI | — |
| `name` | `varchar(150)` | NO | — | — | — | — |
| `category_id` | `bigint unsigned` | NO | — | — | MUL | — |
| `description` | `text` | YES | — | — | — | — |
| `unit_price` | `decimal(12,2)` | NO | — | — | — | — |
| `cost_price` | `decimal(12,2)` | NO | — | — | — | — |
| `attributes` | `json` | YES | — | — | — | — |
| `is_active` | `tinyint(1)` | NO | 1 | — | — | — |
| `discontinued_at` | `datetime` | YES | — | — | — | — |
| `created_at` | `datetime` | NO | CURRENT_TIMESTAMP | DEFAULT_GENERATED | — | — |
| `updated_at` | `datetime` | NO | CURRENT_TIMESTAMP | DEFAULT_GENERATED on update CURRENT_TIMESTAMP | — | — |

Constraints and indexes:

- PRIMARY KEY `PRIMARY` `id`
- UNIQUE `uq_products_sku` `sku`
- FOREIGN KEY `fk_products_category` `category_id`
- CHECK `chk_products_cost_price` `(`cost_price` >= 0)`
- CHECK `chk_products_discontinued_inactive` `((`discontinued_at` is null) or (`is_active` = 0))`
- CHECK `chk_products_is_active` `(`is_active` in (0,1))`
- CHECK `chk_products_unit_price` `(`unit_price` >= 0)`
- INDEX `idx_products_category_id` (`category_id`)

### `schema_migrations`

Tracks applied migrations; scripts/migrate.sh maintains it

| Column | Type | Null | Default | Extra | Key | Notes |
|---|---|---|---|---|---|---|
| `version` | `char(3)` | NO | — | — | PRI | — |
| `name` | `varchar(200)` | NO | — | — | — | — |
| `applied_at` | `datetime` | NO | CURRENT_TIMESTAMP | DEFAULT_GENERATED | — | — |

Constraints and indexes:

- PRIMARY KEY `PRIMARY` `version`

### `suppliers`

Vendor master data

| Column | Type | Null | Default | Extra | Key | Notes |
|---|---|---|---|---|---|---|
| `id` | `bigint unsigned` | NO | — | auto_increment | PRI | — |
| `supplier_code` | `varchar(12)` | NO | — | — | UNI | — |
| `company_name` | `varchar(150)` | NO | — | — | — | — |
| `contact_name` | `varchar(120)` | NO | — | — | — | — |
| `email` | `varchar(150)` | NO | — | — | UNI | — |
| `phone` | `varchar(30)` | YES | — | — | — | — |
| `city` | `varchar(80)` | NO | — | — | — | — |
| `country` | `char(2)` | NO | IN | — | — | — |
| `is_active` | `tinyint(1)` | NO | 1 | — | — | — |
| `created_at` | `datetime` | NO | CURRENT_TIMESTAMP | DEFAULT_GENERATED | — | — |
| `updated_at` | `datetime` | NO | CURRENT_TIMESTAMP | DEFAULT_GENERATED on update CURRENT_TIMESTAMP | — | — |

Constraints and indexes:

- PRIMARY KEY `PRIMARY` `id`
- UNIQUE `uq_suppliers_email` `email`
- UNIQUE `uq_suppliers_supplier_code` `supplier_code`
- CHECK `chk_suppliers_is_active` `(`is_active` in (0,1))`

### `warehouses`

Physical warehouse locations

| Column | Type | Null | Default | Extra | Key | Notes |
|---|---|---|---|---|---|---|
| `id` | `bigint unsigned` | NO | — | auto_increment | PRI | — |
| `code` | `varchar(8)` | NO | — | — | UNI | — |
| `name` | `varchar(100)` | NO | — | — | — | — |
| `city` | `varchar(80)` | NO | — | — | — | — |
| `state` | `varchar(80)` | NO | — | — | — | — |
| `address_line` | `varchar(150)` | NO | — | — | — | — |
| `is_active` | `tinyint(1)` | NO | 1 | — | — | — |
| `created_at` | `datetime` | NO | CURRENT_TIMESTAMP | DEFAULT_GENERATED | — | — |
| `updated_at` | `datetime` | NO | CURRENT_TIMESTAMP | DEFAULT_GENERATED on update CURRENT_TIMESTAMP | — | — |

Constraints and indexes:

- PRIMARY KEY `PRIMARY` `id`
- UNIQUE `uq_warehouses_code` `code`
- CHECK `chk_warehouses_is_active` `(`is_active` in (0,1))`

## Views

- `v_customer_lifetime_value` — see `db/migrations/006_programmability.sql` and `008_customer_loyalty_points.sql` for the SQL
- `v_low_stock` — see `db/migrations/006_programmability.sql` and `008_customer_loyalty_points.sql` for the SQL
- `v_monthly_sales` — see `db/migrations/006_programmability.sql` and `008_customer_loyalty_points.sql` for the SQL
- `v_order_summary` — see `db/migrations/006_programmability.sql` and `008_customer_loyalty_points.sql` for the SQL
- `v_product_margin` — see `db/migrations/006_programmability.sql` and `008_customer_loyalty_points.sql` for the SQL
- `v_supplier_catalog` — see `db/migrations/006_programmability.sql` and `008_customer_loyalty_points.sql` for the SQL

## Routines

- PROCEDURE `sp_cancel_order`
- PROCEDURE `sp_place_order`

## Triggers

| Trigger | Table | Timing | Event |
|---|---|---|---|
| `trg_inventory_block_negative` | `inventory` | BEFORE | UPDATE |
| `trg_orders_audit_status` | `orders` | AFTER | UPDATE |
| `trg_orders_cancelled_at_bi` | `orders` | BEFORE | INSERT |
| `trg_orders_cancelled_at_bu` | `orders` | BEFORE | UPDATE |
| `trg_products_price_history` | `products` | AFTER | UPDATE |
