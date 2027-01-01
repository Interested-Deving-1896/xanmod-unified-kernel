from pathlib import Path
import subprocess

import yaml

ROOT = Path(__file__).resolve().parents[1]


def test_build_entrypoints_have_valid_bash_syntax():
    scripts = (
        "build.sh",
        "kernel/fetch.sh",
        "scripts/build.sh",
        "scripts/fetch-base.sh",
        "scripts/fetch-patches.sh",
    )
    for script in scripts:
        subprocess.run(["bash", "-n", str(ROOT / script)], check=True)


def test_repaired_workflows_are_valid_yaml():
    workflows = (
        ".github/workflows/shallow-reclone-chromium.yml",
        ".github/workflows/upstream-workflow-proposal.yml",
        ".github/workflows/gl-storage-scan.yml",
        ".github/workflows/validate-config.yml",
    )
    for workflow in workflows:
        parsed = yaml.safe_load((ROOT / workflow).read_text(encoding="utf-8"))
        assert isinstance(parsed, dict)
        assert isinstance(parsed.get("jobs"), dict)
