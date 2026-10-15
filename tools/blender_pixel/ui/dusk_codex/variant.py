"""Build variant of the codex (codex.json "variants").

Picked with `build.py --variant <name>`, which sets DUSK_CODEX_VARIANT for
every stage. Without a variant the Dämmerkodex itself is built. A variant
only switches parts off and writes its own master and frames below its
"out" folder, so the tracked master and textures stay untouched.
"""
from __future__ import annotations

import json
import os
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[3]
SPEC = json.loads((HERE / "codex.json").read_text())
ENV = "DUSK_CODEX_VARIANT"
NAME = os.environ.get(ENV, "")
VARIANTS = {name: entry for name, entry in SPEC.get("variants", {}).items() if isinstance(entry, dict)}
if NAME and NAME not in VARIANTS:
    raise SystemExit(f"unknown codex variant {NAME!r}: codex.json has {sorted(VARIANTS)}")
ENTRY = VARIANTS.get(NAME, {})

TABS: bool = ENTRY.get("tabs", True)
RIBBON: bool = ENTRY.get("ribbon", True)
BEAD: bool = ENTRY.get("bead", True)
OUT = REPO / ENTRY.get("out", "build/codex")
BLEND = OUT / "master.blend" if NAME else REPO / SPEC["blend"]
CLIPS: list[str] = ENTRY.get("clips", list(SPEC["clips"]))
# Mesh parts a variant leaves out: they stay in the mesh (the poses and the
# uv slots keep their layout) and collapse inside the page block.
HIDDEN_PARTS = ((() if TABS else ("tabs_r", "tabs_l")) + (() if RIBBON else ("ribbon",))
                + (() if RIBBON and BEAD else ("bead",)))
