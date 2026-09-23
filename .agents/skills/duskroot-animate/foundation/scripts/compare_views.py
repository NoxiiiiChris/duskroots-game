#!/usr/bin/env python3
"""Compare selected logical measurements between canonical and candidate views.

This script intentionally does not pretend it can infer semantic body parts from pixels.
It consumes measurements/annotations produced by the skill and enforces configured tolerances.
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path


def get_path(obj, path):
    cur = obj
    for key in path.split("."):
        if not isinstance(cur, dict) or key not in cur:
            return None
        cur = cur[key]
    return cur


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("canonical", type=Path)
    ap.add_argument("candidate", type=Path)
    ap.add_argument("--rules", type=Path, required=True,
                    help="JSON object mapping dotted metric path to numeric tolerance")
    ap.add_argument("--output", type=Path)
    args = ap.parse_args()

    a = json.loads(args.canonical.read_text(encoding="utf-8"))
    b = json.loads(args.candidate.read_text(encoding="utf-8"))
    rules = json.loads(args.rules.read_text(encoding="utf-8"))

    comparisons = []
    failures = []
    for path, tol in rules.items():
        av = get_path(a, path)
        bv = get_path(b, path)
        if not isinstance(av, (int, float)) or not isinstance(bv, (int, float)):
            result = {"metric": path, "status": "UNAVAILABLE", "canonical": av, "candidate": bv, "tolerance": tol}
            comparisons.append(result)
            failures.append(result)
            continue
        delta = abs(bv - av)
        status = "PASS" if delta <= tol else "FAIL"
        result = {"metric": path, "status": status, "canonical": av, "candidate": bv, "delta": delta, "tolerance": tol}
        comparisons.append(result)
        if status == "FAIL":
            failures.append(result)

    report = {
        "canonical": str(args.canonical),
        "candidate": str(args.candidate),
        "comparisons": comparisons,
        "failures": failures,
        "status": "PASS" if not failures else "FAIL",
    }
    text = json.dumps(report, indent=2)
    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(text + "\n", encoding="utf-8")
    else:
        print(text)
    return 0 if report["status"] == "PASS" else 2


if __name__ == "__main__":
    raise SystemExit(main())
