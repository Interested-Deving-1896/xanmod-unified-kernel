#!/usr/bin/env bash
#
# scripts/includes/fsa-mode.sh — explicit FSA-managed mode detection
#
# A repository is FSA-managed only when its own repository variable
# FSA_MANAGED is exactly "true". The existence of an owner's
# fork-sync-all repository, or the identity/ownership of a token, is not
# evidence that this particular repository is registered with FSA.
#
# FSA's template synchronizer is responsible for setting FSA_MANAGED=true
# on registered consumer repositories. Unregistered repositories remain
# autonomous and retain their local fallback workflows.
#
# Usage:
#   source scripts/includes/fsa-mode.sh
#   if fsa_is_managed; then
#     echo "Managed by fork-sync-all — skipping autonomous fallback"
#     exit 0
#   fi
#
# Environment:
#   FSA_MANAGED — repository variable; only the exact value "true" enables
#                 managed mode. Missing/false/other values are autonomous.
#
# Guard against double-sourcing.
[[ -n "${_FSA_MODE_LOADED:-}" ]] && return 0
_FSA_MODE_LOADED=1

# fsa_is_managed: true only for an explicitly registered repository.
fsa_is_managed() {
  if [[ "${FSA_MANAGED:-}" == "true" ]]; then
    echo "[fsa-mode] FSA_MANAGED=true — explicitly registered managed repository" >&2
    return 0
  fi

  echo "[fsa-mode] FSA_MANAGED is not true — autonomous mode" >&2
  return 1
}

# fsa_should_run_control_plane: true for the canonical control plane and
# for autonomous downstream repositories; false for registered consumers.
fsa_should_run_control_plane() {
  local canonical_owner="${FSA_CANONICAL_OWNER:-Interested-Deving-1896}"
  local repository="${GITHUB_REPOSITORY:-}"

  if [[ "$repository" == "${canonical_owner}/fork-sync-all" ]]; then
    echo "[fsa-mode] Canonical control plane — central fallback services enabled" >&2
    return 0
  fi
  if fsa_is_managed; then
    echo "[fsa-mode] Managed consumer — central fallback services disabled" >&2
    return 1
  fi
  echo "[fsa-mode] Autonomous repository — local fallback services enabled" >&2
  return 0
}
