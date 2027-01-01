import os
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
HELPER = ROOT / "scripts/includes/fsa-mode.sh"


def run_helper(function, env_overrides):
    env = os.environ.copy()
    for key in (
        "FSA_MANAGED",
        "FSA_MANAGED_REPOSITORY",
        "GITHUB_REPOSITORY",
        "REPO_OWNER",
        "GH_TOKEN",
    ):
        env.pop(key, None)
    env.update(env_overrides)
    return subprocess.run(
        ["bash", "-c", f'source "$1"; {function}', "fsa-mode-test", str(HELPER)],
        env=env,
        check=False,
        capture_output=True,
        text=True,
    )


def test_exact_repository_registration_enables_managed_mode():
    result = run_helper(
        "fsa_is_managed",
        {
            "FSA_MANAGED": "true",
            "FSA_MANAGED_REPOSITORY": "Interested-Deving-1896/xanmod-unified-kernel",
            "GITHUB_REPOSITORY": "Interested-Deving-1896/xanmod-unified-kernel",
        },
    )
    assert result.returncode == 0
    assert "Exact repository registration confirmed" in result.stderr


def test_owner_level_fsa_repo_and_broad_flag_do_not_mark_sibling_managed():
    result = run_helper(
        "fsa_is_managed",
        {
            "FSA_MANAGED": "true",
            "FSA_MANAGED_REPOSITORY": "",
            "GITHUB_REPOSITORY": "Interested-Deving-1896/xanmod-unified-kernel",
            "REPO_OWNER": "Interested-Deving-1896",
            "GH_TOKEN": "test-token",
        },
    )
    assert result.returncode == 1
    assert "autonomous mode" in result.stderr


def test_registration_for_different_repository_does_not_match():
    result = run_helper(
        "fsa_is_managed",
        {
            "FSA_MANAGED": "true",
            "FSA_MANAGED_REPOSITORY": "Interested-Deving-1896/fork-sync-all",
            "GITHUB_REPOSITORY": "Interested-Deving-1896/xanmod-unified-kernel",
        },
    )
    assert result.returncode == 1


def test_missing_or_noncanonical_flag_is_autonomous():
    for value in ("", "FALSE", "TRUE", "1", "yes"):
        result = run_helper(
            "fsa_is_managed",
            {
                "FSA_MANAGED": value,
                "FSA_MANAGED_REPOSITORY": "Interested-Deving-1896/xanmod-unified-kernel",
                "GITHUB_REPOSITORY": "Interested-Deving-1896/xanmod-unified-kernel",
            },
        )
        assert result.returncode == 1


def test_canonical_control_plane_runs_even_without_consumer_flag():
    result = run_helper(
        "fsa_should_run_control_plane",
        {"GITHUB_REPOSITORY": "Interested-Deving-1896/fork-sync-all"},
    )
    assert result.returncode == 0
    assert "Canonical control plane" in result.stderr


def test_registered_consumer_does_not_run_control_plane_fallbacks():
    result = run_helper(
        "fsa_should_run_control_plane",
        {
            "GITHUB_REPOSITORY": "Interested-Deving-1896/xanmod-unified-kernel",
            "FSA_MANAGED": "true",
            "FSA_MANAGED_REPOSITORY": "Interested-Deving-1896/xanmod-unified-kernel",
        },
    )
    assert result.returncode == 1
    assert "Managed consumer" in result.stderr
