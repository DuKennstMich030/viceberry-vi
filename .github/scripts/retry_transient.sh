#!/usr/bin/env bash
set -e
set -o pipefail

log=$(mktemp)
trap 'rm -f "$log"' EXIT

for attempt in 1 2 3; do
  set +e
  "$@" 2>&1 | tee "$log"
  status=${PIPESTATUS[0]}
  set -e
  if [ "$status" -eq 0 ]; then
    exit 0
  fi
  if [ "$attempt" -eq 3 ] ||
      grep -Eiq '(^|[^a-z])(compilation error|compile(d|r)? failed|signingConfig|keystore|Dart compilation failed|Kotlin compilation failed)([^a-z]|$)|(^|[[:space:]])error:|^e: |Execution failed for task .*:(compile|sign|package)' "$log" ||
      ! grep -Eiq '(^|[^0-9])(429|502|503|504)([^0-9]|$)|Too Many Requests|Connection reset|Read timed out|Could not HEAD|Could not GET' "$log"; then
    exit "$status"
  fi
  case "$attempt" in
    1) delay=15 ;;
    2) delay=45 ;;
  esac
  echo "Transient network failure; retrying in ${delay}s (attempt $((attempt + 1))/3)."
  sleep "$delay"
done
