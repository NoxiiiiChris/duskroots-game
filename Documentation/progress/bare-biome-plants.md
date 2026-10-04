# Plants for the bare biomes — stone, snow, desert, ash (2026-10-02)

Branch `claude/gracious-panini-599ed5` (worktree
`.claude/worktrees/gracious-panini-599ed5`), from main `51863444`. Follow-up
of [world props batch 1](world-props-batch1.md) (user 2026-10-02: "fitting
plants per biome as a follow-up package with mockups first"). Decisions
(binding):
[prop-and-ground-decisions.md](../domains/art-and-presentation/prop-and-ground-decisions.md#2026-10-02--plants-for-the-bare-biomes-stone-snow-desert-ash-user-decisions);
build tools and commands:
[docs/pipeline/README.md](../../docs/pipeline/README.md#self-modelled-prop-sets-ruins-and-flora-2026-10-02-review-pending).

Status (2026-10-04): **merged into main** on the user's word, after the
in-game checks and the user's density review on in-game captures (see
[Verification](#verification-2026-10-02)).

## Decisions (user, 2026-10-02)

| Topic | Decision |
|---|---|
| Kinds | All sixteen proposed kinds, four per biome. Stone: alpine flower, houseleek, mountain grass, dwarf heath. Snow: snowdrop, frost fern, winterberry twigs, frosted seed stalks. Desert: barrel and column cacti (one kind, two models), agave, dry thorn bush, desert flower. Ash: ember bloom, fireweed, ember mushrooms, ash rose |
| Glow | One faintly glowing detail per biome in the plant's own colour: ember bloom and ember mushrooms (0.5), frost fern tips (0.25), alpine flower and desert flower (0.15) |
| Density | Staggered, stone and snow denser than desert and ash: first `cover_density` 0.06 / 0.04; on in-game captures (2026-10-04) the user doubled it to 0.12 / 0.08 ("Verdoppeln"); by the count below that is about 1 to 1.7 standing plants per chunk in stone, snow and ash against 2.2 in grass (the desert sample of 12 chunks counted high: 1.4 before the doubling) |
| Stone plants' foot | The leaves of houseleek, dwarf heath and alpine flower stand a little above the hard ground, a patchy pebble ring grows round the foot (41 to 71 % covered): left as it is (user 2026-10-04), like the bushes; the cover check's 50 % gate is for hard-based props |
| Biome cap on the plants | Shown in both variants on the mockups; decided "Alle mit Auflage": snow, sand dust and ash dust on the plants of those biomes (stone has no cap). The clean variants were not built |
| Distribution | All kinds of a biome equally frequent |
| Look | Approved on the mockup boards ("Passt, so bauen") |
| Collision | Only the cacti are obstacles; every other new plant is walked through |
| Game starts | Released for this package (prop stage, cover check per biome, density captures); the rule "no game starts for testing" stays otherwise |

## What was built

- **Tools** (`tools/blender_pixel/props/`): `flora_bare.py` (new: colours,
  kinds per biome, glow, dust, the builders of the shapes no builder of
  `flora_props.py` covers); `flora_props.py` builds the new flower clumps
  and rosettes with its own builders (a stem colour for `flowers`, a tip of
  its own colour for `rosette`) and refuses flat colours in the glow key's
  edge range; `model_kit.py` gained the part `lathe` (cacti, mushroom
  caps, seed heads) and `split_end` (a blade's tip
  as a part of its own); `prop_sets.py` gained the prop table fields
  `dusted`, `dust_free` and `glow`; its contact sheet moved to
  `prop_sheet.py` (the file had reached 600 lines).
  `tools/tile_pack/catalog.py`: cover densities of the four biomes.
- **Source** (Git LFS): `art/blender/props/flora/source/flora_split.glb` now
  holds 29 objects (17 new, 252 to 1,004 triangles each); hash in
  `art/blender/SOURCE_MODELS.md`.
- **Runtime art**: 68 new catalogue entries (17 models in four turns) in
  `game/assets/runtime/world/props/flora/`, status `review`, on the scatter's
  cover layer; five of the models with a glow mask. The 92 existing flora
  entries and their sprites are unchanged (the whole-set build wrote them
  byte-identical; dated backup of the folder and the registry with
  `SHA256SUMS` in
  `~/Desktop/Duskroot_Archive/2026-10-02_flora_before_bare_biome_plants/`).
- **Review tool**: `game/tests/capture_prop_stage.gd` gained the presets
  `flora_stone`, `flora_snow`, `flora_desert`, `flora_ash`, each on its
  biome's own ground.

Two findings on the way:

- A plant colour between cyan and teal (hue 0.425 to 0.59, saturation above
  0.3) counts in `prop_sets.passes` as the blended edge of a glow face (the
  crystal key colour) and takes a neighbour's colour: the first frost fern
  and agave came out grey. Their colours now lie beside the range (the C+
  look leans every green towards teal anyway), and `flora_props.py` checks
  every flat colour before a build.
- Thin parts that cross each other (stalks, twigs, narrow fronds) turn into
  dark lines in the C+ look (every pixel has a depth jump to its neighbour).
  The plants are built from few, wide parts.

## Verification (2026-10-02)

- Whole-set build `flora_props.py build`: passes the cover guard
  (`prop_sets.check_cover`: every biome's density and cover props agree);
  `git status` shows no change to any existing flora sprite.
- Registry: 160 flora entries; stone, snow, desert and ash each carry their
  four kinds with equal weights (the two cactus models share one kind's
  weight).
- Seat: the seat check (`contour_seat.py`) skips the cover layer, so the
  cacti, the only hard-based plants, were measured with its functions: six
  of the eight sprites seated (median 0.7 to 2.4 cm), two borderline (upper
  quartile 4.9 cm against the 4.5 cm limit, where two bodies meet). The
  first models had a narrower foot and hung 3.6 to 8.5 cm up; the bodies now
  meet the ground at full width. The leafy plants measure 3 to 11 cm like
  the round bushes (leaves stand above the ground; the seat rule is for
  hard-based props).

- Prop stage size check (presets `flora_stone`, `flora_snow`,
  `flora_desert`, `flora_ash`; game start released by the user): factor 1.00
  to 1.02 for all 17 models (the player reads 1.74 m); the glowing parts
  show in the night shots.
- Sonnet code review of the diff: no defect; fixed from it: `prop_sets.py`
  split (contact sheet), a clearer cap test, `dust_free` documented, guards
  in `split_end` and for a kind's shared weight, the frost fern's dark green
  moved further from the glow key's range (its four sprites re-rendered),
  one shared flat colour table with a name clash check.

In-game runs with a world start (2026-10-04, on the branch with main merged
in; they need a calm machine: a start in stone, snow or ash failed on the
10 s start fail-safe at a load of 5 and more):

- Cover check per biome (`capture_cover_props.gd`, `COVER_BIOMES=<biome>
  COVER_ONLY=<the kinds' first turns>`): snow 4 of 4 (foot 79 to 100 %),
  desert 5 of 5 (90 to 100 %), ash 4 of 4 (71 to 93 %), nothing grows
  through any plant. Stone 3 of 4: alpine flower 71 %, mountain grass 53 %,
  houseleek 52 %, dwarf heath 50 % (fails the 50 % gate); an earlier run on
  another spot gave 41 to 66 %, the pebbles lie in patches. Accepted by the
  user for these leafy plants (see Decisions).
- Prop stage after the merge of main: factor 1.00 to 1.02 for all 17.
- `tools/check.py`: passes (import, 41 terrain checks).
- Plants per 16 m chunk of a biome's ground round the spawn, counted in the
  running world with a scratch capture (deleted afterwards), at the first
  densities: stone 0.86, snow 0.62, desert 1.40, ash 0.49; grass counts 2.24
  with the same counter (the "about seven" of batch 1 are candidates before
  the clearance to main props and the ground tests). The user doubled the
  four densities on these captures (`artifacts/bare-biome-plants/world_*`).
  In snow the plants stand in the snow layer like the rocks and reach out
  of it.
- The doubled densities are a change of four table values; no sprite
  changed (whole-set post: byte-identical) and no in-game run was repeated
  for them.

## Open points

- The cacti changed after the mockup approval (full-width foot for the seat
  rule) and the frost fern's dark green moved by a few steps: reported to
  the user; the in-game captures show the final sprites.
- Sound (per-phase audio check, user 2026-10-02): nothing built; a plant
  rustle and an ember crackle at the glowing ash plants are open rows in the
  sound backlog.
- One limb part (user 2026-10-04, "Jetzt erledigen", then "Passt, einbauen
  und mergen" on a before/after board): the package first had a straight
  two-point part of its own beside the trees' `model_kit.limb` (a tube
  through any number of points). It is gone; the stems, stalks and twigs of
  seven plants (snowdrop, winterberry, seed stalks, thorn bush, column
  cactus, desert flower, fireweed) are `limb` through two points (helper
  `stick` in `flora_bare.models`, its ring spin seeded by the piece's name
  so the plant's own random sequence stays). The ring stands turned
  differently, so their sprites were rendered again: same silhouettes, 2 to
  41 % of the pixels differ in shading. Backup of the first sprites:
  `~/Desktop/Duskroot_Archive/2026-10-04_flora_before_limb_rerender/`. All
  other flora sprites stayed byte-identical; prop stage 1.00 to 1.02 and
  `tools/check.py` pass on the new sprites; the cover check was not run
  again for them (their feet and sizes are unchanged).
- Cleaner than the colour guard, not done (it is the ruins' path and needs
  their sprites byte-identical as proof): limit the key-edge step in
  `prop_sets.passes` to props that have glow key faces.
- `contour_seat.py` checks the main layer only; a `--layers` option would
  let it check the cover layer's hard-based plants (the cacti).
- Props keep status `review` in the registry.
