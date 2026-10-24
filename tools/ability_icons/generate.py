#!/usr/bin/env python3
"""Generate one ability icon sheet with Codex's built-in image tool.

Reads the master prompt and one sheet from prompts/ability_icons_v1.md,
attaches the approved anchor sheet, the style references, the sheet layout and
the dial mockup, and runs `codex exec` (ChatGPT login, no API key). The sheet
is saved untouched to ~/Downloads/Inspo/ability_icons/ as
<date>_codex_<sheet>_r<round>_g<canvas>_c<candidate>.png. It is raw material:
snap.py and wheel_mockup.py come next, and nothing enters game/ without the
user's review (Documentation/plan/ability-icons.md §7).

Usage:
    python3 tools/ability_icons/generate.py S1 [--candidate 1] [--round 1]
        [--canvas 48] [--no-anchor]
"""
from __future__ import annotations

import argparse
import datetime as dt
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
BRIEF = ROOT / "prompts" / "ability_icons_v1.md"
OUT_DIR = Path.home() / "Downloads" / "Inspo" / "ability_icons"
MASTER = "## Master prompt v2"
ANCHOR = "anchor_S0.png"
REFERENCES = ("ref_6.jpg", "ref_3.jpg", "ref_4.jpg", "ref_7.jpg", "ref_5.jpg", "ref_1.jpg")
MOCKUP = "wheel_mockup_standin_48.png"
CODEX_TIMEOUT_S = 1500
# Every Codex call runs on this model (user 2026-10-15: "nicht 6-sol sondern
# 6.1-sol"); the CLI's own default differs.
MODEL = "gpt-6.1-sol"
ERROR_TAIL = 3000

ANCHOR_LINE = ("the first (A) is the approved anchor sheet of this icon set and the style target: match its pixel size, "
               "its dark ground with one ring behind the symbol, its outlines, its tone count and how large its "
               "symbols sit; never repeat one of its symbols; ")
ANCHOR_NOTE = "the 1st is A (the approved anchor sheet, the style target), then "

WRAPPER = """Use your built-in image_gen tool (the imagegen skill's default built-in mode;
no API key, no CLI fallback) to generate exactly ONE image, then stop.

Attached images, in order: {anchor_note}six style references, then L (the
sheet layout to reproduce), then W (the dial with stand-in pictures).

Image aspect ratio {cols}:{rows}, as large as the tool allows.

When the image is generated, copy the selected file into the current directory as
{target} and print only its absolute path. Do not edit, crop or post-process it.

=== PROMPT ===
{prompt}
"""


def fenced_after(text: str, marker: str) -> str:
    start = text.index(marker)
    match = re.search(r"```\n(.*?)\n```", text[start:], re.S)
    if match is None:
        raise ValueError(f"no fenced block after {marker!r}")
    return match.group(1)


def sheet_heading(text: str, sheet: str) -> tuple[int, int, str]:
    """Columns, rows and key colour from a heading like `**S1 spells (3 x 3, key colour flat magenta #ff00ff)**`."""
    heading = re.search(rf"\*\*{sheet} [^\n]*?\((\d+) x (\d+), key colour ([^)]*)\)", text)
    if heading is None:
        raise ValueError(f"no grid and key colour in the {sheet} heading")
    return int(heading.group(1)), int(heading.group(2)), heading.group(3)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("sheet", help="e.g. S1")
    parser.add_argument("--candidate", type=int, default=1)
    parser.add_argument("--round", type=int, default=1)
    parser.add_argument("--canvas", type=int, default=48, help="art grid named in the prompt")
    parser.add_argument("--no-anchor", action="store_true", help="for a new anchor sheet: no style target attached")
    args = parser.parse_args()

    text = BRIEF.read_text()
    cols, rows, key = sheet_heading(text, args.sheet)
    master = fenced_after(text, MASTER)
    values = {"{cols}": cols, "{rows}": rows, "{key}": key, "{canvas}": args.canvas,
              "{anchor_line}": "" if args.no_anchor else ANCHOR_LINE}
    for name, value in values.items():
        master = master.replace(name, str(value))
    prompt = master + "\n" + fenced_after(text, f"**{args.sheet} ")

    images = [] if args.no_anchor else [OUT_DIR / ANCHOR]
    images += [OUT_DIR / name for name in REFERENCES]
    key_hex = re.search(r"#([0-9a-fA-F]{6})", key)
    images.append(ROOT / "template" / f"sheet_{cols}x{rows}_{key_hex.group(1).lower() if key_hex else 'ff00ff'}.png")
    images.append(OUT_DIR / MOCKUP)
    missing = [str(image) for image in images if not image.exists()]
    if missing:
        print("missing attachment:", ", ".join(missing), file=sys.stderr)
        return 1

    target = f"{dt.date.today().isoformat()}_codex_{args.sheet}_r{args.round}_g{args.canvas}_c{args.candidate}.png"
    instruction = WRAPPER.format(anchor_note="" if args.no_anchor else ANCHOR_NOTE, cols=cols, rows=rows,
                                 target=target, prompt=prompt)
    command = ["codex", "exec", "-m", MODEL, "--skip-git-repo-check", "-s", "workspace-write", "-C", str(OUT_DIR)]
    for image in images:
        command += ["-i", str(image)]
    command += ["--", instruction]
    result = subprocess.run(command, capture_output=True, text=True, timeout=CODEX_TIMEOUT_S)
    produced = OUT_DIR / target
    if not produced.exists():
        # Codex may leave the file under its generated_images folder.
        print(result.stdout[-ERROR_TAIL:], result.stderr[-ERROR_TAIL:], file=sys.stderr)
        return 2
    print(produced)
    return 0


if __name__ == "__main__":
    sys.exit(main())
