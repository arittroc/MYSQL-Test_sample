# Performance notes (measured, not estimated)

All plans and timings below are real `EXPLAIN ANALYZE` output from MySQL 8.4.8
on the build machine (Windows 11, local loopback, InnoDB, default settings) against
the **large seed profile**:

```bash
./scripts/seed.sh --large     # 50,000 orders, 125,532 order_items, 500 customers, 120 products
./scripts/migrate.sh down 007 # baseline: single-column FK indexes only
# run the EXPLAIN ANALYZE commands below
./scripts/migrate.sh up 007   # composite and covering indexes
# run the same EXPLAIN ANALYZE commands again
```

The seed load itself took about 20 seconds on this machine (as reported by `time`).
Single-run timings on one machine are not a benchmark; read the plan shapes and
the row counts first, then the milliseconds.

## Indexes added by migration 007

| Index | Columns | Serves | Replaces |
|---|---|---|---|
| `idx_orders_customer_date` | `orders (customer_id, order_date)` | Customer order history ordered by date | `idx_orders_customer_id` (leftmost prefix still satisfies the FK) |
| `idx_orders_status_date` | `orders (status_id, order_date)` | Status filter + date range reports | `idx_orders_status_id` |
| `idx_order_items_product_covering` | `order_items (product_id, order_id, quantity, line_total)` | Totals for one product without reading table rows | `idx_order_items_product_id` |

Why composites: the queries filter on the first column (`customer_id`, `status_id`,
`product_id`) and then range-scan or sort on the second (`order_date`) or read the
extra columns (`quantity`, `line_total`) from the index itself. One composite index
does the job of the old single-column FK index and adds the second column, so the
old index is dropped instead of kept.

Why not more indexes: every index adds write cost on `orders` and `order_items` and
uses InnoDB buffer pool memory. `order_date` alone is not indexed because the only
proven date-range query also filters by `status_id`; a separate `idx_orders_order_date`
was not added without a query that needs it. Low-selectivity columns such as
`is_active` are not indexed.

---

## Q1 — One customer's 10 latest orders

```sql
SELECT o.id, o.order_number, o.order_date, os.code, o.required_date
FROM orders o
JOIN order_statuses os ON os.id = o.status_id
WHERE o.customer_id = 14
ORDER BY o.order_date DESC
LIMIT 10;
```

### Before (only `idx_orders_customer_id`)

```text
*************************** 1. row ***************************
EXPLAIN: -> Limit: 10 row(s)  (cost=84.7 rows=10) (actual time=0.9..0.916 rows=10 loops=1)
    -> Nested loop inner join  (cost=84.7 rows=121) (actual time=0.898..0.914 rows=10 loops=1)
        -> Sort: o.order_date DESC  (cost=42.4 rows=121) (actual time=0.877..0.878 rows=10 loops=1)
            -> Index lookup on o using idx_orders_customer_id (customer_id=14)  (cost=42.4 rows=121) (actual time=0.199..0.77 rows=121 loops=1)
        -> Single-row index lookup on os using PRIMARY (id=o.status_id)  (cost=0.251 rows=1) (actual time=0.0032..0.00323 rows=1 loops=10)
```

### After (`idx_orders_customer_date`)

```text
*************************** 1. row ***************************
EXPLAIN: -> Limit: 10 row(s)  (cost=84.7 rows=10) (actual time=0.106..0.117 rows=10 loops=1)
    -> Nested loop inner join  (cost=84.7 rows=121) (actual time=0.106..0.117 rows=10 loops=1)
        -> Index lookup on o using idx_orders_customer_date (customer_id=14) (reverse)  (cost=42.4 rows=121) (actual time=0.0987..0.101 rows=10 loops=1)
        -> Single-row index lookup on os using PRIMARY (id=o.status_id)  (cost=0.251 rows=1) (actual time=0.00133..0.00136 rows=1 loops=10)
```

What changed: the separate `Sort: o.order_date DESC` step is gone. MySQL reads the
composite index backwards and stops after 10 rows (loops=1, rows=10 on orders instead
of reading all 121 orders and sorting them).

---

## Q2 — Completed revenue by month, 1 Jan – 30 Jun 2026

```sql
SELECT DATE_FORMAT(o.order_date, '%Y-%m') AS sales_month,
       COUNT(DISTINCT o.id) AS orders_count,
       SUM(oi.line_total) AS revenue
FROM orders o
JOIN order_items oi ON oi.order_id = o.id
WHERE o.status_id = 4
  AND o.order_date >= '2026-01-01' AND o.order_date < '2026-07-01'
GROUP BY DATE_FORMAT(o.order_date, '%Y-%m')
ORDER BY sales_month;
```

(`status_id = 4` is `completed`; see `order_statuses`.)

### Before (only `idx_orders_status_id`)

```text
*************************** 1. row ***************************
EXPLAIN: -> Group aggregate: count(distinct o.id), sum(oi.line_total)  (cost=14467 rows=247) (actual time=85.8..154 rows=6 loops=1)
    -> Nested loop inner join  (cost=8353 rows=61137) (actual time=71.4..141 rows=20876 loops=1)
        -> Sort: sales_month  (cost=541 rows=24897) (actual time=71.2..72.2 rows=8319 loops=1)
            -> Filter: ((o.order_date >= TIMESTAMP'2026-01-01 00:00:00') and (o.order_date < TIMESTAMP'2026-07-01 00:00:00'))  (cost=541 rows=24897) (actual time=1.95..61.9 rows=8319 loops=1)
                -> Index lookup on o using idx_orders_status_id (status_id=4)  (cost=541 rows=24897) (actual time=1.89..59 rows=32443 loops=1)
        -> Index lookup on oi using uq_order_items_order_product (order_id=o.id)  (cost=0.614 rows=2.46) (actual time=0.00708..0.00806 rows=2.51 loops=8319)
```

### After (`idx_orders_status_date`)

```text
*************************** 1. row ***************************
EXPLAIN: -> Group aggregate: count(distinct o.id), sum(oi.line_total)  (cost=20329 rows=195) (actual time=29.2..115 rows=6 loops=1)
    -> Nested loop inner join  (cost=16511 rows=38175) (actual time=12.8..102 rows=20876 loops=1)
        -> Sort: sales_month  (cost=3150 rows=15546) (actual time=12.1..13.1 rows=8319 loops=1)
            -> Filter: ((o.status_id = 4) and (o.order_date >= TIMESTAMP'2026-01-01 00:00:00') and (o.order_date < TIMESTAMP'2026-07-01 00:00:00'))  (cost=3150 rows=15546) (actual time=0.305..5.36 rows=8319 loops=1)
                -> Covering index range scan on o using idx_orders_status_date over (status_id = 4 AND '2026-01-01 00:00:00' <= order_date < '2026-07-01 00:00:00')  (cost=3150 rows=15546) (actual time=0.296..3.92 rows=8319 loops=1)
        -> Index lookup on oi using uq_order_items_order_product (order_id=o.id)  (cost=0.614 rows=2.46) (actual time=0.00938..0.0104 rows=2.51 loops=8319)
```

What changed: the scan on `orders` reads only rows in the date range of the completed
status (`Covering index range scan`, 8,319 rows) instead of every completed order
(32,443 rows) and filtering dates afterwards. Measured time went from about 154 ms to
about 115 ms on this machine. The join to `order_items` (8,319 index lookups) now
dominates the time, which is why the gain is moderate.

---

## Q3 — Sales totals for one product

```sql
SELECT COUNT(*) AS line_count,
       COALESCE(SUM(oi.quantity), 0) AS units_sold,
       COALESCE(SUM(oi.line_total), 0.00) AS revenue
FROM order_items oi
WHERE oi.product_id = 7;
```

### Before (only `idx_order_items_product_id`)

```text
*************************** 1. row ***************************
EXPLAIN: -> Aggregate: sum(oi.line_total), sum(oi.quantity), count(0)  (cost=471 rows=1) (actual time=2.07..2.07 rows=1 loops=1)
    -> Index lookup on oi using idx_order_items_product_id (product_id=7)  (cost=366 rows=1047) (actual time=0.24..1.95 rows=1047 loops=1)
```

### After (`idx_order_items_product_covering`)

```text
*************************** 1. row ***************************
EXPLAIN: -> Aggregate: sum(oi.line_total), sum(oi.quantity), count(0)  (cost=215 rows=1) (actual time=0.748..0.748 rows=1 loops=1)
    -> Covering index lookup on oi using idx_order_items_product_covering (product_id=7)  (cost=110 rows=1047) (actual time=0.182..0.523 rows=1047 loops=1)
```

What changed: the plan says `Covering index lookup`: `quantity` and `line_total` are
in the index, so MySQL does not read the 1,047 `order_items` rows. Measured time went
from about 2.07 ms to about 0.75 ms for this small lookup; the important part is the
plan shape, which also holds when a product has far more order lines.

---

## Honest limits of this evidence

- One machine, one dataset, one run per query. Buffer pool state was not controlled
  between runs.
- The dataset is synthetic and small by warehouse standards (50k orders). These
  numbers show that the indexes change the access path as intended; they are not a
  capacity plan.
- Q2 still sorts the grouped result. A stored summary table or an index on a generated
  month column would remove that sort, but that adds write cost and is not needed at
  this size.
- Migration 007 was applied, rolled back and re-applied during this measurement; the
  test suite also rolls migration 008 down and up on seeded data.
