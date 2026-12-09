#!/usr/bin/env bash
# Resolve symbolic XanMod lanes to verified upstream GitLab branch names.
# MAIN follows the GitLab project's declared default branch. EDGE/LTS require
# explicit lane mapping because version ordering does not identify their roles.
# RT is inferred only when exactly one real-time branch exists.
set -euo pipefail

XANMOD_BRANCH_API_URL="${XANMOD_BRANCH_API_URL:-https://gitlab.com/api/v4/projects/xanmod%2Flinux/repository/branches?per_page=100}"

resolve_xanmod_branch() {
  local requested="${1:-MAIN}"
  local lane="${requested^^}"
  local response branch_rows selected override_name override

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
  branch_rows="$(printf '%s' "$response" | python3 -c '
import json, sys
data = json.load(sys.stdin)
if not isinstance(data, list):
    raise SystemExit("GitLab branch response is not a JSON array")
for item in data:
    if isinstance(item, dict) and isinstance(item.get("name"), str):
        print(item["name"] + "\t" + str(item.get("default", False)).lower())
')"

  [[ -n "$branch_rows" ]] || {
    printf 'ERROR: GitLab returned no XanMod branch names\n' >&2
    return 2
  }

  case "$lane" in
    MAIN)
      selected="$(printf '%s\n' "$branch_rows" | awk -F '\t' '$2 == "true" { print $1 }')"
      [[ "$(printf '%s\n' "$selected" | sed '/^$/d' | wc -l)" -eq 1 ]] || {
        printf 'ERROR: GitLab must identify exactly one default XanMod branch for MAIN\n' >&2
        return 2
      }
      ;;
    EDGE|LTS|RT)
      case "$lane" in
        EDGE) override_name="XANMOD_EDGE_BRANCH" ;;
        LTS) override_name="XANMOD_LTS_BRANCH" ;;
        RT)  override_name="XANMOD_RT_BRANCH" ;;
      esac
      override="${!override_name:-}"
      if [[ -n "$override" ]]; then
        if ! printf '%s\n' "$branch_rows" | cut -f1 | grep -Fxq -- "$override"; then
          printf 'ERROR: %s=%s is not present in the live XanMod branch list\n' "$override_name" "$override" >&2
          return 2
        fi
        selected="$override"
      elif [[ "$lane" == "RT" ]]; then
        selected="$(printf '%s\n' "$branch_rows" | cut -f1 | grep -E '^[0-9]+\.[0-9]+-rt$' || true)"
        [[ "$(printf '%s\n' "$selected" | sed '/^$/d' | wc -l)" -eq 1 ]] || {
          printf 'ERROR: RT is ambiguous or unavailable; set XANMOD_RT_BRANCH to a verified upstream branch\n' >&2
          return 2
        }
      else
        printf 'ERROR: %s has no authoritative branch-name mapping in GitLab; set %s to a verified branch or pass its exact version ref\n' "$lane" "$override_name" >&2
        return 2
      fi
      ;;
  esac

  [[ -n "$selected" ]] || {
    printf 'ERROR: no upstream branch matches XanMod lane %s\n' "$lane" >&2
    return 2
  }
  printf '%s\n' "$selected"
}
