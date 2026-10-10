# Ability icons, generation briefing v1 (Codex, built-in image tool)

Briefing for the sheets Codex generates. Decisions, format and the path from a
generated sheet to a shipped icon: `Documentation/plan/ability-icons.md`. A
generated sheet is raw material: it is brought onto the pixel grid, reduced to
the tone slots, repaired and reviewed by the user before anything enters
`game/`.

## Attachments (every run, in this order)

| Image | File | Role |
|---|---|---|
| 1 to 6 | `~/Downloads/Inspo/ability_icons/ref_1.jpg` to `ref_6.jpg` | The user's style references. Rendering only, never subjects |
| L | `tools/ability_icons/template/sheet_<cols>x<rows>_ff00ff.png` (`sheet_template.py`) | The sheet layout to reproduce |
| W | `~/Downloads/Inspo/ability_icons/wheel_mockup_standin_48.png` (`wheel_mockup.py`) | How a picture is cut to a disc on the dial. Its pictures are stand-ins from reference 3 |
| A | the approved anchor sheet, from the first batch after S0 | The style target; it then goes first |

Never attach the game's existing symbols (combat symbols, element symbols,
wheel icons, the old item atlas): the user rejected them.

What the references are for: 1 a painted glowing motif on a dark ground,
3 and 5 the level of the pictures (halo, bold motif, contrast), 4 one colour
family per group and readability when small, 6 a limited ramp and the same
picture recoloured, 2 a round core with a highlight for projectiles.

## Run

One sheet per run, with `codex exec` and the image tool, as
`tools/icon_concepts/generate.py` does it (that runner is extended by a
catalogue and an attachment list, not copied). The wrapper asks for exactly
one image, saved untouched as
`~/Downloads/Inspo/ability_icons/<date>_codex_<sheet>_c<candidate>.png`. Two
candidates per sheet; a later round changes one thing only.

## Master prompt v1

```
You are painting one sheet of original pixel-art ability icons for Duskroots,
a dark, cozy exploration and building game (dusk mood, teal rift light, mossy
greens, warm lamp light, cool blue shadows). The icons sit on a round HUD
dial: each picture is later shown through a round mask.

Attached images: 1 to 6 are style references, L is the sheet layout, W shows
the dial. Take from 1 to 6 only their rendering: bold silhouettes on dark
grounds, disciplined hue-shifted colour ramps, crisp pixel clusters, dithered
halos, restrained light. Never copy a subject, a layout, a frame or an exact
shape from them. The pictures inside W are stand-ins, neither a style nor a
subject target; W only shows that the corners of a picture are lost.

Layout, binding:
- Reproduce layout L exactly: {cols} x {rows} equal square pictures,
  separated and surrounded by wide gutters of one perfectly flat colour,
  {key}, identical in every gutter pixel and used nowhere inside a picture.
- Every picture is a full square painted to its four edges. No frame, border,
  bevel, rounded corner, medallion ring, drop shadow, caption, number, letter
  or rune.

Each picture, binding:
- Pixel art as if drawn on a 48 x 48 pixel canvas and shown enlarged with
  hard square pixels, the same pixel size in every picture. No anti-aliasing,
  blur, smooth gradient, soft glow, noise or photographic texture.
- Ground: two dark tones of the picture's own hue, darker towards the
  corners, with a sparse halo of pixel dither behind the motif.
- Motif: one bold subject, upright and centred, inside the central circle of
  40 pixels. The strokes that carry its meaning stay inside 36 pixels and are
  at least 2 pixels thick. Rays, trails and sparks may reach the edge but
  stay secondary: cutting their tips must not change what the icon says.
- Light from the upper left: one crisp highlight cluster. A deep coloured
  outline, never pure black.
- Colour: one hue-shifted ramp of five steps for the energy (highlights
  drift warm and bright, shadows drift cool), at most three neutral steps
  (steel, stone, bone, bark) for solid matter, and nothing else. The hue of
  each picture is given with its subject.
- Every icon is an individually designed motif. None is a mirrored, turned,
  recoloured or repeated version of another; neighbours differ in
  silhouette, inner structure and direction of motion.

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

The subject lines are proposals for the prompt; the user judges the motifs on
the sheet. Icons marked teal are recoloured to the player's element in the
game.

**S0 anchor (3 x 3, key colour flat magenta #ff00ff)**

```
1. Rift slash [teal]: one diagonal cut of rift light tearing the air, the
   tear widest in its middle, thin splinters of light leaving it.
2. Blade [teal]: rift energy focused into a narrow thrusting blade, seen at a
   steep angle, a clean edge of light along one side.
3. Force [teal]: a broad heavy impact, a blunt head of energy striking down
   and the shock arcs it throws out to both sides.
4. Thread [teal]: a taut strand of rift light swung in one open curve that
   loops once, its tip snapping like a whip.
5. Shard [teal]: angular fragments of rift crystal flying apart from one
   point, each fragment a different size and angle.
6. Ember breath [flame]: a cone of embers fanning out from a small source,
   single sparks ahead of it.
7. Rift shield [teal]: a curved pane of rift light held up, a blow glancing
   off its face.
8. Rift bridge [teal]: a drawn band of light spanning a gap between two rock
   edges.
9. Light seed [teal]: a seed set in the ground with a small steady light
   above it.
```

**S1 spells (3 x 3, key colour flat magenta #ff00ff)**

```
1. Break wave [teal]: a ring of ground breaking outward into blocks.
2. Rift discharge [teal]: a held charge released as one forked bolt.
3. Earth thrust [earth]: a wedge of ground thrust up, clods flying.
4. Frost breath [frost]: a breath curling into ice crystals around a centre.
5. Glide [teal]: a leaf shape sinking slowly, held on a cushion of air.
6. Matter pull [teal]: small cubes of matter spiralling inward to a point.
7. Rift sight [teal]: an eye opening inside one pulse ring.
8. Reshape [teal]: a lasso loop carrying a block of ground along its line.
9. Root grip [nature]: roots growing along a line and closing like a grip.
```

**S2 spells (3 x 2, key colour flat magenta #ff00ff)**

```
1. Scoop [water]: a ribbon of water lifted along one drawn stroke.
2. Lure [teal]: sound rings rising from a small horn shape.
3. Soul call [teal]: a wisp leaving an open hand and pointing ahead.
4. Home call [teal]: a rift core inside a closed ring, a path leading in.
5. Imprint [teal]: a stamped pattern of blocks, one copy lifting off it.
6. A second take on the icon named after the S0 review.
```

The Rissgeflecht nodes follow with the tree (A6) as sheets T1 to T4.

## A sheet is generated again, not repaired, when

- the pictures are not equal squares on the template's grid, or the pixel
  size differs between pictures;
- a gutter is shaded, tinted or touched by a picture's glow;
- edges are soft, or a picture has a frame, a ring, letters or runes;
- two motifs repeat, mirror or only recolour each other;
- a motif needs its corners to be understood.
