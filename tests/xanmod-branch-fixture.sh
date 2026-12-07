#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# A deterministic API fixture: no network request is made by this test.
export XANMOD_BRANCH_API_JSON='[
  {"name":"6.17"},
  {"name":"6.18"},
  {"name":"6.19"},
  {"name":"6.18-rt"},
  {"name":"6.19-rt"}
]'
# shellcheck source=../scripts/lib/xanmod-branch.sh
source "${ROOT}/scripts/lib/xanmod-branch.sh"
[[ "$(resolve_xanmod_branch MAIN)" == "6.19" ]]
[[ "$(resolve_xanmod_branch EDGE)" == "6.19" ]]
[[ "$(resolve_xanmod_branch LTS)" == "6.18" ]]
[[ "$(resolve_xanmod_branch RT)" == "6.19-rt" ]]
[[ "$(resolve_xanmod_branch 6.17)" == "6.17" ]]
if resolve_xanmod_branch NOT_A_LANE >/dev/null 2>&1; then
  echo "Unsupported symbolic branch unexpectedly accepted" >&2
  exit 1
fi
echo "XanMod branch resolver fixture passed."
