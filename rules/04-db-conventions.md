# 04 — Database conventions

## Naming

| Object | Rule | Example |
|---|---|---|
| Table | plural snake_case | `order_items` |
| Column | singular snake_case, no table prefix except in M:N and audit tables | `unit_price` |
| Primary key | `id` (BIGINT UNSIGNED AUTO_INCREMENT) | `orders.id` |
| Foreign key column | `<singular referenced table>_id` | `customer_id` |
| Natural/business key | descriptive name + UNIQUE | `customers.customer_code`, `products.sku` |
| Lookup table | plural noun; columns `id`, `code` (UNIQUE), `label`, `description` | `order_statuses.code = 'shipped'` |
| Index | `idx_<table>_<cols>` / `uq_<table>_<cols>` | `idx_orders_status_id_order_date` |
| Constraint (CHECK) | `chk_<table>_<rule>` | `chk_order_items_quantity_positive` |
| View | `v_<name>` | `v_order_summary` |
| Stored procedure | `sp_<verb>_<noun>` | `sp_place_order` |
| Trigger | `trg_<table>_<action>` | `trg_products_price_history` |
| Migration | `NNN_short_description.sql` + `NNN_short_description_down.sql` | `008_customer_loyalty_points.sql` |

## Data types

- Surrogate keys: `BIGINT UNSIGNED AUTO_INCREMENT`.
- Codes/short labels: `VARCHAR(20)`–`VARCHAR(40)`. Names: `VARCHAR(100)`–`VARCHAR(200)`.
- Money: `DECIMAL(12,2)` (line totals `DECIMAL(14,2)`); never FLOAT/DOUBLE. Currency is USD by convention (sample).
- Quantities: `INT UNSIGNED` or `INT` with CHECK, depending on whether subtraction underflow matters; `inventory.quantity_on_hand` is signed `INT` so a negative value can be blocked by a CHECK and a trigger with a clear error.
- Percentages/rates: `DECIMAL(5,2)`.
- Timestamps: `DATETIME` (not TIMESTAMP) to avoid the 2038 range and implicit time zone conversion; defaults `CURRENT_TIMESTAMP`, `ON UPDATE CURRENT_TIMESTAMP` where the row is mutable.
- Dates: `DATE` for order/business dates.
- Flags: `TINYINT(1)` with CHECK IN (0,1), named `is_*`.
- JSON only where the shape varies per product: `products.attributes`.
- Lookups: lookup table with FK, not ENUM. Trade-off: an ENUM is stored in the table definition and needs ALTER to add a value, and it is MySQL-specific; a lookup table adds a join but lets an admin add values with INSERT, keeps FK integrity, and works across engines.

## Constraints

- Every table has a primary key.
- Every foreign key states `ON DELETE` and `ON UPDATE` explicitly. Default is `RESTRICT`/`RESTRICT` so history cannot vanish by accident. Lookup FKs use `RESTRICT`. Child rows that are pure detail of a parent may `CASCADE` on delete only when the parent itself is not historical (none in this schema except addresses of a customer, which are `CASCADE`).
- Natural keys get a UNIQUE constraint.
- CHECK constraints carry a name and encode one business rule each.
- SQL is written so checks are enforced in MySQL 8.4 (CHECK is enforced; no check can reference another table or use non-deterministic functions).

## SQL style

- Keywords UPPERCASE, identifiers lower_snake_case.
- One column per line in CREATE TABLE and SELECT lists longer than a few columns.
- Explicit column lists on INSERT.
- Short `--` comments above each table and non-obvious column explain WHY, not what.
- Money math in DECIMAL; totals computed from rows, not stored twice, except generated columns.

## Comment standard

Each table comment answers: what business thing is stored and why the key/delete rule is safe. Each migration header says: what it changes, whether it is reversible, and its dependencies.

## Migration checklist

- [ ] Number is the next free `NNN`; never reuse or edit an applied number.
- [ ] Up script runs on a fresh database after all earlier migrations.
- [ ] Down script reverses the up script; down scripts are not needed on a fresh install but must exist for `008` and every new migration.
- [ ] Script is idempotent where reasonable (`CREATE TABLE IF NOT EXISTS` is NOT used for schema changes after 001 except where stated; instead migrations are applied once and tracked in `schema_migrations`).
- [ ] Applied migrations are recorded in `schema_migrations` by `scripts/migrate.sh`.
- [ ] New/changed objects are added to `db/tests/` and `03-architecture.md`.
- [ ] `./scripts/test.sh` passes and the evidence is in `06-status.md`.
