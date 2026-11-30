#!/usr/bin/env bash
# Release guard (issues #30, #15).
# Usage: breaking-guard.sh <version> [<last-tag>]
# Fails when <version> is not a strict X.Y.Z, is not greater than <last-tag>, or is a
# minor/patch bump while a PR labelled `breaking` merged since <last-tag>.
# No <last-tag> means the first release: any valid version passes.
#
# PR lookup seam: if BREAKING_LOOKUP_CMD is set it is run with <last-tag> and must print
# the numbers of `breaking` PRs merged since the tag, one per line. Production lookup:
# GITHUB_REPOSITORY and GH_TOKEN (gh) are used, see lookup_breaking_prs below.
set -u

version="${1-}"
last="${2-}"
fail() { echo "breaking-guard: $1" >&2; exit 1; }

re='^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$'
[[ "$version" =~ $re ]] || fail "version '$version' is not a strict X.Y.Z (no leading v, no pre-release, no leading zeros)"

# Production lookup. REST only, works with the job's GITHUB_TOKEN: for each first-parent
# commit since the tag, GET repos/{repo}/commits/{sha}/pulls (squash and merge commits both
# map to their PR) and keep the PRs labelled `breaking`. The search API is not used: it is
# rate-limited to 30 requests a minute and its index lags behind merges.
lookup_breaking_prs() {
  local tag="$1" sha shas out all=""
  shas="$(git rev-list --first-parent "$tag..HEAD")" || return 1
  # No pipe into a loop: a pipeline's status is its last command's, so a failed
  # `gh api` would be lost and the guard would fail open.
  while read -r sha; do
    [ -n "$sha" ] || continue
    out="$(gh api "repos/${GITHUB_REPOSITORY}/commits/${sha}/pulls" \
      --jq '.[] | select(any(.labels[]?; .name == "breaking")) | .number')" || return 1
    [ -z "$out" ] || all+="$out"$'\n'
  done <<< "$shas"
  printf '%s' "$all" | sort -un
}

[ -n "$last" ] || { echo "breaking-guard: no previous tag, first release $version allowed"; exit 0; }

lre='^v?([0-9]+)\.([0-9]+)\.([0-9]+)$'
[[ "$last" =~ $lre ]] || fail "last tag '$last' is not vX.Y.Z"
last_v="${last#v}"
major="${version%%.*}"
last_major="${last_v%%.*}"

[ "$version" != "$last_v" ] && [ "$(printf '%s\n%s\n' "$last_v" "$version" | sort -V | tail -1)" = "$version" ] \
  || fail "version $version must be greater than the last tag $last"

if [ "$major" -gt "$last_major" ]; then
  echo "breaking-guard: major bump $last -> v$version, ok"
  exit 0
fi

if [ -n "${BREAKING_LOOKUP_CMD-}" ]; then
  prs="$("$BREAKING_LOOKUP_CMD" "$last")" || fail "PR lookup failed"
else
  prs="$(lookup_breaking_prs "$last")" || fail "PR lookup failed"
fi

if [ -n "$prs" ]; then
  list="$(printf '%s' "$prs" | tr '\n' ' ')"
  fail "PR(s) labelled breaking merged since $last (#${list% }): a breaking change needs a new major version, not $version"
fi
echo "breaking-guard: $version after $last, no breaking PR since, ok"
