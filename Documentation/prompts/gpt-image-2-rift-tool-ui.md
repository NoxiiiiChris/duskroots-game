# GPT Image 2 — Rift-tool UI sheets (A3, 2026-09-26)

Purpose: replace the code-drawn placeholder glyphs of the rift-tool UI
(mode strip, template radial, material list, fusion panel) with pixel art
in the existing HUD style (`game/art/2d/ui/hq_v3/`). Three sheets, one
prompt each (user decision: several sheets).

How to use:

1. Attach both reference images to every prompt:
   `artifacts/a3-ui-prompts/style_reference_hq_v3.png` (the existing HUD
   icons, enlarged 8×) and `artifacts/a3-ui-prompts/current_ui_ingame.png`
   (the current placeholder UI in the game).
2. Request a **transparent background** (API: `background: "transparent"`,
   PNG output) and the canvas size named in the prompt.
3. Paste the shared style block first, then the prompt for the sheet.
4. Generated art is **review material**. It is cut, downsampled
   nearest-neighbour to native pixels and checked in the asset review before
   anything replaces runtime art (project rule).

Every sheet uses a strict grid: each cell is 256 × 256 px and holds one
16 × 16 **art-pixel** icon, so one art pixel = a 16 × 16 px block. A
nearest-neighbour downscale by 16 then gives exact native icons.

---

## Shared style block (paste before every sheet prompt)

```
STYLE (match the two attached reference images exactly):
Crisp retro pixel art for a cozy-mystic isometric game HUD called Duskroots.
Every icon is built on a hard 16x16 art-pixel grid; one art pixel is drawn as
a perfectly square, flat-colour block of exactly 16x16 image pixels. No
anti-aliasing, no gradients inside a pixel, no blur, no soft glow, no
dithering noise, no sub-pixel detail, no drop shadows outside the icon.
Outline: a 1-art-pixel pure black (#000000) outline around every silhouette.
Fittings: warm bronze/copper metal (#c88a4a mid, #e1c682 highlight, #6b4122
shadow) like the reference frames. Accent gem: a small sapphire (#2f7fff
mid, #9fe0ff highlight) where noted. Fills: rich, saturated, 3-4 tones per
material, light always from the top-left, one bright highlight pixel.
Dark UI tone for backgrounds of frames only: deep navy #0f1320 / #1a2030.
Readable at 16x16 native size: bold simple silhouettes, no text, no letters,
no numbers unless the prompt says so. Transparent background everywhere
outside the icons. Keep a clear empty margin: each icon stays inside the
central 14x14 art pixels of its 16x16 cell.
GRID: the canvas is divided into equal 256x256 px cells, left-to-right,
top-to-bottom, exactly in the order listed. Cells marked EMPTY stay fully
transparent. Do not draw grid lines, labels or captions.
```

---

## Sheet 1 — Tool modes, shapes, tool actions (1536 × 1024 px, 6 × 4 cells)

```
SHEET 1 of 3: rift-tool modes and building shapes. Canvas 1536x1024 px,
6 columns x 4 rows of 256x256 cells.

Row 1 (tool modes, ACTIVE state, bronze fittings with a glowing teal
rift-energy core #5ad8c8/#e6fff7):
1. SHAPE (build): two stacked earth blocks rising, a small teal spark above.
2. DISSOLVE (dig/break down): a block breaking into 5-6 square fragments
   that drift upward and fade in teal.
3. FIGHT: a crescent energy slash arc (teal, bright rim) crossing a short
   bronze hilt.
4. ELEMENT: a faceted triangle crystal with five tiny coloured facets
   (green, brown, blue, orange, ice-blue) around a white core.
5. BIND (catch): two concentric energy loops (lasso rings) with a small
   knot, teal.
6. UNDISCOVERED SHAPE: a bronze rune tablet with a glowing question mark
   made of teal pixels (the only glyph allowed on this sheet).

Row 2: the same five modes in LOCKED state (same silhouettes, desaturated
to grey-blue #4a5060/#6e7480, no glow) each with a tiny bronze padlock in
the lower-right corner; cell 6 = a lone bronze padlock with a sapphire
keyhole.

Row 3 (building shapes / templates, bronze rim, stone-grey #8a8e96 blocks):
1. FREE: a hand-drawn closed lasso loop (dotted teal line) around a flat
   patch of ground.
2. STAIRS: three rising square steps seen isometrically.
3. RAMP: a smooth wedge slope rising left to right.
4. LEVEL: a flat plate with a small spirit-level bubble (sapphire).
5. WALL: a long thin brick wall segment, isometric.
6. PILLAR: a single tall square column on a small base.

Row 4 (tool actions):
1. STYLE SOFT: one rounded, organic mound block.
2. STYLE HARD: one crisp, sharp-edged cube.
3. HEIGHT UP: a bronze up-arrow over a block edge.
4. HEIGHT DOWN: a bronze down-arrow into a pit edge.
5. FUSION: two small material cubes (sand-yellow and stone-grey) merging
   into one glowing cube, teal swirl between them.
6. RADIAL CENTRE: a small round bronze boss with a sapphire, meant as the
   centre cap of a ring menu.
```

## Sheet 2 — Materials and elements (1536 × 1024 px, 6 × 4 cells)

```
SHEET 2 of 3: materials and element ingredients. Canvas 1536x1024 px,
6 columns x 4 rows of 256x256 cells. Every MATERIAL is one isometric cube
(top face lighter, left face mid, right face darker) showing the material's
texture in 3-4 tones, black outline. Every ELEMENT is a faceted gem-drop
shape with a bronze cap, glowing in its colour.

Row 1 (base materials):
1. EARTH: brown soil cube (#7e583a mid) with a few pebble pixels and a thin
   grass fringe on the top edge.
2. STONE: grey cobble cube (#8a8e96) with dark mortar lines.
3. SAND: pale golden cube (#d2b87e) with small sand grain dots and a soft
   wind ripple.
4. SNOW: white-blue cube (#e6ecf6) with a bright sparkle pixel.
5. WOOD: plank cube (#8c5c34) with vertical plank seams and one knot.
6. WATER: a rounded water droplet, not a cube (#4f8fd0 mid, #a8d4f0 shine).

Row 2 (refined materials):
1. GLASS: pale cyan cube (#96dce6), slightly see-through look (lighter
   inner pixels), two white diagonal shine lines.
2. CLAY: terracotta cube (#be6a46) with smooth surface and fingerprint dots.
3. ICE: light-blue cube (#96c8f0) with white crack lines.
4. BRICK: red-brown cube (#a04234) with a clear running-bond brick pattern.
5. EMPTY
6. EMPTY

Row 3 (element ingredients, base palette v2):
1. NATURE: green gem-drop (#78c460) with a tiny leaf.
2. EARTH: amber-brown gem-drop (#b88a4a) with a small crystal shard.
3. WATER: deep blue gem-drop (#3a8ad8) with a wave curl.
4. FLAME: orange-red gem-drop (#f07a38) with a flame tongue tip.
5. FROST: ice-blue gem-drop (#7cc8f0) with a snowflake spark.
6. EMPTY

Row 4: EMPTY, EMPTY, EMPTY, EMPTY, EMPTY, EMPTY
```

## Sheet 3 — Frames and panels (1536 × 1024 px, free layout on a 16 px art grid)

```
SHEET 3 of 3: UI frames and panels for 9-slice use. Canvas 1536x1024 px.
Here ONE ART PIXEL = 8x8 image pixels (not 16). Draw each piece at the
exact art-pixel size given, place them left-to-right, top-to-bottom with at
least 8 art pixels of transparent space between pieces. No text anywhere.
Dark panel fill #0f1320 at 90% opacity look (draw it opaque #121726), 1-art-
pixel black outer outline, 1-art-pixel bronze inner border (#c88a4a with
#e1c682 top-left highlight and #6b4122 bottom-right shadow). Borders must be
uniform along each side so the piece can be 9-sliced (corners 4x4 art
pixels, straight edges repeatable).

Pieces:
A. MODE SLOT, normal: 22x22 art pixels, dark fill, bronze border.
B. MODE SLOT, selected: 22x22, brighter gold border (#e1c682), a small
   sapphire cabochon centred on the top edge.
C. MODE SLOT, locked: 22x22, grey-blue border (#4a5060), no gem.
D. PANEL (fusion panel / material list background): 48x48 art pixels,
   ornate bronze corners (4x4) with a tiny sapphire in the top-left corner.
E. INGREDIENT SLOT: 18x18, recessed look (inner 1-pixel dark bevel).
F. RESULT BUTTON normal: 44x18, bronze border, dark fill.
G. RESULT BUTTON pressed/active: 44x18, gold border, fill lit teal
   (#1e4a4a) from inside.
H. LIST ROW HIGHLIGHT: 54x10, soft gold bar (#e1c682 at low intensity drawn
   as #3a3424) with 1-pixel gold end caps.
I. RADIAL INNER RING: a full circle ring 96x96 art pixels, ring thickness 6,
   dark fill, bronze edges, six faint bronze notch marks at 60° steps
   (first at 12 o'clock).
J. RADIAL OUTER RING: circle ring 176x176, thickness 10, dark fill, bronze
   edges, no notches.
K. RADIAL SELECTION WEDGE: a 60° ring segment matching ring I, gold edges,
   lit teal fill.
L. SEPARATOR: 48x2 bronze line with 1-pixel darker underline.
```

---

Integration notes (for the implementer, not for the image model):
- Downscale sheets 1–2 by 16, sheet 3 by 8, nearest neighbour; verify each
  icon sits on the 16 px grid (no half pixels) before use.
- Replace `RiftToolHud._icon`, `RiftToolHud.material_icon` and the
  `FusionPanel` drawing with the sliced textures; keep the element icons
  keyed by `Entity.BASE_ELEMENTS`.
- Asset review and hashes before integration (AGENTS.md).
