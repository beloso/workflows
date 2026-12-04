#!/usr/bin/env bash
# wiki-check.sh: deterministic checks on a project's docs/wiki/ (see sdd/WIKI.md). Used by the wiki-keeper
# before it commits, and by CI in project repos (copied to .github/scripts/wiki-check.sh).
#
#   wiki-check.sh [--base <git-ref>] [<repo-root>]
#
# Checks:
#   1. every relative link in docs/wiki/**/*.md resolves to an existing file or directory;
#   2. every capability in openspec/specs/<cap>/ has docs/wiki/capabilities/<cap>.md;
#   3. docs/wiki/README.md is at most 200 lines;
#   4. with --base: if openspec/specs/ or docs/adr/ changed since <git-ref>, docs/wiki/ changed too.
# Skips quietly when the repo has no docs/wiki/ and nothing in openspec/specs/.
# Exit code: 0 if all pass, 1 otherwise. Needs: bash, git, grep, sed.
set -uo pipefail

base="" root="."
while [ $# -gt 0 ]; do
  case $1 in
    --base) base=$2; shift 2 ;;
    -h|--help) sed -n '2,14p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) root=$1; shift ;;
  esac
done
cd "$root" || exit 2
wiki=docs/wiki
errors=0
fail() { echo "FAIL: $*"; errors=$((errors + 1)); }

has_specs=0
[ -d openspec/specs ] && [ -n "$(ls -A openspec/specs 2>/dev/null)" ] && has_specs=1
if [ ! -d "$wiki" ]; then
  if [ $has_specs = 1 ]; then fail "openspec/specs/ exists but there is no $wiki/ (run the wiki-keeper in bootstrap mode)"; exit 1; fi
  echo "no $wiki/ and no specs: nothing to check"; exit 0
fi

# 1. relative links
broken=$(while IFS= read -r page; do
  dir=$(dirname "$page")
  grep -oE '\]\([^)]+\)' "$page" | sed -E 's/^\]\(//; s/\)$//; s/[[:space:]]+"[^"]*"$//' | while IFS= read -r target; do
    case $target in (http://*|https://*|mailto:*|\#*) continue ;; esac
    path=${target%%#*}
    [ -z "$path" ] && continue
    [ -e "$dir/$path" ] || echo "$page -> $target"
  done
done < <(find "$wiki" -name '*.md' -type f | sort))
while IFS= read -r line; do [ -n "$line" ] && fail "broken link: $line"; done <<< "$broken"

# 2. capability coverage
if [ $has_specs = 1 ]; then
  for d in openspec/specs/*/; do
    cap=$(basename "$d")
    [ -f "$wiki/capabilities/$cap.md" ] || fail "capability '$cap' has no page $wiki/capabilities/$cap.md"
  done
fi

# 3. home size
if [ -f "$wiki/README.md" ]; then
  n=$(wc -l < "$wiki/README.md")
  [ "$n" -le 200 ] || fail "$wiki/README.md has $n lines (max 200): split pages out"
else
  fail "$wiki/README.md (the home page) is missing"
fi

# 4. drift against a base ref
if [ -n "$base" ]; then
  changed=$(git diff --name-only "$base"...HEAD 2>/dev/null) || { fail "cannot diff against $base"; changed=""; }
  if printf '%s\n' "$changed" | grep -qE '^(openspec/specs|docs/adr)/' &&
     ! printf '%s\n' "$changed" | grep -q "^$wiki/"; then
    fail "openspec/specs/ or docs/adr/ changed since $base but $wiki/ did not (run the wiki-keeper in update mode)"
  fi
fi

[ $errors -eq 0 ] && echo "wiki OK" || echo "$errors problem(s)"
[ $errors -eq 0 ]
