#!/usr/bin/env bash
# fetch-base.sh — fetch the distro kernel base source tree
#
# Checks whether a {distro}-{arch}-kernel-base repo exists and has content.
# If populated, clones it as the source tree (preferred path).
# If not yet populated, falls back to fetching a vanilla kernel tarball
# matching the XanMod target version.
#
# The base repo readiness check: looks for a sentinel file "READY" at repo root.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

source "${SCRIPT_DIR}/lib/log.sh"

DISTRO="${DISTRO:-debian}"
ARCH="${ARCH:-amd64}"
XANMOD_BRANCH="${XANMOD_BRANCH:-main}"
GITHUB_ORG="${GITHUB_ORG:-Interested-Deving-1896}"
GH_TOKEN="${GH_TOKEN:-${GITHUB_TOKEN:-}}"

BUILD_DIR="${BUILD_DIR:-${REPO_ROOT}/build/${DISTRO}/${ARCH}}"
SRC_DIR="${SRC_DIR:-${BUILD_DIR}/src}"
CACHE_DIR="${CACHE_DIR:-${REPO_ROOT}/.cache}"

BASE_REPO_NAME="${DISTRO}-${ARCH}-kernel-base"
BASE_REPO_URL="https://github.com/${GITHUB_ORG}/${BASE_REPO_NAME}.git"

mkdir -p "${BUILD_DIR}" "${CACHE_DIR}"

# ── check base repo readiness ─────────────────────────────────────────────────
check_base_repo_ready() {
  local url="$1"
  # Use gh API to check for READY sentinel file (avoids full clone for readiness check)
  if [[ -n "${GH_TOKEN}" ]]; then
    local api_url="https://api.github.com/repos/${GITHUB_ORG}/${BASE_REPO_NAME}/contents/READY"
    local http_code
    http_code="$(curl -s -o /dev/null -w "%{http_code}" \
      -H "Authorization: token ${GH_TOKEN}" \
      -H "Accept: application/vnd.github.v3+json" \
      "${api_url}")"
    [[ "${http_code}" == "200" ]]
  else
    # Without token, try a shallow clone and check
    git ls-remote --exit-code "${url}" HEAD &>/dev/null
  fi
}

# ── clone base repo ───────────────────────────────────────────────────────────
clone_base_repo() {
  local url="$1"
  local dest="$2"

  if [[ -n "${GH_TOKEN}" ]]; then
    # Inject token into URL for authenticated clone
    local auth_url="${url/https:\/\//https:\/\/${GH_TOKEN}@}"
    git clone --depth=1 "${auth_url}" "${dest}"
  else
    git clone --depth=1 "${url}" "${dest}"
  fi
}

# ── fallback: fetch vanilla kernel tarball ────────────────────────────────────
fetch_vanilla_fallback() {
  local dest="$1"
  local version_file="${REPO_ROOT}/patches/VERSION"

  # fetch-patches.sh must run first so the exact XanMod base is known.
  [[ -f "${version_file}" ]] || die "Missing ${version_file}; fetch the XanMod patch metadata before fetching the base tree"

  local KERNEL_VERSION
  local BASE_TAG
  local BASE_COMMIT
  KERNEL_VERSION="$(grep -m1 '^kernel_version=' "${version_file}" | cut -d= -f2)"
  BASE_TAG="$(grep -m1 '^base_tag=' "${version_file}" | cut -d= -f2)"
  BASE_COMMIT="$(grep -m1 '^base_commit=' "${version_file}" | cut -d= -f2)"
  local stable_repo="${LINUX_STABLE_REPO:-https://git.kernel.org/pub/scm/linux/kernel/git/stable/linux.git}"

  [[ -n "${KERNEL_VERSION}" && -n "${BASE_TAG}" && -n "${BASE_COMMIT}" ]] \
    || die "VERSION metadata must include kernel_version, base_tag, and base_commit"

  log_info "Fetching vanilla kernel ${KERNEL_VERSION} (${BASE_TAG}) from ${stable_repo}"
  mkdir -p "${dest}"
  git clone --quiet --depth=1 --branch "${BASE_TAG}" "${stable_repo}" "${dest}" \
    || die "Failed to clone canonical Linux stable tag ${BASE_TAG}"

  local actual_commit
  actual_commit="$(git -C "${dest}" rev-parse HEAD)"
  [[ "${actual_commit}" == "${BASE_COMMIT}" ]] \
    || die "Fetched base commit ${actual_commit} does not match pinned ${BASE_COMMIT}"
}

# ── main ──────────────────────────────────────────────────────────────────────
log_step "fetch-base" "Resolving pinned vanilla source tree for ${DISTRO}/${ARCH}"

# A READY sentinel only proves that a per-distro repository contains files; it
# does not prove that its source tree is the exact vanilla commit required by
# this XanMod patch series. Never substitute an unverified base repository.
version_file="${REPO_ROOT}/patches/VERSION"
[[ -f "${version_file}" ]] || die "Missing ${version_file}; run fetch-patches.sh first"
expected_commit="$(grep -m1 '^base_commit=' "${version_file}" | cut -d= -f2)"
[[ -n "${expected_commit}" ]] || die "VERSION metadata is missing base_commit"

if [[ -d "${SRC_DIR}/.git" ]]; then
  actual_commit="$(git -C "${SRC_DIR}" rev-parse HEAD 2>/dev/null || true)"
  if [[ "${actual_commit}" == "${expected_commit}" ]]; then
    log_info "Pinned vanilla source already present at ${SRC_DIR} (${expected_commit})"
    exit 0
  fi
  die "Existing source tree at ${SRC_DIR} is not the pinned vanilla commit (expected ${expected_commit}, found ${actual_commit:-unknown}); refusing to apply XanMod patches to an unverified tree"
fi

if [[ -e "${SRC_DIR}" ]]; then
  die "Existing source path ${SRC_DIR} is not a verified Git checkout; refusing to reuse it"
fi

log_info "Fetching only the canonical, commit-pinned Linux stable source"
fetch_vanilla_fallback "${SRC_DIR}"
log_info "Verified pinned vanilla source tree: ${SRC_DIR} (${expected_commit})"
