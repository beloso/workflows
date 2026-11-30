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
block_re='^([[:space:]]*)(-[[:space:]]+)?([A-Za-z0-9_.-]+|"[^"]*"|'"'"'[^'"'"']*'"'"'):[[:space:]]*[|>][+-]?[0-9]*[[:space:]]*(#.*)?$'
flow_line_re='^[[:space:]]*(-[[:space:]]+)?(([A-Za-z0-9_.-]+:[[:space:]]*)?[{[])'
flow_uses_re='[{,][[:space:]]*"?uses"?:[[:space:]]*("[^"]*"|'"'"'[^'"'"']*'"'"'|[^,}[:space:]]*)(.*)$'
sha_re='^[^@[:space:]]+@[0-9a-fA-F]{40}$'
docker_re='^docker://[^[:space:]]+@sha256:[0-9a-fA-F]{64}$'

bad=0

# report <line> <message>  (cur holds the file being scanned)
report() { echo "$cur:$1: $2"; bad=$((bad + 1)); }

# check_value <line> <value>: judge one `uses:` value
check_value() {
  local n="$1" v="$2" path
  v="${v%%[[:space:]]#*}"                      # trailing "# vX" comment
  v="${v%"${v##*[![:space:]]}"}"               # trailing whitespace
  case "$v" in \"*\") v="${v#\"}"; v="${v%\"}" ;; \'*\') v="${v#\'}"; v="${v%\'}" ;; esac
  if [ -z "$v" ]; then
    report "$n" "unsupported: uses: has no value on its line (put the ref on the same line)"
    return
  fi
  if [[ "$v" =~ ^[|\>][+-]?[0-9]*$ ]]; then
    report "$n" "unsupported multi-line uses (block scalar '$v'): write the ref on one line"
    return
  fi
  case "$v" in ./*|.) return ;; esac
  [[ "$v" =~ $docker_re ]] && return
  [[ "$v" =~ $sha_re ]] && return
  path="${v%%@*}"
  case "$path" in "$self_repo"|"$self_repo"/*) return ;; esac
  report "$n" "not pinned to a full commit SHA: $v"
}

for cur in "${files[@]}"; do
  n=0
  skip_col=-1   # inside a block scalar whose key sits at this column; -1 when not in one
  while IFS= read -r line || [ -n "$line" ]; do
    n=$((n + 1))
    if [ "$skip_col" -ge 0 ]; then
      stripped="${line#"${line%%[![:space:]]*}"}"
      indent=$(( ${#line} - ${#stripped} ))
      # blank lines and lines indented deeper than the key belong to the block scalar
      if [ -z "$stripped" ] || [ "$indent" -gt "$skip_col" ]; then continue; fi
      skip_col=-1
    fi
    if [[ "$line" =~ $block_re ]]; then
      skip_col=$(( ${#BASH_REMATCH[1]} + ${#BASH_REMATCH[2]} ))
    fi
    if [[ "$line" =~ $uses_re ]]; then
      check_value "$n" "${BASH_REMATCH[2]}"
    elif [[ "$line" =~ $flow_line_re ]]; then
      rest="$line"
      while [[ "$rest" =~ $flow_uses_re ]]; do
        val="${BASH_REMATCH[1]}" rest="${BASH_REMATCH[2]}"   # check_value clobbers BASH_REMATCH
        check_value "$n" "$val"
      done
    fi
  done < "$cur"
done

if [ "$bad" -gt 0 ]; then
  echo "pin-check: $bad unpinned or unsupported ref(s); pin by 40-char SHA with a '# vX' comment" >&2
  exit 1
fi
