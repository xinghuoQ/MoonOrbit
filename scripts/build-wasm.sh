#!/usr/bin/env bash
# Build in place. No Wasm files are copied into the web shell.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

moon build --target wasm-gc --release --deny-warn
root=_build/wasm-gc/release
if [[ ! -s "$root/build/src/bridge/bridge.wasm" ]]; then
  echo "Missing Wasm-GC bridge under $root" >&2
  exit 1
fi
while IFS= read -r -d '' file; do
  bytes=$(wc -c < "$file")
  awk -v path="$file" -v bytes="$bytes" 'BEGIN {printf "%s  %.2f KB\n", path, bytes / 1024}'
done < <(find "$root" -type f -name '*.wasm' -print0)
