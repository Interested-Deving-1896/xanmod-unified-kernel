#!/usr/bin/env python3
"""Keep XanMod's offline source-branch fallback aligned with verified upstream."""
from pathlib import Path
import re
import unittest

FETCH_SCRIPT = Path(__file__).resolve().parents[2] / "kernel/fetch.sh"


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
            {
                "MAIN": "7.3",
                "EDGE": "7.3",
                "LTS": "6.18",
                "RT": "6.18-rt",
            },
        )


if __name__ == "__main__":
    unittest.main(verbosity=2)
