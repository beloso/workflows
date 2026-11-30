#!/usr/bin/env bash
# Assert the release rewrite left no stale internal action ref (decision #8, addendum).
# Usage: assert-refs.sh <version> [dir]
# Fails if any `beloso/workflows/.github/actions/<name>@<ref>` under <dir>/.github/workflows/
# has a <ref> other than `v<version>`, whatever the line looks like (quoted, in `with:`,
# after a comment). A partial or failed rewrite therefore cannot ship.
set -euo pipefail

version="${1-}"
dir="${2:-.}"
re='^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$'
[[ "$version" =~ $re ]] || { echo "assert-refs: version '$version' is not a strict X.Y.Z" >&2; exit 1; }

[ -d "$dir/.github/workflows" ] || { echo "assert-refs: $dir/.github/workflows not found" >&2; exit 1; }

# grep exits 1 for "no match", which is fine; >1 is a real error.
found=0
all="$(grep -rnoE "beloso/workflows/\.github/actions/[A-Za-z0-9._-]+@[^[:space:]#\"']*" "$dir/.github/workflows")" || found=$?
[ "$found" -le 1 ] || { echo "assert-refs: grep failed" >&2; exit 1; }

stale="$(printf '%s\n' "$all" | grep -v -E "@v${version//./\\.}\$" | grep -v '^$' || true)"
if [ -n "$stale" ]; then
  echo "assert-refs: internal action refs not at @v$version after the rewrite:" >&2
  printf '%s\n' "$stale" >&2
  exit 1
fi
echo "assert-refs: every internal action ref is @v$version"
