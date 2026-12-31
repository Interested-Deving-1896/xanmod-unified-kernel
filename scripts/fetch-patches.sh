#!/usr/bin/env bash
# fetch-patches.sh — fetch XanMod patch series from upstream
#
# Strategy:
#   1. Clone/update gitlab.com/xanmod/linux (primary)
#   2. Fall back to github.com/xanmod/linux if GitLab is unreachable
#   3. Find the merge-base between the XanMod branch and the vanilla base tag
#   4. Generate a patch series via git format-patch
#   5. Write VERSION metadata

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

source "${SCRIPT_DIR}/lib/log.sh"

XANMOD_BRANCH="${XANMOD_BRANCH:-7.3}"
XANMOD_REPO="${XANMOD_REPO:-https://gitlab.com/xanmod/linux.git}"
XANMOD_REPO_FB="${XANMOD_REPO_FB:-https://github.com/xanmod/linux.git}"
# Stable point-release tags (for example v7.3.11) are maintained separately
# from the XanMod source remote.
LINUX_STABLE_REPO="${LINUX_STABLE_REPO:-https://git.kernel.org/pub/scm/linux/kernel/git/stable/linux.git}"

CACHE_DIR="${CACHE_DIR:-${REPO_ROOT}/.cache}"
XANMOD_CACHE="${CACHE_DIR}/xanmod-linux"
PATCHES_DIR="${PATCHES_DIR:-${REPO_ROOT}/patches}"

mkdir -p "${CACHE_DIR}" "${PATCHES_DIR}"

# ── clone or update XanMod repo ───────────────────────────────────────────────
clone_or_update() {
  local url="$1"
  local dest="$2"
  local branch="$3"

  if [[ -d "${dest}/.git" ]]; then
    log_info "Updating XanMod cache from ${url}"
    git -C "${dest}" remote set-url origin "${url}"
    git -C "${dest}" fetch --prune origin "${branch}"
    git -C "${dest}" checkout -B "${branch}" FETCH_HEAD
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

# Patch generation must see every parent commit. A shallow boundary inside the
# range makes git format-patch treat that boundary commit as a root commit,
# potentially emitting a full-tree patch instead of the commit's real diff.
XANMOD_HEAD="$(git rev-parse HEAD)"
if [[ "$(git rev-parse --is-shallow-repository)" == "true" ]]; then
  log_info "Fetching complete XanMod history before generating patches"
  # Use the remote's configured branch refspec. Depth-limited clones can
  # reject a later explicit ref lookup even though the branch was cloned.
  git fetch --unshallow --no-tags origin \
    || die "Unable to fetch complete XanMod history"
  [[ "$(git rev-parse HEAD)" == "${XANMOD_HEAD}" ]] \
    || die "XanMod HEAD changed while complete history was being fetched"
  [[ "$(git rev-parse --is-shallow-repository)" == "false" ]] \
    || die "XanMod cache is still shallow after unshallow fetch"
fi
[[ "$(git rev-parse --is-shallow-repository)" == "false" ]] \
  || die "XanMod cache is still shallow; refusing incomplete patch generation"
[[ "$(git rev-parse HEAD)" == "${XANMOD_HEAD}" ]] \
  || die "XanMod HEAD changed while preparing the complete patch history"

# ── extract kernel version from XanMod Makefile ───────────────────────────────
log_info "Extracting kernel version"
cd "${XANMOD_CACHE}"

KERNEL_VERSION_MAJOR="$(grep -m1 '^VERSION\s*=' Makefile | awk '{print $3}')"
KERNEL_VERSION_MINOR="$(grep -m1 '^PATCHLEVEL\s*=' Makefile | awk '{print $3}')"
KERNEL_VERSION_PATCH="$(grep -m1 '^SUBLEVEL\s*=' Makefile | awk '{print $3}')"
KERNEL_VERSION="${KERNEL_VERSION_MAJOR}.${KERNEL_VERSION_MINOR}.${KERNEL_VERSION_PATCH}"

# XanMod appends its own version suffix to EXTRAVERSION
XANMOD_EXTRAVERSION="$(grep -m1 '^EXTRAVERSION\s*=' Makefile | awk '{print $3}' || echo "")"
# Extract numeric XanMod version (e.g. "-xanmod1" → "1")
XANMOD_VERSION="$(echo "${XANMOD_EXTRAVERSION}" | grep -oP '(?<=xanmod)\d+' || echo "1")"

log_info "Kernel version: ${KERNEL_VERSION}, XanMod version: ${XANMOD_VERSION}"

# ── find vanilla base tag ─────────────────────────────────────────────────────
# XanMod branches are based on vanilla kernel tags (v6.x.y or v6.x)
# Try exact patch tag first, then minor-only tag
BASE_TAG="v${KERNEL_VERSION}"
if ! git tag -l "${BASE_TAG}" | grep -q .; then
  BASE_TAG="v${KERNEL_VERSION_MAJOR}.${KERNEL_VERSION_MINOR}"
fi

# Fetch the canonical vanilla stable tag explicitly. XanMod's remote does not
# necessarily publish the corresponding upstream Linux stable tags.
log_info "Fetching canonical vanilla base tag ${BASE_TAG} from ${LINUX_STABLE_REPO}"
git fetch --no-tags --depth=1 "${LINUX_STABLE_REPO}" \
  "+refs/tags/${BASE_TAG}:refs/tags/${BASE_TAG}" \
  || die "Unable to fetch canonical Linux stable tag ${BASE_TAG}"

BASE_COMMIT="$(git rev-parse --verify "${BASE_TAG}^{commit}" 2>/dev/null)" \
  || die "Fetched base tag ${BASE_TAG} does not resolve to a commit"

# Require XanMod HEAD to descend directly from the selected vanilla tag. A
# shallow clone may need additional ancestry before Git can prove that relation.
MERGE_BASE="$(git merge-base HEAD "${BASE_TAG}" 2>/dev/null || true)"
if [[ -z "${MERGE_BASE}" ]]; then
  log_info "Deepening XanMod history to verify the vanilla base ancestry"
  git fetch --deepen=1000 origin \
    || die "Unable to deepen XanMod history for base ancestry verification"
  MERGE_BASE="$(git merge-base HEAD "${BASE_TAG}" 2>/dev/null || true)"
fi
[[ -n "${MERGE_BASE}" ]] \
  || die "No common ancestor found between XanMod HEAD and ${BASE_TAG}"
[[ "${MERGE_BASE}" == "${BASE_COMMIT}" ]] \
  || die "XanMod merge base ${MERGE_BASE} does not equal canonical vanilla tag ${BASE_COMMIT}"

# ── generate patch series ─────────────────────────────────────────────────────
log_info "Generating patch series from ${MERGE_BASE:0:12} to HEAD"

# Clear old patches
rm -f "${PATCHES_DIR}"/*.patch

PATCH_COUNT="$(git format-patch \
  --output-directory="${PATCHES_DIR}" \
  --no-signature \
  --zero-commit \
  "${MERGE_BASE}..HEAD" | wc -l)"

log_info "Generated ${PATCH_COUNT} patches in ${PATCHES_DIR}/"

# ── write VERSION metadata ────────────────────────────────────────────────────
cat > "${PATCHES_DIR}/VERSION" << EOF
xanmod_branch=${XANMOD_BRANCH}
kernel_version=${KERNEL_VERSION}
xanmod_version=${XANMOD_VERSION}
base_tag=${BASE_TAG}
base_tag_source=${LINUX_STABLE_REPO}
base_commit=${BASE_COMMIT}
merge_base=${MERGE_BASE}
patch_count=${PATCH_COUNT}
generated_at=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
EOF

log_info "Version metadata written to ${PATCHES_DIR}/VERSION"
cat "${PATCHES_DIR}/VERSION"
