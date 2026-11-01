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

### The Rissgeflecht's nodes (user 2026-10-12)

Of the tree's 36 nodes and 6 seams, 14 are carried by discs that exist (the
six keystone spells, the four focus forms, four seam spells). The other 28 get
a symbol of their own on sheets N1 to N4; the user sent the proposals to the
sheets as listed ("Vorschläge so zeichnen lassen", readability before fitting
the world) and judges every picture on its snapped disc. N4's spare cells hold
second takes of the symbols that were least certain. The feather stays
Glide's alone, so the Light cut is a chisel.

**N1 nodes: shape and dissolve (3 x 3, key colour flat magenta #ff00ff)**

```
1. Wide reach [teal]: one open hand reaching to the right, fingers spread,
   two short straight motion lines behind the wrist.
2. Great loop [teal]: a lasso: one large open rope loop lying wide, its rope
   end trailing to the lower left.
3. Bold shapes [teal]: a stone arch: two short pillars joined by a round arch
   of wedge stones, open in the middle.
4. Framework [teal]: a thick horizontal beam resting on one post at its left
   end and jutting far to the right, one diagonal strut under it.
5. Layer lore [teal]: three flat slabs stacked with small gaps between them,
   seen slightly from above, each slab a different tone.
6. Light cut [teal]: a chisel pointing to the lower right, one small bright
   spark at its tip.
7. Rich harvest [teal]: a sickle with a curved blade, one ear of grain lying
   across it.
8. Fine sieve [teal]: a round sieve seen at an angle with a visible mesh,
   four grains falling below it.
9. Depth sense [teal]: a plumb line: a cord hanging straight from the top
   with a pointed weight at its end.
```

**N2 nodes: dissolve, fight, body, bind (3 x 3, key colour flat magenta #ff00ff)**

```
1. Parting art [teal]: a wedge driven from above into a square block that
   splits into two halves.
2. Calm breath [teal]: a pair of lungs, simple and symmetrical, with a short
   windpipe.
3. Pull-up [teal]: one hand gripping the edge of a stone ledge from below.
4. Firm step [teal]: one sturdy boot seen from the side, standing on a short
   ground line.
5. Soft fall [teal]: a plump square cushion with one thick arrow pointing
   down onto it.
6. Toughness [teal]: a heart covered by a riveted armour plate.
7. Deep reserve [teal]: a round-bellied vial with a stopper, a lightning bolt
   inside it.
8. Firm loop [teal]: a rope tied into one tight knot, both ends sticking out.
9. Quick bind [teal]: a stopwatch seen from the front with one hand and a
   button on top.
```

**N3 nodes: bind, resonance, seam (3 x 3, key colour flat magenta #ff00ff)**

```
1. Calm hand [teal]: one closed eye: a curved lid line with lashes pointing
   down.
2. Strong bond [teal]: a heart with a paw print in its middle.
3. Field gift [teal]: a paw print with one bright four-point star above it.
4. Keen sense [teal]: three pulse rings around one bright dot, the rings open
   at the bottom.
5. Wide view [teal]: a spyglass of three tubes pointing to the upper right.
6. Eagerness [teal]: an open book seen from the front with one bright
   four-point star above its pages.
7. Fusion sense [teal]: two drops leaning towards each other and merging into
   one where they touch.
8. Long echo [teal]: an hourglass with sand in both halves.
9. Shard burst [teal]: a stone bursting apart, three pointed shards flying to
   the right.
```

**N4 nodes: seam and second takes (3 x 2, key colour flat magenta #ff00ff)**

```
1. In step [teal]: one boot print and one paw print side by side.
2. Light cut, a second take [teal]: a cube whose upper corner is sliced
   cleanly off by one thin curved cut line.
3. Quick bind, a second take [teal]: a rope loop with one small wing on its
   side.
4. Calm breath, a second take [teal]: a curling cloud of breath, three soft
   round swirls drifting to the right.
5. Strong bond, a second take [teal]: two thick chain links locked into each
   other.
6. Soft fall, a second take [teal]: a round puff of cloud with one thick
   arrow pointing down into it.
```

The user's verdict on the snapped discs of N1 to N4 (2026-10-12): approved
are N1.1 to N1.3, N1.5, N1.7 to N1.9, N2.1, N2.2 (the lungs are Calm breath),
N2.5 (the cushion is Soft fall), N2.6 to N2.8, N3.3 to N3.9, N4.1, N4.2 (the
cut cube is Light cut) and N4.5 (the chain links are Strong bond). Not taken:
N1.6, N3.2, N4.4, N4.6, and both takes of Quick bind (N2.9, N4.3). Drawn
again on N5: Framework (read as a gallows), Firm step (restless, ran out of
the disc), Calm hand (too pale), Pull-up (the ledge was lost to the disc) and
Quick bind as a rope loop with a lightning bolt.

**N5 nodes again (3 x 2, key colour flat magenta #ff00ff)**

```
1. Framework [teal]: a thick flat slab carried by one sturdy triangular
   bracket under its middle, everything well inside the centre of the picture.
2. Firm step [teal]: one simple sturdy boot seen from the side, drawn in a
   few large flat shapes with a thick sole and three studs under it, centred,
   no ground and nothing else.
3. Calm hand [teal]: one closed eye drawn large and bright: a thick bright
   curved lid line with five thick lashes pointing down, centred.
4. Pull-up [teal]: a forearm rising from the bottom of the picture, its hand
   hooked over a thick horizontal bar that crosses the picture's centre.
5. Quick bind [teal]: an open rope loop with one thick lightning bolt
   striking through it.
6. Framework, a second take [teal]: a T: one pillar carrying a wide beam
   centred on its top, two short diagonal struts between them.
```

The user's verdict on N5 (2026-10-12): approved are N5.2 (Firm step), N5.4
(Pull-up), N5.5 (Quick bind) and N5.6 (the T is Framework). The closed eye
of Calm hand was not taken a second time; N6 offers six different symbols for
it and the user picks on the picture.

**N6 Calm hand, six takes (3 x 2, key colour flat magenta #ff00ff)**

```
1. Calm hand [teal]: an upright index finger in front of closed lips, the
   sign for silence.
2. Calm hand [teal]: one open hand held flat and level, palm down, with a
   short straight line under it.
3. Calm hand [teal]: a cat's paw stepping softly, toes spread, with two small
   curved lines of quiet beside it.
4. Calm hand [teal]: an ear crossed by one thick diagonal bar.
5. Calm hand [teal]: a sleeping crescent moon with a closed eye and one small
   letterless sleep bubble above it.
6. Calm hand [teal]: one large still drop hanging from a leaf tip, perfectly
   round, with no ripple.
```

### The wheel's other icons (user 2026-10-11)

Modes, layers, works, templates, building pieces, furniture and materials get
icons by the same path; each symbol shows **what the entry does**. They are
painted teal like every icon that is recoloured; whether they follow the
player's colour or a fixed colour per mode is decided on a mockup. W0 is their
first sheet and is reviewed before the batches.

**W0 modes, layers, works (4 x 3, key colour flat magenta #ff00ff)**

```
1. Build mode [teal]: a mason's trowel lying across one stone block.
2. Fight mode [teal]: two swords crossed in an X, points up.
3. Magic mode [teal]: a wizard's staff, upright, topped with a round orb.
4. Bind mode [teal]: an animal's paw print inside one closed rope loop.
5. Work layer [teal]: a pickaxe and a shovel crossed in an X.
6. Shapes layer [teal]: a set square (drafting triangle) lying over a square
   drawn as a dashed outline.
7. Materials layer [teal]: three stacked blocks, two below and one on top,
   each with a different surface pattern.
8. Buildings layer [teal]: a small house front with a pointed roof and a door.
9. Furnishing layer [teal]: one armchair seen from the front.
10. Fight forms layer [teal]: a knight's helmet seen from the front, with a
    visor slit.
11. Shape, raising ground [teal]: one cube rising out of a ground line, a
    thick arrow pointing up beside it.
12. Dissolve, removing ground [teal]: one cube whose right half breaks apart
    into small squares drifting away to the right.
```

W0 is approved (user 2026-10-11: all twelve symbols fit; these icons follow
the player's colour too).

**W1 templates and building pieces (4 x 3, key colour flat magenta #ff00ff)**

```
1. Free shape [teal]: a lasso: one rope drawn as an irregular closed loop
   with a short loose end.
2. Stairs in the ground [teal]: four stone steps seen from the side, rising
   to the right.
3. Ramp [teal]: one solid wedge seen from the side, rising to the right.
4. Level ground [teal]: a flat slab with a mason's level (a bar with a bubble
   vial) lying on it.
5. Wall [teal]: a straight wall of large bricks seen from the front.
6. Pillar [teal]: one free-standing round column with base and capital.
7. Swap material [teal]: two different blocks side by side with two curved
   arrows between them, one pointing each way.
8. Base core [teal]: a faceted crystal standing in a low stone socket.
9. Door [teal]: a wooden door with an arched top, a ring handle.
10. Window [teal]: a window with four panes in a frame.
11. Fence [teal]: a wooden fence of three pointed pickets on two rails.
12. Chest [teal]: a closed treasure chest with a lock plate.
```

**W2 building pieces and furniture (3 x 3, key colour flat magenta #ff00ff)**

```
1. Floor plate [teal]: one flat square floor tile seen from above at an
   angle, with a plank pattern.
2. Gable roof [teal]: a house roof with two slopes seen from the front, a
   triangle of tiles.
3. Hip roof [teal]: a roof with four slopes seen from an angle, a low pyramid
   of tiles.
4. Built stairs [teal]: a wooden staircase with a handrail seen from the
   side.
5. Ladder [teal]: a wooden ladder of five rungs, leaning.
6. Bed [teal]: a bed seen from the side with a pillow and a blanket.
7. Table [teal]: a four-legged table seen from an angle.
8. Chair [teal]: a plain wooden chair seen from an angle.
9. Shelf [teal]: a shelf of three boards holding a few books.
```

**W3 furniture (3 x 3, key colour flat magenta #ff00ff)**

```
1. Rug [teal]: a rectangular rug with a border and fringes, seen from above.
2. Plant [teal]: a potted plant with three large leaves.
3. Picture [teal]: a framed picture of a mountain, hanging.
4. Lamp [teal]: a standing oil lamp with a round glass and a flame.
5. Lantern [teal]: a hanging lantern with a handle ring and a flame inside.
6. Crystal lamp [teal]: a glowing crystal set on a small stand.
7. Rift shelf [teal]: a shelf of two boards with a jagged crack of light
   running down its middle.
8. Free shape, a second take [teal]: a hand-drawn dashed outline of an
   irregular blob with a pencil at its end.
9. Swap material, a second take [teal]: one block split diagonally, each
   half with a different surface pattern, one curved arrow around it.
```

Materials keep **their own natural colour** (user 2026-10-11) and are not
recoloured; the same icons serve the wheel, the cost rows and the matter
list. A building material is one cube of it, an ingredient is the thing
itself. The ground behind it is the darkest tone of the material's own hue.

**M1 materials (3 x 3, key colour flat magenta #ff00ff)**

```
1. Earth [dark brown to warm ochre]: one cube of soil with small stones and
   a root in it.
2. Stone [cool grey]: one rough grey stone cube with a crack.
3. Sand [pale yellow sand]: one cube of sand, grains trickling off a corner.
4. Snow [white with pale blue shadows]: one cube of snow with a soft rounded
   top.
5. Wood [warm brown]: one short log seen at an angle, rings on its cut end.
6. Water [clear blue]: one cube of water with a wave line on top and a
   bright reflection.
7. Glass [pale blue-green]: one clear glass cube, bright edges and a
   diagonal shine.
8. Clay [red-brown terracotta]: one smooth lump of clay with a thumb dent.
9. Ice [light icy blue]: one ice cube with sharp facets and a white edge.
```

**M2 materials (3 x 3, key colour flat magenta #ff00ff)**

```
1. Brick [brick red with pale mortar]: one cube built of red bricks.
2. Planks [mid brown wood]: one cube of wooden planks with nail heads.
3. Birch planks [cream wood with dark knots]: one cube of pale planks.
4. Dark planks [very dark brown wood]: one cube of dark planks.
5. Cobblestone [mixed greys]: one cube of round cobbles set in mortar.
6. Stone brick [light grey]: one cube of large cut stone bricks.
7. Sandstone [warm sand yellow with bands]: one cube with horizontal layers.
8. Crystal grass [violet-pink grass on dark earth]: one cube of earth with a
   top of glowing violet grass blades.
9. Crystal stone [blue-grey stone with cyan crystals]: one stone cube with
   two crystals growing from it.
```

**M3 materials (3 x 3, key colour flat magenta #ff00ff)**

```
1. Ember stone [dark brown rock with orange cracks]: one rock cube with
   glowing cracks.
2. Obsidian [black with violet shine]: one sharp-edged glassy black cube.
3. Essence [bright teal]: one drop-shaped flask of glowing teal liquid.
4. Fibre [straw yellow]: one bundle of plant fibres tied in the middle.
5. Basalt [dark charcoal grey]: one cube of hexagonal basalt columns.
6. Glimmer shard [bright orange]: one pointed glowing orange shard.
7. Frost down [white and pale blue]: one fluffy feather tuft with frost
   crystals.
8. Sediment core [layered ochre and brown]: one drilled cylinder of layered
   sediment.
9. Copper [orange-brown metal with green patina]: one lump of copper ore in
   rock.
```

**M4 materials (3 x 2, key colour flat magenta #ff00ff)**

```
1. Iron [rust brown and dark grey]: one lump of iron ore in rock.
2. Silver [pale cool grey-white metal]: one lump of silver ore in rock.
3. Dusk ore [deep violet with bright violet veins]: one lump of dark ore
   with glowing veins.
4. Glow dust [pale warm yellow]: one small heap of glowing dust with three
   large grains.
5. Spider silk [off-white]: one skein of silk thread wound in a figure of
   eight.
6. Essence, a second take [bright teal]: one faceted teal gem drop without a
   flask.
```

The rug and the picture of W3 filled their square and lost their edges to the
disc; they are generated again, smaller:

**W4 rug and picture again (3 x 2, key colour flat magenta #ff00ff)**

```
1. Rug [teal]: a small rectangular rug with a border and short fringes at
   its two short ends, seen from above, lying well inside the central
   circle with dark ground all around it.
2. Rug, a second take [teal]: a rug half rolled up, the rolled end on the
   left, the flat end with fringes on the right, well inside the circle.
3. Rug, a third take [teal]: a small round rug with a ring pattern and
   fringes all around, well inside the circle.
4. Picture [teal]: a small framed picture of a mountain hanging from a nail
   by a cord, the whole frame well inside the central circle with dark
   ground all around it.
5. Picture, a second take [teal]: a small oval framed portrait silhouette
   hanging from a nail, well inside the circle.
6. Picture, a third take [teal]: a small square frame holding a sun over
   hills, standing on a small easel, well inside the circle.
```

The rug is the half rolled one and the picture the hanging mountain (user).
The wall, the rift shelf and the gable roof fill their square too and are
generated again, smaller:

**W5 wall, rift shelf, gable roof again (3 x 2, key colour flat magenta #ff00ff)**

```
1. Wall [teal]: a short free-standing piece of wall of large bricks, three
   rows high, with an uneven top edge, seen from the front, well inside the
   central circle with dark ground all around it.
2. Wall, a second take [teal]: a short piece of brick wall seen at an angle,
   so that its thickness shows, well inside the circle.
3. Rift shelf [teal]: a small wall shelf of two boards on brackets, a jagged
   crack of bright light running down its middle, well inside the central
   circle with dark ground all around it.
4. Rift shelf, a second take [teal]: a small standing shelf with two boards
   and side posts, a bright jagged crack glowing between the boards, well
   inside the circle.
5. Gable roof [teal]: a small roof with two slopes seen at an angle, tiles on
   the near slope and a ridge, the triangle of the gable facing left, well
   inside the central circle with dark ground all around it.
6. Gable roof, a second take [teal]: a small roof seen from the front as an
   upturned V of tiles on a short beam, well inside the circle.
```

W1 to W3 and M1 to M4 are approved (user 2026-10-11): Free is the lasso, Swap
the two blocks with arrows, Essence the flask. Crystal grass and glow dust are
generated again:

**M5 two materials again (3 x 2, key colour flat magenta #ff00ff)**

```
1. Crystal grass [violet-pink blades on dark brown earth]: one cube of dark
   earth seen at an angle, its top covered by short upright grass blades in
   glowing violet-pink. Clearly grass on soil, not coral.
2. Crystal grass, a second take [violet-pink on dark earth]: one grass tuft
   of seven pointed violet-pink blades growing from a small mound of earth.
3. Crystal grass, a third take [violet-pink on dark earth]: one square sod of
   earth seen from the side, a thick fringe of violet-pink grass on top.
4. Glow dust [pale warm yellow]: one low cone-shaped heap of fine dust, drawn
   as many tiny grains, a few grains scattered beside it.
5. Glow dust, a second take [pale warm yellow]: one small open pouch with
   fine glowing dust spilling out of it.
6. Glow dust, a third take [pale warm yellow]: one shallow bowl filled with
   fine glowing dust, a thin trail of grains falling into it.
```

**W6 the work Graben, six takes (3 x 2, key colour flat magenta #ff00ff)**

The third work on the layer Werk (A4.8 tunnels, package 3, 2026-10-15): it
digs a roofed tunnel into a wall or the ground. It stands beside Shape (a
cube rising) and Dissolve (a cube breaking apart), so it must not show a
cube; the user picks one take.

```
1. Dig, tunnel mouth [teal]: a rock face seen from the front with a dark,
   square-cornered tunnel opening in its middle, well inside the circle.
2. Dig, a second take [teal]: a pickaxe striking into a block of rock, a
   dark square hole opening where it strikes, well inside the circle.
3. Dig, a third take [teal]: a cross-section of ground (a grass line on top,
   soil below) with a dark horizontal tunnel running under the grass line,
   well inside the circle.
4. Dig, a fourth take [teal]: a shovel blade pushing into a hillside, a dark
   tunnel opening behind it, well inside the circle.
5. Dig, a fifth take [teal]: a tunnel entrance framed by two wooden posts
   and a beam across the top, darkness inside, well inside the circle.
6. Dig, a sixth take [teal]: a thick arrow pointing right that bores into a
   rock block, leaving a dark round tunnel behind its tip, well inside the
   circle.
```

The build rework's ore blocks (A4.8 part 8, build-rework.md §2.13; their looks
approved in the game, user 2026-10-23): a block of each ore for free building,
drawn like the cubes of M2.

**M6 ore blocks (3 x 2, key colour flat magenta #ff00ff)**

```
1. Copper block [warm copper orange with green patina]: one cube of hammered
   copper plates seen at an angle, green patina in the seams.
2. Iron block [dark grey with rust]: one cube of dark iron plates with a rivet
   at each plate's corner, a few rust specks.
3. Silver block [pale cool silver-white]: one cube of polished silver plates
   with a bright diagonal shine on each face.
4. Dusk stone [very dark violet with bright violet veins]: one cube of dark
   stone with glowing violet veins running across its faces.
5. Copper block, a second take [warm copper orange with green patina]: one
   cube of copper bricks, patina along their edges.
6. Dusk stone, a second take [very dark violet with bright violet veins]: one
   rough-hewn dark stone cube, its veins glowing brightest at its edges.
```

The silver block (picture 3) and the Dämmerstein with veins across its faces
(picture 4) are approved (user 2026-10-24). On the 48 grid with eight colours
the copper block lost its patina and the iron block most of its rivets; both
are generated again with larger accents:

**M7 copper and iron block again (3 x 2, key colour flat magenta #ff00ff)**

```
1. Copper block [warm copper orange with bright green patina]: one cube of
   hammered copper plates seen at an angle, wide bands of bright green patina
   filling the seams between the plates.
2. Copper block, a second take [warm copper orange with bright green patina]:
   one copper cube whose lower half is crusted with thick bright green
   patina, its upper half shiny orange.
3. Copper block, a third take [warm copper orange with bright green patina]:
   one cube of four large copper plates per face, each plate with a broad
   bright green patina border.
4. Iron block [dark grey with rust]: one cube of dark iron plates with one
   large round rivet in each corner of every face, each rivet three pixels
   wide with a bright highlight.
5. Iron block, a second take [dark grey with rust]: one dark iron cube held by
   a broad band round its middle, five large bright rivets on the band.
6. Iron block, a third take [dark grey with rust]: one dark iron cube with
   thick edges studded with large bright rivets, rust streaks below them.
```

The build rework's block shapes (A4.8 part 8, package 6d; user 2026-10-25:
own discs instead of the stand-ins bld_plate, tpl_stairs and tpl_ramp): the
band's half block, stair step and slope, which take the last block's
material. They stand beside the material cubes, so each shows one block cut
to its shape; two takes each, the user picks one per shape.

**W7 block shapes, two takes each (3 x 2, key colour flat magenta #ff00ff)**

```
1. Half block [teal]: one flat slab, a cube cut to half its height, seen at
   an angle from above, well inside the circle.
2. Half block, a second take [teal]: a cube drawn as a thin dashed outline,
   only its lower half solid and filled, seen at an angle, well inside the
   circle.
3. Stair step [teal]: one block cut into two steps seen at an angle from
   above, a low step in front and a step twice as high behind it, well
   inside the circle.
4. Stair step, a second take [teal]: one two-step block seen straight from
   the side, a low step on the left and a high step on the right, well
   inside the circle.
5. Slope [teal]: one wedge-shaped block seen at an angle from above, its top
   a smooth ramp rising toward the back, well inside the circle.
6. Slope, a second take [teal]: one wedge seen straight from the side, a
   right triangle rising to the right with a small arrow pointing up its
   slope, well inside the circle.
```

Round 1 (2026-10-26): the user picked takes 1, 3 and 5, then found them
flat beside the door and the stone ("not yet on the level of the others").
W8 is W7's second round and changes one thing: the blocks get the surface
detail the build discs have (carved stone, cracks, chipped corners, a bright
glint), the same shapes and views as takes 1, 3 and 5:

**W8 block shapes with surface detail (3 x 2, key colour flat magenta #ff00ff)**

```
1. Half block [teal]: one flat slab of carved stone, half as tall as it is
   wide, seen at an angle from above: a few cracks across its top, one
   chipped corner, a seam along each side, a bright glint on its front
   edge, well inside the circle.
2. Half block, a second take [teal]: one flat slab of stone bricks, half as
   tall as it is wide, seen at an angle from above: one course of large
   bricks with dark mortar lines, a bright glint on its front edge, well
   inside the circle.
3. Stair step [teal]: one block of carved stone cut into two steps seen at
   an angle from above, a low step in front and a step twice as high behind
   it: worn, cracked step tops, chipped front edges, a bright glint on each
   step's edge, well inside the circle.
4. Stair step, a second take [teal]: one two-step block of stone bricks seen
   at an angle from above, a low step in front and a high step behind it:
   large bricks with dark mortar lines, a bright glint on each step's edge,
   well inside the circle.
5. Slope [teal]: one wedge of carved stone seen at an angle from above, its
   ramp rising toward the back: the ramp face worn with a few cracks, a
   chipped low edge, a bright glint along the ramp's top edge, well inside
   the circle.
6. Slope, a second take [teal]: one wedge of stone bricks seen at an angle
   from above, its ramp rising toward the back: brick courses with dark
   mortar lines on its sides, a bright glint along the ramp's top edge, well
   inside the circle.
```

Round 2 (2026-10-26): the user picked takes 1, 3 and 5 (the stone slab, step
and wedge) and approved them as discs in all nine ramps beside the door and
the stairs; masters and atlas v7.

The fish's drops (fish F6, user 2026-10-26/27): fish bones ("Gräten") and
one scale per element. Ingredients, so each is the thing itself in its own
colours; every scale is painted on its own (user 2026-10-27: eight
individually painted scales, not one motif recoloured), so each has its own
shape and surface besides its element's hue. Four takes of the bones, the
user picks one.

**M8 element scales (3 x 2, key colour flat magenta #ff00ff)**

```
1. Ember scale [flame]: one large rounded fish scale shaped like a shield,
   glowing orange at its middle, its rim cracked like cooling embers, well
   inside the circle.
2. Earth scale [earth]: one thick rounded fish scale shaped like a flat
   pebble, concentric growth rings across its face like a tree's, well
   inside the circle.
3. Frost scale [frost]: one pointed, leaf-shaped fish scale of ice, a white
   frosted rim and three small ice crystals at its tip, well inside the
   circle.
4. Moss scale [nature]: one round fish scale of deep green, its lower half
   overgrown with a cushion of bright moss, well inside the circle.
5. Mist scale [water]: one oval fish scale of pale clear blue with three wavy
   water lines across its face and one curl of mist at its upper edge, drawn
   as flat shapes, well inside the circle.
6. Sun scale [warm gold to pale yellow]: one round golden fish scale with a
   rim of short triangular sun rays along its top edge, well inside the
   circle.
```

**M9 two scales and the fish bones (3 x 2, key colour flat magenta #ff00ff)**

```
1. Moon scale [pale silver-lavender, deep blue shadows]: one crescent-shaped
   silver fish scale, its inner curve in shadow, a pearly highlight on its
   outer curve, well inside the circle.
2. Star scale [pale violet to white]: one diamond-shaped fish scale with a
   four-pointed star on its face and violet edges, well inside the circle.
3. Fish bones [pale bone cream, dark grey-brown ground]: one fish skeleton
   seen from the side: a head, a spine with curved ribs and a forked tail,
   well inside the circle.
4. Fish bones, a second take [pale bone cream, dark grey-brown ground]: three
   fish bones crossed in a small bundle, one of them a spine piece with ribs,
   well inside the circle.
5. Fish bones, a third take [pale bone cream, dark grey-brown ground]: one
   fish skeleton bent in a curve, its head up, two loose ribs lying beside
   it, well inside the circle.
6. Fish bones, a fourth take [pale bone cream, dark grey-brown ground]: one
   fish skull seen from the side with a short spine and three ribs behind
   it, set on a diagonal, well inside the circle.
```

Round 1 (2026-10-27): the user approved the six scales of M8 and the fish
bones of M9 picture 3 (one skeleton from the side). The moon scale (a
crescent: it read as the moon) and the star scale (a diamond: it read as a
crystal) are drawn again as scales first, three takes each:

**M10 moon and star scale again (3 x 2, key colour flat magenta #ff00ff)**

```
1. Moon scale [pale silver-lavender, deep blue shadows]: one rounded fish
   scale shaped like a fingernail, its face pearly silver with a thin
   crescent engraved on it, its lower edge overlapping a darker scale behind
   it, well inside the circle.
2. Moon scale, a second take [pale silver-lavender, deep blue shadows]: one
   round pearly fish scale with a dark crescent shadow along one side like
   the moon's phase and fine growth lines along its rim, well inside the
   circle.
3. Moon scale, a third take [pale silver-lavender, deep blue shadows]: one
   teardrop-shaped silver fish scale with a band of pale lavender shimmer
   across it like moonlight on water, well inside the circle.
4. Star scale [pale violet to white]: one rounded violet fish scale with a
   small four-pointed white star on its face, a pale rim and the edge of a
   darker scale showing behind it, well inside the circle.
5. Star scale, a second take [pale violet to white]: one round violet fish
   scale with five small white star dots on its face like a constellation,
   fine growth lines along its rim, well inside the circle.
6. Star scale, a third take [pale violet to white]: one shield-shaped deep
   violet fish scale whose rim is set with small pale star points, well
   inside the circle.
```

## A sheet is generated again, not repaired, when

- the pictures are not equal squares on the template's grid, or the pixel
  size differs between pictures;
- a gutter is shaded, tinted or touched by a picture's glow;
- edges are soft, or a picture has a frame, a ring, letters or runes;
- two motifs repeat, mirror or only recolour each other;
- a symbol cannot be named at the wheel's size, or needs its corners.
