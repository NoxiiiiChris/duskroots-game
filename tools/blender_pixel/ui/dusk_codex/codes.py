"""Encodings shared by the pixel post and the page tools (no heavy imports).

UV map B = slot | (tone index + 1) << SLOT_BITS; ramps run line, deep,
shadow, base, light with the authored colour at BASE_TONE.
"""
BASE_TONE = 3
TONE_INDEX = {-2: 0, -1: 1, 0: 2, 1: 3}   # tone step -> index in the uv map's B high nibble
SLOT_BITS = 4
