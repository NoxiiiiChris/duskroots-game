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
`COVER_PAVING=1`). The hollow round the real plaza in deep snow fits (user 2026-10-02, on
the world props session's capture: "Passt so").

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
all seven seated rock models read factor 1.00 (ok; limit 1 ± 0.15).
`capture_prop_stage.gd` now keeps its window always on top like the other
capture tools (a background window stops drawing on macOS and the run
stalled).

**Later results (2026-10-02).** The stone cover check
(`game/tests/capture_cover_props.gd`, `COVER_BIOMES=stone`) ran: 48 of 50 props
pass. The three seated bare ones pass: `bp_crystal_18_bare` foot 97 %,
`bp_crystal_50_bare` 90 %, `bp_rock_20_bare` 80 %. Two props fail:
`bp_bush_44` (36 %, expected; it has now left the game, see below) and
`bp_rock_05_bare` with 0 % foot. Rock 05 was not touched; the capture shows
that the measure counted no foot pixels, which looks like a measuring fault.
A single re-run (`COVER_ONLY=bp_rock_05_bare`) is a game start that the user
has not released yet: open. The owed paving capture on main's code
(`COVER_BIOME=snow COVER_PAVING=1 COVER_KINDS=slime`, `capture_cover_mobs.gd`)
ran and is fine: the paving lies bare in the snow, the player stands on it
unsunk, and off the paving the player and the slime sink into the snow as
before. Closed.

**`bp_bush_44` (user 2026-10-02).** The seat step does not help a leafy
plant: bush 44 measured 9.6 cm before and 8.6 cm after in a mockup, and all
six bushes measure 6.7-12.3 cm because their leaves spread over the ground.
Bush 44 failed the stone cover check only because it is the only bush on
stone, where the cover is 2-4 px pebbles. Decision: remove `bp_bush_44`
completely and model and texture a new bush in Blender in its place (own
model, mockup first). Decided on 2026-10-02: the replacement is a berry bush,
a dense low bush with orange berries as in the forest benchmark (mockup
first). Done: the berry bush is built (woodland set, see "Tree rework: the
self-modelled trees") and `bp_bush_44` has left the game.

**Leftover, removed.** A stale unused file pair
`bp_crystal_50_{bare,snow}_crystal.png` lay in the runtime props folder;
crystal 50 has no crystal mask in the catalogue. The two files were removed
on 2026-10-02.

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
  package after the sprites (the world props branch that changes the same
  scatter code has since reached main, 51863444). Built 2026-10-03 as groves,
  see "2026-10-03 — Forest composition: groves (user decisions)".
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
game (no game start for it yet). The prop stage size check of the ten
re-rendered trees ran later on 2026-10-02 (`bp_tree_00, 01, 02, 03, 04, 08,
09, 10, 17, 18`): factor 1.00 to 1.02, all ok
(`artifacts/prop-stage/trees_rework_a/b_*`). A look at them in the game is
still open.

### 2026-10-02 — Tree rework: next steps and decisions

- **Turns.** The user wants the trees rendered from several positions so that
  forests have more variety ("du kannst die Bäume auch gerne aus
  verschiedenen Positionen rendern um dort für Wälder etc. mehr Möglichkeiten
  zu haben"). They are built with the turn mechanism of the world props
  branch (`yaw_deg` render jobs, `_r<k>` ids, `"mirror": false` entries picked
  by the scatter's ordinary weighted pick; weights count per turn). Decided
  (user 2026-10-02): three turns per model (0, 120 and 240 degrees), each its
  own sprite, never mirrored. Done for the new self-modelled trees (next
  section). The remaining GLB trees (`bp_tree_00..19` without 05, 15, 16)
  cannot be turned: a review build rendered the 17 of them at 0, 120 and 240
  degrees (scratch only, nothing in the game; pictures
  `artifacts/tree-rework/turns_old_trees_not_usable_a.png` and `_b.png`).
  These models have a front only (relief models from image-to-3D); turned they
  show flat slabs and wrongly coloured backs. The first turn of every tree was
  bit-identical to the sprite in the game, so the turn step was right; the
  models are the limit. The turn change in `world_props.py` was not committed
  (it would be dead code). Decided (user 2026-10-02, asked with options): the
  old trees stay as they are, unturned and mirrored at random as before;
  variety in forests comes from the 17 self-modelled models with three turns
  each. Not chosen: rebuilding the old species as own models, and deciding
  with the forest composition.
- **New self-modelled trees** (05 birch, 15 and 16 bare trees, slim conifers,
  young trees, charred stumps, a palm, the pink weeping tree, the blue-green
  egg-shaped tree) and the berry bush build on the world props branch's model
  kit (`model_kit.py`, `prop_sets.py`). The world props branch
  (`claude/funny-meitner-fd2c73`) is in main (51863444) and main was merged
  into this branch (3da6d9df). Built, see the next section.
- **`bp_bush_44`** is replaced by the berry bush (see above) and has left the
  game with that swap.
- **Forest composition** was the second package after the sprites; built
  2026-10-03 (see "2026-10-03 — Forest composition: groves (user
  decisions)"). Note from the props session: the cover layer now has about
  seven cover props per 16 m chunk in the green biomes.
- **Crystal rocks in the ash fields** (reported by the world props session;
  the user decided it there on 2026-10-02: "Flammen Element passt für das
  Aschebiome und die Kristalle"): they take the flame element. Applied
  2026-10-04 with the magic rocks (the catalogue field `crystal_elements`
  carries `ash: flame` on the nine bare crystal rocks with a mask; see "Old
  rocks in the ruins' stone tone" below).
- **Peer review** (read-only, 2026-10-02): the world props branch at
  `f2d89164` was reviewed from the cover side, no blocker. Three points (the
  paving measurement counting tufts in front of the near rim, a flat prop's
  footprint offset, an unnamed tilt bound) were sent and, per that session,
  fixed in `e5fa8196`. That session then reported its owed numbers: all its
  runs passed; six of its 20 bare rubble sprites have 55-64 % foot on stone,
  above the 50 % gate.

### 2026-10-02 — Tree rework: the self-modelled trees (woodland set)

Status: built on `claude/reverent-stonebraker-7154da` ("props: self-modelled
trees, stumps and the berry bush (woodland set)"), merged into main on
2026-10-02 on the user's word, together with the seated rocks and the ten
re-rendered trees. The props keep status `review` in the registry; the user
has not seen them in the game world yet.

**User decisions of 2026-10-02 (each asked with options).**

- **Turns.** Three turns per model (0, 120 and 240 degrees), each its own
  sprite, never mirrored (the light stays on the same side).
- **Look, by mockups.** First round: "the trees lack depth of detail in the
  texture", so the trees got bark and leaf patterns, finer leaves and needle
  sprays. Second round: "the long tree (the conifer) must have a visible
  trunk", so conifers show their trunk under the lowest boughs. Then the user
  said "Ja, einbauen" on the review sheet of the real sprites.
- **Biomes.** Slim conifers and the young conifer in forest and stone. Round
  broadleaf tree, lobed oak, young broadleaf tree and birch in grass and
  forest. Egg tree in magic and grove. Weeping tree in grove. Palm in the
  desert only (no prop biome is a beach). Bare trees in stone, desert and
  swamp. Charred stumps in the ash fields, about one prop in six there. Berry
  bush in grass, forest and swamp.
- **Variants, as in the mockup.** Two slim conifers, two bare trees, two berry
  bushes, three charred stumps, one each of the others: 17 models.
- **Replaced.** `bp_tree_05`, `bp_tree_15`, `bp_tree_16` and `bp_bush_44`
  leave the game: the birch replaces tree 05, the bare trees replace 15 and
  16, the berry bush replaces bush 44. Dated backup:
  `~/Desktop/Duskroot_Archive/2026-10-02_trees_05_15_16_bush_44_replaced/`
  (sprites, normal maps, import files, registry, provenance, `SHA256SUMS`,
  README). The user was told that existing worlds get partly different trees
  at the same spots, because the scatter weights changed.
- **No triangle limit** for trees (user 2026-10-02: own Blender models, no
  polygon limit, work efficiently). The largest model has about 28k
  triangles.

**What was built.**

- New prop set `woodland` (id prefix `wood_`). Set tool
  `tools/blender_pixel/props/tree_props.py` (materials, bark and leaf
  patterns, looks, prop table) and `tree_models.py` (the Blender side: the
  models). Source: `art/blender/props/woodland/source/woodland_split.glb`
  (with `.json` and `tex/`). Runtime: `game/assets/runtime/world/props/woodland/`
  (51 sprites, normal maps, `provenance.json`). 51 catalogue entries in
  `game/assets/registry/biome_props.json` (status review, `mirror` false).
  Build: `python3 tools/blender_pixel/props/tree_props.py build [--post-only]
  [--review-only] [--only id,id]`.
- Models (17): `conifer_slim_a`, `conifer_slim_b`, `conifer_young`,
  `broadleaf_round_a`, `broadleaf_oak_a`, `broadleaf_young`, `birch_a`,
  `egg_tree`, `weeping_a`, `palm_a`, `bare_a`, `bare_b`, `charred_a`,
  `charred_b`, `charred_c`, `berry_bush_a`, `berry_bush_b`; ids
  `wood_<model>_r0..r2`.
- How a model is made: a crown is a dark core covered with leaf tufts (fans of
  pointed folded blades, rising on top, hanging at the sides: the leaf
  shingles of the user's reference `2026-10-02_tree_set_reference.jpg`). A
  conifer is a stack of tiers of boughs, each a serrated body with needle
  sprays. A bare tree is a forking limb; a charred stump a broken limb. The
  palm has fronds of a rib with leaflets. The weeping tree hangs long strands
  from its crown's rim. The berry bush is low leaf masses with orange berries
  among the leaf tips.
- Patterns written by the tool: bark with furrows and a lit ridge, a birch's
  dark marks, a palm's rings, a charred trunk's cracked blocks with ash
  flecks; leaves in three tones per tree (palm two), each a pattern of
  overlapping leaf scales.
- Shared pipeline changes: `model_kit.py` got the part `limb` (trunks,
  branches, roots; optional bark ridges and a broken end) and
  `Kit.export(..., max_triangles)`. `prop_sets.py`: a prop spec with a `look`
  renders the extra top light pass and is post-processed by
  `tree_look.stylise`, a category "tree" collides with its trunk, and
  `depth_strength` is set per spec. `tree_look.py`: new look options
  `texture` (tone step from the leaf pattern), `bark_clusters` (the trunk's
  colours found apart from the crown's), `bark_tones` (tones of a trunk whose
  hue is not a bark brown: pale, lilac, charred) and `accents` (colours a
  crown keeps: berries). The ten re-rendered trees are unchanged by this (a
  Sonnet review confirmed that the old path is identical).
- **Scatter weights.** New `world_props.share_pack_weights`: every main-layer
  tree and bush of a biome, whichever tool built it, shares the pack's weight
  sum of its category there (`PACK_WEIGHTS`): equal per model, a model's share
  split over its turns, whole numbers by largest remainder, at least 1. Both
  `world_props.post` and `prop_sets.write_catalogue` call it. The tree and
  bush weight sums of every biome equal the pack sums exactly (grass 55/51,
  grove 38/23, magic 24/6, forest 46/21, swamp 27/24, snow 62/6, stone 22
  trees, desert 23 trees); the tree density per biome is unchanged, the mix
  changed. The ash fields have no pack tree sum: the stumps carry their own
  weight (4 per turn, 36 together beside 190 of rocks and crystals; doubled to
  8 per turn on 2026-10-03 with the volcanic set, see "Basalt and slag props
  for the ash fields" below).
- Removed from `world_props.TREES` and `BUSHES`: 5, 15, 16 and bush 44; their
  sprites, registry entries and provenance records are gone from the game
  (backup above).

**Checks done without a game start.** The catalogue loads headless with all
1018 props (51 `wood_`, none of the four replaced). Seat check
`contour_seat.py --ids wood_`: 51 sprites, 45 seated, 6 to check (five berry
bush turns, one oak turn), 0 hang; the berry bush was lowered until its lowest
leaves reach the ground (the first build hung 10-13 cm). A Sonnet code review
before the commit found one blocker (the three turns of a prop shared one
`biomes` dict, so the weight split was lost); it was fixed and verified by the
sums above. Typing, named pattern constants and stale comments were fixed too.

**Open (tree side).**

- Game starts that the user has not released yet: the cover checks of the
  berry bush in grass, forest and swamp, and a look at the new trees in the
  game. The woodland set has not been seen in the game yet.
- Done: the prop stage size check of the new models
  (`game/tests/capture_prop_stage.gd`, released by the user 2026-10-02). All
  17 models were checked on one turn each: factor 1.01 for the fifteen trees
  and stumps, 1.04 and 1.05 for the two berry bushes, all ok (tolerance
  1 +- 0.15). Results in `artifacts/prop-stage/wood_a/b/c_sizes.txt`,
  pictures `wood_a/b/c_day.png` and `_night.png`.
- Closed by the user's decision: the remaining GLB trees stay unturned (see
  "Tree rework: next steps and decisions").
- Done 2026-10-03: forest composition (forests and clearings after the
  benchmark `2026-10-02_forest_clearing_benchmark_pinterest.jpg`) as the
  second package in `WorldPropScatter`; merged into main 2026-10-03, see
  "Forest composition: groves" below.
- Ash crystals take the flame element with the next reviewed rock build.
  Done 2026-10-04 (see "Old rocks in the ruins' stone tone" below): built on
  the branch with the magic rocks.

## 2026-10-03 — Forest composition: groves (user decisions)

Status: **merged into main 2026-10-03** by fast-forward on the user's word
(commit 63b5bc74, "props: forest composition, trees stand in groves with
clearings"; main is at 5eaceda1; backup of the old main in
`~/Desktop/Duskroot_Archive/2026-10-03_main_before_forest_composition_merge.bundle`).
The groves stay dormant in main until the A4.8 branch (which raises
`WorldDescriptor.GENERATOR_VERSION` to 4) is merged. Second package of the tree rework; the
woodland set it composes is above.

**User decisions of 2026-10-03 (each chosen on mockups with options).**

- **Forest biome: "B: medium groves".** Forest and grove use a stand pattern
  of cell 24 m with cover 0.45; snow uses medium conifer stands, cell 24 m,
  cover 0.4.
- **Meadow: "C: small groups".** Grass, swamp and magic use cell 14 m, cover
  0.3. Stone gets a few small groups (cell 12 m, cover 0.15).
- **Desert and ash keep the scattered props** (no groves).
- **Mix: "one main species per stand".** Each stand has one leading model
  (70 % of its trees, one of its three turns); the rest are any tree of the
  biome. The stand is the blob around the coarse octave's dominant lattice
  point, so one stand has one leading model.
- **Old worlds: "only in new worlds"**, tied to the A4.8 world format. Groves
  are active only when `WorldDescriptor.GENERATOR_VERSION >= 4`
  (`WorldGroves.FIRST_GENERATOR_VERSION`). Main is at version 3, so groves stay
  dormant until the A4.8 branch (which raises the version) is merged. Existing
  worlds keep their old scatter; with groves off the scatter is bit-identical
  to before.
- **Density: "So lassen" (user 2026-10-03).** The grove density stays as in
  the chosen mockup (6-12 times the old tree count, no rocks inside stands). It
  is looked at again in the game once A4.8 is in, then tuned if needed.
- **Next in the props queue (user 2026-10-03):** the basalt and slag prop
  mockups (done the same day, built as the volcanic set, see "Basalt and slag
  props for the ash fields" below). No game starts were released for the open visual checks (berry bush
  cover check, the new trees in the world, the `bp_rock_05_bare` re-run); they
  stay open.

**Mechanism.**

- **Field.** A seeded value-noise field per world in two octaves, `[scale,
  weight]` = `[1.0, 0.65]` and `[2.3, 0.35]`, smoothstep blend, from the world
  seed (`WorldSeed.domain_hash`, domain "groves"). Per biome a style holds
  `cell_m` (size of the stand pattern) and `cover` (share of the ground above
  the threshold). The threshold is the field's sampled quantile, computed by
  `tools/tile_pack/catalog.py` (`GROVES`, `GROVE_OCTAVES`, `GROVE_EDGE` 0.07,
  `grove_threshold`) and written into `game/assets/registry/biome_props.json`
  as `biomes.<b>.groves` `{cell_m, cover, threshold}` and the top-level
  `grove_field` `{octaves, edge}`.
- **Runtime.** New `game/scripts/world/props/world_groves.gd` (class
  `WorldGroves`): the field, the zones NONE / OPEN / EDGE / STAND, the tree
  chance (0.55 plus 4.0 per field unit above the threshold, starting 0.02
  inside), edge bushes (35 % per cell) and the leading model.
  `world_prop_scatter.gd` gains a "grove" layer: a 6x6 grid per 16 m chunk,
  keys `grove:<chunk>/<gx>,<gy>`, hash domain "props-grove". In stands it
  places trees, in the edge band bushes such as the berry bush. The main layer
  keeps only open ground: no main props, rocks included, inside stands and
  edge bands, as in the chosen mockup. The cover layer keeps its 1.5 m
  clearance from grove trees too. The digest slices are shared helpers now
  (`roll`, `roll_at`, `roll_unit`, `SLOTS`). `world_prop_catalog.gd` reads
  `groves` and `grove_field` (fails closed when a value is missing) and gains
  `pick_kind`, `turns_of` and `model_of`.
- **Tools and evidence.** `game/tests/export_grove_scatter.gd` (headless,
  `Godot --headless --path game --script res://tests/export_grove_scatter.gd
  -- forest,grass,...`) writes `artifacts/forest-composition/scatter_<biome>.json`
  for a 5x3 chunk strip, seed 4242. `tools/blender_pixel/props/grove_overview.py`
  renders `overview_<biome>.png` from it with the real sprites. No game start
  was made.

**Measured** (Sonnet code review, 400 chunks per biome, groves on versus old).
Trees rise strongly, as the chosen mockup implies: forest 728 to 6173, snow
784 to 5501, grass 604 to 3568, stone 140 to 1694. Rocks in the forest fall
from 1431 to 461, because no main props stand inside stands. A point to watch
in the in-game look and in the final performance test before the alpha release
(no performance work now, user rule 2026-09-30).

**Open.**

- The in-world look of the groves: only possible after A4.8 is merged, or with
  a released capture.
- Berry bush cover checks, a look at the new trees in the game world, and the
  `bp_rock_05_bare` re-run (all game starts the user has not released yet).
- Next in this queue: the rock recolour mockup (done 2026-10-04, see
  "Old rocks in the ruins' stone tone" below), the `ground_cover.gd` split,
  the magic cover check; ash crystals take the flame element with the next rock
  build (done 2026-10-04, same section). (Basalt and slag props: built as the volcanic set, next section.)

## 2026-10-03 — Basalt and slag props for the ash fields (user decisions)

Status: **built (eac800dd1, basalt yield 6c8e2e1c8) and merged into main
2026-10-04** by fast-forward on the user's word ("Ja, jetzt in main"; dated
backup bundle of the old main:
`~/Desktop/Duskroot_Archive/2026-10-04_main_before_volcanic_set.bundle`).
Registry status `review`. Next package of the props queue after the groves.
Mockups: `artifacts/volcanic-props/mockup_volcanic_v1.png` and `_v2.png`; built
sheet `sheet_volcanic_built.png`.

**User decisions of 2026-10-03 (each asked with options on the mockups).**

- **All seven candidates are built:** basalt column cluster tall (up to 2.7 m)
  and low, toppled columns with a stump, slag boulder with embers, slag boulder
  cold, slag heap, and the spatter cone with a glowing vent (21 sprites: seven
  models, three turns each).
- **Basalt tone: "the same as in Gaiathyr's attack"**, i.e. his FX band
  `basalt`, sRGB (84, 82, 96), a dark grey with a faint violet cast (second
  tone (70, 68, 82)). It takes the C+ hewn ramp and the ash cap.
- **Ember glow as shown on the mockup.**
- **Mix: the new props replace half of the ash fields' rocks, density
  unchanged.** The volcanic sprites weigh 189 together beside the rocks' and
  crystals' 190. The charred stumps were doubled to weight 8 per turn
  (`tree_props.ASH_WEIGHT`), so about one prop in six there stays a stump (72
  of 451).
- Three real turns per prop (0, 120, 240 degrees), never mirrored, as the
  woodland set.

**User decisions of 2026-10-04 (each asked with options).**

- **Merge: "Ja, jetzt in main".** The volcanic set is in main since 2026-10-04
  (fast-forward; package commits eac800dd1 and 6c8e2e1c8; backup bundle of the
  old main above).
- **Basalt yield: "Basalt".** Dissolved basalt columns (the three basalt
  props: column clusters tall and low, toppled columns with a stump) yield the
  material **basalt** instead of stone; the slag props and all other rocks keep
  yielding stone. Mechanism (6c8e2e1c8): an optional catalogue field `matter`
  on a prop entry (validated with `MaterialRegistry.buildable`), read by
  `MaterialRegistry.prop_yield` for category rock; the `prop_sets.py` spec key
  `matter`; the 9 basalt registry entries carry `"matter": "basalt"`. Checked
  headless: basalt entries yield `{"basalt": n}`, slag `{"stone": n}`, 1107
  props load without errors; a Sonnet review found no consumer that assumes
  stone.
- **Sound: "Ja, leises Knistern + Zischen".** Glowing slag gets a quiet ember
  crackle, the spatter cone a quiet vent hiss. Status: decided, not generated
  and not wired yet (the user generates the sounds from prompts; row in
  `Documentation/audio/sfx-backlog.md`).
- **Next in the props queue: the rock recolour mockup** (the old rocks in the
  ruins' stone tone, mockup first; done 2026-10-04, next section).

**Mechanism.**

- New prop set `volcanic` (sprite prefix `volc`). Set tool
  `tools/blender_pixel/props/volcanic_props.py`, Blender side
  `volcanic_models.py`, built on `model_kit.py` and `prop_sets.py` like the
  ruins and the woodland set. Runtime:
  `game/assets/runtime/world/props/volcanic/` (21 sprites with normal maps, 9
  glow masks, `provenance.json`); source `art/blender/props/volcanic/source/`.
  Registry: 21 `volc_*` entries in `game/assets/registry/biome_props.json`
  (category rock, biome ash only, status review; the nine basalt entries also
  carry `matter: basalt`, see the decisions of 2026-10-04); the registry holds
  1107 props now.
- **Embers.** Cracks in the slag pattern, ember cores and the cone's vent
  floor carry the flat colour EMBER (255, 138, 40). They use the `glow` spec of
  `prop_sets.py` (catalogue `glow_mask`, `glow_strength` 0.8; the mechanism
  from the bare-biome plants, in main). New on top: `"unlit": True` shows the
  glow faces in their flat colour, unshaded. A first try with the crystal mask
  (key colour in the texture) left teal edge pixels and was dropped; the
  crystal mask stays for flat key faces.
- **Seat rule.** Columns and the cone are built from below the ground and cut
  at it; slag lumps have their centres near the ground. Seat check
  (`contour_seat.py --ids volc_`): 18 seated, 3 to check (the slag heap's
  three turns: small loose lumps, not solid), 0 hang.
- **Colliders.** Column clusters and the cone have solids, the heap is not
  solid, the others use the measured footprint.
- **Review and merge.** A Sonnet code review found no blocker; fixed: the
  columns were not cut at the ground, the cone's vent floor was open, magic
  numbers were named, glow only on the ember props. Main was merged into the
  branch (the bare-biome plants are in main since 2026-10-04, 6121f746e); the
  only conflict was the `glow` docstring in `prop_sets.py`; the volcanic
  sprites are byte-identical after the merge. Merged into main 2026-10-04.

**Checks done without a game start:** the catalogue loads headless (1107
props); the seat check above. **Not done at that time (no game start released
by the user):** prop stage size check, cover check, the in-game look, the night
glow. The prop stage size check and the night glow were done 2026-10-04, see
below.

**Open.**

- Closed 2026-10-04: basalt columns stay in the ash fields only ("Nur in der
  Asche"); the question whether they also stand elsewhere is answered.
- The glowing slag's crackle and the cone's hiss: decided 2026-10-04, still to
  generate and wire (audio backlog).
- Done 2026-10-04 (game start released for the prop stage): the prop stage
  size check, all seven volcanic props read at factor 1.00 (the cone 1.01), all
  ok, and the embers glow at night (`artifacts/prop-stage/volcanic_day.png`,
  `volcanic_night.png`, `volcanic_sizes.txt`). Still open: the cover check and
  the in-game look in a real world.
- The basalt rock set for ash cliffs was not part of this package; it was built
  as a terrain change on 2026-10-04, see "Basalt rock set for the ash fields'
  cliffs" below.

## 2026-10-04 — Old rocks in the ruins' stone tone (user decisions)

Status: the recolour is **built (commit 0205b69d0), approved ("Passt, jetzt in
main") and merged into main 2026-10-04**, together with the magic biome's rocks
(commit 18dfb4be1) and the flame crystals, by fast-forward on the user's word
("Ja, alles in main"). Main had moved with the Rifthollow locomotion rework, so
main was merged into the branch `claude/reverent-stonebraker-7154da` first
(merge commit 54b208d96, no conflicts). Backup bundle of the old main
(7469c1d3f): `~/Desktop/Duskroot_Archive/2026-10-04_main_before_rock_tones.bundle`. The in-game look is open (no game start released).
Next in the props queue at that time (user 2026-10-04): the basalt rock set for
the ash cliffs (mockups first); done the same day, see "Basalt rock set for the
ash fields' cliffs" below.
Closes the follow-up
"recolour the existing rocks to the ruins' stone" of world props batch 1 (user
2026-10-01).

**User decisions of 2026-10-04 (each asked with options).**

- **"C: voller Ruinen-Ton"**, on the mockup
  `artifacts/rock-recolour/mockup_rock_recolour_v1.png` (A today, B halfway, C
  the ruins' tone, shown for moss and snow). Where the ruins are blue-grey ("Wo
  Ruinen blaugrau sind"), the old rocks take the ruins' blue-grey stone: the
  rocks `bp_rock_*` and the stone of the snow crystal rocks `bp_crystal_*_snow`,
  under the caps **moss** (grass, forest), **swamp** and **snow**. Rocks under
  **sand** (desert) and **bare** (stone, ash) keep the game's
  stone tones, as the ruins do there.
- **Basalt columns stay in the ash fields only** ("Nur in der Asche"): the open
  point "basalt outside the ash fields" of the volcanic set is closed.
- **The magic biome's rocks get their own sprites** in the ruins' tone with the
  violet moss cap ("Ja, mit violettem Moos"; mockup
  `artifacts/rock-recolour/mockup_rocks_magic_v1.png`). Built 2026-10-04 (see
  "Magic rocks and flame crystals as built" below).
- **The ash fields' crystal rocks take the flame element** (decided
  2026-10-02, "Flammen Element passt für das Aschebiome und die Kristalle";
  applied 2026-10-04, see below).

**Mechanism.** `tools/blender_pixel/props/world_props.py` holds `RUIN_STONE`
(100, 114, 148), the single source of the ruins' stone colour
(`ruin_props.STONE` takes it), and `RUIN_STONE_CAPS` ("moss", "swamp", "snow").
`ruin_stone_ramp` lets a grey rock material keep its luma and take
`RUIN_STONE`'s hue and saturation; plants and crystal glints keep their own
ramp. `cool_stone_ramp` is the light tone that keeps the cool hue (moved from
`prop_sets.hewn_ramp`, which now calls it; the ruins' ramps are unchanged,
checked on 5011 colours). Two corrections during the build: at equal HSV value
the blue read darker than the mockup (now equal luma), and the stone ramp's
light tone turned teal on blue (now the ruins' cool light tone).

**Result.** 127 sprites rebuilt, colour only: alpha, normal maps, crystal
masks, anchors and the registry are unchanged; `provenance.json` hashes
updated. The build was `world_props.py build --only <all rock objects>` (a
render of all 51 rock models, since the worktree had no cached passes), then
`--post-only`. Check picture: `artifacts/rock-recolour/built_rocks_ruin_tone.png`.
Backup of the old sprites (265 files + SHA256SUMS):
`~/Desktop/Duskroot_Archive/2026-10-04_rocks_before_recolour/`.

**Checks done without a game start:** a Sonnet review found nothing beyond two
nits (fixed); the catalogue loads headless (1107 props, 0 errors).

**Magic rocks and flame crystals as built (2026-10-04, commit 18dfb4be1, merged
into main 2026-10-04).**

- **Magic rocks ("Ja, mit violettem Moos").** The magic biome's rocks no longer
  share the stone biome's bare sprites. The three rocks it scatters
  (`MAGIC_ROCKS` = 02, 20, 25) and the ten crystal rocks get their own sprites
  under the magic cap: the ruins' blue-grey stone (`RUIN_STONE_CAPS` now
  includes magic) with the ruins' violet moss cap (`CAPS["magic"]`, colour (98,
  80, 163), cover 0.75). 13 new registry entries `bp_rock_{02,20,25}_magic` and
  `bp_crystal_*_magic` (39 new sprite files with normal maps and crystal
  masks); the 13 `*_bare` entries lose the magic biome. Weights unchanged
  (magic rocks 6, magic crystals 10; stone and ash unchanged, 180 rocks + 10
  crystals each). Registry total 1120 props. Seat check of the new sprites:
  none hangs. Check picture `artifacts/rock-recolour/built_rocks_magic.png`.
- **Ash crystals take flame.** The nine bare crystal rocks with a mask carry
  `crystal_elements` `ash: flame` (through `BIOME_FORCE["ash"]`), so in the ash
  fields their prisms are tinted and lit with the flame element instead of
  staying untinted. This closes the open item "ash crystals take the flame
  element with the next reviewed rock build".
- **Tool changes** (`tools/blender_pixel/props/world_props.py`): `CRYSTAL_CAPS`,
  `MAGIC_CAP`, `MAGIC_ROCKS`; crystals take their biomes from `CAPS` like rocks
  (bare: stone; magic: magic; snow: snow). A partial build (`--only`) that holds
  every prop of a category now writes fresh weights for that category (before,
  a partial build always kept the old `biomes` and `crystal_elements`).
  `RETIRED = [44]`: the removed bush model 44 (2026-10-02) is excluded from the
  job list, where a full build would have turned it into a rock. The line-up of
  `game/tests/capture_props_review.gd` uses `bp_crystal_31_magic` for the magic
  shot and adds `bp_crystal_31_bare` in ash.
- **Checks without a game start:** a Sonnet review without blockers (two points
  fixed: a stale docstring and the review line-up); the catalogue loads
  headless with 1120 props and 0 errors.

**Open.**

- The in-game look of the recoloured rocks, the magic rocks and the flame
  crystals (a game start the user has not released).
- The magic cover check, the `ground_cover.gd` split.
- The basalt rock set for the ash cliffs (user 2026-10-04, mockups first):
  done the same day, see the next section.

## 2026-10-04 — Basalt rock set for the ash fields' cliffs (user decisions)

Status: **built (commit 4169300a9) and merged into main 2026-10-04** by
fast-forward on the user's word ("Gleich, nach Doku + Gedächtnis"). Backup
bundle of the old main:
`~/Desktop/Duskroot_Archive/2026-10-04_main_before_basalt_cliffs.bundle`. A
terrain change, not a prop: it closes the roadmap item "a basalt rock set for
ash cliffs" of the volcanic set and of the props queue.

- **What is built.** The natural cliff walls of the ash fields take a rock set
  of their own, set 6 "basalt" (`TerrainCliffRelief.ROCK["ash"] = 6`), a
  seventh `ROCK_TONES` row `908d9a 807e8c 6f6d7c 55535f 2a2933` (shader
  `terrain_cliff.gdshader`, `rock_tones[35]`) and `TerrainCliffRock.SCALE` 1.5
  like the mountain set. Before, ash walls used the mountain stone set. On
  screen the basalt reads in the tones of the basalt props and Gaiathyr's basalt
  columns. The palette is lighter than those sprite colours on purpose: the
  scene's light darkens dark tones more than light ones (measured on the stage:
  stone mid `8a8794` shows about (114, 100, 105)).
- **User decisions 2026-10-04**, asked on the cliff-stage mockups
  `artifacts/cliff-stage/mockup_basalt_cliffs_v1.png` (A basalt tones on
  today's block form, B column form, C columns with glowing joints, C at
  night): **"A: Blockform"**, and glowing joints **"Nein"**. The column form
  and the ember joints were built switchable for the mockups and removed again
  with their switches (open choices are built switchable, the losers deleted
  after the pick).
- **Fixed on the way.** Ledges of ash cliffs showed the stone tile with green
  moss. A new cover set 9 "ash ground" (`ASH_COVER`, `GROUND["ash"]`, shader
  uniform `ash_cover`) shows the stone tile greyed and without moss, as
  `terrain_top.gdshader` shows the ash ground.
- **Geometry and collision unchanged:** the form size equals the mountain set's,
  so stone and ash walls share their geometry.
- **Tool.** `game/tests/capture_cliff_stage.gd` gains `--ash` (the whole stage
  becomes ash fields). Final captures
  `artifacts/cliff-stage/basalt_{mountain,lowland,low}.png`; regression
  `after_basalt_{mountain,lowland,desert}.png` (other biomes unchanged).
- **Checks.** Cliff stage captures (game start released by the user for the cliff
  stage and the prop stage, 2026-10-04); a Sonnet review without findings beyond
  comment nits. **Not checked in a real world.**

**Open.** The look of the basalt cliffs in a real world (game start not
released). The user handed a terrain generation requirement to the A4.8 water
look session at the same time; that session was told about this cliff change.

## 2026-10-08 — Water plants and props that answer the world (user decisions)

Brief (user 2026-10-08): more ground and world props for a livelier world;
water plants above and under water matter most; built by ourselves after two
references (a 3 x 3 sheet of small pixel meadow plants; a painted sheet of red,
coral-like alien shrubs), the sensible ones picked, the rest spread over
other biomes; Duskroot's art style. References:
`art/references/inspo/props_rocks_foliage/2026-10-08_*.jpg` (third-party
images: shapes only, nothing traced). The package was announced on
2026-10-04 ("water plants under and above water, every water but puddles").

How the references were sorted: the pixel sheet gives the bank plants (reed
stalks, head spikes, blossom spikes, broad leaves) and two meadow plants; the
shrub sheet's shapes (finger tubes, forked branches, stems with caps, bells,
long fronds) read as coral and fit under water in Duskroot tones, its own red
only in the ash fields, its bells in violet in the magic biome.

Decisions on the mock-up `artifacts/water-plants/mockup_water_plants_v1.png`:

- **All four water groups are built**: bank and shallows, floating, submerged
  natural, submerged coral forms; and **all four land plants**: ember shrub
  (ash), bell shrub (magic), yarrow and wild grain (grass, grove).
- **Deep water: "Überall, auch tief"**: submerged plants also stand on deep
  ground, where the water hides them (88 % from 1.3 m of water over a
  pixel); not placed by depth, no change to the water shader.
- **Coral forms only in special waters**: the magic biome, mountain lakes,
  flooded sinkholes and craters.
- **Frozen water**: frosted stalks at the bank (cattail, reed, rush); nothing
  floating, nothing under the ice.
- **Edits**: plants follow the natural water (gone where their spot is
  edited or dry; new edit water stays bare; nothing stored). A growth system
  for dug ponds was not chosen.
- **Glow at night**: bell mouths (anemone soft, bell shrub like the magic
  blossoms), ember shrub tips (as the ember bloom), the lotus's blossom, the
  finger coral's tips.
- **Density** on a map of seed 1 (`artifacts/water-plants/density_v1.png`):
  "Passt so", the mix of habitats "So lassen".
- **Game starts** released for this package: prop stage and targeted
  captures at the water.

Decisions on the props' answers (user 2026-10-08: "für alle Props, auch die
bestehenden und zukünftigen, bei denen es Sinn macht: durchlaufen erlauben
und Reaktion darauf einbauen (wackeln, wippen etc.)"; and on the first game
capture: the props' answer to the water and world physics, the weather, was
missing):

- **Bushes** are walked through but slow a body to 85 %, with a clear swing.
- **Solid props**: tree crowns, cacti and small solid props swing briefly
  when a body runs into them; rocks, ruins and basalt stay rigid, and so do
  stumps and lying logs ("Stämme und Stümpfe starr"; catalogue field
  `rigid`, set for the charred stumps).
- **Every actor** triggers it, a larger body harder.
- **Wind, weather and water** move props, cover and floating leaves
  together (one wind, its gusts, stronger under clouds and in rain; the
  water's swell under water; running water).

Built: `tools/blender_pixel/props/aquatic_props.py` + `aquatic_models.py`
(set `aquatic`, ids `aqua_*`, four turns, never mirrored), the land plants in
`flora_props.py` / `flora_bare.py`, `WorldWaterPlants`, `WorldValueNoise`,
the catalogue's layer `water`, `PropTouches`, `wind_gusts.gdshaderinc`,
`world_prop_afloat.gdshader`. Checked: `test_water_plants.gd`,
`test_prop_touches.gd`, the prop stage (factor 1.00 to 1.01 for all new
plants), captures at a lake shore in clear weather and in rain. Review
tools: `export_water_plants.gd` + `water_overview.py` (map),
`capture_water_plants.gd` (game). Open: the look in the user's play test,
the sounds (sound backlog).

Follow-up 2026-10-09 (the merged state checked in the game, a GIF per
point; `capture_water_plants.gd` gained `--lead`, `--mob`, `--biome`,
`--gap`, a weather list and `>@<prop>` walks, `tools/review_gif.py` joins
the frames):

- **Reactions and wind stay as built** (user: "Passt so" for the strength
  and length of the swing and for the wind per weather, clear 1 / cloudy
  1.5 / rain 1.8).
- **Ponds carry only what fits** (user, on a small pond covered by lily
  pads and an oasis under three lotus leaves): a pond's floating leaves lie
  wholly inside its outline and clear of each other
  (`WorldWaterPlants.fits_pond`); a small pond keeps its bank stalks and
  none or one leaf.
- **Coral forms in deep special water**: left where they are (hidden from
  about 3 m of water); their glow through the water is the visual finish's
  (A8.5).
- **Sounds: natural, dry, close**, four takes per rustle and three per
  knock and plop (`sfx_prop_*`, sfx-master-plan 4.12), approved on the
  listening page; plants on the bed stay silent.
- Not captured: ruins and charred stumps run into (rigid by
  `test_prop_touches.gd`), the magic biome in the world (prop stage
  presets `aqua_magic`, `aqua_magic_special`).

## 2026-10-02 — World props batch 1: ruins and nature fillers (user decisions)

Status: merged into main 2026-10-02 (the user reviewed the density on
in-game captures and gave the word); the props keep status `review` in the
registry.
User decisions of 2026-10-01 (each asked with options) and 2026-10-02,
binding:

- **Scope.** A first batch of new world props from four reference images of
  the user (archived read-only in
  `~/Desktop/Duskroot_Archive/source_models/2026-10-01_world_props_references/`
  with `SHA256SUMS`). They are third-party style and shape references only:
  nothing is copied, traced or shipped. Houses and settlements are out of
  scope. The world should feel fuller, "jedoch nicht übertrieben". The looks
  of the ruins and plants were approved on mockups ("Passt, so bauen").
- **Ruin motifs, all four.** A pillar kit (three heights, each intact /
  chipped / broken / split) with rubble (five pieces); a free-standing
  stone arch; a rune gate on a round paved plaza with crystal pedestals;
  ruined wall pieces (long wall, wall with an arched window, low wall, pier
  with a wall stub).
- **Nature fillers.** Flower clumps (white, red, blue, pink, yellow), ferns
  and leafy plants (two each), round leafy bushes (three sizes). No pond
  clearing (terrain, the A4.8 session's area).
- **3D source.** Everything is self-modelled in Blender from primitives with
  a hard limit of 10,000 triangles per prop (the largest built has 4,858).
  No Meshy credits are spent.
- **Placement.** Both scattered small groups and composed ruin sites on the
  landmark regions reserved for ruins. Density "dezent": a small ruin group
  about every 100 m and one composed site on every ruin landmark region
  (measured: about one site per 325 m). The user reviewed it on a map and
  in-game captures (2026-10-02): the ruins fit ("Passt so"); the plants
  were doubled ("Mehr Pflanzen") to about seven cover plants per 16 m chunk
  in grass, grove and magic, six in forest and four in swamp, round bushes
  about one in four of them.
- **Orientations.** Props stand in different orientations: four real
  rendered turns (0, 45, 90, 135 degrees), never mirrored, so the baked
  light stays true ("Varianz, nicht wie aufgeklebt; Licht und Schatten
  müssen sauber berechnet werden, auch bei den Rotationen"). The rule
  applies to the new props only for now. Wide pieces (gate, arch, walls)
  never stand with their narrow end to the camera, because the 90 degree
  turn reads as a post (user 2026-10-02): their 90 degree sprites stay in
  the stock but are not placed. Pillars, rubble and pedestals use all turns.
- **Biomes.** Ruins stand in every biome, and the stone takes a cap per
  biome like the rocks: moss, swamp moss, snow, sand dust, ash dust, bare.
  Snow caps lie in soft patches (drifts) instead of speckles (user
  2026-10-02). Stone colour: the ruins' own blue-grey in grass, grove,
  forest, swamp and snow; the game's stone tones in stone, desert and ash.
  Every biome gets its props, also biomes generated later (user 2026-10-02:
  "Achte drauf, dass auch wenn die anderen Biome später generiert werden
  (Magie bspw.) dort auch die passenden Props gesetzt werden"). Mechanism:
  the biome table `BIOMES` in `tools/tile_pack/catalog.py` names for every
  biome its `ruin_cap` (a cap of `world_props.CAPS`) and its `cover_density`
  (0.0 means no plants there); `tools/blender_pixel/props/prop_sets.py`
  refuses a build when a biome has no ruin cap or element, or when a biome's
  cover density and its cover props disagree; the game reads the cap from
  the catalogue (`WorldPropCatalog.ruin_cap`), and `RuinSites` hard-codes no
  biome list.
- **Magic biome** (built, not generated yet): ruins in the blue-grey stone
  with a violet moss cap (moss and ivy violet), and own magic plant
  variants with violet leaves and pale blossoms that glow softly like the
  magic cover's tips (catalogue fields `glow_mask`, `glow_strength`).
  Approved on mockups ("Passt, so bauen"). Ten of the twelve plants grow
  there (not the red and yellow flowers). The blue flower grows there in
  two variants that share its weight (user 2026-10-02, "Baue beide ein"):
  with pale blossoms, and with the violet moss settled on its blossoms.
- **Bare biomes.** Stone, snow, desert and ash get no plants from this
  package (cover density 0.0 there).
- **Glow.** Rune glyphs and pedestal crystals glow in the element of the
  biome (the existing crystal mask and element tint of the prop shader; ash
  glows in flame). The ash fields' element is flame for the rocks' crystals
  too (user 2026-10-02: "Flammen Element passt für das Aschebiome und die
  Kristalle"; `world_props.BIOME_FORCE`): they take the tint since the rock
  build of 2026-10-04 (built on the branch, see "Old rocks in the ruins' stone
  tone").
- **Protection.** Ruins are protected: the catalogue category `ruin` yields
  no matter, and every piece blocks terrain edits under its foot (the plaza
  under exactly its paved disc). Scattered props keep clear of the ruins,
  trees by a crown's width more; no ruin piece stands in the spawn clearing.
- **Rubble sits in the ground.** The five rubble pieces follow the seat rule
  for low props (the cover session's seat check
  `tools/blender_pixel/props/contour_seat.py`, plan approved by the user
  2026-10-02): their blocks are built deeper than the ground line and cut
  there, so no tilted block hovers on hard ground.
- **The rune gate is decoration now** and is recorded as the place of the
  later rift sites; it has no function. A portal that does something is
  gameplay and stays the user's decision; the Ancients stay teased only.
- **The plaza is paving.** The ground cover stays off it by the cover's
  paving rule (`GroundCoverProps.PAVED_GROUP`, commit `8cc04007`).
- **Sound.** The glowing parts get a quiet hum: one hum for all biomes
  (user 2026-10-02). It is a row in the sound backlog and is generated only
  after the user's release. Steps on the plaza sound like stone: a follow-up
  task in the sound backlog (user 2026-10-02), not part of this package.
  Done 2026-10-02: `GroundSurface.at` answers stone on paving
  (`GroundCoverProps.on_paving`), after water and a structure plate or floor
  and before a built terrain material and the biome, so the steps and
  landings of the player and of every mob and the player's sit, rise and
  skid sounds use the existing stone takes on the plaza; no new sound.
  The paving is bare stone for the feet in every way (user 2026-10-02): the
  puff under a foot is stone dust there, not the biome's colours
  (`Footfalls.ground_colours`), and paving is never trudged: on the plaza in
  snow and swamp the player and the mobs walk at full speed in their plain
  gait (`WorldGait.on_paving`, the one test all three use).
- **The plaza in deep snow** lies in a shallow hollow: the snow layer ends
  just outside the paving (user 2026-10-02: "Passt so").

How it is built: `tools/blender_pixel/props/` (`model_kit.py`,
`prop_sets.py`, `ruin_props.py`, `ruin_models.py`, `flora_props.py`) models
the sets in Blender and renders them in the C+ look; `RuinSites`
(`game/scripts/world/props/ruin_sites.gd`) places the ruin sites and groups
as pure functions of world seed and natural terrain; the plants stand on the
scatter's cover layer. Details and commands:
[docs/pipeline/README.md](../../../docs/pipeline/README.md#self-modelled-prop-sets-ruins-and-flora-2026-10-02-review-pending),
progress log [world-props-batch1.md](../../progress/world-props-batch1.md).

Follow-ups after this package: recolour the existing rocks to the ruins'
stone (user 2026-10-01; mockup first; done 2026-10-04, see "Old rocks in the
ruins' stone tone" above; the magic rocks and flame crystals followed the same
day), and fitting plants for
the bare biomes stone, snow, desert and ash (user 2026-10-02; built, see the
next section).

## 2026-10-02 — Plants for the bare biomes: stone, snow, desert, ash (user decisions)

Status: merged into main 2026-10-04 (the user reviewed the density on
in-game captures and gave the word); registry status `review`. Follow-up of
world props batch 1. User decisions of
2026-10-02 (each asked with options), binding:

- **Kinds, four per biome** (all sixteen proposed kinds were chosen).
  Stone: alpine flower clump (pale star blossoms, felt leaves), houseleek
  rosettes (green domes with red tips, one flower stalk), mountain grass
  tussock, dwarf heath (violet blossoms). Snow: snowdrop clump, frost fern
  (rime tips), winterberry twigs (bare, red berries), frosted seed stalks.
  Desert: barrel and column cacti (one kind, two models), agave, dry thorn
  bush, desert flower (a succulent with red and yellow blossoms). Ash: ember
  bloom, fireweed (magenta spikes), ember mushrooms (dark caps over glowing
  gills), ash rose (a grey-violet rosette).
- **Look** approved on mockups ("Passt, so bauen"): boards per biome with
  the player as the size reference, both dust variants, turns and a
  simulated night (`artifacts/bare-biome-plants/`, built from the
  `--review-only` sprites; nothing stood in the runtime folder before the
  approval).
- **Glow: one faintly glowing detail per biome**, in the plant's own colour
  (catalogue `glow_mask`, `glow_strength`, the magic blossoms' mechanism):
  ember bloom and ember mushrooms 0.5, the frost fern's rime tips 0.25, the
  alpine flower's and the desert flower's blossoms 0.15 (the magic blossoms
  glow with 0.4).
- **Every plant carries its biome** ("Alle mit Auflage"): snow on the snow
  plants, sand dust in the desert, ash dust in the ash fields (the ruins'
  caps, on the up faces; blossoms and glowing parts stay free); stone has no
  cap. The clean variants shown on the mockups were not built.
- **Density, staggered**: stone and snow denser than desert and ash. First
  `cover_density` 0.06 and 0.04; on in-game captures the user doubled it
  (2026-10-04, "Verdoppeln") to 0.12 and 0.08 (grass has 0.14, which counts
  as about 2.2 standing plants per 16 m chunk; the bare biomes counted 0.5
  to 1.4 before the doubling).
- **Stone plants' foot**: houseleek, dwarf heath and alpine flower hold
  their leaves a little above the hard ground and stand in a patchy pebble
  ring (41 to 71 % of the foot covered in the cover check). Left as it is
  (user 2026-10-04): leafy plants are judged like the bushes, the 50 % gate
  and the seat rule are for hard-based props.
- **Distribution**: all kinds of a biome equally frequent (the two cactus
  models share their kind's weight).
- **Collision**: only the cacti are obstacles, like the round bushes; every
  other new plant is walked through like the flowers and ferns. The cacti do
  not sway in the wind.
- Four real turns each, never mirrored; self-modelled in Blender, far below
  the limit of 10,000 triangles (largest: 1,004).

How it is built: `tools/blender_pixel/props/flora_bare.py` (tables and
builders; `flora_props.py` builds the flower clumps and rosettes among them
with its own builders), the new part `lathe` in `model_kit.py`
and `split_end` (stems and twigs are the trees' `limb` through two points), and two prop table fields in `prop_sets.py` (`dusted`,
`glow`). A plant colour must not lie in the glow key's edge range (cyan to
teal): such faces count as the blended edge of a glow face and lose their
colour; `flora_props.py` refuses the build. Log:
[bare-biome-plants.md](../../progress/bare-biome-plants.md).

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
