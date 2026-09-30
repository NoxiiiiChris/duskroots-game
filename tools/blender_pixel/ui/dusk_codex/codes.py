"""Encodings and the palette shared by the pixel post and the page tools (no heavy imports).

UV map B = slot | (tone index + 1) << SLOT_BITS; ramps run line, deep,
shadow, base, light with the authored colour at BASE_TONE.
"""
BASE_TONE = 3
TONE_INDEX = {-2: 0, -1: 1, 0: 2, 1: 3}   # tone step -> index in the uv map's B high nibble
SLOT_BITS = 4


def palette(spec: dict) -> dict:
    """codex.json "palette" plus one diffuse tab colour per chapter (tab_<index>), so a new
    chapter needs no palette entry."""
    entries = {name: entry for name, entry in spec["palette"].items() if name != "notes"}
    for i, chapter in enumerate(spec["chapters"]):
        entries[f"tab_{i}"] = {"rgb": chapter["rgb"], "kind": "diffuse"}
    return entries
