"""Fast live pixel preview: post-process raw static renders into a labelled turnaround.

    python3 tools/blender_pixel/preview_static.py <raw_dir> <out.png> [character]

raw_dir is the directory render_character(..., animation=None) wrote to.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))
import contact  # noqa: E402
import pixelpost  # noqa: E402

REPO = TOOLS.parents[1]


def main(raw_dir: Path, out: Path, character: str = "rifthollow") -> None:
    char = json.loads((TOOLS / "characters" / character / "character.json").read_text())
    prof = json.loads((TOOLS / "profiles" / f"{char['profile']}.json").read_text())
    tok = prof["direction_file_tokens"]
    order = prof["direction_order"]
    raws = [raw_dir / "static" / tok[d] / f"{character}_static_{tok[d]}_000.png" for d in order]
    _, final, palette = pixelpost.process_frames(raws, prof, char.get("palette"),
                                                 {**char["style"], "bands": char["bands"]})
    ref = Image.open(REPO / char["canonical_reference"]).convert("RGBA")
    contact.turnaround(dict(zip(order, final)), order, out, reference=ref, anchor=tuple(prof["frame_anchor"]))
    s = final[order.index("S")]
    print(json.dumps({"out": str(out), "palette": len(palette), "south_bbox": s.getbbox(),
                      "reference_bbox": ref.getbbox()}))


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]), *(sys.argv[3:4]))
