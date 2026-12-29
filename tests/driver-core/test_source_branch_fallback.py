#!/usr/bin/env python3
"""Keep XanMod source selection and kernel architecture mapping correct."""
from pathlib import Path
import re
import subprocess
import unittest

ROOT = Path(__file__).resolve().parents[2]
FETCH_SCRIPT = ROOT / "kernel/fetch.sh"
DETECT_SCRIPT = ROOT / "scripts/lib/detect.sh"
VERSION_HELPER = ROOT / "scripts/lib/kernel-version.sh"


class XanModSourceBranchFallbackTests(unittest.TestCase):
    def test_offline_fallback_matches_last_verified_upstream_branches(self):
        text = FETCH_SCRIPT.read_text(encoding="utf-8")
        match = re.search(
            r"declare -A BRANCH_FALLBACK=\(\s*(.*?)\s*\)",
            text,
            re.DOTALL,
        )
        self.assertIsNotNone(match, "BRANCH_FALLBACK map must remain explicit")
        entries = dict(
            re.findall(r'\[(MAIN|EDGE|LTS|RT)\]="([^"]+)"', match.group(1))
        )
        self.assertEqual(
            entries,
            {"MAIN": "7.3", "EDGE": "7.3", "LTS": "6.18", "RT": "6.18-rt"},
        )

    def test_debian_amd64_maps_to_linux_x86_arch(self):
        result = subprocess.run(
            ["bash", "-c", 'source "$1"; karch_for amd64', "_", str(DETECT_SCRIPT)],
            check=True, capture_output=True, text=True,
        )
        self.assertEqual(result.stdout.strip(), "x86")
        source = DETECT_SCRIPT.read_text(encoding="utf-8")
        self.assertNotRegex(source, r'amd64\)\s+echo "x86_64"')

    def test_patch_application_configures_identity_for_cloned_and_tarball_sources(self):
        script = (ROOT / "scripts/apply-patches.sh").read_text(encoding="utf-8")
        email_config = script.index('git config user.email "${GIT_COMMITTER_EMAIL:-build@xanmod-unified-kernel}"')
        name_config = script.index('git config user.name "${GIT_COMMITTER_NAME:-xanmod-unified-kernel build}"')
        patch_apply = script.index("git am --no-gpg-sign")
        self.assertLess(email_config, patch_apply)
        self.assertLess(name_config, patch_apply)
        self.assertGreater(email_config, script.index('if [[ ! -d ".git" ]]'))

    def test_patch_version_is_resolved_before_base_source_fetch(self):
        build_script = (ROOT / "scripts/build.sh").read_text(encoding="utf-8")
        patch_fetch = build_script.index('bash "${SCRIPT_DIR}/fetch-patches.sh"')
        base_fetch = build_script.index('bash "${SCRIPT_DIR}/fetch-base.sh"')
        self.assertLess(patch_fetch, base_fetch)
        self.assertIn('[[ "${SKIP_FETCH}" == "0" ]] || [[ ! -f "${PATCHES_DIR}/VERSION" ]]', build_script)

    def test_patch_fetch_uses_independent_vanilla_stable_tag_remote(self):
        script = (ROOT / "scripts/fetch-patches.sh").read_text(encoding="utf-8")
        self.assertIn('BASE_TAG="v${KERNEL_VERSION}"', script)
        self.assertIn('VANILLA_REPO="${VANILLA_REPO:-https://github.com/gregkh/linux.git}"', script)
        self.assertIn('git remote add vanilla "${VANILLA_REPO}"', script)
        self.assertIn('git fetch --depth=1 vanilla "refs/tags/${BASE_TAG}:refs/tags/${BASE_TAG}"', script)
        self.assertNotIn('git fetch --depth=1 origin "refs/tags/${BASE_TAG}:refs/tags/${BASE_TAG}"', script)
        self.assertIn('git fetch --unshallow origin "${XANMOD_BRANCH}"', script)
        self.assertIn('BASE_COMMIT="$(git rev-parse "${BASE_TAG}^{commit}")"', script)
        self.assertIn('git merge-base HEAD "${BASE_COMMIT}"', script)
        self.assertIn('!= "${BASE_COMMIT}"', script)
        self.assertIn("does not descend from exact base tag", script)
        self.assertNotIn("using oldest reachable commit", script)
        self.assertNotIn('BASE_TAG="v${KERNEL_VERSION_MAJOR}.${KERNEL_VERSION_MINOR}"', script)


    def test_kernel_version_parser_handles_makefile_whitespace_and_xanmod_suffix(self):
        import tempfile
        with tempfile.TemporaryDirectory() as directory:
            makefile = Path(directory) / "Makefile"
            makefile.write_text(
                "VERSION = 7\nPATCHLEVEL = 3\nSUBLEVEL = 11\nEXTRAVERSION = -xanmod2\n",
                encoding="utf-8",
            )
            command = (
                'source "$1"; '
                'kernel_version_from_makefile "$2"; '
                'xanmod_version_from_makefile "$2"'
            )
            result = subprocess.run(
                ["bash", "-c", command, "_", str(VERSION_HELPER), str(makefile)],
                check=True, capture_output=True, text=True,
            )
            self.assertEqual(result.stdout.splitlines(), ["7.3.11", "2"])

    def test_kernel_version_parser_rejects_missing_fields(self):
        import tempfile
        with tempfile.TemporaryDirectory() as directory:
            makefile = Path(directory) / "Makefile"
            makefile.write_text("VERSION = 7\nPATCHLEVEL = 3\n", encoding="utf-8")
            result = subprocess.run(
                ["bash", "-c", 'source "$1"; kernel_version_from_makefile "$2"',
                 "_", str(VERSION_HELPER), str(makefile)],
                capture_output=True, text=True,
            )
            self.assertNotEqual(result.returncode, 0)

    def test_patch_fetch_uses_shared_portable_version_parser(self):
        script = (ROOT / "scripts/fetch-patches.sh").read_text(encoding="utf-8")
        self.assertIn('source "${SCRIPT_DIR}/lib/kernel-version.sh"', script)
        self.assertIn('KERNEL_VERSION="$(kernel_version_from_makefile Makefile)"', script)
        self.assertNotIn("grep -m1 '^VERSION\\\\s*='", script)

    def test_build_entrypoints_default_to_verified_upstream_branch(self):
        required = {
            "Makefile": "XANMOD_BRANCH  ?= 7.3",
            "scripts/build.sh": 'XANMOD_BRANCH="${XANMOD_BRANCH:-7.3}"',
            "scripts/lkf-build.sh": 'XANMOD_BRANCH="${XANMOD_BRANCH:-7.3}"',
            "scripts/fetch-base.sh": 'XANMOD_BRANCH="${XANMOD_BRANCH:-7.3}"',
            "scripts/fetch-patches.sh": 'XANMOD_BRANCH="${XANMOD_BRANCH:-7.3}"',
            "AGENTS.md": "| `XANMOD_BRANCH` | `7.3` |",
            ".github/workflows/build.yml": "default: '7.3'",
            ".github/workflows/watch-upstream.yml": "default: '7.3'",
            ".github/workflows/release.yml": "default: '7.3'",
            "remixes/desktop-arm64.toml": 'XANMOD_BRANCH = "7.3"',
            "remixes/desktop-amd64.toml": 'XANMOD_BRANCH = "7.3"',
            "remixes/desktop-amd64-llvm.toml": 'XANMOD_BRANCH = "7.3"',
        }
        for relative_path, expected in required.items():
            with self.subTest(path=relative_path):
                self.assertIn(expected, (ROOT / relative_path).read_text(encoding="utf-8"))


if __name__ == "__main__":
    unittest.main(verbosity=2)
