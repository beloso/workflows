#!/usr/bin/env bash
# Validate a PR title as a Conventional Commit and its labels (decision #16).
# Usage: pr-title.sh <title> <comma-separated-labels>
set -u

title="${1-}"
labels="${2-}"
fail() { echo "pr-title: $1" >&2; exit 1; }

# GitHub's revert button titles the PR `Revert "<original title>"` (nested for a revert of
# a revert). Unwrap them and validate the original; a revert has no place for `!`, so the
# breaking-marker/label rule does not apply to it.
revert=false
revert_re='^Revert "(.*)"$'
while [[ "$title" =~ $revert_re ]]; do
  title="${BASH_REMATCH[1]}"
  revert=true
done

re='^(feat|fix|docs|ci|chore|refactor|test)(\(([^()[:space:]]+)\))?(!)?: (.+)$'
[[ "$title" =~ $re ]] || fail "title '$title' does not match 'type(scope)?!?: subject' with type one of feat, fix, docs, ci, chore, refactor, test"
type="${BASH_REMATCH[1]}"
bang="${BASH_REMATCH[4]}"
subject="${BASH_REMATCH[5]}"

[ "${#title}" -le 72 ] || fail "title is ${#title} characters; the limit is 72"
[[ "$title" != *. ]] || fail "title must not end with a full stop"

# Imperative heuristic: reject a first word that looks past-tense (-ed), minus common
# imperative verbs that end that way, or that is a common third-person verb (adds,
# fixes ...). A blanket -s rule rejected plurals and imperatives such as "tests", "alias".
first="${subject%% *}"
lower="$(printf '%s' "$first" | tr '[:upper:]' '[:lower:]')"
case "$lower" in
  embed|speed|feed|need|seed|proceed|succeed|exceed|bleed|shred|bundle) ;;
  *ed) fail "subject must be imperative; '$first' looks past-tense (use e.g. 'add', not 'added')" ;;
  adds|fixes|updates|removes|makes|uses|bumps|moves|changes|improves|renames|refactors|\
  supports|handles|allows|ensures|introduces|creates|deletes|sets|gets|runs|checks)
    fail "subject must be imperative; '$first' is third-person (use e.g. 'add', not 'adds')" ;;
esac

# Labels: exactly one type label, matching the title's type (feat -> feature, the other
# types share their name). `breaking` is separate and goes on top of the type label.
want_label="$type"
[ "$type" != feat ] || want_label=feature

has_breaking=false
type_labels=()
IFS=',' read -r -a arr <<< "$labels"
for l in "${arr[@]}"; do
  l="${l#"${l%%[![:space:]]*}"}"; l="${l%"${l##*[![:space:]]}"}"
  case "$l" in
    breaking) has_breaking=true ;;
    feature|fix|docs|ci|chore|refactor|test) type_labels+=("$l") ;;
  esac
done

if [ "${#type_labels[@]}" -eq 0 ]; then
  fail "PR has no type label; add '$want_label' to match the title type '$type'"
elif [ "${#type_labels[@]}" -gt 1 ]; then
  fail "PR has ${#type_labels[@]} type labels (${type_labels[*]}); keep only '$want_label', the label matching the title type '$type'"
elif [ "${type_labels[0]}" != "$want_label" ]; then
  fail "label '${type_labels[0]}' does not match the title type '$type'; use the label '$want_label' or change the title type"
fi

# A revert has no place for `!` (it restores earlier behaviour): the breaking rule does not apply.
[ "$revert" = false ] || { echo "pr-title: ok (revert of a valid title)"; exit 0; }

if [ -n "$bang" ] && [ "$has_breaking" = false ]; then
  fail "title has '!' but the PR lacks the 'breaking' label; add the label or drop the '!'"
fi
if [ -z "$bang" ] && [ "$has_breaking" = true ]; then
  fail "PR has the 'breaking' label but the title has no '!' before the colon; add '!' or remove the label"
fi
echo "pr-title: ok"
