#!/usr/bin/env bash
# apply-patches.sh — apply the verified final XanMod source-tree delta
#
# Applies the aggregate tree diff to an exact vanilla source tree.
# Skips application when the marker commit is already present.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

source "${SCRIPT_DIR}/lib/log.sh"

PATCHES_DIR="${PATCHES_DIR:-${REPO_ROOT}/patches}"
SRC_DIR="${SRC_DIR:-${REPO_ROOT}/build/${DISTRO:-debian}/${ARCH:-amd64}/src}"

if [[ ! -d "${PATCHES_DIR}" ]]; then
  die "Patches directory not found: ${PATCHES_DIR} — run fetch-patches.sh first"
fi
if [[ ! -f "${PATCHES_DIR}/VERSION" ]]; then
  die "Patch provenance file missing: ${PATCHES_DIR}/VERSION"
fi

PATCH_FILES=("${PATCHES_DIR}"/*.patch)
if [[ ! -e "${PATCH_FILES[0]}" ]]; then
  die "No .patch files found in ${PATCHES_DIR} — run fetch-patches.sh first"
fi

PATCH_COUNT="${#PATCH_FILES[@]}"
if [[ "${PATCH_COUNT}" -ne 1 ]]; then
  die "Expected one aggregate XanMod tree-diff patch, found ${PATCH_COUNT}; refusing ambiguous application"
fi
if ! grep -q '^patch_format=tree-diff$' "${PATCHES_DIR}/VERSION"; then
  die "Unsupported patch format; expected provenance-pinned tree-diff"
fi

EXPECTED_BASE_TREE="$(sed -n 's/^base_tree=//p' "${PATCHES_DIR}/VERSION")"
EXPECTED_SOURCE_TREE="$(sed -n 's/^source_tree=//p' "${PATCHES_DIR}/VERSION")"
KERNEL_VERSION="$(sed -n 's/^kernel_version=//p' "${PATCHES_DIR}/VERSION")"
if [[ -z "${EXPECTED_BASE_TREE}" || -z "${EXPECTED_SOURCE_TREE}" || -z "${KERNEL_VERSION}" ]]; then
  die "Patch provenance lacks base_tree, source_tree, or kernel_version"
fi

log_step "apply-patches" "Applying exact XanMod tree delta to ${SRC_DIR}"
if [[ ! -d "${SRC_DIR}" ]]; then
  die "Source directory not found: ${SRC_DIR} — run fetch-base.sh first"
fi

cd "${SRC_DIR}"

# Initialise a git repo in the source tree if not already one
# (vanilla tarball extractions won't have .git)
if [[ ! -d ".git" ]]; then
  log_info "Initialising git repo in source tree for patch application"
  git init -q
  git config user.email "build@xanmod-unified-kernel"
  git config user.name "xanmod-unified-kernel build"
  git add -A
  git commit -q -m "vanilla kernel source"
fi

# A version string alone is not sufficient provenance: require the complete
# source tree to match the exact signed vanilla stable tag's Git tree object.
ACTUAL_BASE_TREE="$(git rev-parse 'HEAD^{tree}')"
if [[ "${ACTUAL_BASE_TREE}" != "${EXPECTED_BASE_TREE}" ]]; then
  die "Source tree does not match verified vanilla base tree (expected ${EXPECTED_BASE_TREE}, got ${ACTUAL_BASE_TREE}); refusing to apply XanMod delta"
fi

# Configure deterministic, repository-local identity for the final tree commit.
git config user.email "${GIT_COMMITTER_EMAIL:-build@xanmod-unified-kernel}"
git config user.name "${GIT_COMMITTER_NAME:-xanmod-unified-kernel build}"

# Check if the exact delta was already applied.
MARKER="xanmod-patches-applied"
if git log --oneline --grep="${MARKER}" | grep -q .; then
  log_info "XanMod tree delta already applied — skipping"
  exit 0
fi

if ! git diff --quiet || ! git diff --cached --quiet; then
  die "Source tree is dirty before XanMod patch application; refusing to mix changes"
fi

# Check and apply the single aggregate diff; no commit in upstream history is
# skipped, reordered, or replayed independently.
log_info "Checking aggregate tree delta"
git apply --check "${PATCH_FILES[0]}"
git apply --index "${PATCH_FILES[0]}"
ACTUAL_SOURCE_TREE="$(git write-tree)"
if [[ "${ACTUAL_SOURCE_TREE}" != "${EXPECTED_SOURCE_TREE}" ]]; then
  die "Applied tree does not match verified XanMod HEAD (expected ${EXPECTED_SOURCE_TREE}, got ${ACTUAL_SOURCE_TREE}); refusing to continue"
fi
git commit -q -m "XanMod ${KERNEL_VERSION}: apply verified upstream tree delta"
git commit --allow-empty -q -m "${MARKER}: ${KERNEL_VERSION}"

log_info "Exact XanMod tree delta applied successfully"
