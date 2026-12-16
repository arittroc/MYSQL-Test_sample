# ER diagram — `bmad_trading`

The source of truth is the Mermaid `erDiagram` below. An exported image is in
[`er-diagram.svg`](er-diagram.svg), rendered from this exact Mermaid text with the public
kroki.io renderer (regenerate with `./scripts/export_er_diagram.sh`; needs network access).
Columns shown are the keys and the columns that carry the relationships; the full
column list is in [`data-dictionary.md`](data-dictionary.md).

```mermaid
erDiagram
  departments {
    BIGINT id PK
    VARCHAR name UK
    VARCHAR location
  }
  employees {
    BIGINT id PK
    VARCHAR employee_code UK
    VARCHAR email UK
    BIGINT department_id FK
    BIGINT manager_id FK
    DATE hire_date
    TINYINT is_active
  }
  customers {
    BIGINT id PK
    VARCHAR customer_code UK
    VARCHAR customer_type
    VARCHAR company_name
    VARCHAR email UK
    TINYINT is_active
    INT loyalty_points
  }
  customer_addresses {
    BIGINT id PK
    BIGINT customer_id FK
    VARCHAR address_type
    VARCHAR city
    VARCHAR postal_code
    TINYINT is_default
  }
  product_categories {
    BIGINT id PK
    BIGINT parent_id FK
    VARCHAR name
    VARCHAR slug UK
  }
  products {
    BIGINT id PK
    VARCHAR sku UK
    BIGINT category_id FK
    DECIMAL unit_price
    DECIMAL cost_price
    JSON attributes
    DATETIME discontinued_at
  }
  suppliers {
    BIGINT id PK
    VARCHAR supplier_code UK
    VARCHAR company_name
    VARCHAR email UK
  }
  product_suppliers {
    BIGINT id PK
    BIGINT product_id FK
    BIGINT supplier_id FK
    DECIMAL supplier_price
    SMALLINT lead_time_days
    TINYINT is_preferred
  }
  warehouses {
    BIGINT id PK
    VARCHAR code UK
    VARCHAR name
    VARCHAR city
  }
  inventory {
    BIGINT id PK
    BIGINT warehouse_id FK
    BIGINT product_id FK
    INT quantity_on_hand
    INT reorder_level
  }
  order_statuses {
    BIGINT id PK
    VARCHAR code UK
    VARCHAR label
  }
  payment_statuses {
    BIGINT id PK
    VARCHAR code UK
    VARCHAR label
  }
  payment_methods {
    BIGINT id PK
    VARCHAR code UK
    VARCHAR label
  }
  orders {
    BIGINT id PK
    VARCHAR order_number UK
    BIGINT customer_id FK
    BIGINT sales_rep_id FK
    BIGINT status_id FK
    BIGINT warehouse_id FK
    BIGINT shipping_address_id FK
    DATETIME order_date
    DATETIME cancelled_at
  }
  order_items {
    BIGINT id PK
    BIGINT order_id FK
    BIGINT product_id FK
    INT quantity
    DECIMAL unit_price
    DECIMAL discount_percent
    DECIMAL line_total
  }
  payments {
    BIGINT id PK
    BIGINT order_id FK
    BIGINT payment_method_id FK
    BIGINT payment_status_id FK
    DECIMAL amount
    VARCHAR reference UK
    DATETIME paid_at
  }
  price_history {
    BIGINT id PK
    BIGINT product_id FK
    DECIMAL old_price
    DECIMAL new_price
    VARCHAR changed_by
    DATETIME changed_at
  }
  audit_log {
    BIGINT id PK
    VARCHAR table_name
    BIGINT record_id
    VARCHAR action
    JSON old_data
    JSON new_data
    VARCHAR changed_by
    DATETIME changed_at
  }
  code_sequences {
    VARCHAR name PK
    INT next_value
  }

  departments ||--o{ employees : "has"
  employees |o--o{ employees : "manages"
  employees |o--o{ orders : "sells"
  customers ||--o{ customer_addresses : "has"
  customers ||--o{ orders : "places"
  customer_addresses |o--o{ orders : "ships to"
  product_categories |o--o{ product_categories : "parent of"
  product_categories ||--o{ products : "classifies"
  products ||--o{ product_suppliers : "sourced via"
  suppliers ||--o{ product_suppliers : "supplies"
  warehouses ||--o{ inventory : "stores"
  products ||--o{ inventory : "stocked as"
  warehouses ||--o{ orders : "fulfils"
  orders ||--|{ order_items : "contains"
  products ||--o{ order_items : "ordered as"
  order_statuses ||--o{ orders : "status of"
  orders ||--o{ payments : "paid by"
  payment_methods ||--o{ payments : "uses"
  payment_statuses ||--o{ payments : "has"
  products ||--o{ price_history : "price changes"
```

Notes:

- `code_sequences` is a one-row-per-name counter table with no FK to other tables.
- `audit_log` has no FK on purpose: it is a generic log keyed by `(table_name, record_id)`
  and must outlive the rows it describes.
- `orders.warehouse_id` records the warehouse that fulfils the order so
  `sp_cancel_order` can put stock back in the right place.
- `line_total` is a stored generated column and is not written by any client.
