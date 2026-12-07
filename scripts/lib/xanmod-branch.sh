#!/usr/bin/env bash
# Resolve symbolic XanMod lanes to real upstream GitLab branch names.
# Accepts an exact branch name unchanged; symbolic lanes are resolved from
# the live GitLab branch API and fail closed when the API cannot be read.
set -euo pipefail

XANMOD_BRANCH_API_URL="${XANMOD_BRANCH_API_URL:-https://gitlab.com/api/v4/projects/xanmod%2Flinux/repository/branches?per_page=100}"

resolve_xanmod_branch() {
  local requested="${1:-MAIN}"
  local lane="${requested^^}"
  local response branches selected

  case "$lane" in
    MAIN|EDGE|LTS|RT) ;;
    *)
      [[ "$requested" =~ ^[0-9]+\.[0-9]+(-rt)?$ ]] || {
        printf 'ERROR: unsupported XanMod branch selector: %s\n' "$requested" >&2
        return 2
      }
      printf '%s\n' "$requested"
      return 0
      ;;
  esac

  if [[ -n "${XANMOD_BRANCH_API_JSON:-}" ]]; then
    response="$XANMOD_BRANCH_API_JSON"
  else
    command -v curl >/dev/null 2>&1 || {
      printf 'ERROR: curl is required to resolve XanMod branch %s\n' "$lane" >&2
      return 2
    }
    response="$(curl -fsSL --max-time 15 "$XANMOD_BRANCH_API_URL")" || {
      printf 'ERROR: unable to retrieve XanMod branches from GitLab; refusing a guessed branch\n' >&2
      return 2
    }
  fi

  command -v python3 >/dev/null 2>&1 || {
    printf 'ERROR: python3 is required to parse the XanMod branch API response\n' >&2
    return 2
  }
  branches="$(printf '%s' "$response" | python3 -c '
import json, sys
data = json.load(sys.stdin)
if not isinstance(data, list):
    raise SystemExit("GitLab branch response is not a JSON array")
for item in data:
    if isinstance(item, dict) and isinstance(item.get("name"), str):
        print(item["name"])
')"

  [[ -n "$branches" ]] || {
    printf 'ERROR: GitLab returned no XanMod branch names\n' >&2
    return 2
  }

  case "$lane" in
    MAIN|EDGE)
      selected="$(printf '%s\n' "$branches" | grep -E '^[0-9]+\.[0-9]+$' | sort -V | tail -n 1)"
      ;;
    LTS)
      selected="$(printf '%s\n' "$branches" | grep -E '^[0-9]+\.[0-9]+$' | sort -V | tail -n 2 | head -n 1)"
      ;;
    RT)
      selected="$(printf '%s\n' "$branches" | grep -E '^[0-9]+\.[0-9]+-rt$' | sort -V | tail -n 1)"
      ;;
  esac

  [[ -n "$selected" ]] || {
    printf 'ERROR: no upstream branch matches XanMod lane %s\n' "$lane" >&2
    return 2
  }
  printf '%s\n' "$selected"
}
