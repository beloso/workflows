#!/usr/bin/env bash
# Pin the internal action refs to a release (issues #30, #8).
# Usage: rewrite-refs.sh <version> [dir]
# Rewrites every `uses: beloso/workflows/.github/actions/<name>@<anything>` in
# <dir>/.github/workflows/*.yml to `@v<version>` and prints a unified diff. Idempotent.
# Touches nothing else: other owners, third-party actions, local refs and reusable
# workflow refs (`.../.github/workflows/...`) are left alone.
set -eu

version="${1-}"
dir="${2:-.}"
re='^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$'
[[ "$version" =~ $re ]] || { echo "rewrite-refs: version '$version' is not a strict X.Y.Z" >&2; exit 1; }

shopt -s nullglob
tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT
for f in "$dir"/.github/workflows/*.yml; do
  sed -E "s#^([[:space:]]*(-[[:space:]]+)?uses:[[:space:]]*beloso/workflows/\\.github/actions/[A-Za-z0-9._-]+)@[^[:space:]#]+#\\1@v${version}#" "$f" > "$tmp"
  if ! cmp -s "$f" "$tmp"; then
    diff -u --label "a/${f#"$dir"/}" --label "b/${f#"$dir"/}" "$f" "$tmp" || true
    cat "$tmp" > "$f"
  fi
done
