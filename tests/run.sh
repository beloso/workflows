#!/usr/bin/env bash
# Run every tests/*.test.sh; print pass/fail per file; exit non-zero if any failed.
set -uo pipefail

dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
shopt -s nullglob
files=("$dir"/*.test.sh)

if [ "${#files[@]}" -eq 0 ]; then
  echo "no test files (tests/*.test.sh): nothing to run, passing"
  exit 0
fi

failed=0
for f in "${files[@]}"; do
  name="$(basename "$f")"
  if bash "$f"; then
    echo "PASS $name"
  else
    echo "FAIL $name"
    failed=$((failed + 1))
  fi
done

echo "${#files[@]} file(s), $failed failed"
[ "$failed" -eq 0 ]
