# Ability icons, generation briefing (Codex, built-in image tool)

Briefing for the sheets Codex generates. Decisions, format and the path from a
generated sheet to a shipped icon: `Documentation/plan/ability-icons.md`. A
generated sheet is raw material: `snap.py` brings it onto the pixel grid with
few colours, then it is repaired by hand and reviewed by the user before
anything enters `game/`.

## Rounds

- **Round 1 (2026-10-10, master prompt v1, sheets S0 c1 and c2): rejected.**
  The user could not tell what the motifs were, and the sheets were not real
  pixel art (soft glow, fine uneven pixels, small sparks, two landscapes).
  Lesson: an icon is a **symbol**, named by its silhouette, drawn as
  low-resolution pixel art.
- **Round 2 (2026-10-11, master prompt v2): approved.** Every subject is a
  universal symbol taken from the vocabulary of the user's references (fist,
  sword, hammer, shield, eye, snowflake ...); hard rules for the pixel grid
  and the colour count. The user chose sheet `2026-10-11_codex_S0_r2_g24_c1`
  as the **anchor sheet** (all nine symbols fit) and the **48 grid**; snapped
  to 48 it is `~/Downloads/Inspo/ability_icons/anchor_S0.png`. Asked for a 24
  grid, the image tool still drew finer; `snap.py` to 24 turned it to mud.

- **Spell sheets (2026-10-11): approved.** `2026-10-11_codex_S1_r1_g48_c1`
  and `2026-10-11_codex_S2_r1_g48_c1`, one candidate each with the anchor
  attached, all symbols fit. Imprint is the stamp (picture 6 of S2); the cube
  with its outlined copy (picture 5) is dropped.

From the first batch after S0 the anchor goes first, and `{anchor_line}` reads:
"the first (A) is the approved anchor sheet of this icon set and the style
target: match its pixel size, its dark ground with one ring behind the symbol,
its outlines, its tone count and how large its symbols sit; never repeat one
of its symbols; ". For S0 it was empty.

## Attachments (every run, in this order)

| Image | File | Role |
|---|---|---|
| 1 | `~/Downloads/Inspo/ability_icons/ref_6.jpg` | Main target: bold symbols, five flat tones, one palette per group, the fist |
| 2 | `ref_3.jpg` | Main target: one symbol on a dark ground with a dithered burst |
| 3 | `ref_4.jpg` | Main target: symbols that read at 16 px, one colour family per row |
| 4 | `ref_7.jpg` | Main target: the plainest symbol shapes |
| 5 | `ref_5.jpg` | Contrast and light |
| 6 | `ref_1.jpg` | A glowing motif on a dark ground, tiles as tree nodes |
| L | `tools/ability_icons/template/sheet_<cols>x<rows>_ff00ff.png` (`sheet_template.py`) | The sheet layout to reproduce |
| W | `~/Downloads/Inspo/ability_icons/wheel_mockup_standin_48.png` (`wheel_mockup.py`) | How a picture is cut to a disc on the dial. Its pictures are stand-ins from reference 3 |
| A | the approved anchor sheet, from the first batch after S0 | The style target; it then goes first |

`ref_2.jpg` (frameless orbs) is not attached: the icons have a painted ground.
Never attach the game's existing symbols (combat symbols, element symbols,
wheel icons, the old item atlas) or a rejected sheet: the user rejected them.
The symbols found in the references for every subject are on the review board
`~/Downloads/Inspo/ability_icons/symbol_board_v1.png`.

## Run

One sheet per run: `python3 tools/ability_icons/generate.py <sheet>` runs
`codex exec` with the image tool and the attachments above. The wrapper asks
for exactly one image, saved untouched as
`~/Downloads/Inspo/ability_icons/<date>_codex_<sheet>_r<round>_g<canvas>_c<candidate>.png`.
A later round changes one thing only. `{canvas}` is the art grid named in the
prompt (48). The concept runner `tools/icon_concepts/generate.py` follows the
same pattern but is untracked in the main checkout; when it is committed, the
two become one.

## Master prompt v2

```
You are drawing one sheet of original pixel-art ability icons for Duskroots,
a dark, cozy exploration and building game. They are HUD symbols: a player
must name each one at a glance, at thumbnail size.

Attached images: {anchor_line}the next six are style references, then L, the
sheet layout, and W, the HUD dial. From the references take the
craft: real low-resolution pixel art, bold universal symbols (a fist, a
sword, a shield, an eye, a snowflake), flat colour clusters, about five tones
per icon, a dark ground. Use the same universal symbol language, but draw
every symbol anew; never trace or copy a reference icon. The pictures inside
W are stand-ins; W only shows that each picture is later cut to a round disc,
so its corners are lost.

Layout, binding:
- Reproduce layout L exactly: {cols} x {rows} equal square pictures,
  separated and surrounded by wide gutters of one perfectly flat colour,
  {key}, identical in every gutter pixel and used nowhere inside a picture.
- Every picture is a full square painted to its four edges. No frame, border,
  bevel, rounded corner, medallion ring, drop shadow, caption, number, letter
  or rune.

Pixel art, binding:
- Each picture is drawn on a {canvas} x {canvas} pixel grid and shown
  enlarged: every art pixel is one large, perfectly square, flat-coloured
  block, the same size in every picture and aligned to one grid. Count the
  grid: {canvas} blocks across, {canvas} blocks down.
- At most 8 flat colours per picture. No anti-aliasing, blur, gradient, soft
  glow, semi-transparent pixel, noise, sub-pixel detail, tiny sparks or dust.
  Light is a brighter flat colour, never a glow.
- Checker dither only in the ground behind the symbol, and sparingly.

Each picture, binding:
- One symbol, big and simple: it fills the central circle, about 80 percent
  of the picture's width, upright and centred, built from a few large shapes.
  Its silhouette alone must name it. If a child could not name the symbol in
  one second, it is wrong.
- Ground: the darkest tone of the picture's hue, flat, with at most one ring
  or burst of the second-darkest tone behind the symbol. No scenery, no
  landscape, no horizon, no background objects.
- The symbol has a dark outline and inside it three to four tones from a mid
  tone to a pale highlight, lit from the upper left; the highlight is a few
  flat blocks.
- Colour: one hue family per picture, named with its subject. A pale warm
  cream may serve as the highest highlight; neutral grey only for steel and
  stone.
- Every icon is individually designed. None is a mirrored, turned,
  recoloured or repeated version of another.

Colour families:
- teal: the rift's own light, deep blue-green shadows to a pale mint highlight.
- flame: deep wine red through orange to pale yellow.
- frost: deep indigo through ice blue to near white.
- earth: dark umber through ochre to pale sand, shadows towards violet.
- nature: deep blue-green through leaf green to pale yellow-green.
- water: deep navy through clear blue to pale cyan.

Subjects, left to right, top to bottom:
```

## Sheets

The symbols are proposals from the references' vocabulary; the user judges
them on the sheet. Icons marked teal are recoloured to the player's element in
the game.

**S0 anchor (3 x 3, key colour flat magenta #ff00ff)**

```
1. Strike [teal]: a clenched fist seen from the side, punching to the right,
   with one thick open impact ring behind the knuckles.
2. Blade [teal]: a short straight sword, its blade pointing to the upper
   right, with one curved slash trail behind it.
3. Force [teal]: a heavy war hammer striking down, a jagged impact star under
   its head.
4. Thread [teal]: a whip: a short handle at the lower left and a cord drawn
   as one bold S-curve that ends in a small loop.
5. Shard [teal]: three pointed crystal shards of different sizes flying to
   the upper right, short straight speed lines behind them.
6. Ember breath [flame]: one large flame with three tongues, leaning to the
   right as if blown.
7. Rift shield [teal]: a shield seen from the front, a bright diamond in its
   centre.
8. Rift bridge [teal]: an arched bridge seen from the side: one thick bright
   arc resting on two short stone posts, nothing else.
9. Light seed [teal]: a round seed with a two-leaf sprout and a bright
   four-point star above it.
```

**S1 spells (3 x 3, key colour flat magenta #ff00ff)**

```
1. Break wave [teal]: a round patch of ground split by thick cracks that
   radiate from its centre, one ring around it.
2. Rift discharge [teal]: one thick lightning bolt, a zigzag from the upper
   left to the lower right.
3. Earth thrust [earth]: three pointed rock spikes bursting up from a ground
   line, the middle one the tallest.
4. Frost breath [frost]: one six-armed snowflake.
5. Glide [teal]: one large feather, drifting diagonally.
6. Matter pull [teal]: a spiral vortex with three arms and a bright centre,
   two small cubes riding on its arms.
7. Rift sight [teal]: one open eye with a bright iris, short rays as lashes.
8. Reshape [teal]: a cube with two curved arrows circling it, one above
   pointing right, one below pointing left.
9. Root grip [nature]: thick roots rising from below and closing around a
   small round stone like fingers.
```

**S2 spells (3 x 2, key colour flat magenta #ff00ff)**

```
1. Scoop [water]: a single curling wave with one drop above its crest.
2. Lure [teal]: a curved horn with three sound arcs leaving its mouth.
3. Soul call [teal]: a small ghost light: a teardrop wisp with two eyes and a
   curled tail.
4. Home call [teal]: a small house with a pointed roof inside a spiral ring.
5. Imprint [teal]: two identical cubes side by side, the left one solid, the
   right one drawn as a bright outline only.
6. Imprint, a second take [teal]: a stamp with a handle pressing down on a
   square block that shows the same pattern as the stamp's face.
```

The Rissgeflecht nodes follow with the tree (A6) as sheets T1 to T4.

## A sheet is generated again, not repaired, when

- the pictures are not equal squares on the template's grid, or the pixel
  size differs between pictures;
- a gutter is shaded, tinted or touched by a picture's glow;
- edges are soft, or a picture has a frame, a ring, letters or runes;
- two motifs repeat, mirror or only recolour each other;
- a symbol cannot be named at the wheel's size, or needs its corners.
