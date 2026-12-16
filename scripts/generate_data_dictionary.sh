#!/usr/bin/env bash
# Regenerate docs/data-dictionary.md from the live database.
set -euo pipefail
source "$(dirname "$0")/lib.sh"
ensure_mysql_answers
"$PYTHON" "$ROOT_DIR/scripts/generate_data_dictionary.py"
