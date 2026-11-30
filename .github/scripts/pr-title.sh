#!/usr/bin/env bash
# Validate a PR title as a Conventional Commit (decision #16).
# Usage: pr-title.sh <title> <comma-separated-labels>
set -u

title="${1-}"
labels="${2-}"
fail() { echo "pr-title: $1" >&2; exit 1; }

re='^(feat|fix|docs|ci|chore|refactor|test)(\(([^()[:space:]]+)\))?(!)?: (.+)$'
[[ "$title" =~ $re ]] || fail "title '$title' does not match 'type(scope)?!?: subject' with type one of feat, fix, docs, ci, chore, refactor, test"
bang="${BASH_REMATCH[4]}"
subject="${BASH_REMATCH[5]}"

[ "${#title}" -le 72 ] || fail "title is ${#title} characters; the limit is 72"
[[ "$title" != *. ]] || fail "title must not end with a full stop"

# Imperative heuristic: reject a first word that looks past-tense (-ed) or
# third-person (-s), minus common imperative verbs that end that way.
first="${subject%% *}"
lower="$(printf '%s' "$first" | tr '[:upper:]' '[:lower:]')"
case "$lower" in
  embed|speed|feed|need|seed|proceed|succeed|exceed|bleed|shred|bundle|\
  *ss|*us|*is) ;;
  *ed|*s) fail "subject must be imperative; '$first' looks past-tense or third-person (use e.g. 'add', not 'added' or 'adds')" ;;
esac

has_breaking=false
IFS=',' read -r -a arr <<< "$labels"
for l in "${arr[@]}"; do
  l="${l#"${l%%[![:space:]]*}"}"; l="${l%"${l##*[![:space:]]}"}"
  [ "$l" = breaking ] && has_breaking=true
done

if [ -n "$bang" ] && [ "$has_breaking" = false ]; then
  fail "title has '!' but the PR lacks the 'breaking' label; add the label or drop the '!'"
fi
if [ -z "$bang" ] && [ "$has_breaking" = true ]; then
  fail "PR has the 'breaking' label but the title has no '!' before the colon; add '!' or remove the label"
fi
echo "pr-title: ok"
