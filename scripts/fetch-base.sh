#!/usr/bin/env bash
# fetch-base.sh — materialise the exact vanilla source tree used by XanMod provenance
#
# Per-distro kernel-base repositories and kernel.org release tarballs are not
# interchangeable with the Git tree of the signed stable tag. The aggregate
# XanMod delta is pinned to that Git tree, so every build must start from it.
# fetch-patches.sh runs first and populates .cache/xanmod-linux plus patches/VERSION.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
source "${SCRIPT_DIR}/lib/log.sh"

DISTRO="${DISTRO:-debian}"
ARCH="${ARCH:-amd64}"
BUILD_DIR="${BUILD_DIR:-${REPO_ROOT}/build/${DISTRO}/${ARCH}}"
SRC_DIR="${SRC_DIR:-${BUILD_DIR}/src}"
CACHE_DIR="${CACHE_DIR:-${REPO_ROOT}/.cache}"
XANMOD_CACHE="${XANMOD_CACHE:-${CACHE_DIR}/xanmod-linux}"
VERSION_FILE="${PATCHES_DIR:-${REPO_ROOT}/patches}/VERSION"

log_step "fetch-base" "Materialising exact vanilla source for ${DISTRO}/${ARCH}"

if [[ ! -f "${VERSION_FILE}" ]]; then
  die "Patch provenance file missing: ${VERSION_FILE} — run fetch-patches.sh first"
fi
if [[ ! -d "${XANMOD_CACHE}/.git" ]]; then
  die "Verified XanMod Git cache missing: ${XANMOD_CACHE} — run fetch-patches.sh first"
fi

BASE_COMMIT="$(sed -n 's/^base_commit=//p' "${VERSION_FILE}")"
EXPECTED_BASE_TREE="$(sed -n 's/^base_tree=//p' "${VERSION_FILE}")"
BASE_TAG="$(sed -n 's/^base_tag=//p' "${VERSION_FILE}")"
if [[ -z "${BASE_COMMIT}" || -z "${EXPECTED_BASE_TREE}" || -z "${BASE_TAG}" ]]; then
  die "Patch provenance lacks base_commit, base_tree, or base_tag"
fi

if ! git -C "${XANMOD_CACHE}" cat-file -e "${BASE_COMMIT}^{tree}" 2>/dev/null; then
  die "Verified base commit ${BASE_COMMIT} is absent from XanMod cache"
fi
CACHE_BASE_TREE="$(git -C "${XANMOD_CACHE}" rev-parse "${BASE_COMMIT}^{tree}")"
if [[ "${CACHE_BASE_TREE}" != "${EXPECTED_BASE_TREE}" ]]; then
  die "Cached stable tag tree mismatch (expected ${EXPECTED_BASE_TREE}, got ${CACHE_BASE_TREE})"
fi

mkdir -p "${BUILD_DIR}"
if [[ -e "${SRC_DIR}" ]]; then
  if [[ -d "${SRC_DIR}/.git" ]]; then
    EXISTING_TREE="$(git -C "${SRC_DIR}" rev-parse 'HEAD^{tree}' 2>/dev/null || true)"
    if [[ "${EXISTING_TREE}" == "${EXPECTED_BASE_TREE}" ]]; then
      log_info "Existing source tree already matches exact vanilla base ${BASE_TAG}"
      exit 0
    fi
  fi
  die "Existing source directory ${SRC_DIR} is not the exact vanilla base tree; refusing to reuse or overwrite it"
fi

mkdir -p "${SRC_DIR}"
log_info "Exporting signed stable tag ${BASE_TAG} (${BASE_COMMIT}) from verified Git cache"
git -C "${XANMOD_CACHE}" archive --format=tar "${BASE_COMMIT}" | tar -xf - -C "${SRC_DIR}"

# Recreate the Git tree object from the exported files and compare it before
# any XanMod changes. Force-add ensures source files covered by upstream
# .gitignore patterns are still represented in the tree comparison.
git -C "${SRC_DIR}" init -q
git -C "${SRC_DIR}" config user.email "build@xanmod-unified-kernel"
git -C "${SRC_DIR}" config user.name "xanmod-unified-kernel build"
git -C "${SRC_DIR}" add -f -A
ACTUAL_BASE_TREE="$(git -C "${SRC_DIR}" write-tree)"
if [[ "${ACTUAL_BASE_TREE}" != "${EXPECTED_BASE_TREE}" ]]; then
  die "Exported stable source tree mismatch (expected ${EXPECTED_BASE_TREE}, got ${ACTUAL_BASE_TREE}); refusing to continue"
fi
git -C "${SRC_DIR}" commit -q -m "Vanilla Linux ${BASE_TAG}: verified source tree"
log_info "Exact vanilla source tree verified: ${ACTUAL_BASE_TREE}"
