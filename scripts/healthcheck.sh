#!/usr/bin/env sh
set -euo pipefail

target_url="${1:-http://localhost:8080/healthz}"

if ! command -v curl >/dev/null 2>&1; then
  printf "ERROR: curl is required but not installed.\n" >&2
  exit 1
fi

http_code="$(curl -sS -o /dev/null -w "%{http_code}" --max-time 5 "$target_url" || true)"

if [ "$http_code" -eq 200 ]; then
  printf "OK: %s returned HTTP %s\n" "$target_url" "$http_code"
  exit 0
else
  printf "FAIL: %s returned HTTP %s (expected 200)\n" "$target_url" "$http_code" >&2
  exit 1
fi