#!/usr/bin/env bash
# fetch-base.sh — fetch the distro kernel base source tree
#
# Checks whether a {distro}-{arch}-kernel-base repo exists and has content.
# If populated, clones it as the source tree (preferred path).
# If not yet populated, falls back to a vanilla kernel tarball matching the
# exact XanMod target version recorded by fetch-patches.sh.
#
# The base repo readiness check: looks for a sentinel file "READY" at repo root.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

source "${SCRIPT_DIR}/lib/log.sh"

DISTRO="${DISTRO:-debian}"
ARCH="${ARCH:-amd64}"
XANMOD_BRANCH="${XANMOD_BRANCH:-7.3}"
GITHUB_ORG="${GITHUB_ORG:-Interested-Deving-1896}"
GH_TOKEN="${GH_TOKEN:-${GITHUB_TOKEN:-}}"

BUILD_DIR="${BUILD_DIR:-${REPO_ROOT}/build/${DISTRO}/${ARCH}}"
SRC_DIR="${SRC_DIR:-${BUILD_DIR}/src}"
CACHE_DIR="${CACHE_DIR:-${REPO_ROOT}/.cache}"
VERSION_FILE="${REPO_ROOT}/patches/VERSION"

BASE_REPO_NAME="${DISTRO}-${ARCH}-kernel-base"
BASE_REPO_URL="https://github.com/${GITHUB_ORG}/${BASE_REPO_NAME}.git"

mkdir -p "${BUILD_DIR}" "${CACHE_DIR}"

expected_kernel_version() {
  if [[ ! -f "${VERSION_FILE}" ]]; then
    die "Missing ${VERSION_FILE}; run fetch-patches.sh before fetch-base.sh"
  fi
  local version
  version="$(sed -n 's/^kernel_version=//p' "${VERSION_FILE}" | head -n1)"
  [[ -n "${version}" ]] || die "No kernel_version recorded in ${VERSION_FILE}"
  printf '%s\n' "${version}"
}

source_kernel_version() {
  local makefile="$1/Makefile"
  [[ -f "${makefile}" ]] || die "Kernel Makefile not found in $1"
  awk -F= '
    /^VERSION[[:space:]]*=/ { gsub(/[[:space:]]/, "", $2); v=$2 }
    /^PATCHLEVEL[[:space:]]*=/ { gsub(/[[:space:]]/, "", $2); p=$2 }
    /^SUBLEVEL[[:space:]]*=/ { gsub(/[[:space:]]/, "", $2); s=$2 }
    END {
      if (v == "" || p == "" || s == "") exit 1
      print v "." p "." s
    }
  ' "${makefile}"
}

verify_source_version() {
  local expected actual
  expected="$(expected_kernel_version)"
  actual="$(source_kernel_version "${SRC_DIR}")" || die "Unable to determine source kernel version in ${SRC_DIR}"
  if [[ "${actual}" != "${expected}" ]]; then
    die "Kernel source mismatch: base source is ${actual}, XanMod patch metadata requires ${expected}; refusing to apply patches"
  fi
  log_info "Verified base source version ${actual} matches XanMod patch metadata"
}

# ── check base repo readiness ─────────────────────────────────────────────────
check_base_repo_ready() {
  local url="$1"
  if [[ -n "${GH_TOKEN}" ]]; then
    local api_url="https://api.github.com/repos/${GITHUB_ORG}/${BASE_REPO_NAME}/contents/READY"
    local http_code
    http_code="$(curl -s -o /dev/null -w "%{http_code}" \
      -H "Authorization: token ${GH_TOKEN}" \
      -H "Accept: application/vnd.github.v3+json" \
      "${api_url}")"
    [[ "${http_code}" == "200" ]]
  else
    git ls-remote --exit-code "${url}" HEAD &>/dev/null
  fi
}

# ── clone base repo ───────────────────────────────────────────────────────────
clone_base_repo() {
  local url="$1"
  local dest="$2"

  if [[ -n "${GH_TOKEN}" ]]; then
    local auth_url="${url/https:\/\//https:\/\/${GH_TOKEN}@}"
    git clone --depth=1 "${auth_url}" "${dest}"
  else
    git clone --depth=1 "${url}" "${dest}"
  fi
}

# ── fallback: fetch vanilla kernel tarball ────────────────────────────────────
fetch_vanilla_fallback() {
  local dest="$1"
  local kernel_version
  kernel_version="$(expected_kernel_version)"
  local major="${kernel_version%%.*}"
  local tarball_url="https://cdn.kernel.org/pub/linux/kernel/v${major}.x/linux-${kernel_version}.tar.xz"
  local tarball_cache="${CACHE_DIR}/linux-${kernel_version}.tar.xz"

  log_info "Fetching vanilla kernel ${kernel_version} from kernel.org"
  if [[ ! -f "${tarball_cache}" ]]; then
    curl -fL --progress-bar "${tarball_url}" -o "${tarball_cache}" \
      || die "Failed to download ${tarball_url}"
  else
    log_info "Using cached tarball: ${tarball_cache}"
  fi

  log_info "Extracting to ${dest}"
  mkdir -p "${dest}"
  tar -xf "${tarball_cache}" --strip-components=1 -C "${dest}"
}

# ── main ──────────────────────────────────────────────────────────────────────
log_step "fetch-base" "Resolving source tree for ${DISTRO}/${ARCH} (XanMod branch: ${XANMOD_BRANCH})"
expected_kernel_version >/dev/null

if [[ -d "${SRC_DIR}/.git" ]] || [[ -f "${SRC_DIR}/Makefile" ]]; then
  log_info "Source tree already present at ${SRC_DIR} — verifying version"
  verify_source_version
  exit 0
fi

log_info "Checking base repo: ${BASE_REPO_NAME}"
if check_base_repo_ready "${BASE_REPO_URL}"; then
  log_info "Base repo is ready — cloning ${BASE_REPO_URL}"
  clone_base_repo "${BASE_REPO_URL}" "${SRC_DIR}"
  log_info "Source tree from base repo: ${SRC_DIR}"
else
  log_warn "Base repo '${BASE_REPO_NAME}' not yet populated (READY sentinel missing)"
  log_info "Falling back to vanilla kernel tarball"
  fetch_vanilla_fallback "${SRC_DIR}"
  log_info "Source tree from kernel.org: ${SRC_DIR}"
fi

verify_source_version
