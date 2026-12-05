#!/usr/bin/env bash
# Build the MoonBit bridge as a JavaScript ES module and copy it into web/.
# Usage: ./scripts/build-web.sh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$REPO_ROOT"

SOURCE="_build/js/release/build/src/bridge/bridge.js"
DEST="web/bridge.js"

echo "Building MoonBit JS target (release)..."
moon build --target js --release

if [ ! -f "$SOURCE" ]; then
  echo "Error: build artifact not found: $SOURCE" >&2
  exit 1
fi

cp "$SOURCE" "$DEST"
echo "Copied $SOURCE -> $DEST"
echo
echo "Start a local static server with:"
echo "  python -m http.server 8080 --directory web"
echo "Then open http://localhost:8080/"
