#!/usr/bin/env python3
"""Enforce the Duskroot hard-gate rule for qa_report.json."""

from __future__ import annotations

import argparse
import json
from pathlib import Path


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("qa_report", type=Path)
    args = ap.parse_args()

    qa = json.loads(args.qa_report.read_text(encoding="utf-8"))
    gates = qa.get("hard_gates", {})
    bad = {k: v for k, v in gates.items() if v != "PASS"}
    failures = qa.get("failures", [])
    declared = qa.get("overall")

    valid = declared == "PASS" and not bad and not failures
    if valid:
        print("PASS: all hard gates pass and no failures remain")
        return 0

    print("FAIL")
    print(json.dumps({"declared_overall": declared, "nonpassing_hard_gates": bad, "failure_count": len(failures)}, indent=2))
    return 2


if __name__ == "__main__":
    raise SystemExit(main())
