---
paths:
  - "tools/blender_pixel/**"
  - "art/**"
  - "docs/pipeline/**"
  - "game/assets/**"
  - "game/scripts/entities/**"
  - "game/scripts/gameplay/**"
  - "game/scripts/presentation/**"
---

# Art and creature rules (binding)

Moved here from the former `AGENTS.md` (2026-10-06). Which figures already meet
a rule is state and lives in `STATE.md` and `docs/pipeline/README.md`.

## Character pipeline (2026-09-24)

The only character and asset production path is the Blender pixel pipeline:
canonical brief `docs/pipeline/DUSKROOT_BLENDER_PIXEL_PIPELINE.md`,
implementation state and decisions in `docs/pipeline/README.md`, tools in
`tools/blender_pixel/`. The binding player character is `rifthollow` (master
`art/blender/characters/rifthollow/rifthollow_master.blend`, runtime under
`game/assets/runtime/characters/rifthollow/`, exported by
`tools/blender_pixel/godot_export.py`). The old `duskroot_default` player and
the old pipelines (PixelLab, Asset Lab generation, Sprite-Fusion,
`tools/animation_pipeline`) are archived (external backup
`~/Desktop/Duskroot_Archive/2026-09-24_old_player_character_and_pipelines.zip`).
Choose and document an individual frame count per animation from its motion
phases; explicit user counts win.

## Integration gates

Before any integration: a fresh technical PASS, individually resolved visual
REVIEWs, original-size, nearest-neighbour and playback evidence for every
required direction, exact hashes, an authorized scope, and a verified dated
backup outside `game/`. Any changed input invalidates its review. A missing
clip fails closed. Do not introduce duplicate Godot resource imports or UIDs
and do not bulk-delete directories. A new skill or passing headless tests do
not authorize swapping active art.

## Direction rule (amended 2026-09-24)

The player and every Blender-rebuilt creature render and face all eight
directions through `OctantFacing` (W+D faces north-east, hysteresis near
octant boundaries). Directional actors not yet rebuilt through the Blender
pipeline keep the four-direction `CardinalFacing` rule (analog: dominant axis
with hysteresis). `CardinalFacing` also owns the camera yaw and the
world/screen conversion.

## Locomotion quality rule (user 2026-10-01)

The reference is Sylvaroth's reworked locomotion (`docs/pipeline/README.md`,
"Locomotion" and "Ground contact"). Everything that walks and is built or
rebuilt through the Blender pipeline (every Ancient, mob and player character)
moves at the world's 100 ms beat with gaits authored as functions of time, has
start and stop transitions, turns in steps so that a foot never turns or
slides on the ground, and exports its motion data with the sprites (`feet_m`,
`travel_m`; `tools/blender_pixel/creature_motion.py`). In the game its feet
stay planted and each foot has its own ground contact (`ActorFeet`,
`Footfalls`). Every future mob, character and Ancient meets this from its
first version. Existing figures are reworked figure by figure, each in its own
session with its own review, on the shared foundation (step planner
`tools/blender_pixel/creature_gait.py`, `GaitWalker`, `GaitMotion`; workflow
and quality gates in the skill `duskroot-blender-sprites` section 4D).

Decided for all mobs (user 2026-10-02): the body steps on with each pose (no
gliding); open choices are built switchable and the losers deleted after the
user's pick. Whether a figure stands on one pivot in every direction is asked
per figure. The player's figure is drawn on the body, which the camera
follows, and its feet's ground contact keeps the planned spots (user
2026-10-04).

## World contact rule (user 2026-10-01)

Every existing and future mob, Ancient and player character, with all their
abilities, meets the world by one rule (plan and state in
`Documentation/plan/creatures.md` §8.2):

- The body stands in the world through `ActorContact`: ground also under rift
  edits, steps hopped, drops fallen, wading, trudging and lava by the player's
  rules, knockback, terrain-edit occupancy by its real radius.
- Every stride, landing and footfall is shown and heard through `Footfalls`:
  surface sound, dust, splash, prints, tremor.
- Every ability is a blow resolved by `WorldImpacts`: damage and knockback for
  the player and creatures in reach, the cover scarred, props rocking, water
  and lava answering, a heavy blow's dent in the terrain as the world actor,
  never on a plot.

New mobs and abilities use these three; no creature brings its own copy. Mobs
do not strike each other on purpose: they hold a blow while another creature
stands in it and then circle to a free side (`BlowHold`), so nobody blocks for
good. A creature hit by anyone but the player flinches and goes on with what
it was doing; only the player's blow turns it on the player. The player is
thrown back only by a hard blow; a light one nudges a step beside the hurt
gesture (user 2026-10-02).

## Post-processing (user 2026-09-26)

The Duskroot full-frame filter is removed completely. It is rebuilt later as
proper post-processing, never as a UI overlay; requirements in
`Documentation/domains/art-and-presentation/post-processing.md`.
