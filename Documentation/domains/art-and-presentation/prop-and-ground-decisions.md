# Art and presentation — prop and ground decisions

Binding user decisions on world props and ground contact (queue 4 of the
Blender pipeline). They extend [decisions.md](decisions.md) and are kept in
their own file while that file has pending unrelated edits in the main
checkout (2026-09-28).

## 2026-09-27 — Binding prop look "C+" (user decision)

All world props — the Blender-pipeline props of queue 4, every future prop and
the existing props that are not replaced — follow one look: world pixel art at
24 px per metre that reads hand-drawn and fits Duskroot. Chosen from a
side-by-side comparison (pack ramps / hand-pixelled / Duskroot tone), then made
"more detailed" at the user's request: the model's own colours clustered into
material colours (greens lean teal like the pack foliage), hard five-tone ramps
with navy-leaning shadows and warm lights, tone from a light pass, texture
detail as a high-pass, dark inner lines at depth jumps (clump and rock-face
edges), the pack's navy outline. Props are scaled uniformly only (never on one
axis) and never randomly at scatter time, so the pixel grid stays 24 px/m.
Implementation: `tools/blender_pixel/props/world_props.py`; details and the
remaining work in `docs/pipeline/README.md` "World props". Status:
`Implemented` for trees, rocks, crystal rocks, bushes and the Ancient traces
(review pending). Same day the user removed every 2D pack prop (trees, bushes,
plants, rocks, wood; only the Ancient traces and crystals stay); backup
`~/Desktop/Duskroot_Archive/2026-09-27_pack_2d_props.zip`.

## 2026-09-28 — Standing ground cover, props stand in the grass (user decision)

Binding: the grass is higher and every creature and prop standing in it
really stands IN it (feet and bases covered), with no flat decal or nest on
top on covered ground ("keine doppelte Überlagerung", same colour as the
ground, physically correct). The grass bends away in pixel steps, springs
back, keeps a trampled trail, sways in a light stepped wind and throws subtle
blade bits; shadows of props and creatures fall cleanly on it. Coverage is
everywhere on grass ground with varying height. Order: grass, grove and
forest first (done, 59/59 props checked), then swamp as reeds, magic (violet,
faint glowing tips), thick snow physics (feet sink, a trail that drifts
shut, snow dust), desert (slight sinking, footprints, sparse dry tufts,
dust) and stone (sparse moss/gravel tufts, the odd pebble). Digging or
dissolving leaves the biome's bare natural ground. Grass liveliness (user
choice, strength as shown): ground patches on the tufts, cool root band, warm
blade tips, per-tuft variation with drier tufts, travelling gust bands.
Implementation and check:
`docs/pipeline/README.md` "Standing ground cover and ground contact".

## 2026-09-29 — Swamp ground cover: cattail reeds, free water spots (user decision)

Second biome under the standing-cover rule, chosen from three in-game
mockups (tall common reed with plumes / cattail clumps over sedge / low
mix): **look B**, olive sedge tufts everywhere with cattail clumps
(0.8–1.0 m, brown heads) in the tall patches. The user added a binding
rule for every biome: **there must be free spots where water lies, grown
naturally**. So ponds and puddles carry no cover in any biome (grass too,
where it used to grow through them), the reeds reach right to their edge;
the swamp ground's wet patches (its painted wet tones, about a third of the
ground) stay free to the pixel, plus about 12 % natural clearings with
frayed edges. A prop standing on free ground keeps a **tussock** round its
foot (sedge and reeds on its rim and stand), so nothing ever stands pasted
on bare ground. Liveliness "sumpfig": a wet, darker root band, more dead
brown stalks, warmer tips. Particles: reed bits plus the odd water or mud
drop, also when wading through a pond. Check: all 15 swamp props stand in
the cover (`capture_cover_props.gd`, foot ≥ 82 %, through 0 %).
Implementation: `docs/pipeline/README.md` "Standing ground cover and ground
contact".

## 2026-09-29 — Magic ground cover: violet grass, pale glowing tips (user decision)

Third biome under the standing-cover rule. The world does not generate the
magic biome yet; the user chose to build its cover now and review it on a
stage (grass ground shown as magic ground); it grows in the game as soon as
the generator makes magic ground. Chosen from three looks (free joints with
cyan tips / dense meadow over the joints / free joints with pale violet
tips): **look C**, violet grass on the flagstones with the glowing rift
joints kept free (the free-spots rule), pale violet glowing tips on about
one tuft in eight, **a little taller than the grass** (~0.4 m, patches
~0.8 m); particles: blade bits plus slowly rising glowing sparks. Check: all
18 magic props stand in the cover (foot ≥ 97 %). Order of the remaining
biomes (user): snow, desert, stone, then **volcano** (a new biome still to
build; reference: the ash beetle being built and the fantasy biome style
sheet for the ash fields). Swamp lake banks become mud with reeds instead
of beach sand (user approved; built by the A4.7 terrain session in its
generator package).

## 2026-09-29 — Snow: a continuous layer with hills, tracks and bursts (user decision)

The first snow mockups (single snow humps packed side by side) read "like
pimples on the ground, not natural snow" (user). Snow is therefore one
continuous layer resting on the ground, natural by construction: small
hills from fractal noise (the user asked for Perlin/Gaussian-like variation;
**look C**, hills up to ~0.4 m, ~2 m across, over a 0.14 m base), thinning
out at its edges, feet and bases standing in it. Tracks stay for a while
and drift shut (**30 s**), footprints alternate left and right, a landing
presses a crater and throws snow aside, snow dust while walking. Checked:
34 snow props stand in the snow. With it (user, same day): the player's
see-through silhouette no longer shows the feet through grass, reeds or
snow (it starts above the cover's height), and the review tools start the
world right in the tested biome to save time.

## 2026-09-29 — Desert: thin sand, shallow prints, sparse dry tufts (user decision)

Of three in-game mockups (light waves, flat and very sparse, deeper drifts)
the user chose **look A**: a thin sand layer (~5 cm, low waves up to ~12 cm
over 4 m) the feet sink into a little, shallow footprints that drift shut
in **30 s** (like snow), sparse dry straw tufts in loose groups, straw
tussocks round every prop's foot, sand grains while walking and a burst of
sand on landing. Deeper drifts were not taken: the body walks on the
terrain, so higher sand would bury the feet on every crest. Checked: 31
desert props stand in the sand. Stream beds stay free of every cover
(terrain session, A4.7).

## 2026-09-29 — Stone: moss on the moss, gravel in the joints (user decision)

A first try scattered gravel evenly over the flagstones and read as noise.
The cover now follows the ground tile: low moss cushions grow only on the
tile's painted moss, small gravel collects in the dark joints between the
flagstones, and a rare single pebble lies on bare stone. Of three densities
the user chose **look A** (medium) and **stiff + grains**: nothing sways,
walking kicks up a few grey grains; hard ground, no sinking, no prints.
Tussocks of gravel and moss round every prop's foot. The user then asked
for a much more naturally generated pattern (both the ground and the
cover): moss is a world-noise field instead of the tile's repeating
stripes, creeps along the joints, and leaves the flagstones readable under
it; gravel lies in irregular scree patches. Checked on an in-game preview
("Passt"); the terrain session paints the ground moss on a moss-free tile.
After A4.7 the stone ground is the natural rock tile: gravel follows its
cracks, and the moss cushions take the painted moss's own tones (same
colour as the ground).

## 2026-10-01 — Ash fields: slag, embers and charred scrub on an ash layer (user decision)

Until now the ash fields carried the stone cover (green moss cushions and
grey gravel on ash). From three in-game looks (slag / slag with embers /
charred scrub with embers) the user chose **slag with embers mixed with
patches of charred scrub**, and **footprints**: a thin soft ash layer over
the dark rock takes shallow prints like sand. The glowing cracks stay cut
out of the layer and the rock next to lava stays bare, so the signature
glow is never buried. Result approved in the game ("Passt").

## 2026-09-30 — Every mob in the cover (user decisions, binding)

All mobs, not only slime, fox and moosling, leave prints in snow and sand
and push the cover like the player; this binds every future mob too.
Creatures keep their body on the ground and lift only their sprite, which
the cover reads generically. In deep snow small mobs vanished (up to 0.65 m
of snow on hills against a 0.67 m slime): of "sink fully", "stand on top"
and "sink a share", the user chose **sink a share**: every creature sinks at
most a quarter of its height (the slime a tenth, its eyes sit low), the
snow round and in front of it dips into a bowl. The slime's real sun shadow
falls into that hollow (user chose the real shadow over none).

## 2026-09-29 — No cover through structures (user decision, binding)

Ground cover, snow and sand never grow through player-built pieces, floors
or rugs, for every current and future cover (user). They grow right up to a
structure's edge; a floor or rug laid on the ground in deep snow or sand
lies lower than the layer beside it, as if sunk in (user: "Passt", checked
in grass, snow and desert). Removing a structure lets the cover grow back.

### 2026-10-02 — The same rule for a world prop's paving

The structures rule extends to paving that belongs to a world prop (first
case: the plaza of the ruins' rune gate, world props batch 1). No tuft, rim
tuft or layer grows through the paved footprint, no tussock stands round
it, and an actor on it stands in no cover (no prints, no particles). A snow,
sand or ash layer ends one grid step outside the paving, so the paving lies
in a shallow hollow like a floor laid in deep snow. Checked with a synthetic
paved disc in grass, snow and desert (`capture_cover_mobs.gd`,
`COVER_PAVING=1`). **Open:** the hollow round the real plaza in deep snow is
shown to the user by the world props session; the look is not approved yet.

## 2026-10-02 — Props sit in the ground: the seat check (user-approved plan)

Three of the ruins' rubble blocks failed the stone cover check (foot covered
to 30-45 %). The cause was the model, not the cover: the blocks were lifted
2 cm and tilted, so the sprite's bottom contour hung 6-7 cm above the
ground, where stone's 2-4 px pebbles cannot reach (taller cover hides the
gap in every other biome). The two long-known stone failures
(`bp_crystal_18_bare`, `bp_bush_44`) have the same cause.

Rule: a prop's base lies in the ground, like the rocks'. The stone look stays
as approved; no taller or denser pebbles. Measured by
`tools/blender_pixel/props/contour_seat.py` (true height of the bottom
contour from the depth map), calibrated on 74 props against the stone cover
check: **seated** (median up to 3 cm, upper quartile up to 4.5 cm: foot
67-95 %), **check** (median up to 5 cm: foot 52-88 %, the cover check
decides), **hangs** (median above 5 cm: foot 30-69 %, all five failures).
New low props (rubble, low rocks) have to be seated on every turn and cap.

The rubble is rooted, not sunk (built by the world props session; five
models, 140 sprites): each block is modelled deeper than its height, tilted
about its ground point and cut at the ground line, so its top stays where it
was and nothing hangs. Sinking the blocks instead (by one flat depth, or
each until its underside lay under the ground) buried the small chunks,
because the blocks' surface roughness lifts single underside points as much
as the tilt does. The fallen pillar shaft is lowered until its underside
lies under the ground. Result: all 140 sprites seated (worst median 2.3 cm,
worst upper quartile 4.0 cm; before: medians of 3.1-7.2 cm).

17 existing sprites hang too (`bp_crystal_18`, `bp_crystal_50`,
`bp_rock_20`, the moss and swamp caps of `bp_rock_03`, `_42`, `_49`,
`_52`). **User 2026-10-02: seat them as well, in A4.9** (props queue): new
reviewed versions of approved art with a dated backup, never overwritten in
place.

### 2026-10-02 — The old hanging rocks are seated

**Cause.** The 17 sprites come from seven source models (`rocks_bushes_03`,
`18`, `20`, `42`, `49`, `50`, `52` in
`art/blender/props/rocks_bushes/source/rocks_bushes_split.glb`): `bp_crystal_18`
and `bp_crystal_50` (bare, snow), `bp_rock_20` in five caps, and the moss and
swamp caps of `bp_rock_03`, `42`, `49`, `52`. The rock-and-plant groups 03,
42, 49 and 52 exist only with a moss and a swamp cap, which is why only those
caps were listed. In each of the seven models the real base lies 2.5 to
11.1 cm above the model's lowest point: a small loose part (a splinter, a
pebble, a leaf tip of the rock-and-plant groups) reaches under the base, and
the render step that puts the lowest vertex on the ground lifts the whole
model. Anchor, `depth_origin_m` and the caps were right. Measured base
heights: 18: 11.1 cm, 42: 8.5, 49: 8.4, 52: 8.2, 50: 7.6, 03: 7.1, 20: 2.5;
every other rock model: 1.3 cm or less.

**Fix (renderer, `tools/blender_pixel/props/world_props.py`).** A seat step
for rocks. After the uniform scale the build measures the base
(`base_height`: lowest vertex per 6 cm footprint cell, cells whose lowest
vertex is above 0.25 m ignored, lower quartile). A base higher than 2 cm
(`SEAT_MIN_M`) is lowered to the ground plus 2 cm root depth (`SEAT_ROOT_M`),
and everything under the ground is cut away (`seat_in_ground`, a plane cut in
Blender). A base above 0.15 m (`SEAT_MAX_M`) stops the build. Rocks at or
below 2 cm take the old path and render unchanged. Crystal facets are judged
on the whole model before the cut, because the cut splits loose parts and
would otherwise change the crystal mask. The sink is recorded per sprite in
`provenance.json` as `seat_sink_m`. Only the category rock is seated; bushes,
trees and Ancient traces are not.

**Result (user approved the before/after mockups on 2026-10-02: same ids,
dated backup, new versions replace the old ones).** Sinks: 03 9.1 cm, 18 13.1,
20 4.5, 42 10.5, 49 10.4, 50 9.6, 52 10.2. Seat check after the build: of
all 210 rock and ruin sprites 150 are seated, 60 to check, 0 hang. Of the 17,
13 are SEATED and 4 CHECK (`bp_rock_49` and `bp_rock_52`, moss and swamp:
median 1.4-1.6 cm, upper quartile 4.6-5.6 cm; the leaves at the rim reach
out, the rocks themselves sit). In the catalogue only `anchor_px`,
`world_height_m`, `depth_m`, `depth_origin_m`, `collision_footprint_m` and
`collision_radius_m` of these 17 entries changed (the sprites are 1-2 texel
rows lower, the footprints within 1 cm); biome weights and order are
unchanged. Backup of the old sprites, registry and provenance with
`SHA256SUMS`: `~/Desktop/Duskroot_Archive/2026-10-02_rocks_before_seat/`.

**Checks (user released the three game starts on 2026-10-02).** The prop
stage size check ran (`game/tests/capture_prop_stage.gd`, tag `seated_rocks`):
all seven seated rock models read factor 1.00 (ok; limit 1 ± 0.15). Still
open: the stone cover check of them (`capture_cover_props.gd`,
`COVER_BIOMES=stone`) and the owed paving capture on main's code
(`capture_cover_mobs.gd`, `COVER_BIOME=snow COVER_PAVING=1`); both are queued
and so far hit the 10 s world start fail-safe under machine load, so no result
exists yet. `capture_prop_stage.gd` now keeps its window always on top like
the other capture tools (a background window stops drawing on macOS and the
run stalled).

**`bp_bush_44` (user 2026-10-02).** The seat step does not help a leafy
plant: bush 44 measured 9.6 cm before and 8.6 cm after in a mockup, and all
six bushes measure 6.7-12.3 cm because their leaves spread over the ground.
Bush 44 failed the stone cover check only because it is the only bush on
stone, where the cover is 2-4 px pebbles. Decision: remove `bp_bush_44`
completely and model and texture a new bush in Blender in its place (own
model, mockup first). Decided on 2026-10-02: the replacement is a berry bush,
a dense low bush with orange berries as in the forest benchmark (mockup
first); `bp_bush_44` leaves the game with that swap, not before. Not built
yet.

**Leftover.** A stale unused file pair `bp_crystal_50_{bare,snow}_crystal.png`
exists in the runtime props folder; crystal 50 has no crystal mask in the
catalogue. To be cleaned up later; nothing was deleted.

## 2026-10-02 — Tree rework (user request and scope)

Some of the 20 trees (`bp_tree_00` to `bp_tree_19`) are to be reworked,
re-rendered and re-textured for higher quality and so that they form real
forests and clearings. References (style, quality and composition only,
nothing traced): `art/references/inspo/props_rocks_foliage/2026-10-02_tree_set_reference.jpg`
(single trees) and `2026-10-02_forest_clearing_benchmark_pinterest.jpg` (the
benchmark for forests and clearings); the originals are read-only in
`~/Desktop/Duskroot_Archive/source_models/2026-10-02_tree_references/`.

Order (user 2026-10-02): the tree rework comes right after the seated rocks,
before the basalt and slag props.

**Audit against the references** (contact sheet of the 20 runtime sprites,
no game start): the conifers 00, 01 and 02 are as wide as they are tall and
carry brown blotches in the lower branches; the crowns of 03, 04, 08, 09, 10
and 18 read speckled instead of clear leaf clumps with a light-to-dark
build-up; 17 is restless; 05 has grey blotches in the crown; the bare trees
15 and 16 stand on root plates as wide as their crown.

**Decided by the user on 2026-10-02:**

- Scope: keep 06, 07, 11, 12, 13, 14 and 19; re-texture and re-render 00,
  01, 02, 03, 04, 08, 09, 10, 17 and 18 from their models; new models for 05,
  15 and 16.
- New species, all four groups: slim conifers and young trees (so that stands
  can overlap and edges can thin out), bare trees and charred stumps, a palm,
  the pink weeping tree and the blue-green egg-shaped tree. Their biomes are
  proposed with each mockup.
- Model source: own Blender models, without a polygon limit, built
  efficiently (no Meshy).
- Forest composition (density, overlapping crowns, darker depth, clearings,
  the mix per biome through the scatter weights) is in scope as a second
  package after the sprites; it waits for the world props branch to reach
  main, which changes the same scatter code.
- Mockups first: one conifer and one broadleaf tree are shown before the
  rest is built. Approved trees are replaced as new reviewed versions with a
  dated backup.

### 2026-10-02 — Tree rework: cause of the old look

The old tree sprites took their tones from the props' nearly frontal sun
(`PROP_LIGHT`), so a crown had hardly any light and dark of its own and the
tone steps fell like noise: the crowns read speckled. The bark rule
(`world_props.bark`: dull greens in the lower 42 % of the tree turn bark brown)
coloured the conifers' lower boughs brown.

### 2026-10-02 — Tree rework: the new look (user decision on mockups)

The user chose on mockups on 2026-10-02 ("2 für Laub, 3 für Nadel"):

- **Broadleaf trees:** clear clumps. Every leaf clump is light on top and dark
  underneath, with dark gaps between the clumps, and the whole crown runs from
  light at the upper left to dark at the lower right. Two to three leaf
  colours per crown with a wide five-tone ramp.
- **Conifers:** the calmer variant, with more lights and hardly any hue swing
  (the needles stay teal); they skip the bark rule.
- Rejected: variant 1 ("lebhaft", the old texturing with volume, restless).
  A leaf-scale pattern in screen space was tried and dropped (it reads as
  stripes).

### 2026-10-02 — Tree rework: implementation

New module `tools/blender_pixel/props/tree_look.py` (tables `LOOKS` and
`REWORKED`, `look_of`, `stylise`). `world_props.py` renders an extra light
pass `<name>_toplight` for a job with `"top_light"` (`tree_look.TOP_LIGHT`: a
sun from the upper left, steeper than the props' sun `PROP_LIGHT`);
`load_passes` reads it as the optional key `"toplight"`, and `post()` uses
`tree_look.stylise` for a reworked tree.

A leaf pixel's light is the clump light (the top light mixed with the
surface's up-facing share) mixed with the crown's form (the blurred depth of
the crown as an envelope, rounded towards the silhouette, lit from the upper
left). Trunk and roots keep the C+ look with the frontal light, darkened in
the crown's shadow.

Per-tree values: the blossom trees 08 and 09 have hardly any hue swing (pink
would turn salmon, white cream); 10 and 17 are damped (no neon greens); 18
keeps the pale rune on its trunk (`crown_from`); 02 and 09 keep white as a
material of its own ("snow"). A reworked tree needs a full build (the top
light pass); `--post-only` works only while that pass exists in
`build/props/world`.

### 2026-10-02 — Tree rework: result

The user approved all ten before/after sheets on 2026-10-02 ("Passt soweit
alles"). Rebuilt in place under the same ids: `bp_tree_00`, `01`, `02`, `03`,
`04`, `08`, `09`, `10`, `17`, `18`. Silhouette, size, anchor, normal map and
catalogue entries are unchanged; only the sprites' colours and the hashes in
`provenance.json` changed. Backup of the old sprites, registry and provenance
with `SHA256SUMS`: `~/Desktop/Duskroot_Archive/2026-10-02_trees_before_rework/`.
Review pictures: `artifacts/tree-rework/` (not tracked). Not yet seen in the
game (no game start for it yet).

### 2026-10-02 — Tree rework: next steps and decisions

- **Turns.** The user wants the trees rendered from several positions so that
  forests have more variety ("du kannst die Bäume auch gerne aus
  verschiedenen Positionen rendern um dort für Wälder etc. mehr Möglichkeiten
  zu haben"). They are built with the turn mechanism of the world props
  branch (`yaw_deg` render jobs, `_r<k>` ids, `"mirror": false` entries picked
  by the scatter's ordinary weighted pick; weights count per turn). Open: how
  many turns, and whether turned trees stop being mirrored.
- **New self-modelled trees** (05 birch, 15 and 16 bare trees, slim conifers,
  young trees, charred stumps, a palm, the pink weeping tree, the blue-green
  egg-shaped tree) and the berry bush build on the world props branch's model
  kit (`model_kit.py`, `prop_sets.py`). The user decided that the world props
  branch (`claude/funny-meitner-fd2c73`) goes into main first; this queue then
  merges main and builds on it. The word for that merge is given in the world
  props session.
- **`bp_bush_44`** is replaced by the berry bush (see above) and leaves the
  game with that swap.
- **Forest composition** stays the second package after the sprites.
- **Crystal rocks in the ash fields** (reported by the world props session;
  the user decided it there on 2026-10-02: "Flammen Element passt für das
  Aschebiome und die Kristalle"): they take the flame element. To be applied
  with this queue's next reviewed rock build after the world props branch is
  in main (the catalogue field `crystal_elements` gains ash).
- **Peer review** (read-only, 2026-10-02): the world props branch at
  `f2d89164` was reviewed from the cover side, no blocker. Three points (the
  paving measurement counting tufts in front of the near rim, a flat prop's
  footprint offset, an unnamed tilt bound) were sent and, per that session,
  fixed in `e5fa8196`. Still owed from that session: the stone foot numbers
  of the 20 bare rubble variants, the control runs and the prop stage factor.

## 2026-09-29 — Sizes and projection, checked against the player (user decision)

Found with the new prop stage (`game/tests/capture_prop_stage.gd`): props
looked only 0.5–0.6x as large beside the player as beside a real 1.75 m
person. Two causes, both fixed (before/after approved by the user):

- **Props show at their rendered size.** The Blender props are rendered at
  the game camera's elevation, 24 px per metre in the view plane; their
  upright quads showed that height foreshortened once more (x0.82, texels
  not square on screen). Binding now: a prop quad's texel rows stand
  `pixel_size / cos(elevation)` tall (`WorldPropScatter.row_metres`), so
  texels are square on screen; the true-depth maths of
  `world_prop_wind.gdshader`, the grass nests and rim tufts use the same
  rows (check: `capture_grass_props.gd` 59/59 after the change).
- **The Rifthollow reads as a ~1.75 m figure.** One 192 px frame is 3.4 m in
  the game (`player.gd` VISUAL_LOGICAL_HEIGHT, `godot_export.py`
  GAME_FRAME_METRES; it was 4.2 m and read as 2.2 m). The locomotion cycle
  metres scale with it (registry 0.707 / 0.903 m). The camera zoom scales
  too, so the player keeps its screen size: default 21 (range 14.5–24, step
  1.2; was 26, 18–30, 1.5).

Rule for every new prop, piece or creature: model it at real metric size
and check it on the prop stage against the player (report
`artifacts/prop-stage/<tag>_sizes.txt`: model height against a plausible
real height, on-screen factor within 1 ± 0.15).

Furniture (A4.5, same day): the bed stands on its four posts (frame,
headboard and footboard 0.2 m above the floor, mattress top 0.35 m for the
approved sleep clips); the lamp is a floor lamp of 1.5 m.

Creatures (user decisions, same day; prop stage preset `creatures`):
- **Sizes**: fox ~0.9 m (juvenile 0.63 m), moosling ~0.9 m, slimes 0.5 /
  0.7 / 1.0 m (small / normal / large) beside the player. Their sprites stand
  square like props (row scale on the sprite; the world-sprite vertex macro
  keeps node scale), jump lifts use the same rows.
- **Wander slower**: only the calm pace follows the size (fox 0.75 → 0.3 m/s,
  moosling 1.1 → 0.58 m/s); the walk cycles were rescaled so the feet stay
  planted, and a wander leg still ends after its old distance. The curious
  approaches use the calm pace and slow down with it (user: keep). Flee (fox
  2.6, moosling 1.65 m/s), pounce 3.0, catch-up 4.4, the companion's follow
  speed (1.1 m/s) and the slime hops stay; the moosling flee and follow walk
  play at the 3.5x animation cap (feet slide ~6 % / ~12 %) until the A7
  re-render lengthens the strides.
- **Body follows size**: collision capsules, sprite depth radius, grass push
  and trail (`GroundCoverField.PUSH_RADIUS_META`), contact shadows, ledge
  guard and the taming prompt; each slime class has its own body.
- **Contact follows body**: a slime lunge touches at both body radii plus
  0.27 m (normal ~0.86 m instead of 1.05 m); attack start, sensing, leash and
  follow distances stay, so a lunge from the very edge of the attack range
  may fall short by up to ~0.14 m (user: keep). The fox's hop heights (rises
  of 0.4–1.3 m) stay.
- **Player attacks reach from the target's edge** (user): the punch reaches
  1.04 m and the rift slash 1.94 m beyond a slime's body, the old reach
  against the old normal slime; smaller slimes are hit from closer.
- **Pixel density**: the creatures keep their finer texels (about 2x the
  player's for fox and moosling) until A7, which re-renders them at the
  player's density with longer walk/flee strides.
