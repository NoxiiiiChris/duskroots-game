# World props batch 1 — ruins and nature fillers (2026-10-01/02)

Branch `claude/funny-meitner-fd2c73` (worktree `.claude/worktrees/funny-meitner-fd2c73`).
Decisions (binding):
[prop-and-ground-decisions.md](../domains/art-and-presentation/prop-and-ground-decisions.md#2026-10-02--world-props-batch-1-ruins-and-nature-fillers-user-decisions);
placement and gate rule: [plan/world.md §3.2](../plan/world.md) (row "World
props batch 1"); build tools and commands:
[docs/pipeline/README.md](../../docs/pipeline/README.md#self-modelled-prop-sets-ruins-and-flora-2026-10-02-review-pending).

Status (2026-10-02): **merged into main** on the user's word, after the
user's density review on a map and in-game captures. The user then looked at
the merged state in the running game (2026-10-02, plants at the doubled
density and the ruins): "Hat alles gepasst." Follow-ups: see
[Open points](#open-points).

## Scope (user, 2026-10-01)

A first batch of new world props from four reference images of the user
(archived read-only in
`~/Desktop/Duskroot_Archive/source_models/2026-10-01_world_props_references/`
with `SHA256SUMS`; style and shape references only). Houses and settlements
are out of scope. Looks approved on mockups ("Passt, so bauen").

- Ruins: a pillar kit (three heights, each intact / chipped / broken / split)
  with rubble (five pieces); a free-standing arch; a rune gate on a round
  paved plaza with crystal pedestals; wall pieces (long wall, wall with an
  arched window, low wall, pier with a wall stub).
- Nature fillers: flower clumps (white, red, blue, pink, yellow), ferns and
  leafy plants (two each), round leafy bushes (three sizes). No pond
  clearing (terrain, the A4.8 session's area).
- Self-modelled in Blender from primitives, at most 10,000 triangles per
  prop (largest built: 4,858). No Meshy credits spent.

## Decisions (user)

| Date | Topic | Decision |
|---|---|---|
| 2026-10-01 | Placement | Scattered small groups and composed ruin sites on the landmark regions reserved for ruins |
| 2026-10-01 | Biomes and stone | Ruins in every biome; the stone takes a cap per biome like the rocks (moss, swamp moss, snow, sand dust, ash dust, bare). Blue-grey stone in grass, grove, forest, swamp and snow; the game's stone tones in stone, desert and ash |
| 2026-10-01 | Orientations | Four real rendered turns (0, 45, 90, 135 degrees), never mirrored, so the baked light stays true; new props only for now |
| 2026-10-01 | Glow | Rune glyphs and pedestal crystals glow in the biome's element (existing crystal mask and element tint; ash glows in flame) |
| 2026-10-01 | Protection | Category `ruin` yields no matter; every piece blocks terrain edits under its foot |
| 2026-10-01 | The gate | Decoration, recorded as the place of the later rift sites, no function; a portal that does something is gameplay and stays the user's decision; the Ancients stay teased only |
| 2026-10-01 | Density | "Dezent": a small ruin group about every 100 m, one composed site on every ruin landmark region, about four cover plants per 16 m chunk in the green biomes, round bushes about one in four of them; final numbers tuned by the user on in-game captures before any merge |
| 2026-10-01 | Sound | The glowing parts get a quiet hum; a row in the sound backlog, generated only after the user's release |
| 2026-10-01 | Follow-up | Recolour the existing rocks to the ruins' stone (mockup first). Done 2026-10-04: "C: voller Ruinen-Ton" under the caps moss, swamp and snow; merged into main 2026-10-04, with the magic rocks and flame crystals of the same day, see [prop-and-ground-decisions.md](../domains/art-and-presentation/prop-and-ground-decisions.md#2026-10-04--old-rocks-in-the-ruins-stone-tone-user-decisions) |
| 2026-10-02 | Wide pieces | Gate, arch and walls never stand with their narrow end to the camera (the 90 degree turn reads as a post); their 90 degree sprites stay in the stock but are not placed; pillars, rubble and pedestals use all turns |
| 2026-10-02 | Later biomes | Every biome gets its props, also biomes generated later; the biome table names each biome's `ruin_cap` and `cover_density`, the build refuses a biome without them, the game reads the cap from the catalogue |
| 2026-10-02 | Magic biome | Built, not generated yet: blue-grey ruins with a violet moss cap; own plant variants (violet leaves, pale blossoms that glow softly); ten of the twelve plants grow there (not the red and yellow flowers); approved on mockups |
| 2026-10-02 | Bare biomes | Stone, snow, desert and ash get no plants from this package (cover density 0.0); fitting plants are a follow-up package, mockups first |
| 2026-10-02 | Snow caps | Soft patches (drifts) instead of speckles |
| 2026-10-02 | Plaza in deep snow | Lies in a shallow hollow, the snow layer ends just outside the paving: "Passt so" |
| 2026-10-02 | Blue magic flower | Both variants are built and share the flower's weight: pale blossoms, and the violet moss settled on the blossoms ("Baue beide ein") |
| 2026-10-02 | Hum | One hum for all biomes; generated only after the user's release |
| 2026-10-02 | Density review | On a map of seed 1 and in-game captures: the ruins fit ("Passt so"); "Mehr Pflanzen": the cover density doubled (grass, grove and magic 0.14, forest 0.12, swamp 0.08: about seven plants per 16 m chunk, six in forest, four in swamp) |
| 2026-10-02 | Ash crystals | The ash fields' element is flame for the rocks' crystals too ("Flammen Element passt für das Aschebiome und die Kristalle"); they take the tint since the rock build of 2026-10-04 (merged into main 2026-10-04) |
| 2026-10-02 | Stone steps on the plaza | Yes, as a follow-up task in the sound backlog, not in this package |
| 2026-10-02 | Rubble seat | The five rubble pieces sit in the ground like the rocks (plan approved by the user in the cover session): blocks are built deeper than the ground line and cut there, the fallen shaft sinks with its far end; proven with the seat check `tools/blender_pixel/props/contour_seat.py` (the cover session's tool and rule) |

## What was built (2026-10-02)

- **Tools** in `tools/blender_pixel/props/`: `model_kit.py` (shared modelling
  kit; `furniture_props.py` uses it, its GLB is byte-identical),
  `prop_sets.py` (shared build steps, biome guards, contact sheet),
  `ruin_props.py` (prop table, patterns), `ruin_models.py`, `flora_props.py`;
  `world_props.py` gained the ash and magic caps (ruins only) and a `look`
  hook in `stylise`. `tools/tile_pack/catalog.py`: `BIOMES` gained `ruin_cap`
  and `cover_density`.
- **Sources** (Git LFS): `art/blender/props/ruins/source/ruins_split.glb`
  (29 objects, at most 4,858 triangles each) and
  `art/blender/props/flora/source/flora_split.glb` (12 objects, at most 3,360
  triangles); hashes in `art/blender/SOURCE_MODELS.md`.
- **Runtime art**: `game/assets/runtime/world/props/ruins/` (637 catalogue
  entries: 25 props, seven caps, up to four turns) and
  `game/assets/runtime/world/props/flora/` (92 entries: 12 plants in four
  turns plus 11 magic variants in four turns, the blue flower in two); all with status `review` in
  `game/assets/registry/biome_props.json`. The ruins carry no scatter
  weights; the plants stand on the scatter's cover layer, in its own hash
  domain, so the trees, rocks and bushes of existing worlds stay where they
  are.
- **Game code**: `RuinSites` (`game/scripts/world/props/ruin_sites.gd`, new)
  places four site layouts (gate plaza, pillar court, wall ruin as the far
  corner of a house, arch) as pure functions of world seed and natural
  terrain. A site stands on the nearest spot within 24 m of its region's
  rolled centre where its pieces find open level ground; sites turn in 45
  degree steps; a paved site needs a flat disc and gives way to another
  layout where none is near. Scattered groups of one or two pieces, one
  rolled per 24 chunks, stand on the nearest open spot of their chunk;
  scattered props and finds keep 7 m clear of a site's centre and 2.2 m of
  any ruin piece, trees 2.5 m more (their crown would hang over the ruin).
  No ruin piece stands in the spawn clearing (5 m round the spawn anchor,
  the scatter's own rule). A piece blocks terrain edits under its foot; the
  plaza protects exactly its paved disc (3.7 m radius). `terrain_landmarks.gd` gained read-only helpers (`_rolls`,
  `ruin_centre`, `RUIN_REACH` 32 m); `site()` returns the same values as
  before and the terrain is unchanged (agreed with the A4.8 session).
  `world_prop_field.gd` places the ruin pieces per chunk (ruins block edits);
  `world_prop_scatter.gd` and `world_prop_catalog.gd` gained the catalogue
  fields `mirror`, `colliders`, `flat`, `glow_mask`, category `ruin` and
  `ruin_cap` per biome (one contact shadow per leg);
  `cover/ground_cover_props.gd` reads every contact shadow of a prop. The
  plaza is paving: the ground cover stays off it (the cover session's paving
  rule, commit `8cc04007`, `GroundCoverProps.PAVED_GROUP`).
- **Review tools**: `game/tests/capture_ruin_sites.gd` (`-- [seed,...]
  --stats` counts sites and groups round the spawn; without `--stats` the
  nearest site of each layout and the nearest groups in the real game at
  three times of day; `-- --stage=<biome>` every site layout composed on
  level ground of the biome, with the gate's collision probe),
  `capture_cover_props.gd` (also tests the ruins' first turn per biome and
  paving), `capture_prop_stage.gd` (presets `ruins`, `ruins_gate`,
  `ruins_walls`, `ruins_turns`, `flora`).

## Verification (2026-10-02)

- Prop stage size check: factor 0.99 to 1.01 for every tested ruin and plant
  (the player reads 1.75 m).
- Real game, seed 1: all four site layouts and three groups stand; the gate
  passage is free and its legs solid (collision probe) in grass, desert, snow
  and stone; no cover grows through the plaza in grass, desert, snow and
  stone.
- Survey over seeds 1, 2, 3 on a 1.4 km square: 19 to 21 standing sites of 23
  to 26 ruin regions (about one site per 325 m), 36 to 67 groups on a 656 m
  square (about one per 100 m).
- Stage captures (`--stage=<biome>`) for grass, desert, snow, stone, swamp,
  ash and magic (shown on the spawn's ground): every layout stands, the gate
  probe reads passage free, leg blocked in each.
- Seat check: `contour_seat.py --ids ruin_rubble --strict` exits 0 (140 of
  140 rubble sprites SEATED; before the seat 98 hung and 42 were borderline,
  three failed the stone cover check at 30 to 45 % foot).
- Three Sonnet code reviews, findings fixed (second round: ruin pieces keep
  the spawn clearing free, the plaza protects exactly its paved disc, cover
  guard runs before anything is written, a blue blossom takes the magic moss
  cap only in its own variant, collider sizes named at the models; third
  round: the edit protection follows a footprint that lies beside the anchor
  (the pier's wall stump), a whole-set build keeps the imports of unchanged
  sprites, a set's registry entries keep one sorted block).
- After the rubble seat and the hum (2026-10-02, evening): the stone cover check of all 20 bare rubble variants and the plaza passes
  (foot 55 to 89 %, through 0 %; before the seat three failed at 30 to 45 %),
  the rubble's first turns and the plaza pass in grass, snow, desert, ash and
  swamp (foot 86 to 100 %), the prop stage reads factor 1.01 for the rubble,
  arch, gate and both blue magic flowers, and in the real game (seed 1) the
  hum loop runs at the gate site and at no other site or group.
- The hum of the glowing parts: one event `sfx_mys_ruin_hum`, signed off by
  the user, played by `RuinSounds` at the nearest glowing piece (sound
  backlog, done log).
- The user looked at the merged state in the running game (2026-10-02, late
  evening; plants at the doubled density, ruins): "Hat alles gepasst."
- Stone steps on the plaza (follow-up, 2026-10-02): a headless check on the
  gate site, composed as `capture_ruin_sites.gd --stage` does, in grass and
  in snow: `GroundSurface.at` answers stone at the plaza's centre and at
  eight points 0.2 m inside its rim, the biome's surface (grass, snow) at
  eight points 1 m outside it, and the ground's own surface again when the
  plaza is hidden; the stone step and the stone sit, rise and skid events
  build. After the user's two decisions (stone dust, no trudging on paving)
  the same check in grass, snow and swamp: on the plaza the gait is plain
  and the speed factor 1.0 (0.85 on the snow and mud beside it), the puff
  colours are the stone pair, and the player standing on it reads the plain
  gait; 1 m outside nothing changed. Two Sonnet code reviews, no bug; one
  comment extended.
- Known cost, left for the final performance test
  ([performance.md](performance.md)): the search for a site's ground reads a
  few hundred terrain cells on the main thread once per site (measured 45 to
  110 ms under machine load, cached afterwards).

## Open points

- Follow-ups: the recolour of the existing rocks to the ruins' stone is done
  (2026-10-04, merged into main; see
  [prop-and-ground-decisions.md](../domains/art-and-presentation/prop-and-ground-decisions.md#2026-10-04--old-rocks-in-the-ruins-stone-tone-user-decisions));
  the plants for stone, snow, desert and ash are built as their own package
  ([bare-biome-plants.md](bare-biome-plants.md)).
- Stone steps on the plaza are done (2026-10-02), with two user decisions
  on what showed on the way: the puff under a foot is stone dust on the
  paving, and paving is never trudged (snow and swamp: plain gait, full
  speed). Left as it is: a foot on a structure plate or floor still throws
  up the colours of the ground below (`Footfalls.ground_colours` knows no
  plates), and the gait changes at the plaza's rim from one step to the
  next, as at a plate's edge. For the final performance test: the paving
  test walks the paved props per call (per footfall, and per frame for an
  actor in snow or swamp).
- Six of the 20 bare rubble sprites stand at 55 to 64 % foot in the stone
  cover check: over its 50 % gate, under the props queue's 65 % target.
