#!/usr/bin/env bash
# Export the Mermaid erDiagram in docs/er-diagram.md to docs/er-diagram.svg
# using the public kroki.io renderer (deflate + base64 URL format). Needs network
# access; if the network is unavailable the .md file is still the source of truth.
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
PYTHON="${PYTHON:-python}"
MD="$ROOT_DIR/docs/er-diagram.md"
SVG="$ROOT_DIR/docs/er-diagram.svg"
ENC="$(mktemp)"

"$PYTHON" - "$MD" "$ENC" <<'PY'
import base64, pathlib, sys, zlib
md = pathlib.Path(sys.argv[1]).read_text(encoding="utf-8")
start = md.index("```mermaid") + len("```mermaid")
end = md.index("```", start)
chart = md[start:end].strip() + "\n"
pathlib.Path(sys.argv[2]).write_text(
    base64.urlsafe_b64encode(zlib.compress(chart.encode("utf-8"), 9)).decode("ascii"),
    encoding="ascii",
)
PY

code="$(cat "$ENC")"
rm -f "$ENC"
http="$(curl -s -o "$SVG" -w "%{http_code}" "https://kroki.io/mermaid/svg/${code}")"
if [ "$http" != "200" ] || ! grep -q "<svg" "$SVG"; then
  echo "kroki.io export failed (HTTP $http). docs/er-diagram.md is still valid." >&2
  rm -f "$SVG"
  exit 1
fi
echo "Wrote $SVG ($(wc -c < "$SVG") bytes)"
