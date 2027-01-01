#!/usr/bin/env python3
"""Keep XanMod source selection and kernel architecture mapping correct."""
from pathlib import Path
import re
import subprocess
import tempfile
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

    def test_build_exports_kernel_arch_before_packaging_subprocesses(self):
        script = (ROOT / "scripts/build.sh").read_text(encoding="utf-8")
        target_arch = script.index("ARCH=\"${ARCH:-amd64}\"")
        export_kernel_arch = script.index('export ARCH="${KARCH}"')
        kernel_version = script.index('KERNEL_VERSION="$(make -s kernelversion)"')
        package_build = script.index('bindeb-pkg')
        self.assertLess(target_arch, export_kernel_arch)
        self.assertLess(export_kernel_arch, kernel_version)
        self.assertLess(export_kernel_arch, package_build)
        self.assertIn('KARCH="$(karch_for "${ARCH}")"', script)

    def test_kernel_config_starts_from_arch_defconfig_and_keeps_modules_enabled(self):
        script = (ROOT / "scripts/build.sh").read_text(encoding="utf-8")
        config_seed = script.index('} defconfig')
        base_fragment = script.index('cat "${CONFIG_BASE}" >> .config')
        olddefconfig = script.index(' olddefconfig', base_fragment)
        self.assertLess(config_seed, base_fragment)
        self.assertLess(base_fragment, olddefconfig)
        for distro in ("debian", "devuan", "ubuntu"):
            with self.subTest(distro=distro):
                self.assertIn('CONFIG_MODULES=y', (ROOT / "configs" / distro / "config.base").read_text(encoding="utf-8"))
        self.assertIn("olddefconfig alone on a missing/empty .config", script)

    def test_packaging_install_phase_is_serial_after_parallel_kernel_build(self):
        script = (ROOT / "scripts/build.sh").read_text(encoding="utf-8")
        parallel_build = script.index('make -j"${JOBS}"')
        build_targets = script.index('"${BUILD_TARGETS[@]}"', parallel_build)
        serial_package = script.index("make -j1", build_targets)
        package_target = script.index("bindeb-pkg", serial_package)
        self.assertLess(parallel_build, build_targets)
        self.assertLess(build_targets, serial_package)
        self.assertLess(serial_package, package_target)
        self.assertIn("HOSTCC=/usr/bin/gcc", script)
        self.assertIn("HOSTCXX=/usr/bin/g++", script)
        self.assertIn('HOSTCFLAGS="-m64 -I/usr/include/${HOST_MULTIARCH}"', script)
        self.assertIn('HOSTCXXFLAGS="-m64 -I/usr/include/${HOST_MULTIARCH}"', script)
        self.assertIn('HOST_MULTIARCH="$(dpkg-architecture -qDEB_HOST_MULTIARCH)"', script)
        self.assertIn('HOSTCFLAGS="-m64 -I/usr/include/${HOST_MULTIARCH}"', script)
        self.assertIn('HOSTCXXFLAGS="-m64 -I/usr/include/${HOST_MULTIARCH}"', script)
        self.assertIn("opensslconf.h", script)
        self.assertIn("native x86_64 compiler ABI and host libc headers", script)
        self.assertIn("dtbs_install", script)
        self.assertIn("whose per-file install -D rules can", script)

    def test_x86_build_omits_unavailable_dtbs_target(self):
        script = (ROOT / "scripts/build.sh").read_text(encoding="utf-8")
        self.assertIn('BUILD_TARGETS=(all modules)', script)
        self.assertIn('if [[ "${KARCH}" != "x86" ]]; then', script)
        self.assertIn('BUILD_TARGETS+=(dtbs)', script)
        self.assertIn('"${BUILD_TARGETS[@]}"', script)
        self.assertNotIn('all modules dtbs', script)


    def test_package_output_moves_use_valid_find_exec_terminators(self):
        script = (ROOT / "scripts/build.sh").read_text(encoding="utf-8")
        self.assertIn('find "${BUILD_DIR}" -maxdepth 1 -name "*.deb" -exec mv {} "${OUTPUT_DIR}/" \\;', script)
        self.assertIn('find "${BUILD_DIR}" -maxdepth 1 -name "*.changes" -exec mv {} "${OUTPUT_DIR}/" \\;', script)
        self.assertNotIn('\\\\;', script)

    def test_build_workflows_install_host_libc_development_headers(self):
        for workflow in (".github/workflows/build.yml", ".github/workflows/release.yml"):
            path = ROOT / workflow
            if path.exists():
                self.assertIn("libc6-dev", path.read_text(encoding="utf-8"))
                self.assertIn("libc6-dev-arm64-cross", path.read_text(encoding="utf-8"))

    def test_patch_application_configures_identity_and_checks_exact_base_tree(self):
        script = (ROOT / "scripts/apply-patches.sh").read_text(encoding="utf-8")
        email_config = script.index('git config user.email "${GIT_COMMITTER_EMAIL:-build@xanmod-unified-kernel}"')
        name_config = script.index('git config user.name "${GIT_COMMITTER_NAME:-xanmod-unified-kernel build}"')
        apply_step = script.index('git apply --index "${PATCH_FILES[0]}"')
        base_check = script.index("Source tree does not match verified vanilla base tree")
        self.assertLess(base_check, apply_step)
        self.assertLess(email_config, apply_step)
        self.assertLess(name_config, apply_step)
        self.assertIn("git apply --check", script)
        self.assertIn('ACTUAL_SOURCE_TREE="$(git write-tree)"', script)
        self.assertIn('EXPECTED_SOURCE_TREE="$(sed -n \'s/^source_tree=//p\' "${PATCHES_DIR}/VERSION")"', script)
        self.assertIn("Applied tree does not match verified XanMod HEAD", script)
        self.assertNotIn("git am ", script)
        self.assertIn("patch_format=tree-diff", script)

    def test_patch_fetch_uses_exact_stable_tag_and_exports_final_tree_delta(self):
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
        self.assertIn('BASE_TREE="$(git rev-parse "${BASE_COMMIT}^{tree}")"', script)
        self.assertIn('git diff --binary --full-index --no-ext-diff "${BASE_COMMIT}" HEAD --', script)
        self.assertIn("patch_format=tree-diff", script)
        self.assertIn("source_head=${SOURCE_HEAD}", script)
        self.assertIn("source_tree=${SOURCE_TREE}", script)
        self.assertNotIn("git format-patch", script)

    def test_aggregate_tree_delta_reproduces_merge_and_revert_final_state(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            upstream = root / "upstream"
            replay = root / "replay"
            upstream.mkdir()
            replay.mkdir()

            def git(cwd, *args):
                return subprocess.run(
                    ["git", *args], cwd=cwd, check=True,
                    capture_output=True, text=True,
                ).stdout.strip()

            git(upstream, "init", "-q", "-b", "main")
            git(upstream, "config", "user.name", "test")
            git(upstream, "config", "user.email", "test@example.invalid")
            (upstream / "base.txt").write_text("base\n", encoding="utf-8")
            git(upstream, "add", "base.txt")
            git(upstream, "commit", "-q", "-m", "base")
            base = git(upstream, "rev-parse", "HEAD")

            git(upstream, "checkout", "-q", "-b", "upstream-side")
            (upstream / "merged.txt").write_text("merged upstream content\n", encoding="utf-8")
            git(upstream, "add", "merged.txt")
            git(upstream, "commit", "-q", "-m", "upstream merge-side change")
            git(upstream, "checkout", "-q", "main")
            git(upstream, "merge", "-q", "--no-ff", "upstream-side", "-m", "merge upstream")
            (upstream / "base.txt").write_text("temporary XanMod change\n", encoding="utf-8")
            git(upstream, "commit", "-qam", "temporary patch")
            (upstream / "base.txt").write_text("base\n", encoding="utf-8")
            git(upstream, "commit", "-qam", "revert temporary patch")
            head = git(upstream, "rev-parse", "HEAD")

            patch = subprocess.run(
                ["git", "diff", "--binary", "--full-index", base, head, "--"],
                cwd=upstream, check=True, capture_output=True, text=True,
            ).stdout
            (replay / "base.txt").write_text("base\n", encoding="utf-8")
            (replay / "base.txt").chmod(0o644)
            git(replay, "init", "-q", "-b", "main")
            git(replay, "config", "user.name", "test")
            git(replay, "config", "user.email", "test@example.invalid")
            git(replay, "add", "base.txt")
            git(replay, "commit", "-q", "-m", "base")
            patch_file = root / "tree-delta.patch"
            patch_file.write_text(patch, encoding="utf-8")
            git(replay, "apply", "--index", str(patch_file))
            git(replay, "commit", "-q", "-m", "apply final tree delta")
            expected_tree = git(upstream, "rev-parse", f"{head}^{{tree}}")
            actual_tree = git(replay, "rev-parse", "HEAD^{tree}")
            self.assertEqual(actual_tree, expected_tree)

    def test_base_fetch_materialises_exact_verified_git_tree_not_distro_repo_or_tarball(self):
        script = (ROOT / "scripts/fetch-base.sh").read_text(encoding="utf-8")
        self.assertIn('VERSION_FILE="${PATCHES_DIR:-${REPO_ROOT}/patches}/VERSION"', script)
        self.assertIn('XANMOD_CACHE="${XANMOD_CACHE:-${CACHE_DIR}/xanmod-linux}"', script)
        self.assertIn('BASE_COMMIT="$(sed -n \'s/^base_commit=//p\' "${VERSION_FILE}")"', script)
        self.assertIn('EXPECTED_BASE_TREE="$(sed -n \'s/^base_tree=//p\' "${VERSION_FILE}")"', script)
        self.assertIn('git -C "${XANMOD_CACHE}" archive --format=tar "${BASE_COMMIT}"', script)
        self.assertIn('git -C "${SRC_DIR}" add -f -A', script)
        self.assertIn('ACTUAL_BASE_TREE="$(git -C "${SRC_DIR}" write-tree)"', script)
        self.assertIn('"${ACTUAL_BASE_TREE}" != "${EXPECTED_BASE_TREE}"', script)
        self.assertIn("Exported stable source tree mismatch", script)
        self.assertNotIn("cdn.kernel.org", script)
        self.assertNotIn("BASE_REPO_NAME", script)
        self.assertNotIn("git clone --depth=1", script)

    def test_patch_version_is_resolved_before_base_source_fetch(self):
        build_script = (ROOT / "scripts/build.sh").read_text(encoding="utf-8")
        patch_fetch = build_script.index('bash "${SCRIPT_DIR}/fetch-patches.sh"')
        base_fetch = build_script.index('bash "${SCRIPT_DIR}/fetch-base.sh"')
        self.assertLess(patch_fetch, base_fetch)
        self.assertIn('[[ "${SKIP_FETCH}" == "0" ]] || [[ ! -f "${PATCHES_DIR}/VERSION" ]]', build_script)

    def test_kernel_version_parser_handles_makefile_whitespace_and_xanmod_suffix(self):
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
        self.assertNotIn("grep -m1 '^VERSION\\s*='", script)

    def test_build_entrypoints_default_to_verified_upstream_branch(self):
        required = {
            "Makefile": "XANMOD_BRANCH  ?= 7.3",
            "scripts/build.sh": 'XANMOD_BRANCH="${XANMOD_BRANCH:-7.3}"',
            "scripts/lkf-build.sh": 'XANMOD_BRANCH="${XANMOD_BRANCH:-7.3}"',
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
