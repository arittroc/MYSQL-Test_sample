# Assumptions log

Every statement about the Client's needs is an assumption. The Client has not sent
designs yet. Each assumption has an ID, the risk if it is wrong, and how to validate
it.

| ID | Assumption | Risk if wrong | How to validate |
|---|---|---|---|
| A-01 | The Client's business is a trading company with about 50–200 employees and two warehouses. | Table set and warehouse model may not fit her business. | First gap-analysis session; compare her entity list with this schema. |
| A-02 | The Client operates in India and uses INR. | Money convention, currency column and seed data would change. | Confirm country, currency and tax needs in intake. |
| A-03 | Each order is fulfilled from one warehouse. | Split shipments need an order-lines allocation table and new procedure logic. | Ask how orders are allocated across warehouses. |
| A-04 | Order statuses are pending, confirmed, shipped, completed and cancelled. | Lookup rows and valid transition rules would differ. | Sign off the status list during constraints review. |
| A-05 | Payments use card, bank transfer, cash and UPI, with pending/paid/failed/refunded states. | Lookup rows and payment rules would change. | Confirm payment methods and refund handling. |
| A-06 | The Client has database designs but they are not available yet. | The sample may not match her real entities and names. | Run the intake process in `docs/adapting-to-client-designs.md` when designs arrive. |
| A-07 | MySQL 8.4 LTS with plain numbered SQL migrations is an acceptable target. | A different MySQL version, engine or migration tool would change the setup. | Confirm target version, hosting and deployment preferences. |
| A-08 | Synthetic data only is acceptable for a sample. | Real sample data would need anonymisation and privacy checks. | Confirm she will not send real customer data for the sample. |
| A-09 | A small profile of 3,000 orders is enough for tests, and a 50,000-order profile is enough for local performance checks. | Real volumes may be far larger; index behaviour could differ. | Ask for row counts per table and yearly growth. |
| A-10 | Least-privilege roles and a tested backup/restore path matter to the Client. | Extra roles or simpler access may be wanted. | Confirm security and backup requirements. |
| A-11 | Online DDL lock time on large tables is not yet a constraint for the sample. | Production migrations may need a maintenance window or tool. | Ask about acceptable downtime and largest table size. |
| A-12 | The Client needs order, stock, monthly sales, customer value, margin and supplier reports. | Report list may be incomplete or different. | Review the list of her existing reports and map them. |
| A-13 | One AI agent runs the BMad personas under Arittro's direction; there is no human team. | Readers may assume a human team existed. | Stated plainly in every client-facing document. |
| A-14 | Arittro's MySQL project experience is limited; PostgreSQL and SQLite are stronger areas. | Overstating experience would mislead the Client. | Stated plainly in the report and README. |
