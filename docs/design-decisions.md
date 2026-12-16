# Design decisions

A short, client-facing summary of the main choices. The full ADR log with dates,
alternatives and consequences is in [`rules/07-decisions.md`](../rules/07-decisions.md).

| # | Decision | Why | Trade-off |
|---|---|---|---|
| 1 | MySQL 8.4 LTS, InnoDB, `utf8mb4` with `utf8mb4_0900_ai_ci` | Current LTS line; enforced CHECK constraints, roles, CTEs, window functions, JSON, generated columns; full Unicode storage | Accent/case-insensitive collation means `'abc' = 'ABC'` (verified); use a binary collation if exact case matters |
| 2 | Docker Compose with a named volume, healthcheck and loopback-only port | Reproducible database on any machine with Docker; MySQL is not reachable from the network | Docker must be installed; the build machine did not have Docker (verified on a local MySQL 8.4.8 instead) |
| 3 | Surrogate `BIGINT UNSIGNED AUTO_INCREMENT` PK + separate UNIQUE natural keys | Stable, narrow FK targets; business codes (`sku`, `customer_code`, `order_number`) can change without touching children | One extra unique index per natural key |
| 4 | Lookup tables for statuses and payment methods instead of ENUM | Values are data: adding a status is an INSERT, FKs enforce valid codes, and queries work across tools | One small join in reports |
| 5 | `DECIMAL(12,2)` for money (line totals `DECIMAL(14,2)`) | Exact arithmetic; never FLOAT for money | Slightly more storage than float; exact rounding rules must be agreed |
| 6 | Orders store no header totals; `order_items.line_total` is a stored generated column | The header can never disagree with its lines; the line formula exists once in the schema | Reports aggregate items (indexes make this cheap at this size) |
| 7 | Soft delete only on `products.discontinued_at` | Historical order lines must still resolve to the product they sold | Active catalogue queries must filter `discontinued_at IS NULL` |
| 8 | One JSON column: `products.attributes` | Product facts (colour, warranty, pack size) vary by category and are displayed, not filtered in hot queries | Database does not strongly type those values; promote to a column + index if a report must filter on one |
| 9 | `DATETIME` rather than `TIMESTAMP` | No 2038 limit and no implicit time-zone conversion | Values are stored in UTC by convention; display time zones are a reporting concern |
| 10 | `sp_place_order` uses `SELECT ... FOR UPDATE` on inventory rows and one warehouse per order | Prevents overselling under concurrency; keeps the transaction simple and explainable | Split-warehouse fulfilment is out of scope and would need a different allocation step |
| 11 | `orders.warehouse_id` stored on the header | Cancelling an order must restore stock to the same warehouse it came from | Orders are tied to one warehouse (accepted for this business) |
| 12 | `orders.order_number` from a locked `code_sequences` row | Unique human-readable numbers without relying on auto-increment gap behaviour | One extra row lock per order placement |
| 13 | Views are `SQL SECURITY DEFINER` | `report_ro_user` can read six reports without any privilege on base tables | Definer accounts need review when views are added (documented in the rules) |
| 14 | Three roles: `app_rw`, `app_ro`, `report_ro` | Least privilege: write access only where needed, reports see views only, no DDL anywhere except root | Root is still needed for migrations, user setup, backup and restore |
| 15 | Deterministic seed with Python + Faker (fixed seed) | Repeatable data for tests and screenshots; two profiles (`small`, `large`) | Faker is a dev-only dependency; generated SQL is loaded by the mysql client |
| 16 | Migration 008 adds `loyalty_points` in three steps (add nullable → backfill → constrain) | Safe on a populated table; rollback script first restores the view without the column, then drops the column | Rollback loses point values |
| 17 | Indexes added from evidence (`007`), old single-column FK indexes dropped | Composite/covering indexes serve the measured queries; composites satisfy the FK requirement, so no duplicate indexes | More write cost than the minimal FK indexes; only three access paths were changed |
| 18 | Price history and order status audit written by triggers | History must not depend on application code remembering to log | Trigger runs with the statement's privileges and uses `CURRENT_USER()` (shared app account, so "who" is the DB account, not a person) |
