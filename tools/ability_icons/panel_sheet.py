#!/usr/bin/env python3
"""Generate one HUD panel sheet (not discs) with Codex's built-in image tool.

Reads the sheet's fenced prompt and the shared rules from a briefing (default
prompts/hud_bars_v1.md), attaches the reference pictures and the sheet's
layout, and runs `codex exec` (ChatGPT login, no API key). The sheet is saved
untouched as <date>_codex_<sheet>_r<round>.png in the output folder, outside
the repository. It is raw material: the part tool (bar_parts.py) snaps and
cuts it, and nothing enters game/ without the user's review.

Usage:
    python3 tools/ability_icons/panel_sheet.py L1 [--round 1]
        [--brief prompts/hud_bars_v1.md] [--out ~/Downloads/Inspo/hud_mockups/bars]
"""
from __future__ import annotations

import argparse
import datetime as dt
import subprocess
import sys
from pathlib import Path

from generate import CODEX_TIMEOUT_S, ERROR_TAIL, fenced_after

ROOT = Path(__file__).resolve().parent
BRIEF = ROOT / "prompts" / "hud_bars_v1.md"
OUT_DIR = Path.home() / "Downloads" / "Inspo" / "hud_mockups" / "bars"
REFERENCES = ("ref_hud.png", "ref_title.png")
RULES = "## Rules"

WRAPPER = """Use your built-in image_gen tool (the imagegen skill's default built-in mode;
no API key, no CLI fallback) to generate exactly ONE image, then stop.

Attached images, in order: R1 and R2 (style references), then L (the sheet
layout to reproduce).

Image aspect ratio 3:2, as large as the tool allows.

When the image is generated, copy the selected file into the current directory as
{target} and print only its absolute path. Do not edit, crop or post-process it.

=== PROMPT ===
{prompt}

{rules}
"""


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("sheet", help="e.g. L1")
    parser.add_argument("--round", type=int, default=1)
    parser.add_argument("--brief", type=Path, default=BRIEF)
    parser.add_argument("--out", type=Path, default=OUT_DIR)
    args = parser.parse_args()

    text = args.brief.read_text()
    prompt = fenced_after(text, f"**{args.sheet} ")
    rules = fenced_after(text, RULES)
    images = [args.out / name for name in REFERENCES] + [args.out / f"layout_{args.sheet}.png"]
    missing = [str(image) for image in images if not image.exists()]
    if missing:
        print("missing attachment:", ", ".join(missing), file=sys.stderr)
        return 1

    target = f"{dt.date.today().isoformat()}_codex_{args.sheet}_r{args.round}.png"
    instruction = WRAPPER.format(target=target, prompt=prompt, rules=rules)
    command = ["codex", "exec", "--skip-git-repo-check", "-s", "workspace-write", "-C", str(args.out)]
    for image in images:
        command += ["-i", str(image)]
    command += ["--", instruction]
    result = subprocess.run(command, capture_output=True, text=True, timeout=CODEX_TIMEOUT_S)
    produced = args.out / target
    if not produced.exists():
        print(result.stdout[-ERROR_TAIL:], result.stderr[-ERROR_TAIL:], file=sys.stderr)
        return 2
    print(produced)
    return 0


if __name__ == "__main__":
    sys.exit(main())
