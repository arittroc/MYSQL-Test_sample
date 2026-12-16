#!/usr/bin/env python3
"""Deterministic synthetic seed generator for the Northline Trading sample database.

Why Python + Faker: a fixed random seed gives repeatable data, and Python keeps
foreign keys consistent across 20 tables and two size profiles. The output is plain
SQL with explicit column lists, so loading needs only the mysql client.

Usage:
    python db/seed/generate_seed.py --profile small --seed 424242 --out db/seed/build/seed_small.sql
    python db/seed/generate_seed.py --profile large --seed 424242 --out db/seed/build/seed_large.sql
"""

from __future__ import annotations

import argparse
import json
import random
from datetime import date, datetime, timedelta
from decimal import Decimal, ROUND_HALF_UP

from faker import Faker

PROFILES = {
    # small is the default: quick to seed, enough rows for every view and test.
    "small": {"employees": 100, "customers": 120, "products": 60, "suppliers": 15, "orders": 3000},
    # large is for performance work (~50k orders).
    "large": {"employees": 100, "customers": 500, "products": 120, "suppliers": 30, "orders": 50000},
}

ORDER_WINDOW_START = datetime(2025, 1, 1, 0, 0, 0)
ORDER_WINDOW_END = datetime(2026, 12, 10, 23, 59, 59)
STATUS_IDS = {"pending": 1, "confirmed": 2, "shipped": 3, "completed": 4, "cancelled": 5}
PAYMENT_STATUS_IDS = {"pending": 1, "paid": 2, "failed": 3, "refunded": 4}

DEPARTMENTS = [
    (1, "Sales", "Kolkata HQ"),
    (2, "Warehouse Operations", "Kolkata HQ"),
    (3, "Procurement", "Kolkata HQ"),
    (4, "Finance", "Kolkata HQ"),
    (5, "Customer Service", "Kolkata HQ"),
    (6, "Administration", "Kolkata HQ"),
]
JOB_TITLES = {
    1: ["Sales Executive", "Senior Sales Executive", "Sales Manager"],
    2: ["Warehouse Associate", "Warehouse Supervisor", "Inventory Controller"],
    3: ["Procurement Officer", "Buyer", "Procurement Manager"],
    4: ["Accounts Assistant", "Accountant", "Finance Manager"],
    5: ["Support Associate", "Support Team Lead", "Customer Service Manager"],
    6: ["HR Assistant", "Office Administrator", "Operations Manager"],
}

WAREHOUSES = [
    (1, "KOL", "Kolkata Central Warehouse", "Kolkata", "West Bengal", "24/2 Fictional Logistics Park, Taratala"),
    (2, "PUN", "Pune Distribution Hub", "Pune", "Maharashtra", "Plot 17, Fictional Industrial Estate, Chakan"),
]

# Top-level categories (ids 1-6) and leaf categories (ids 7-18).
TOP_CATEGORIES = [
    (1, "Electronics", "electronics"),
    (2, "Office Supplies", "office-supplies"),
    (3, "Furniture", "furniture"),
    (4, "Industrial Tools", "industrial-tools"),
    (5, "Safety Equipment", "safety-equipment"),
    (6, "Packaging", "packaging"),
]
LEAF_CATEGORIES = [
    (7, 1, "Mobile Accessories", "mobile-accessories"),
    (8, 1, "Computer Peripherals", "computer-peripherals"),
    (9, 2, "Paper Products", "paper-products"),
    (10, 2, "Writing Instruments", "writing-instruments"),
    (11, 3, "Office Chairs", "office-chairs"),
    (12, 3, "Desks and Storage", "desks-and-storage"),
    (13, 4, "Hand Tools", "hand-tools"),
    (14, 4, "Power Tools", "power-tools"),
    (15, 5, "Workwear", "workwear"),
    (16, 5, "Safety Gear", "safety-gear"),
    (17, 6, "Boxes and Cartons", "boxes-and-cartons"),
    (18, 6, "Tapes and Wraps", "tapes-and-wraps"),
]
LEAF_TOP = {leaf_id: top_id for leaf_id, top_id, _, _ in LEAF_CATEGORIES}
LEAF_ITEMS = {
    7: ["Power Bank", "Phone Case", "Charging Cable", "Bluetooth Speaker", "Phone Stand"],
    8: ["Wireless Mouse", "USB-C Hub", "Keyboard", "Laptop Stand", "Webcam"],
    9: ["A4 Paper Ream", "Notebook", "Sticky Notes", "Legal Pad", "Envelope Pack"],
    10: ["Ball Pen Set", "Gel Pen Pack", "Highlighter Set", "Marker Set", "Pencil Box"],
    11: ["Task Chair", "Executive Chair", "Visitor Chair", "Stool", "Chair Mat"],
    12: ["Writing Desk", "Filing Cabinet", "Bookshelf", "Drawer Unit", "Conference Table"],
    13: ["Hammer", "Screwdriver Set", "Wrench Set", "Measuring Tape", "Pliers"],
    14: ["Cordless Drill", "Angle Grinder", "Heat Gun", "Electric Sander", "Jigsaw"],
    15: ["Safety Vest", "Work Gloves", "Steel-Toe Boots", "Coverall", "Hard Hat"],
    16: ["Safety Goggles", "Ear Muffs", "Respirator Mask", "Face Shield", "First Aid Kit"],
    17: ["Corrugated Box", "Shipping Carton", "Mailer Box", "Bubble Wrap Roll", "Stretch Film Roll"],
    18: ["Packing Tape", "Strapping Roll", "Fragile Label Roll", "Pallet Wrap", "Edge Protector"],
}
BRANDS = ["Northline", "Aster", "Kestrel", "Banyan", "Orbit", "Terra", "Sagar", "Meridian"]
PRICE_RANGE = {  # (low, high) in INR per top-level category
    1: (499, 14999),
    2: (49, 899),
    3: (2499, 24999),
    4: (299, 18999),
    5: (199, 4999),
    6: (99, 2999),
}
ATTRIBUTE_CHOICES = {
    "colour": ["Black", "Grey", "Blue", "White", "Green"],
    "warranty_months": [0, 6, 12, 24],
    "pack_size": [1, 2, 6, 12, 24],
}
SUPPLIER_SUFFIXES = ["Traders", "Distributors", "Enterprises", "Supply Co", "Marketing"]


def sql_literal(value) -> str:
    """Format a Python value as a MySQL literal (strings escaped, money as plain decimals)."""
    if value is None:
        return "NULL"
    if isinstance(value, bool):
        return "1" if value else "0"
    if isinstance(value, int):
        return str(value)
    if isinstance(value, Decimal):
        return format(value, "f")
    if isinstance(value, float):
        return format(Decimal(str(value)).quantize(Decimal("0.01"), rounding=ROUND_HALF_UP), "f")
    if isinstance(value, datetime):
        return "'" + value.strftime("%Y-%m-%d %H:%M:%S") + "'"
    if isinstance(value, date):
        return "'" + value.strftime("%Y-%m-%d") + "'"
    text = str(value)
    text = text.replace("\\", "\\\\").replace("'", "''")
    return "'" + text + "'"


def money(value: float) -> Decimal:
    return Decimal(str(value)).quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)


class SqlWriter:
    """Buffers SQL statements and batches INSERTs for fast loading."""

    def __init__(self) -> None:
        self.parts: list[str] = []
        self.row_counts: dict[str, int] = {}

    def raw(self, statement: str) -> None:
        self.parts.append(statement)

    def insert(self, table: str, columns: list[str], rows: list[list], batch: int = 200) -> None:
        if not rows:
            return
        self.row_counts[table] = self.row_counts.get(table, 0) + len(rows)
        col_sql = "(" + ", ".join(columns) + ")"
        for start in range(0, len(rows), batch):
            chunk = rows[start : start + batch]
            values = ",\n".join("(" + ", ".join(sql_literal(v) for v in row) + ")" for row in chunk)
            self.parts.append(f"INSERT INTO {table} {col_sql} VALUES\n{values};")

    def text(self) -> str:
        return "\n\n".join(self.parts) + "\n"


def build_seed(profile_name: str, seed: int) -> SqlWriter:
    cfg = PROFILES[profile_name]
    rng = random.Random(seed)
    # Faker en_IN gives Indian names and cities; the instance seed keeps it repeatable.
    fake = Faker("en_IN")
    fake.seed_instance(seed)

    w = SqlWriter()
    w.raw(
        f"-- Seed file for profile={profile_name}, seed={seed}. Generated by db/seed/generate_seed.py.\n"
        "-- Synthetic data only. Reloading truncates all data tables first.\n"
        "-- Requires migration 008 (customers.loyalty_points).\n"
        "SET NAMES utf8mb4;\nSET FOREIGN_KEY_CHECKS = 0;"
    )
    tables_to_clear = [
        "audit_log", "price_history", "payments", "order_items", "orders",
        "inventory", "warehouses", "product_suppliers", "suppliers", "products",
        "product_categories", "customer_addresses", "customers", "employees",
        "departments", "code_sequences",
    ]
    w.raw("\n".join(f"TRUNCATE TABLE {t};" for t in tables_to_clear))
    w.raw("SET FOREIGN_KEY_CHECKS = 1;\nSTART TRANSACTION;")

    # ---------- departments ----------
    w.insert(
        "departments", ["id", "name", "location"],
        [[d[0], d[1], d[2]] for d in DEPARTMENTS],
    )

    # ---------- employees ----------
    n_emp = cfg["employees"]
    emp_rows = []
    sales_reps: list[int] = []
    terminated_ids = set(rng.sample(range(7, n_emp + 1), k=min(8, max(1, n_emp - 6))))
    for emp_id in range(1, n_emp + 1):
        if emp_id <= 6:
            dept_id = emp_id  # first six employees are department heads
            manager_id = None
            title = JOB_TITLES[dept_id][-1]
        else:
            dept_id = rng.randint(1, 6)
            manager_id = dept_id
            title = rng.choice(JOB_TITLES[dept_id][:-1])
        first = fake.first_name()
        last = fake.last_name()
        hire = date(2012, 1, 1) + timedelta(days=rng.randint(0, 5100))
        is_active = 1
        termination = None
        if emp_id in terminated_ids:
            is_active = 0
            termination = min(hire + timedelta(days=rng.randint(365, 1500)), date(2026, 11, 30))
        emp_rows.append([
            emp_id, f"EMP-{emp_id:04d}", first, last,
            f"emp{emp_id:03d}@northline.example", dept_id, manager_id, title,
            hire, termination, is_active,
            datetime(2012, 1, 1) + timedelta(days=rng.randint(0, 3000)),
        ])
        if dept_id == 1 and is_active == 1:
            sales_reps.append(emp_id)
    w.insert(
        "employees",
        ["id", "employee_code", "first_name", "last_name", "email", "department_id",
         "manager_id", "job_title", "hire_date", "termination_date", "is_active", "created_at"],
        emp_rows,
    )

    # ---------- categories ----------
    w.insert(
        "product_categories", ["id", "parent_id", "name", "slug", "description"],
        [[c[0], None, c[1], c[2], f"Top-level category: {c[1]}"] for c in TOP_CATEGORIES]
        + [[c[0], c[1], c[2], c[3], f"Sub-category of category {c[1]}"] for c in LEAF_CATEGORIES],
    )

    # ---------- products ----------
    n_products = cfg["products"]
    product_price: dict[int, Decimal] = {}
    product_cost: dict[int, Decimal] = {}
    product_rows = []
    leaf_ids = [c[0] for c in LEAF_CATEGORIES]
    for pid in range(1, n_products + 1):
        leaf_id = leaf_ids[(pid - 1) % len(leaf_ids)]
        top_id = LEAF_TOP[leaf_id]
        brand = rng.choice(BRANDS)
        item = rng.choice(LEAF_ITEMS[leaf_id])
        model = f"{rng.choice('ABCDEFGHJKLMNPQRSTUVWXYZ')}{rng.randint(100, 999)}"
        lo, hi = PRICE_RANGE[top_id]
        price = money(round(rng.uniform(lo, hi), 2))
        cost = money(float(price) * rng.uniform(0.55, 0.78))
        product_price[pid] = price
        product_cost[pid] = cost
        attributes = json.dumps(
            {
                "colour": rng.choice(ATTRIBUTE_CHOICES["colour"]),
                "warranty_months": rng.choice(ATTRIBUTE_CHOICES["warranty_months"]),
                "pack_size": rng.choice(ATTRIBUTE_CHOICES["pack_size"]),
            },
            sort_keys=True,
        )
        discontinued = None
        is_active = 1
        if pid % 20 == 0:  # a few soft-deleted products keep order history resolvable
            is_active = 0
            discontinued = datetime(2026, rng.randint(1, 9), rng.randint(1, 28), 10, 0, 0)
        product_rows.append([
            pid, f"SKU-{pid:05d}", f"{brand} {item} {model}", leaf_id,
            f"Synthetic catalogue item generated for the sample database ({item}).",
            price, cost, attributes, is_active, discontinued,
            datetime(2024, 1, 1) + timedelta(days=rng.randint(0, 500)),
        ])
    w.insert(
        "products",
        ["id", "sku", "name", "category_id", "description", "unit_price", "cost_price",
         "attributes", "is_active", "discontinued_at", "created_at"],
        product_rows,
    )

    # ---------- suppliers and product_suppliers ----------
    n_suppliers = cfg["suppliers"]
    supplier_rows = []
    for sid in range(1, n_suppliers + 1):
        supplier_rows.append([
            sid, f"SUP-{sid:03d}", f"{fake.company()} {rng.choice(SUPPLIER_SUFFIXES)}",
            fake.name(), f"supplier{sid:03d}@supplier.example",
            "+91-" + fake.numerify("9#########"), fake.city(), "IN", 1,
            datetime(2023, 1, 1) + timedelta(days=rng.randint(0, 700)),
        ])
    w.insert(
        "suppliers",
        ["id", "supplier_code", "company_name", "contact_name", "email", "phone",
         "city", "country", "is_active", "created_at"],
        supplier_rows,
    )
    ps_rows = []
    ps_id = 0
    for pid in range(1, n_products + 1):
        k = rng.randint(1, min(3, n_suppliers))
        for index, sid in enumerate(rng.sample(range(1, n_suppliers + 1), k=k)):
            ps_id += 1
            ps_rows.append([
                ps_id, pid, sid, f"S{sid:03d}-{pid:05d}",
                money(float(product_cost[pid]) * rng.uniform(0.9, 1.1)),
                rng.randint(2, 21), 1 if index == 0 else 0,
            ])
    w.insert(
        "product_suppliers",
        ["id", "product_id", "supplier_id", "supplier_sku", "supplier_price",
         "lead_time_days", "is_preferred"],
        ps_rows,
    )

    # ---------- warehouses and inventory ----------
    w.insert(
        "warehouses", ["id", "code", "name", "city", "state", "address_line"],
        [list(row) for row in WAREHOUSES],
    )
    inv_rows = []
    inv_id = 0
    low_stock_pairs = set()
    while len(low_stock_pairs) < 8:
        low_stock_pairs.add((rng.randint(1, 2), rng.randint(1, n_products)))
    for warehouse_id in (1, 2):
        for pid in range(1, n_products + 1):
            inv_id += 1
            reorder = rng.choice([10, 15, 20, 25, 30, 40])
            if (warehouse_id, pid) in low_stock_pairs:
                qty = rng.randint(0, reorder)  # at or below reorder level
            else:
                qty = rng.randint(reorder + 20, 250)
            inv_rows.append([inv_id, warehouse_id, pid, qty, reorder])
    w.insert(
        "inventory", ["id", "warehouse_id", "product_id", "quantity_on_hand", "reorder_level"],
        inv_rows,
    )

    # ---------- customers and addresses ----------
    n_customers = cfg["customers"]
    customer_rows = []
    active_customers: list[int] = []
    address_rows = []
    shipping_by_customer: dict[int, list[int]] = {}
    addr_id = 0
    for cid in range(1, n_customers + 1):
        is_business = rng.random() < 0.55
        company_name = f"{fake.company()} {rng.choice(SUPPLIER_SUFFIXES)}" if is_business else None
        first = fake.first_name()
        last = fake.last_name()
        is_active = 0 if rng.random() < 0.05 else 1
        if is_active:
            active_customers.append(cid)
        created = datetime(2022, 1, 1) + timedelta(days=rng.randint(0, 1200))
        customer_rows.append([
            cid, f"CUST-{cid:05d}", "business" if is_business else "retail", company_name,
            first, last, f"customer{cid:05d}@customer.example",
            "+91-" + fake.numerify("9#########"), is_active, 0, created,
        ])
        shipping_ids: list[int] = []
        n_ship = 2 if rng.random() < 0.25 else 1
        for a_type, count in (("billing", 1), ("shipping", n_ship)):
            for i in range(count):
                addr_id += 1
                if a_type == "shipping":
                    shipping_ids.append(addr_id)
                address_rows.append([
                    addr_id, cid, a_type,
                    f"{fake.building_number()}, {fake.street_name()}",
                    f"Floor {rng.randint(1, 5)}" if rng.random() < 0.4 else None,
                    fake.city(), fake.state(), fake.postcode(), "IN",
                    1 if i == 0 else 0, created,
                ])
        shipping_by_customer[cid] = shipping_ids
    w.insert(
        "customers",
        ["id", "customer_code", "customer_type", "company_name", "contact_first_name",
         "contact_last_name", "email", "phone", "is_active", "loyalty_points", "created_at"],
        customer_rows,
    )
    w.insert(
        "customer_addresses",
        ["id", "customer_id", "address_type", "line1", "line2", "city", "state",
         "postal_code", "country", "is_default", "created_at"],
        address_rows,
    )

    # ---------- orders, items, payments, audit ----------
    n_orders = cfg["orders"]
    window_seconds = int((ORDER_WINDOW_END - ORDER_WINDOW_START).total_seconds())
    order_rows = []
    item_rows = []
    payment_rows = []
    audit_rows = []
    order_total: dict[int, Decimal] = {}
    spend_by_customer: dict[int, Decimal] = {}
    item_id = 0
    payment_id = 0
    product_ids = list(range(1, n_products + 1))

    for oid in range(1, n_orders + 1):
        customer_id = rng.choice(active_customers) if rng.random() < 0.93 else rng.randint(1, n_customers)
        order_dt = ORDER_WINDOW_START + timedelta(seconds=rng.randint(0, window_seconds))
        roll = rng.random()
        if roll < 0.65:
            status = "completed"
        elif roll < 0.75:
            status = "shipped"
        elif roll < 0.83:
            status = "confirmed"
        elif roll < 0.88:
            status = "pending"
        else:
            status = "cancelled"
        shipping_ids = shipping_by_customer[customer_id]
        shipping_address_id = rng.choice(shipping_ids) if shipping_ids else None
        required = (order_dt + timedelta(days=rng.randint(3, 10))).date()
        cancelled_at = None
        notes = None
        if rng.random() < 0.08:
            notes = rng.choice(
                ["Leave at reception", "Call before delivery", "Fragile items", "Urgent dispatch", "GST invoice needed"]
            )
        order_rows.append([
            oid, f"ORD-{order_dt:%Y%m}-{oid:06d}", customer_id, rng.choice(sales_reps),
            STATUS_IDS[status], rng.choice([1, 2]), shipping_address_id, order_dt, required, notes,
            cancelled_at, order_dt, order_dt,
        ])

        # Lines: distinct products, quantities weighted to small values.
        n_lines = rng.choices([1, 2, 3, 4, 5], weights=[25, 30, 22, 15, 8])[0]
        chosen = rng.sample(product_ids, k=min(n_lines, len(product_ids)))
        total = Decimal("0.00")
        for pid in chosen:
            item_id += 1
            qty = rng.choices([1, 2, 3, 4, 5, 6, 8, 10, 12, 20], weights=[30, 22, 15, 10, 7, 5, 4, 3, 2, 2])[0]
            price = product_price[pid]
            discount = Decimal("0.00") if rng.random() < 0.72 else Decimal(str(rng.choice([5, 10, 15])))
            line_total = money(float(qty * price * (Decimal("1") - discount / Decimal("100"))))
            total += line_total
            item_rows.append([item_id, oid, pid, qty, price, discount])
        total = money(float(total))
        order_total[oid] = total

        # Payments: completed orders are paid (15% in two halves), open orders may be pending.
        if status == "completed":
            if rng.random() < 0.15 and total >= Decimal("2.00"):
                first = money(float(total) / 2)
                second = money(float(total) - float(first))
                for idx, part in enumerate((first, second), start=1):
                    payment_id += 1
                    payment_rows.append([
                        payment_id, oid, rng.randint(1, 4), PAYMENT_STATUS_IDS["paid"], part,
                        f"PAY-{oid:06d}-{idx:02d}",
                        order_dt + timedelta(hours=rng.randint(1, 72), days=idx - 1), order_dt,
                    ])
            else:
                payment_id += 1
                payment_rows.append([
                    payment_id, oid, rng.randint(1, 4), PAYMENT_STATUS_IDS["paid"], total,
                    f"PAY-{oid:06d}-01", order_dt + timedelta(hours=rng.randint(1, 72)), order_dt,
                ])
            spend_by_customer[customer_id] = spend_by_customer.get(customer_id, Decimal("0.00")) + total
        elif status == "cancelled":
            cancelled_at = order_dt + timedelta(days=rng.randint(1, 6))
            # The order row was appended above; record its cancellation time now.
            order_rows[-1][10] = cancelled_at
            if rng.random() < 0.5:
                payment_id += 1
                payment_rows.append([
                    payment_id, oid, rng.randint(1, 4), PAYMENT_STATUS_IDS["refunded"], total,
                    f"PAY-{oid:06d}-01", order_dt + timedelta(hours=rng.randint(1, 24)), order_dt,
                ])
        elif status in ("shipped", "confirmed"):
            if rng.random() < 0.6:
                payment_id += 1
                payment_rows.append([
                    payment_id, oid, rng.randint(1, 4), PAYMENT_STATUS_IDS["paid"], total,
                    f"PAY-{oid:06d}-01", order_dt + timedelta(hours=rng.randint(1, 72)), order_dt,
                ])
            else:
                payment_id += 1
                payment_rows.append([
                    payment_id, oid, rng.randint(1, 4), PAYMENT_STATUS_IDS["pending"], total,
                    f"PAY-{oid:06d}-01", None, order_dt,
                ])
        else:  # pending
            if rng.random() < 0.5:
                payment_id += 1
                payment_rows.append([
                    payment_id, oid, rng.randint(1, 4), PAYMENT_STATUS_IDS["pending"], total,
                    f"PAY-{oid:06d}-01", None, order_dt,
                ])

        # Audit trail: one UPDATE row per status step the order went through.
        path = {
            "pending": [],
            "confirmed": ["confirmed"],
            "shipped": ["confirmed", "shipped"],
            "completed": ["confirmed", "shipped", "completed"],
            "cancelled": ["cancelled"],
        }[status]
        previous = "pending"
        step_time = order_dt
        for new_status in path:
            step_time = step_time + timedelta(hours=rng.randint(2, 96))
            if step_time > datetime(2026, 12, 16, 0, 0, 0):
                step_time = order_dt + timedelta(hours=1)
            audit_rows.append([
                "orders", oid, "UPDATE",
                json.dumps({"status": previous}), json.dumps({"status": new_status}),
                "seed@localhost", step_time,
            ])
            previous = new_status

    w.insert(
        "orders",
        ["id", "order_number", "customer_id", "sales_rep_id", "status_id", "warehouse_id",
         "shipping_address_id", "order_date", "required_date", "notes", "cancelled_at",
         "created_at", "updated_at"],
        order_rows, batch=500,
    )
    w.insert(
        "order_items",
        ["id", "order_id", "product_id", "quantity", "unit_price", "discount_percent"],
        item_rows, batch=500,
    )
    w.insert(
        "payments",
        ["id", "order_id", "payment_method_id", "payment_status_id", "amount",
         "reference", "paid_at", "created_at"],
        payment_rows, batch=500,
    )
    w.insert(
        "audit_log",
        ["table_name", "record_id", "action", "old_data", "new_data", "changed_by", "changed_at"],
        audit_rows, batch=500,
    )

    # ---------- price history (coherent chain ending at the current price) ----------
    history_rows = []
    for pid in rng.sample(product_ids, k=min(15, len(product_ids))):
        current = product_price[pid]
        n_changes = rng.randint(1, 3)
        change_dates = sorted(
            datetime(2024, 1, 1) + timedelta(days=rng.randint(0, 330)) for _ in range(n_changes)
        )
        chain = []
        new_price = current
        for _ in reversed(change_dates):
            old_price = money(float(new_price) * rng.uniform(0.9, 1.1))
            if old_price == new_price:
                old_price = money(float(new_price) + 10.0)
            chain.append((old_price, new_price))
            new_price = old_price
        chain.reverse()
        for changed_at, (old_price, new_price) in zip(change_dates, chain):
            history_rows.append([pid, old_price, new_price, "seed@localhost", changed_at])
    w.insert(
        "price_history",
        ["product_id", "old_price", "new_price", "changed_by", "changed_at"],
        history_rows,
    )

    # Loyalty points formula shared with migration 008: 1 point per 10 INR of completed orders.
    w.raw(
        "UPDATE customers c\n"
        "JOIN (\n"
        "  SELECT o.customer_id, FLOOR(SUM(oi.line_total) / 10) AS points\n"
        "  FROM orders o\n"
        "  JOIN order_statuses os ON os.id = o.status_id AND os.code = 'completed'\n"
        "  JOIN order_items oi ON oi.order_id = o.id\n"
        "  GROUP BY o.customer_id\n"
        ") t ON t.customer_id = c.id\n"
        "SET c.loyalty_points = t.points;"
    )
    w.raw(f"INSERT INTO code_sequences (name, next_value) VALUES ('order', {n_orders + 1});")
    w.raw("COMMIT;")
    return w


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Generate deterministic seed SQL for the BMad trading sample.")
    parser.add_argument("--profile", choices=PROFILES.keys(), default="small")
    parser.add_argument("--seed", type=int, default=424242)
    parser.add_argument("--out", required=True)
    args = parser.parse_args()
    writer = build_seed(args.profile, args.seed)
    with open(args.out, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(writer.text())
    print(f"Wrote {args.out}")
    for table, count in writer.row_counts.items():
        print(f"  {table}: {count}")
