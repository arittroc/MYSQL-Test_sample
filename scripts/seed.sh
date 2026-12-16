#!/usr/bin/env bash
# Generate deterministic seed SQL and load it into the local database.
# Usage: ./scripts/seed.sh            (small profile, ~3,000 orders)
#        ./scripts/seed.sh --large    (~50,000 orders, for performance work)
set -euo pipefail
source "$(dirname "$0")/lib.sh"

profile="small"
while [ $# -gt 0 ]; do
  case "$1" in
    --large) profile="large"; shift ;;
    --small) profile="small"; shift ;;
    --profile) profile="$2"; shift 2 ;;
    *) echo "Unknown argument: $1 (use --large or --small)" >&2; exit 1 ;;
  esac
done

ensure_mysql_answers
seed_value="${SEED:-424242}"

# Seed needs migration 008 (customers.loyalty_points). Fail fast with a clear message.
has_column="$(mysql_root "$MYSQL_DATABASE" -N -B -e \
  "SELECT COUNT(*) FROM information_schema.columns
   WHERE table_schema='$MYSQL_DATABASE' AND table_name='customers' AND column_name='loyalty_points'" 2>/dev/null || echo 0)"
if [ "$has_column" != "1" ]; then
  echo "Migration 008 (customers.loyalty_points) is not applied. Run ./scripts/migrate.sh first." >&2
  exit 1
fi

build_dir="$ROOT_DIR/db/seed/build"
mkdir -p "$build_dir"
out="$build_dir/seed_${profile}.sql"

"$PYTHON" "$ROOT_DIR/db/seed/generate_seed.py" --profile "$profile" --seed "$seed_value" --out "$out"
mysql_root "$MYSQL_DATABASE" < "$out"

echo "Seed loaded: profile=$profile seed=$seed_value"
mysql_root "$MYSQL_DATABASE" -t -e "
SELECT 'departments' AS table_name, COUNT(*) AS row_count FROM departments
UNION ALL SELECT 'employees', COUNT(*) FROM employees
UNION ALL SELECT 'customers', COUNT(*) FROM customers
UNION ALL SELECT 'customer_addresses', COUNT(*) FROM customer_addresses
UNION ALL SELECT 'product_categories', COUNT(*) FROM product_categories
UNION ALL SELECT 'products', COUNT(*) FROM products
UNION ALL SELECT 'suppliers', COUNT(*) FROM suppliers
UNION ALL SELECT 'product_suppliers', COUNT(*) FROM product_suppliers
UNION ALL SELECT 'warehouses', COUNT(*) FROM warehouses
UNION ALL SELECT 'inventory', COUNT(*) FROM inventory
UNION ALL SELECT 'orders', COUNT(*) FROM orders
UNION ALL SELECT 'order_items', COUNT(*) FROM order_items
UNION ALL SELECT 'payments', COUNT(*) FROM payments
UNION ALL SELECT 'price_history', COUNT(*) FROM price_history
UNION ALL SELECT 'audit_log', COUNT(*) FROM audit_log;"
