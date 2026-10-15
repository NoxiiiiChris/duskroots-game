"""Have Codex generate one picture into ~/Downloads/Inspo/skill_tree/ (raw review material).

Usage: codex_image.py <target name without date> <ratio> <prompt file> [attachment ...]
"""
import datetime as dt
import subprocess
import sys
from pathlib import Path

OUT_DIR = Path.home() / "Downloads/Inspo/skill_tree"
TIMEOUT_S = 1500

WRAPPER = """Use your built-in image_gen tool (the imagegen skill's default built-in mode;
no API key, no CLI fallback) to generate exactly ONE image, then stop.

Image aspect ratio {ratio}, as large as the tool allows.

When the image is generated, copy the selected file into the current directory as
{target} and print only its absolute path. Do not edit, crop or post-process it.

=== PROMPT ===
{prompt}
"""


def main() -> int:
    name, ratio, prompt_path = sys.argv[1:4]
    target = f"{dt.date.today().isoformat()}_{name}.png"
    if (OUT_DIR / target).exists():
        print("exists:", target)
        return 1
    command = ["codex", "exec", "--skip-git-repo-check", "-s", "workspace-write", "-C", str(OUT_DIR)]
    for image in sys.argv[4:]:
        command += ["-i", image]
    command += ["--", WRAPPER.format(ratio=ratio, target=target, prompt=Path(prompt_path).read_text())]
    result = subprocess.run(command, stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=TIMEOUT_S)
    if (OUT_DIR / target).exists():
        print(OUT_DIR / target)
        return 0
    print((result.stdout or "")[-800:], (result.stderr or "")[-800:])
    return 2


if __name__ == "__main__":
    sys.exit(main())
