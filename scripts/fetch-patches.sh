#!/usr/bin/env bash
# fetch-patches.sh — fetch XanMod patch series from upstream.
# A missing vanilla base tag is fetched from the kernel.org stable repository;
# an unknown merge base is a hard failure, never a guessed shallow-history base.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
source "${SCRIPT_DIR}/lib/log.sh"

XANMOD_BRANCH="${XANMOD_BRANCH:-7.3}"
XANMOD_REPO="${XANMOD_REPO:-https://gitlab.com/xanmod/linux.git}"
XANMOD_REPO_FB="${XANMOD_REPO_FB:-https://github.com/xanmod/linux.git}"
VANILLA_REPO="${VANILLA_REPO:-https://git.kernel.org/pub/scm/linux/kernel/git/stable/linux.git}"
CACHE_DIR="${CACHE_DIR:-${REPO_ROOT}/.cache}"
XANMOD_CACHE="${CACHE_DIR}/xanmod-linux"
PATCHES_DIR="${PATCHES_DIR:-${REPO_ROOT}/patches}"

mkdir -p "${CACHE_DIR}" "${PATCHES_DIR}"

clone_or_update() {
  local url="$1"
  local dest="$2"
  local branch="$3"
  if [[ -d "${dest}/.git" ]]; then
    log_info "Updating XanMod cache from ${url}"
    git -C "${dest}" remote set-url origin "${url}"
    git -C "${dest}" fetch --depth=200 origin "${branch}" 2>&1 | tail -3
    git -C "${dest}" checkout -B "${branch}" "origin/${branch}"
  else
    log_info "Cloning XanMod from ${url} (branch: ${branch})"
    git clone --depth=200 --branch "${branch}" "${url}" "${dest}"
  fi
}

log_step "fetch-patches" "Fetching XanMod branch '${XANMOD_BRANCH}'"
if clone_or_update "${XANMOD_REPO}" "${XANMOD_CACHE}" "${XANMOD_BRANCH}"; then
  log_info "Fetched from primary: ${XANMOD_REPO}"
else
  log_warn "Primary fetch failed, trying fallback: ${XANMOD_REPO_FB}"
  clone_or_update "${XANMOD_REPO_FB}" "${XANMOD_CACHE}" "${XANMOD_BRANCH}" \
    || die "Both primary and fallback XanMod repos unreachable"
  log_info "Fetched from fallback: ${XANMOD_REPO_FB}"
fi

cd "${XANMOD_CACHE}"
KERNEL_VERSION_MAJOR="$(awk -F= '/^VERSION[[:space:]]*=/ {print $2; exit}' Makefile | tr -d ' ')"
KERNEL_VERSION_MINOR="$(awk -F= '/^PATCHLEVEL[[:space:]]*=/ {print $2; exit}' Makefile | tr -d ' ')"
KERNEL_VERSION_PATCH="$(awk -F= '/^SUBLEVEL[[:space:]]*=/ {print $2; exit}' Makefile | tr -d ' ')"
if [[ ! "${KERNEL_VERSION_MAJOR}.${KERNEL_VERSION_MINOR}.${KERNEL_VERSION_PATCH}" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  die "Unable to determine a numeric kernel version from the selected XanMod branch"
fi
KERNEL_VERSION="${KERNEL_VERSION_MAJOR}.${KERNEL_VERSION_MINOR}.${KERNEL_VERSION_PATCH}"
XANMOD_EXTRAVERSION="$(awk -F= '/^EXTRAVERSION[[:space:]]*=/ {print $2; exit}' Makefile | tr -d ' ')"
XANMOD_VERSION="$(printf '%s' "${XANMOD_EXTRAVERSION}" | grep -oE 'xanmod[0-9]+' | grep -oE '[0-9]+$' || echo "1")"
log_info "Kernel version: ${KERNEL_VERSION}, XanMod version: ${XANMOD_VERSION}"

BASE_TAG="v${KERNEL_VERSION}"
if ! git rev-parse -q --verify "refs/tags/${BASE_TAG}^{commit}" >/dev/null; then
  log_info "Fetching exact vanilla base tag ${BASE_TAG} from ${VANILLA_REPO}"
  git fetch --no-tags --depth=200 "${VANILLA_REPO}" \
    "refs/tags/${BASE_TAG}:refs/tags/${BASE_TAG}" \
    || die "Unable to fetch exact vanilla base tag ${BASE_TAG}"
fi
if ! git rev-parse -q --verify "refs/tags/${BASE_TAG}^{commit}" >/dev/null; then
  die "Exact vanilla base tag ${BASE_TAG} is unavailable"
fi
MERGE_BASE="$(git merge-base HEAD "${BASE_TAG}")" \
  || die "XanMod branch ${XANMOD_BRANCH} has no merge base with ${BASE_TAG}"
log_info "Verified vanilla base tag ${BASE_TAG}; merge base ${MERGE_BASE}"

rm -f "${PATCHES_DIR}"/*.patch
PATCH_COUNT="$(git format-patch --output-directory="${PATCHES_DIR}" --no-signature --zero-commit "${MERGE_BASE}..HEAD" | wc -l)"
log_info "Generated ${PATCH_COUNT} patches in ${PATCHES_DIR}/"

cat > "${PATCHES_DIR}/VERSION" << EOF
xanmod_branch=${XANMOD_BRANCH}
kernel_version=${KERNEL_VERSION}
xanmod_version=${XANMOD_VERSION}
base_tag=${BASE_TAG}
merge_base=${MERGE_BASE}
patch_count=${PATCH_COUNT}
generated_at=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
EOF

log_info "Version metadata written to ${PATCHES_DIR}/VERSION"
cat "${PATCHES_DIR}/VERSION"
