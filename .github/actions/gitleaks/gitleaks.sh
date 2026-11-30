#!/usr/bin/env bash
# Download a pinned gitleaks, verify its sha256, scan a range or the full history, write
# a step summary.
#
# Run directly (the action does) it calls `main`. Sourced (tests do), it only defines
# functions, so a test can replace `expected_sha256` or `download_asset` after sourcing
# and then call `main`: that is the seam for the tamper test, there is no user-facing
# way to change the expected hash.
#
# Inputs (env): GITLEAKS_SCOPE (auto|range|full, default auto), GITLEAKS_BASE and
#   GITLEAKS_HEAD (explicit range), GITLEAKS_EVENT_NAME, GITLEAKS_PR_BASE/_PR_HEAD,
#   GITLEAKS_PUSH_BEFORE/_PUSH_AFTER (event values, used when no explicit range),
#   GITLEAKS_CONFIG_PATH (--config; empty: gitleaks reads <repo>/.gitleaks.toml),
#   GITLEAKS_BASELINE_PATH (--baseline-path), GITLEAKS_REPORT_PATH and
#   GITLEAKS_REPORT_FORMAT (default json; the report is always redacted),
#   GITLEAKS_REPO_PATH (default .),
#   RUNNER_ARCH_NAME (X64 or ARM64, from runner.arch).
# <repo>/.gitleaksignore is read by gitleaks itself.
# TEST-ONLY env: GITLEAKS_TEST_BIN, path of an installed gitleaks to use instead of
#   downloading (skips download and checksum; only for tests: self-test sets it after installing via install_gitleaks).
# Exit codes: 0 clean, 1 leaks found, 2 scan error (incl. bad scope), 3 checksum mismatch or download failure.
set -uo pipefail

GITLEAKS_VERSION="8.30.1"

# Fixed sha256 of the release tarballs (linux). Bumping the version needs new hashes.
expected_sha256() {
  case "$1" in
    x64) echo "551f6fc83ea457d62a0d98237cbad105af8d557003051f41f3e7ca7b3f2470eb" ;;
    arm64) echo "e4a487ee7ccd7d3a7f7ec08657610aa3606637dab924210b3aee62570fb4b080" ;;
    *) return 1 ;;
  esac
}

asset_arch() {
  case "${1,,}" in
    x64 | amd64 | x86_64) echo x64 ;;
    arm64 | aarch64) echo arm64 ;;
    *) return 1 ;;
  esac
}

# download_asset <arch> <dest-file>
download_asset() {
  curl -fsSL --retry 3 -o "$2" \
    "https://github.com/gitleaks/gitleaks/releases/download/v${GITLEAKS_VERSION}/gitleaks_${GITLEAKS_VERSION}_linux_$1.tar.gz"
}

# verify_sha256 <file> <expected>; returns non-zero on mismatch
verify_sha256() {
  local actual
  actual="$(sha256sum "$1" | cut -d' ' -f1)"
  [ "$actual" = "$2" ]
}

# install_gitleaks <arch> <dir>: download, verify, extract; prints the binary path
install_gitleaks() {
  local arch="$1" dir="$2" tarball expected
  tarball="$dir/gitleaks.tar.gz"
  expected="$(expected_sha256 "$arch")" || return 3
  download_asset "$arch" "$tarball" || { echo "download failed" >&2; return 3; }
  if ! verify_sha256 "$tarball" "$expected"; then
    echo "checksum mismatch: refusing to use the downloaded gitleaks" >&2
    return 3
  fi
  tar -xzf "$tarball" -C "$dir" gitleaks || return 3
  echo "$dir/gitleaks"
}

summary() {
  if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
    printf '%s\n' "$*" >>"$GITHUB_STEP_SUMMARY"
  else
    printf '%s\n' "$*"
  fi
}

# resolve_scope: sets SCOPE_MODE (range|full), SCOPE_BASE, SCOPE_HEAD and SCOPE_NOTE from
# the inputs. Returns 2 with SCOPE_NOTE set when no valid scope can be derived.
resolve_scope() {
  local scope="${GITLEAKS_SCOPE:-auto}" event="${GITLEAKS_EVENT_NAME:-}" zero=0000000000000000000000000000000000000000
  SCOPE_MODE="" SCOPE_BASE="" SCOPE_HEAD="" SCOPE_NOTE=""
  case "$scope" in
    auto | range | full) ;;
    *) SCOPE_NOTE="unknown scope '$scope' (use auto, range or full)"; return 2 ;;
  esac
  if [ "$scope" = full ]; then SCOPE_MODE=full; return 0; fi

  if [ -n "${GITLEAKS_BASE:-}" ] && [ -n "${GITLEAKS_HEAD:-}" ]; then
    SCOPE_BASE="$GITLEAKS_BASE" SCOPE_HEAD="$GITLEAKS_HEAD"
  else
    case "$event" in
      pull_request | pull_request_target) SCOPE_BASE="${GITLEAKS_PR_BASE:-}" SCOPE_HEAD="${GITLEAKS_PR_HEAD:-}" ;;
      push)
        SCOPE_BASE="${GITLEAKS_PUSH_BEFORE:-}" SCOPE_HEAD="${GITLEAKS_PUSH_AFTER:-}"
        if [ "$SCOPE_BASE" = "$zero" ]; then
          SCOPE_MODE=full
          SCOPE_NOTE="the push created a new branch (all-zero before), so there is no base: scanning the full history"
          return 0
        fi
        # A force push leaves `before` out of the repo (no longer reachable from any ref):
        # no base to diff against, so scan everything rather than fail for good.
        if [ -n "$SCOPE_BASE" ] && ! git -C "${GITLEAKS_REPO_PATH:-.}" cat-file -e "${SCOPE_BASE}^{commit}" 2>/dev/null; then
          SCOPE_MODE=full
          SCOPE_NOTE="the push's before commit ${SCOPE_BASE} is not in this checkout (force push?), so there is no base: scanning the full history"
          return 0
        fi
        ;;
    esac
  fi

  if [ -z "$SCOPE_BASE" ] || [ -z "$SCOPE_HEAD" ]; then
    if [ "$scope" = auto ]; then
      SCOPE_MODE=full
      SCOPE_NOTE="no commit range for event '${event:-none}', scanning the full history"
      return 0
    fi
    SCOPE_NOTE="scope 'range' needs base and head inputs or a pull_request/push event (event is '${event:-none}')"
    return 2
  fi
  SCOPE_MODE=range
}

main() {
  local repo="${GITLEAKS_REPO_PATH:-.}" tmp bin arch log rc what base head
  local -a args=()
  tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp"' RETURN

  if ! resolve_scope; then
    echo "$SCOPE_NOTE" >&2
    summary "### gitleaks: scan error"
    summary "${SCOPE_NOTE}. Nothing was scanned."
    return 2
  fi
  base="$SCOPE_BASE" head="$SCOPE_HEAD"
  if [ "$SCOPE_MODE" = full ]; then what="the full history"; else what="\`${base}..${head}\`"; fi
  [ -z "$SCOPE_NOTE" ] || { echo "$SCOPE_NOTE"; summary "Note: ${SCOPE_NOTE}."; }

  # A shallow checkout hides history: a full scan would pass over the missing commits and
  # a range could silently shrink. Refuse in every scope mode.
  if [ "$(git -C "$repo" rev-parse --is-shallow-repository 2>/dev/null)" = true ]; then
    echo "shallow checkout: gitleaks needs the full history (actions/checkout with fetch-depth: 0)" >&2
    summary "### gitleaks: scan error"
    summary "The checkout is shallow, so part of the history is missing and nothing was scanned. This is not a leak result: use \`fetch-depth: 0\` on the checkout."
    return 2
  fi

  if [ -n "${GITLEAKS_TEST_BIN:-}" ]; then
    bin="$GITLEAKS_TEST_BIN"
  else
    arch="$(asset_arch "${RUNNER_ARCH_NAME:-$(uname -m)}")" || {
      summary "### gitleaks: unsupported architecture"
      echo "unsupported architecture '${RUNNER_ARCH_NAME:-$(uname -m)}'" >&2
      return 3
    }
    if ! bin="$(install_gitleaks "$arch" "$tmp")"; then
      summary "### gitleaks: not run"
      summary "The gitleaks download failed its checksum check or could not be fetched. Nothing was scanned."
      return 3
    fi
  fi

  # gitleaks 8.30.1 exits 0 ("no leaks found", 0 commits) when git rejects the range, so
  # an unreachable base would pass silently. Validate the range ourselves first.
  if [ "$SCOPE_MODE" = range ]; then
    if ! git -C "$repo" rev-list "${base}..${head}" >/dev/null 2>"$tmp/range.err"; then
      cat "$tmp/range.err" >&2
      summary "### gitleaks: scan error"
      summary "The range \`${base}..${head}\` is not valid in this checkout, so nothing was scanned. This is not a leak result (missing commits need \`fetch-depth: 0\`)."
      return 2
    fi
    args+=(--log-opts="${base}..${head}")
  fi
  [ -z "${GITLEAKS_CONFIG_PATH:-}" ] || args+=(--config "$GITLEAKS_CONFIG_PATH")
  [ -z "${GITLEAKS_BASELINE_PATH:-}" ] || args+=(--baseline-path "$GITLEAKS_BASELINE_PATH")

  if [ -n "${GITLEAKS_REPORT_PATH:-}" ]; then
    args+=(--report-path "$GITLEAKS_REPORT_PATH" --report-format "${GITLEAKS_REPORT_FORMAT:-json}")
  fi

  log="$tmp/scan.log"
  "$bin" git "${args[@]}" --redact --verbose --exit-code=2 --no-banner "$repo" >"$log" 2>&1
  rc=$?
  cat "$log"

  case "$rc" in
    0)
      summary "### gitleaks: no leaks found"
      summary "Scanned ${what}."
      return 0
      ;;
    2)
      summary "### gitleaks: leaks found"
      summary "Scanned ${what}. Secret values are redacted; see the step log for rule, file and commit. Rotate any real secret: removing it from a later commit does not remove it from history."
      return 1
      ;;
    *)
      summary "### gitleaks: scan error"
      summary "gitleaks exited with code ${rc} on ${what}, so it was not fully scanned. This is not a leak result: check the step log (missing commits need \`fetch-depth: 0\`)."
      return 2
      ;;
  esac
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  main "$@"
fi
