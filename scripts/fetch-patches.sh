#!/usr/bin/env bash
# fetch-patches.sh — fetch XanMod patch series from upstream
#
# Strategy:
#   1. Clone/update gitlab.com/xanmod/linux (primary)
#   2. Fall back to github.com/xanmod/linux if GitLab is unreachable
#   3. Fetch the exact vanilla stable tag from the Linux stable repository
#   4. Verify the XanMod branch descends from that exact tag
#   5. Generate a patch series via git format-patch
#   6. Write VERSION metadata

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
source "${SCRIPT_DIR}/lib/log.sh"
source "${SCRIPT_DIR}/lib/kernel-version.sh"

XANMOD_BRANCH="${XANMOD_BRANCH:-7.3}"
XANMOD_REPO="${XANMOD_REPO:-https://gitlab.com/xanmod/linux.git}"
XANMOD_REPO_FB="${XANMOD_REPO_FB:-https://github.com/xanmod/linux.git}"
# XanMod's repository does not carry the vanilla Linux stable release tags.
# Use Greg Kroah-Hartman's stable tree as the independent, signed tag source.
VANILLA_REPO="${VANILLA_REPO:-https://github.com/gregkh/linux.git}"

CACHE_DIR="${CACHE_DIR:-${REPO_ROOT}/.cache}"
XANMOD_CACHE="${CACHE_DIR}/xanmod-linux"
PATCHES_DIR="${PATCHES_DIR:-${REPO_ROOT}/patches}"
mkdir -p "${CACHE_DIR}" "${PATCHES_DIR}"

clone_or_update() {
  local url="$1" dest="$2" branch="$3"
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

log_info "Extracting kernel version"
cd "${XANMOD_CACHE}"
KERNEL_VERSION="$(kernel_version_from_makefile Makefile)" \
  || die "Could not parse VERSION/PATCHLEVEL/SUBLEVEL from upstream Makefile"
XANMOD_VERSION="$(xanmod_version_from_makefile Makefile)"
log_info "Kernel version: ${KERNEL_VERSION}, XanMod version: ${XANMOD_VERSION}"

# XanMod's remote contains the patched branch, not vanilla stable release tags.
# Fetch the exact tag from the independently maintained Linux stable repository.
BASE_TAG="v${KERNEL_VERSION}"
if ! git show-ref --verify --quiet "refs/tags/${BASE_TAG}"; then
  log_info "Fetching exact vanilla base tag ${BASE_TAG} from ${VANILLA_REPO}"
  if git remote get-url vanilla >/dev/null 2>&1; then
    git remote set-url vanilla "${VANILLA_REPO}"
  else
    git remote add vanilla "${VANILLA_REPO}"
  fi
  git fetch --depth=1 vanilla "refs/tags/${BASE_TAG}:refs/tags/${BASE_TAG}" \
    || die "Exact vanilla stable tag ${BASE_TAG} is unavailable from ${VANILLA_REPO}; refusing an unverified patch base"
fi

if [[ "$(git rev-parse --is-shallow-repository)" == "true" ]]; then
  log_info "Completing XanMod branch ancestry to calculate a verified merge-base"
  git fetch --unshallow origin "${XANMOD_BRANCH}" \
    || die "Could not complete XanMod branch history; refusing an unverified patch base"
fi

# Annotated tags resolve to tag-object IDs unless explicitly peeled. Compare
# commit IDs so the ancestry check is against the signed tag's target commit.
BASE_COMMIT="$(git rev-parse "${BASE_TAG}^{commit}")" \
  || die "Could not resolve vanilla stable tag ${BASE_TAG} to a commit"
MERGE_BASE="$(git merge-base HEAD "${BASE_COMMIT}")" \
  || die "No merge-base exists between XanMod HEAD and ${BASE_TAG}"
if [[ "$(git rev-parse "${MERGE_BASE}^{commit}")" != "${BASE_COMMIT}" ]]; then
  die "XanMod branch does not descend from exact base tag ${BASE_TAG}; refusing to generate a mismatched patch series"
fi
log_info "Verified exact vanilla stable tag and merge-base: ${BASE_TAG} (${BASE_COMMIT})"

log_info "Generating patch series from ${MERGE_BASE:0:12} to HEAD"
rm -f "${PATCHES_DIR}"/*.patch
PATCH_COUNT="$(git format-patch \
  --output-directory="${PATCHES_DIR}" \
  --no-signature \
  --zero-commit \
  "${MERGE_BASE}..HEAD" | wc -l)"
log_info "Generated ${PATCH_COUNT} patches in ${PATCHES_DIR}/"

cat > "${PATCHES_DIR}/VERSION" << EOF
xanmod_branch=${XANMOD_BRANCH}
kernel_version=${KERNEL_VERSION}
xanmod_version=${XANMOD_VERSION}
base_tag=${BASE_TAG}
vanilla_repo=${VANILLA_REPO}
merge_base=${MERGE_BASE}
patch_count=${PATCH_COUNT}
generated_at=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
EOF
log_info "Version metadata written to ${PATCHES_DIR}/VERSION"
cat "${PATCHES_DIR}/VERSION"
