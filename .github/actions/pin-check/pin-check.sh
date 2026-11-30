#!/usr/bin/env bash
# Fail when a `uses:` value is a third-party ref not pinned to a full commit SHA.
#
# Usage: pin-check.sh [dir...]        (default: .github)
# Env:   SELF_REPO  owner/repo whose own refs are exempt (default: beloso/workflows)
#
# Scans, under each dir: every `workflows/*.yml|yaml` and every `action.yml|yaml`.
# Allowed: local `./...`; `docker://...@sha256:<64 hex>`; `owner/repo[/path]@<40 hex>`
# (actions and reusable workflows alike); and refs to SELF_REPO at any ref.
#
# Why SELF_REPO is exempt: this repo's reusable workflows call its own composite
# actions as `beloso/workflows/.github/actions/<name>@main` until the release job
# rewrites them to `@vX.Y.Z` (decision #8). Those refs are release-managed by this
# repo, not third-party, so they cannot be SHA-pinned in the source tree.
set -uo pipefail

self_repo="${SELF_REPO:-beloso/workflows}"
dirs=("$@")
[ "${#dirs[@]}" -gt 0 ] || dirs=(.github)

files=()
for d in "${dirs[@]}"; do
  if [ ! -d "$d" ]; then
    echo "pin-check: not a directory: $d" >&2
    exit 2
  fi
  while IFS= read -r f; do files+=("$f"); done < <(
    find "$d" -type f \( -path '*/workflows/*.yml' -o -path '*/workflows/*.yaml' \
      -o -name action.yml -o -name action.yaml \) | LC_ALL=C sort
  )
done

uses_re='^[[:space:]]*(-[[:space:]]+)?uses:[[:space:]]*(.*)$'
sha_re='^[^@[:space:]]+@[0-9a-fA-F]{40}$'
docker_re='^docker://[^[:space:]]+@sha256:[0-9a-fA-F]{64}$'

bad=0
for f in "${files[@]}"; do
  n=0
  while IFS= read -r line || [ -n "$line" ]; do
    n=$((n + 1))
    [[ "$line" =~ $uses_re ]] || continue
    v="${BASH_REMATCH[2]}"
    v="${v%%[[:space:]]#*}"                      # trailing "# vX" comment
    v="${v%"${v##*[![:space:]]}"}"               # trailing whitespace
    case "$v" in \"*\") v="${v#\"}"; v="${v%\"}" ;; \'*\') v="${v#\'}"; v="${v%\'}" ;; esac
    [ -n "$v" ] || continue
    case "$v" in ./*|.) continue ;; esac
    [[ "$v" =~ $docker_re ]] && continue
    [[ "$v" =~ $sha_re ]] && continue
    path="${v%%@*}"
    case "$path" in "$self_repo"|"$self_repo"/*) continue ;; esac
    echo "$f:$n: not pinned to a full commit SHA: $v"
    bad=$((bad + 1))
  done < "$f"
done

if [ "$bad" -gt 0 ]; then
  echo "pin-check: $bad unpinned ref(s); pin by 40-char SHA with a '# vX' comment" >&2
  exit 1
fi
