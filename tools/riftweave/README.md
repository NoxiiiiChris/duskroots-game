# Riftweave screen: export tools

The tools that turn reviewed pictures into what the game's Riftweave screen
draws (`Documentation/plan/progression.md` §6.2). The look mockups and the
Codex prompts stay in `tools/ui_concepts/riftweave/`. Nothing here writes into
`game/` yet: the versioned export follows once the parts are approved.

## The root layer and its vein mask

```
python3 tools/ui_concepts/riftweave/root_guide.py . <unused> <guide.png>
python3 tools/ui_concepts/riftweave/codex_image.py codex_tree_roots_R2_r1 3:2 \
    tools/ui_concepts/riftweave/prompts/roots_R2.md <guide.png> <parts sheet T1>
python3 tools/riftweave/root_mask.py <root drawing> <guide.json> <out dir>
python3 tools/riftweave/root_preview.py <out dir> <review dir> [node to grow]
```

The approved drawing is `2026-10-13_codex_tree_roots_R2_r1.png` in the user's
inspiration folder (`~/Downloads/Inspo/skill_tree/`, user 2026-10-13: "R2
passt so"; the vein a texel wide with a texel of glowing wood beside it:
"passt so").

`root_mask.py` reads everything from the drawing (Codex moves the guide's
places): the sockets, and every root's vein, which it traces anew as a path
one texel wide and paints in place of the drawn channel. It fails when a root
of the guide is not drawn unbroken, or when the veins of roots from different
sockets share a texel.

The mask is made for ONE canvas shader over the whole layer:

| Channel | Meaning |
|---|---|
| R | segment id, 1 and up (0: no vein) |
| G | progress along the segment, 0 at its start |
| B | 255 the vein, 128 the wood beside it that glows with the vein, 64 a side rootlet's part that sways (R and G zero there) |
| A | 255 on all three |

A segment is a piece of vein with one set of roots running over it: a root's
own piece, or a piece several roots share (the trunk at the core, the stem
above a fork). The game keeps one fill of 0..1 per segment; a texel is lit
when its progress is not beyond its segment's fill. `roots.json` lists per
root its segments in growing order with their lengths, so a root grows at one
speed, and a shared segment takes the largest fill any of its roots gives it.
`root_preview.py` fills by the same rule on the CPU for review pictures.

## The bed

```
python3 tools/riftweave/bed_guide.py <roots.json> <bed guide.png>
python3 tools/ui_concepts/riftweave/codex_image.py codex_tree_bed_D2_r1 3:2 \
    tools/ui_concepts/riftweave/prompts/bed_D2.md <bed guide.png> <the earlier bed>
python3 tools/riftweave/bed_fit.py <bed drawing> <bed guide.json> <out dir>
uv run tools/ui_concepts/riftweave/bed_sample.py . <out> <parts T1 dir> <world capture> <roots dir> <bed dir>
```

The soil layers are the rings, so a line between two layers runs midway
between two rows of sockets (`bed_guide.py` reads the rows from the root
layer). Codex keeps the layers and moves their lines; `bed_fit.py` reads the
drawn lines, stretches every layer to its height and reduces the picture to
the grid with a palette per layer. The approved drawing is
`2026-10-13_codex_tree_bed_D2_r1.png` (user 2026-10-13: "passt so").

Decided on the animation sample (`bed_sample.py`, user 2026-10-13), all
stepped at the world's 100 ms beat: a pulse runs along grown veins, single
stones breathe between two tones, crystals twinkle in the deep, spores drift,
a beetle walks, the eight sealed sockets glimmer, and only the side rootlets
sway by a texel (the main roots stand still). Light is drawn: stepped discs
laid additively round the core, the taken nodes and a glimmering seal; no
2D lights. The amount shown fits. The deep with the sealed sockets has a stop
of its own when scrolling (ring III and the seals in view, the world gone),
before the tree shrinks to its strip.

What each costs in the game: pulse, glow and the rootlets' sway live in the
one vein shader (the mask marks the texels that sway); stones, crystals, spores, beetle, seals and light discs are small
sprites from one texture switched by script, with no shader of their own.
The sample's beetle, spores, twinkles and glimmer are stand-ins drawn by
code: the real ones come with the parts export.

## The detail panel's frames

```
python3 tools/riftweave/parts_cut.py P3 <sheet P3> <parts dir>
```

The cut of sheet P3 (`2026-10-12_codex_tree_detail_parts_P3_r1.png`) lost the
blue frames' gold studs and drew every corner differently. The tool evens the
four frames (user 2026-10-14, "Nieten/Rahmen passen"): one stud (`STUD`, lit
from the top left, not mirrored) on all four corners of every frame, the
card's crest on its top edge cut out as `card_crest` so a nine-slice never
repeats it, and per frame a compact nine-slice source `<frame>_nine.png`
(its corners, edges evened to their most common texel per row or column, a
piece of face from the middle; the tablet keeps its patterned edges whole).
`frames.json` gives each frame's corner and the crest's place on the card
(offset from the card's middle and above its top edge, in texels).

## The export (package 3b)

```
uv run tools/riftweave/export.py stage <dir>   # everything for review, nothing in game/
uv run tools/riftweave/export.py write         # game/assets/runtime/ui/riftweave/v1 + dated backup zip
uv run tools/riftweave/export.py check         # rebuild and compare with v1
uv run tools/riftweave/test_bed_life.py        # regression test of the crystal search
```

`export.py` rebuilds every piece from the approved pictures in the
inspiration folder (its `SOURCES`) with the tools above, so a rebuild gives
the same bytes; its docstring lists the six textures and their JSON. Written
as v1 on 2026-10-15 (user: "Ja, schreiben"); a changed piece is the next
version. The breathing stones and crystals are found in the bed by
`bed_life.py`, the panel's veins drawn by `panel_veins.py`; the mockups
import both, so mockups and export agree. The deep's crystals were never
found before 2026-10-15 (the deep is snapped to a few tones and its brightest
is the percentile itself), so the approved sample had none; with the fix the
user chose to keep them ("Mit Kristallen").

Everything but the text is pixel art (user 2026-10-15): the textures are flat
tones with hard alpha; only the three light discs carry their three stepped
light shares as alpha. The game draws them with nearest filtering, no
mipmaps, lossless import, integer scales and positions on the two-pixel
texel grid; the stage gems in the spell level plaques are drawn at 2x like
everywhere, and the panel's turn uses whole-texel widths.

## The tree's data for the game

```
python3 tools/riftweave/tree_data.py write   # game/data/riftweave/riftweave.json + index.json
python3 tools/riftweave/tree_data.py check   # fails when the copy differs from the source
python3 tools/riftweave/test_tree_data.py    # the art check refuses a missing socket or a stray root
```

The JSON under `tools/blender_pixel/ui/energy_tree/` stays the one source
(user 2026-10-15); the prototype reads it as before. `tree_data.py` runs its
loader (`tree_model.export`) and checks the art version's `roots.json`
against the tree: every node has a socket (the sixth seam one per screen
edge), every parent link is a drawn root and the other way round. After a
change to the tree's source, run `write` again; a new node also needs a
redrawn root layer (accepted on 2026-10-12).
