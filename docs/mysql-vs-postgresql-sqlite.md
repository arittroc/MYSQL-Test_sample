# MySQL vs PostgreSQL vs SQLite — practical translation notes

Arittro's main database experience is PostgreSQL and SQLite; this project is MySQL.
This page records what was **verified on MySQL 8.4.8** in this repo and marks anything
not verified here. No PostgreSQL or SQLite server was run on the build machine, so the
other-engine column describes documented behaviour and must be re-checked on a real
server before relying on it.

## Summary table

| Topic | MySQL 8.4 (verified here) | PostgreSQL (not run here) | SQLite (not run here) |
|---|---|---|---|
| Auto-number primary key | `BIGINT UNSIGNED AUTO_INCREMENT` (schema) | `GENERATED ... AS IDENTITY` or `bigserial` | `INTEGER PRIMARY KEY AUTOINCREMENT` |
| Identifier quoting | Backticks (`` `name` ``); double quotes are string literals by default | Double quotes for identifiers | Double quotes for identifiers (and backticks for compatibility) |
| String comparison | Default `utf8mb4_0900_ai_ci` is case- and accent-insensitive | Case-sensitive per collation | Case-sensitive by default (`BINARY` collation for exact) |
| UNIQUE with mixed case | Verified: inserting `CUSTOMER00001@...` fails against `customer00001@...` (error 1062) | Unique is case-sensitive unless using `citext` or a case-insensitive collation | Case-sensitive by default |
| GROUP BY | `ONLY_FULL_GROUP_BY` is on by default (verified via `@@sql_mode`) | Requires all non-aggregated columns in GROUP BY (or PK functional dependency) | Permits bare columns (picks an arbitrary row) |
| CHECK constraints | Enforced (error 3819 in tests) | Enforced | Enforced since SQLite 3.37 (older versions ignored CHECK) |
| Partial indexes (`WHERE` on index) | Not supported; use generated columns or composite indexes | Supported | Supported |
| Stored procedures | `CREATE PROCEDURE` + `DELIMITER` in client; `CALL`; OUT params | PL/pgSQL `CREATE PROCEDURE` / functions | Not supported |
| Triggers | `BEFORE/AFTER` per row; cannot be on views | Row/statement triggers, needs trigger function | Row triggers supported |
| Raise custom error | `SIGNAL SQLSTATE '45000' SET MYSQL_ERRNO = ..., MESSAGE_TEXT = ...` | `RAISE EXCEPTION` with SQLSTATE | `RAISE(ABORT, '...')` |
| Row locking | `SELECT ... FOR UPDATE` inside a transaction (used in both procedures) | Same syntax | Whole-database lock on write; no row-level locks |
| JSON | Native `JSON` type, validated on insert (verified: seed `JSON_VALID` test) | `jsonb` (binary, indexable with GIN) | JSON functions on TEXT, no JSON type before 3.45 JSONB |
| Generated columns | `GENERATED ALWAYS AS (...) STORED` (verified: `order_items.line_total`) | `GENERATED ALWAYS AS (...) STORED` | Generated columns since 3.31 |
| `FLOAT`/`DOUBLE` vs money | Use `DECIMAL(12,2)` (schema) | `NUMERIC(12,2)` | Money stored as INTEGER cents or NUMERIC (dynamic typing accepts anything) |
| Date/time type | `DATETIME` (no time zone conversion) vs `TIMESTAMP` (automatic, 2038 limit) | `timestamp with time zone` / `timestamp without time zone` | TEXT/REAL storage; no true date type |
| Roles | `CREATE ROLE`, `GRANT role TO user`, `SET DEFAULT ROLE` (verified: permission tests) | `CREATE ROLE` + `GRANT` (login roles are separate) | No users/roles (file permissions) |
| Case of table names | `lower_case_table_names = 1` on this Windows build (verified) | Folds unquoted names to lower case | Table names case-insensitive in queries |
| Insert returning id | `LAST_INSERT_ID()` (used in `sp_place_order`) | `RETURNING id` | `last_insert_rowid()` |
| Upsert | `INSERT ... ON DUPLICATE KEY UPDATE` (used in migration 001) | `INSERT ... ON CONFLICT DO UPDATE` | `INSERT ... ON CONFLICT DO UPDATE` |
| Recursive CTE | `WITH RECURSIVE` supported (used in Q08) | Same syntax | Same syntax |

## Notes on the most common surprises

### 1. Quoting and identifiers

MySQL treats double quotes as string literals unless `ANSI_QUOTES` is enabled.
Verified: `SELECT ("double quoted")` returns the string. Use backticks for identifiers
that clash with reserved words or contain special characters; otherwise plain
lower_snake_case needs no quoting at all.

### 2. Case-insensitive text by default

Verified on this server (`@@collation_server = utf8mb4_0900_ai_ci`, expression
`'abc' = 'ABC' COLLATE utf8mb4_0900_ai_ci` returns 1) and through the schema: the
seed's `CUSTOMER00001@CUSTOMER.EXAMPLE` hit the unique key of `customer00001@customer.example`
(error 1062). Decide deliberately per column: keep `_ai_ci` for names and emails, or use
`utf8mb4_0900_as_cs` / `utf8mb4_bin` for case-sensitive codes. PostgreSQL is
case-sensitive by default; SQLite compares text as binary unless a NOCASE collation is used.

### 3. GROUP BY is strict

`ONLY_FULL_GROUP_BY` is part of the default `sql_mode` on this MySQL 8.4.8 install
(verified). Every non-aggregated selected column must be grouped or functionally
dependent on a grouped primary key. SQLite is looser; PostgreSQL is similar to MySQL here.

### 4. CHECK is real, but still simple

CHECK constraints are enforced and named errors come back as error 3819 (tested for
negative prices, zero quantity, discount range and negative loyalty points). MySQL
CHECK cannot reference other tables or use non-deterministic functions; use triggers
for cross-row rules (here `trg_inventory_block_negative`).

### 5. No partial indexes

PostgreSQL and SQLite can index only the rows matching a condition (for example
`WHERE status = 'pending'`). MySQL has no partial index syntax. Options:
a composite index whose leading columns match the query (what migration 007 does), a
generated column that is NULL for excluded rows and indexed, or a separate summary table.
The composite/generated options were not needed here beyond migration 007.

### 6. Stored procedures and DELIMITER

`mysql` client scripts use `DELIMITER $$` around `CREATE PROCEDURE` and triggers so
the inner semicolons are not treated as statement ends. `SIGNAL` only accepts a
variable or literal for `MESSAGE_TEXT`, not an expression like `CONCAT(...)`; the
procedures build a `v_msg` variable first. Custom error numbers (45001-45010) are set
with `MYSQL_ERRNO` and tested by number in `db/tests/` and `scripts/test.sh`.

### 7. Locking

`SELECT ... FOR UPDATE` locks the selected rows until `COMMIT` or `ROLLBACK`
(used in `sp_place_order` for `inventory` and `code_sequences`, and in
`sp_cancel_order` for the `orders` row). SQLite has no row-level locking; PostgreSQL
has the same syntax. Tests prove the rollback behaviour on insufficient stock.

### 8. JSON

`products.attributes` is a native `JSON` column. Inserts with invalid JSON are rejected
(JSON type validation) and tests check `JSON_VALID(attributes) = 1` for all seeded rows.
MySQL JSON cannot be indexed directly the way PostgreSQL `jsonb` uses GIN; promote a
field to a generated column and index that if it must be filtered quickly. That was
not needed here.

### 9. Returning generated ids and upserts

MySQL uses `LAST_INSERT_ID()` (used in `sp_place_order`); PostgreSQL uses
`RETURNING id`. Migration 001 seeds lookup rows with
`INSERT ... AS new ON DUPLICATE KEY UPDATE`, which is MySQL-specific; PostgreSQL and
SQLite use `ON CONFLICT ... DO UPDATE`.

## What is not verified here

- Any PostgreSQL or SQLite statement on this page was **not executed** for this project.
  Treat those columns as documented behaviour to confirm on the target server.
- MySQL replication, GTID, performance_schema and optimizer hints were not explored.
- Behaviour of `utf8mb4_0900_ai_ci` for Indic scripts beyond basic equality was not tested
  with real language samples; the seed's names are synthetic Faker `en_IN` strings.
