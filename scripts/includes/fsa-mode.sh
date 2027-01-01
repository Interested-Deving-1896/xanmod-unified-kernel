#!/usr/bin/env bash
#
# scripts/includes/fsa-mode.sh — exact FSA repository registration detection
#
# A consumer is FSA-managed only when both conditions hold:
#   1. FSA_MANAGED is exactly "true"; and
#   2. FSA_MANAGED_REPOSITORY exactly matches GITHUB_REPOSITORY.
#
# The second value must be provisioned for the individual registered
# repository. An owner-level FSA repository, token identity, or broadly
# inherited FSA_MANAGED flag is not sufficient to register every sibling repo.
# The canonical FSA control-plane repository is recognized explicitly.
#
# Usage:
#   source scripts/includes/fsa-mode.sh
#   if fsa_is_managed; then
#     echo "Managed by fork-sync-all — skipping autonomous fallback"
#     exit 0
#   fi
#
# Environment:
#   FSA_MANAGED              — must be exactly "true".
#   FSA_MANAGED_REPOSITORY  — exact owner/repository slug registered by FSA.
#   GITHUB_REPOSITORY       — current owner/repository slug (GitHub Actions).
#
# Guard against double-sourcing.
[[ -n "${_FSA_MODE_LOADED:-}" ]] && return 0
_FSA_MODE_LOADED=1

fsa_is_managed() {
  local canonical_owner="${FSA_CANONICAL_OWNER:-Interested-Deving-1896}"
  local repository="${GITHUB_REPOSITORY:-}"
  local registered_repository="${FSA_MANAGED_REPOSITORY:-}"

  if [[ "$repository" == "${canonical_owner}/fork-sync-all" ]]; then
    echo "[fsa-mode] Canonical FSA control plane" >&2
    return 0
  fi

  if [[ "${FSA_MANAGED:-}" == "true" \
        && -n "$repository" \
        && "$registered_repository" == "$repository" ]]; then
    echo "[fsa-mode] Exact repository registration confirmed: $repository" >&2
    return 0
  fi

  echo "[fsa-mode] No exact FSA repository registration for ${repository:-unknown}; autonomous mode" >&2
  return 1
}

# fsa_should_run_control_plane: true for the canonical control plane and
# autonomous downstream repositories; false for explicitly registered consumers.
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
