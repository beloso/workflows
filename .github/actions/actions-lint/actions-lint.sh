#!/usr/bin/env bash
# Run actionlint on the workflows under <path>/.github/workflows, then pin-check.
#
# Usage: actions-lint.sh [path]        (default: .)
# Env:   SELF_REPO  owner/repo whose own refs pin-check exempts (default: beloso/workflows)
#
# Workflow files are passed to actionlint explicitly: with no arguments it looks for the
# project root by walking up to .git, which would lint the wrong tree for a nested path.
# A tree with no workflows has nothing for actionlint to check (it would exit non-zero).
set -uo pipefail

path="${1:-.}"
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
status=0

files=()
if [ -d "$path/.github/workflows" ]; then
  while IFS= read -r f; do files+=("$f"); done < <(
    find "$path/.github/workflows" -maxdepth 1 -type f \( -name '*.yml' -o -name '*.yaml' \) | LC_ALL=C sort
  )
fi

if [ "${#files[@]}" -gt 0 ]; then
  actionlint -color "${files[@]}" || status=1
else
  echo "actions-lint: no workflows under $path/.github/workflows, skipping actionlint"
fi

if [ -d "$path/.github" ]; then
  # Same repo, same ref as this action: see action.yml for why this is a path, not `uses:`.
  bash "$here/../pin-check/pin-check.sh" "$path/.github" || status=1
else
  echo "actions-lint: no $path/.github, skipping pin-check"
fi

exit "$status"
