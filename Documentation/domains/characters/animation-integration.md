# Duskroot motion integration — quality_v5, 2026-09-10

Status: `Implemented` for the local default character. The user explicitly
requested source repairs, review, backup and activation. This is a local
revision of the existing identity, not promotion of the rejected PixelLab v1
candidate. Product M1 remains `Partially Implemented`.

Target supersession (2026-09-21): this file's eight-direction counts, mappings,
hashes and reviews describe the preserved active quality_v5 implementation.
They do not require eight directions for future production. New directional
sets use North, South, East and West; diagonal movement resolves to those states
through the binding dominant-axis/last-facing rule. No active file changes or
diagonal-file removal are authorized by that decision.

## Active assets and sources

- Registry: `game/assets/registry/assets.json`, existing
  `characters:duskroot_default`, `approved`, `motion_revision: quality_v5`.
- Runtime: `game/assets/runtime/characters/duskroot_default/quality_v5/`.
- Authoring: `game/assets/source/duskroot_default/quality_v5/`, with `.gdignore`:
  complete parts, earlier parts, per-frame layers, anatomical pivots, palette
  repairs, original reference provenance and composition scripts. Godot imports
  only runtime PNGs; no copied UID/import sidecars or second runtime rig.
- Desktop: `/Users/christiandreger/Desktop/Duskroot_Rigging_Final/animations/versions/quality_v5`.
  The successful original `../../breathing_idle` is preserved byte-for-byte.
- 448 versioned final frames and 56 sheets; plus 64 existing idle frames.
  Runtime contains these 512 frames and eight retained single-frame sit poses:
  520 PNGs, 72 directional clips. Action/gather compatibility aliases retain
  one idle pose until dedicated farming-action art exists.

Direction mapping is explicit, without mirroring: `northeast` → `north-east`,
`southeast` → `south-east`, `southwest` → `south-west`, `northwest` → `north-west`;
cardinal names remain unchanged. All eight directions use their own references.

## Clip contract

| Desktop | Runtime state | Frames/direction | Frame durations, milliseconds | Total | Loop |
|---|---|---:|---|---:|---|
| breathing_idle | idle | 8 | 300 × 8 | 2400 ms | true |
| walk | walk | 8 | 100 × 8 | 800 ms | true |
| sprint | run | 8 | 70 × 8 | 560 ms | true |
| jump | jump | 8 | 50,60,60,80,90,60,90,110 | 600 ms | false |
| sprint_jump | sprint_jump | 8 | 30,40,50,70,70,40,70,80 | 450 ms | false |
| sleep | sleep | 8 | 450 × 8 | 3600 ms | true |
| strike_left | strike_left | 4 | see `character.json` | see `character.json` | false |
| strike_right | strike_right | 4 | see `character.json` | see `character.json` | false |

The `walk` and `sprint`/`run` rows are historical: since 2026-10-03 the walk, run, wade and trudge are planned
gaits (see "Planned locomotion" below).

Each PNG is transparent RGBA, 256 × 256, hard alpha, with anchor (128,192).
Sheets are 2048 × 256, eight columns without gaps. Canvas offset from idle is
(0,0); the character is not scaled. Sleep uses the documented same-canvas
support arrangement. Native Sprite3D pixel size/offset and glow/occlusion
geometry remain tied to the existing registry. Authored idle disables the old
whole-sprite breathing transform to avoid applying breathing twice.

`sprite_animation_system.gd` validates optional `frame_durations_ms` and adds
SpriteFrames weights `duration_ms * fps / 1000`. The loader preserves these
weights when adding aliases. Up to 128 clips are supported (the active set has
72). Walk/run phase and frame progress survive speed or direction changes.

## Repairs and visual review

The rejected heel-only repair treated a symptom. The actual source defect was
an x128 cut assigning one visible boot to independently animated legs. The near
sole now follows the original curved occlusion boundary: East/right
[114,182,140,192), West/left [115,182,141,192), both 26 × 10 px. All 226/238
opaque original sole texels remain intact and translate by integer pixels.
The calf has one continuous skin map, without a separately rotated/cut boot.

V5 additionally rebuilds complete far arms and legs from the material and
volume of the same direction, preserving original visible far-foot texels.
There is no mirrored opposite-view substitute, global foot enlargement or
invented glowing detail. Former far arms had four material shades and reduced
width; their completed sources now match near-arm volume and shading.

| View / part | Near / far median perpendicular width | Near / far material shades | Near / far shading pixels |
|---|---:|---:|---:|
| East arm | 20 / 20 px | 11 / 11 | 303 / 346 |
| West arm | 22.5 / 22.5 px | 13 / 13 | 365 / 418 |
| East leg | 22.5 / 22.5 px | 12 / 12 | 252 / 266 |
| West leg | 24 / 24 px | 12 / 11 | 258 / 270 |

The full-part comparison uses six cross-sections normal to the two bones.
Occlusion is measured separately: visible area must not be mistaken for missing
source geometry. Per-frame comparison uses opposing gait phases i versus i+4,
or the corresponding opposite-hand punch. Walk/run far-to-near width ratios
are 0.97–1.07, with at least comparable shading detail. Source outline medians
are 2 px; rasterized poses and outline runs are recorded individually.
`far_limb_and_jump_validation.json` has 2,192 checks covering source and frame
connectivity, shading, matched-phase widths, invariant jump torso and attached
roots. `SIDE_PIXEL_REVIEW.md` explains the definitions and exact values.
The historical v4 side-gait JSON preserves near-sole provenance; its old far
limb measurements are explicitly superseded.

Both jumps were rebuilt as 128 independently composed frames. Normal jump uses
one unscaled completed torso; sprint_jump uses one fixed forward-lean torso
from sprint phase 00. Their texture, silhouette and opaque area stay identical
after reversing translation in every frame. No per-frame belly scaling,
filler or changing core patch is allowed. Shoulder and hip roots follow the
same torso translation; head adds a subtle -1/+1 px follow-through while face
pixels remain unchanged. Sprint-jump 00/07 exactly match sprint 00.
The original jump_south's 600 ms, launch/flight/landing character remains the
reference; its torso squash is intentionally replaced by controlled weight
shift under the user's newer rigid-torso requirement.

V5 contains 177 pixel-changed frames versus v4. All 128 jump frames were freshly
composed; 15 rest/boundary poses reproduce their predecessor naturally.
The other changes are 32 E/W gait frames and 32 E/W punch frames. Sleep and the
successful original breathing_idle remain byte-identical.

Review every direction/frame against its own reference and intact parts, then
play all directions synchronously at native size and integer Nearest Neighbor
zoom. Check the full limb and its actual visible portion, silhouette width,
outline, texture depth, joints, face and contact. Review 07→00 for loops and
full one-shots plus return pose. Automated pixel counts never replace this
visual gate; a rejected revision must remain inactive.

`quality_review.json` binds the reviewed 448 frames to hashes. All changed
frames were inspected in contact sheets. Actual synchronized browser playback
covered all eight directions; jumps, gaits and punches at 1×/2×, explicit gait
seams, preserved idle/sleep rechecked at 1× with prior 2× review retained.
Original Godot jump_south playback/captures remain in the isolated reference
lab from earlier in this task. The current game's separate graphical evidence
uses main.tscn, real player state/input/physics and the existing Animation Lab;
see `artifacts/motion-v5/` and the validation status for completed results.

An existing scene change was first observed during v5 verification:
`main.tscn` sets the old authoring `Body.visible=false`. Its author is unknown;
it was preserved, not attributed to this rebuild. Exact current hash and
original-backup verification are in `observed_scene_changes.json`. Reference
animation tracks are unchanged. Do not silently classify this as an unchanged
original scene or restore over it without checking subsequent work.

## Jump presentation and physics

Gravity 24, jump velocity 7, walk speed 4.5, run speed 7 and cooldown 0.15 remain
unchanged. PNGs contain body pose, never the world-space flight arc. The
original rig's sprite displacement is not baked again into these PNGs.
`start_jump` selects sprint_jump only from actual sprint movement. It starts
world velocity immediately, preserving responsiveness. Frames 00–03 advance
using authored durations; 04 is held while rising, 05 while falling. Only
actual `is_on_floor()` starts 06 (landing) and 07 (recovery). Sprint_jump 07
matches sprint 00. Airborne facing and launch movement remain committed.

The table reports preview durations, not a promise of a fixed physical flight
time. Runtime flight can extend frames 04/05; landing and recovery keep their
own durations. Initial compression overlaps the beginning of world ascent
because the existing jump input is immediate. A grounded anticipation delay
would be a separate gameplay change, not an implicit physics adjustment.

## Strike combo, PlayerClips and PlayerSeat (2026-09-30)

The old one-click punch (`punch_left`/`punch_right`, `start_punch`,
`attack_started`/`attack_ended`, the `MobDirector` punch hit) and the dead
player `sleeping` state were removed. The binding clips, their specs and the
integration backup are in
[docs/pipeline/README.md](../../../docs/pipeline/README.md#rifthollow-clips-2026-09-30-integrated).

**Strike combo.** `strike_right` and `strike_left` (4 poses each: wind-up,
contact, follow-through, recover; phases `contact` 1 and `cancel` 3) are
driven by `PlayerStrike` (`game/scripts/gameplay/player_strike.gd`). The click
calls `start_strike(world_direction, release)`; the two hands alternate as a
two-hit combo. The rift tool's element slash and the hit leave the hand at the
contact frame (`release` callback, about 120 ms after the click, sounds via
`RiftToolFight._release`). The body stops for the strike; from the `cancel`
frame on, movement or the next strike cuts it. A staggered player cannot
strike. Busy clicks are dropped, never queued.

**PlayerClips** (`game/scripts/gameplay/player_clips.gd`) owns the
presentation clips around the player: idle variants after 8-14 s (context: rain shakes, snow or night shivers,
desert wipes, evening yawns instead of stretching), the gestures hurt,
interact and wave (key V, action `emote_wave`), the channel pose while a
Shape/Dissolve stroke is drawn, knockback and the gait state. The turn steps,
the sprint turn and the walk/run transitions it owned until 2026-10-02 moved to
`PlayerStride` (see "Planned locomotion" below).

**PlayerSeat** (`game/scripts/gameplay/player_seat.gd`) owns the seated
states: ground sit (key C / pad Y), rest (at night or after a sprint of 6 s
or more), edge sit (a drop of 0.75 m or more within 1 m ahead, including the
two neighbouring octants; the sprite sits on the lip, the body stays) and the
chair (E at a chair, scripted like the bed, four diagonals only).
`SpriteAnimationSystem.MAX_SEQUENCE_CLIPS` is 512.

## Gaits, status clips, death and respawn (2026-10-01)

Second batch (built on `feature/rifthollow-movement`, approved by the user
on 2026-10-01); clips, specs, the swim
clips' water surface and the backup are in
[docs/pipeline/README.md](../../../docs/pipeline/README.md#rifthollow-movement-clips-2026-10-01-integrated).

**Gaits.** `WorldGait` (`game/scripts/world/world_gait.gd`) names how the
ground under a position is crossed: `wade` (shallow water, flooded edits),
`stream`, `pond` (ponds, lava), `swim` (deep water, still closed off),
`trudge` (snow and swamp biomes, built snow; only on the terrain itself, not
on plates or floors) or plain ground, with a speed factor per gait
(`WorldGait.SPEED`: wade 0.55, pond 0.7, trudge 0.85). The App hands the
gait and the water surface to the Player every physics frame
(`Player.read_ground`). `PlayerClips.gait_state` / `idle_state` pick the
clip: `wade` / `wade_idle` in water, `trudge` in snow and swamp (a sprint
plays `run`), `swim` / `swim_idle` in deep water (the figure then floats
with its anchor at the surface, `PlayerClips.update_float`). The gait clips
are played by `PlayerStride` since 2026-10-03 (planned wade and trudge gaits;
the registry's cycle-metres entries are gone); swim plays its clip at 1x. Only
swimming blocks sitting.

**Status.** A stunned player plays the `stagger` loop while pixel stars
circle the head (`StatusFeedback`). A shove of 1 m/s or more
(`PlayerStatusBody.shove_began`) turns the body to face its source and plays
`knockback`; dust kicks up while it slides.

**Death and respawn.** When the vitals die, the session plays the death
sounds, starts `PlayerFate.die()` and counts `RESPAWN_DELAY_SECONDS` (1.8 s)
down itself; the planned respawn screen will own that wait. The figure
falls onto the back (`death`), then dissolves into rift pixels in four steps
(`dissolve` in `dr_character_sprite.gdshader`, an ordered 4x4 pattern over
the sprite texels; sparks in the element colours and `sfx_ply_dissolve` come
from `PlayerBodyFx`). After the wait the session respawns the body and calls
`PlayerFate.arrive()`: sparks gather from a ring, the figure assembles in
steps and plays `respawn`. The body is held throughout; a death in a bed,
on a chair or on a ladder respawns the same way.

**Step presentation.** `FootstepDust` splashes harder and leaves water rings
per wading step, rings now and then while standing in water, and kicks up
snow or mud chunks per trudging step; the wade gait plays `sfx_step_wade`,
the swim gait `sfx_step_swim` per stride and `sfx_step_tread` on the spot.
Since 2026-10-03 the strides are the feet's (`ActorFeet`, see "Planned
locomotion"); `FootstepDust` keeps landings, water entry, idle ripples and swim
strokes. The airborne poses (jump, fall, step hop) live in `PlayerAirPoses`.

Scheduled (user 2026-10-01, the roadmap's creatures track): cliff drops with
fall damage in A4.8; the movement package (swimming, a ledge pull-up and a
glide, the last two unlocked in A6) after the A4.8 merge and before A5; the
respawn screen with a timer in A5.

## Planned locomotion (2026-10-03)

The locomotion rework brought the player to the locomotion quality rule
(approved by the user 2026-10-03, merged into main 2026-10-04; runtime v4 `game/assets/runtime/characters/rifthollow/v4/` since 2026-10-04, with 6 poses for the walk, the run and the trudge and the figure drawn on the body, picked by the user in the game 2026-10-04),
details and numbers in
[docs/pipeline/README.md](../../../docs/pipeline/README.md) "Rifthollow (runtime v4").
Walk, run, wade and trudge are planned gaits (6 poses each at the 100 ms
beat) with planned starts, stops, turns and gait-change clips; the paces and
the physics are unchanged.

**PlayerStride** (`game/scripts/gameplay/player_stride.gd`) owns walking: it
advances a pose when the body has covered the pose's way along the figure's
way. The figure is drawn on the body and moves on with it between two poses
(the camera follows the body, so a figure standing still per pose read as a
camera that jumps); a ground spot moves on by each pose's planned way for the
feet's ground contact. It also owns
the turns (one octant out of a loop pose, a hop for 90 degrees or more),
the starts, stops, gait changes and the stall tracking. `PlayerClips` keeps the
overlays only (gestures, idle variants, channel pose, knockback) and the gait
state. The sprint skids `run_stop` and `run_turn` are unchanged: a reversal of
135 degrees or more while sprinting is the skid turn.

**Feet.** `Player` uses `ActorFeet`: every foot has its own print, dust,
splash and surface sound at its strike (airborne feet set down quietly; the
landing keeps its own sound). The run shows from a stand when sprinting and
stays through a reversal (`RUN_FROM_PACE`). The player's frames are built once
and shared (`Player.shared_sprite_frames`), warmed up by the App while the
title shows. `SpriteAnimationSystem.MAX_SEQUENCE_CLIPS` is 1024. Removed:
`MAX_LOCOMOTION_FPS`, `FPS_CAPPED_LOCOMOTION`, `LOCOMOTION_STATES`, the
cycle-metres playback and the registry's walk, run, wade and trudge cycle
metres and `walkAnimationRate`.

## Backup and restore

Dated backup, created before replacement:
`/Users/christiandreger/Desktop/Duskroot_Backups/animation_integration_2026-09-10_19-03-03`.
`manifest.json` records relative original paths, SHA-256 hashes and new paths;
`originals/` preserves affected assets, scripts, scenes, resources, imports,
registry and documentation. Its README contains restoration instructions.
It is outside `game/`, so Godot cannot import backup copies or duplicate UIDs.

To restore: close Godot/game; verify every backup file against its manifest;
preserve any newer work first; copy the listed originals back to the recorded
project root; remove only manifest-listed new paths after confirming they still
belong to this revision; then run headless editor import and `tools/check.py`.
The latest nested checkpoint `quality_v5_2026-09-10_20-15-03` records the
listed runtime/source/script state immediately before v5, including quality_v4
and the observed scene change. It is not a complete project snapshot; its
restoration_note distinguishes task-created documentation without a pre-task
original. The parent backup is the complete rollback for this task.
The parent backup restores the pre-task game. Inactive v3/v4/fallback runtime
folders have `.gdignore`, preventing duplicate imports.
No broad deletion of current assets or Godot cache is required. Old source
PNGs were never overwritten. Do not restore blindly over subsequent work.

## Rebuild, import and checks

Use `_source/rebuild.py` into a new Desktop version. Never call historical
`make_sources()` over completed parts, edit active exported frames in place,
copy `.uid`/`.import` files, or regenerate an eight-panel sheet as one image.
The new version must repeat all visual gates and retain complete per-frame
composition metadata. `tools/import_character_motion.py` is versioned: it requires a matching `quality_vN` directory/review version, exact hashes, a
matching pre-integration registry backup and absent destination folders. Do not rerun it
over an active version. Each later migration requires its own reviewed version and registry-matching
backup checkpoint. The original task backup remains the full rollback source.

Reproducible project checks:

```sh
python3 tools/check_asset_pipeline.py
python3 tools/check.py
.tools/Godot.app/Contents/MacOS/Godot --path game --script res://tests/test_motion_integration.gd -- --capture-motion
```

The last command runs actual viewport mouse events, GUI consumption, fast
clicks/holding, both hands in all directions, measured displacement, normal and
sprint jump/grounded landing, then all authored clips in the existing lab. It
disables saves. Headless and graphical JSON reports distinguish execution modes.
The aggregate includes the new motion-integration regression suite.
Current numerical results live in the validation status, not in this contract.

Remaining limits: the fully hidden E/W far arms lack complete original artwork
and are locally reconstructed. Art inspection is the agent's recorded review,
not a claimed later human acceptance. Target hardware/export/co-op acceptance,
combat damage and precise stride-to-distance tuning beyond the measured
unchanged movement speeds remain separate work.
