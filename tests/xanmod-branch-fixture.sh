#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# Mirrors the live API shape: the project explicitly marks its default branch.
export XANMOD_BRANCH_API_JSON='[
  {"name":"7.3","default":true},
  {"name":"7.2","default":false},
  {"name":"6.18","default":false},
  {"name":"6.18-rt","default":false}
]'
# shellcheck source=../scripts/lib/xanmod-branch.sh
source "${ROOT}/scripts/lib/xanmod-branch.sh"

[[ "$(resolve_xanmod_branch MAIN)" == "7.3" ]]
[[ "$(XANMOD_LTS_BRANCH=6.18 resolve_xanmod_branch LTS)" == "6.18" ]]
[[ "$(resolve_xanmod_branch RT)" == "6.18-rt" ]]
[[ "$(resolve_xanmod_branch 6.18)" == "6.18" ]]

if resolve_xanmod_branch EDGE >/dev/null 2>&1; then
  echo "Unmapped EDGE lane unexpectedly guessed a branch" >&2
  exit 1
fi
if XANMOD_LTS_BRANCH=6.17 resolve_xanmod_branch LTS >/dev/null 2>&1; then
  echo "Invalid lane override unexpectedly accepted" >&2
  exit 1
fi
if resolve_xanmod_branch NOT_A_LANE >/dev/null 2>&1; then
  echo "Unsupported symbolic branch unexpectedly accepted" >&2
  exit 1
fi
echo "XanMod branch resolver fixture passed."
