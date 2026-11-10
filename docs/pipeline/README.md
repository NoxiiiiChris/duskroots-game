# Duskroot Blender pixel-sprite pipeline

Canonical specification (unchanged, source of truth):
[DUSKROOT_BLENDER_PIXEL_PIPELINE.md](DUSKROOT_BLENDER_PIXEL_PIPELINE.md).
This file holds the implementation state, the decisions taken and deviations
from the brief. It does not replace the brief.

## State (session recovery)

| Item | Value |
|---|---|
| Phase | 1 complete for locomotion: the Rifthollow is **integrated as the binding player** (merged into `main` 2026-09-25). Phase 2 started: **Slime v3 integrated** (2026-09-26, see "Slime v3" below); **Moosling rebuilt and integrated** into runtime v3 (2026-09-26, branch `feature/moosling-rebuild`, see "Moosling" below). the Rifthollow strike combo, sits, turn, transitions, idle variants and gestures were **built and integrated 2026-09-30** (see "Rifthollow clips 2026-09-30" below); the A4.5 **ladder and bed clips** (climb, climb exit, lie down, sleep, get up) are integrated (2026-09-28, see "Rifthollow A4.5 clips" below) |
| Branch / worktree | Developed on `feature/blender-pixel-pipeline` (worktree `../Farming-BlenderPipeline`); **merged into `main` on 2026-09-25** (fast-forward to 75211879). The main checkout's uncommitted Sprite-Fusion/PixelLab edits from 2026-09-23 were saved before the merge as `~/Desktop/Duskroot_Archive/2026-09-25_main_uncommitted_before_blender_merge.patch` |
| Last milestone | Game integration 2026-09-24: `game/assets/runtime/characters/rifthollow/v1/` (352 frames, 6 clips × 8 directions, provenance with sha256), registry `characters:rifthollow` active, `player.gd` `CHARACTER_ID = "rifthollow"`, eight-direction `OctantFacing`, jump ground crouch, ledge fall, glow radii rift 1 / outline 3; the old player and old pipelines are archived |
| Master file | `art/blender/characters/rifthollow/rifthollow_master.blend` (rebuilt by `tools/blender_pixel/characters/rifthollow/build_master.py`) |
| Render profile | **Active: `tools/blender_pixel/profiles/duskroot_pixel_192.json`** (192×192, anchor (96,144), 2-px outline). Alternatives kept: `duskroot_pixel.json` (128×2), `_160`, `_256` |
| Rebuild + export | `python3 tools/blender_pixel/build.py rifthollow static idle walk run jump fall sprint_jump`, then `python3 tools/blender_pixel/godot_export.py rifthollow --version v1 --activate`, then a Godot import (the new PNG `.import` files are committed) |
| Archive | `~/Desktop/Duskroot_Archive/2026-09-24_old_player_character_and_pipelines.zip` (11,910 files, sha256 `f335bb89f6dbbd3191e96199e6f43af919f3024484b32cfc822bddf3868ea2ac`, contains `ARCHIVE_MANIFEST.json` with a per-file sha256 and the old registry entry). Git history keeps everything |
| Next step | Fresh session: use the project skill `.claude/skills/duskroot-blender-sprites` (start the session in `../Farming`). Queue (user 2026-09-25, scope asked per item): 2. Moosling rebuild (done 2026-09-26, pending in-game approval and merge); 3. fox = **Fadenfuchs** (integrated as a wild animal 2026-09-27, taming later, see "Fadenfuchs" below); 4. trees, bushes, rocks and crystal rocks from attached GLBs (**built 2026-09-27 in look C+, review fixes and Ancient traces in C+ done, all 2D pack props removed, in-game review pending**, see "World props" below); 5. **the eight Ancients last** (user 2026-09-26: only after the animals/props stand), sources `art/blender/ancients/` (Nerevyth's back must be reshaped first). Source models (hashes, repo and archive paths, inspection): `art/blender/SOURCE_MODELS.md` |

### Merge notes (historical, merge done 2026-09-25)
- The branch touches files the parallel session also works on: `game/scripts/gameplay/player.gd`, `game/scripts/presentation/animation_showcase.gd`, `game/scripts/assets/asset_loader.gd`, `game/assets/registry/assets.json`, `game/art/2d/duskroot_asset_manifest.json`, `game/scenes/main.tscn` (2D rig experiment removed), tests (`test_sprite_contract`, `test_motion_integration`, `test_asset_pipeline`, `test_art_ui`, `test_clean_world`), `tools/check.py` (PixelLab unit step and asset-lab smoke removed), `AGENTS.md`, `Documentation/domains/characters/decisions.md`.
- Pre-existing failures on main (not caused by this branch): `check.py` stops at the shader naming contract (`game/art/shaders/ui/space_backdrop.gdshader` lacks the `dr_` prefix, commit 84ce2464), and Godot tests such as `test_foundation` report viewport/RID leaks at exit, which `check.py` counts as `ERROR:`. Both fixed 2026-09-28 (shaders renamed to `dr_*`, `WorldMenu` frees its detached planet preview).

### Animation style (binding, user 2026-09-25)
- Every exported frame is its own key pose; keys are CONSTANT (stepped), at least 2 timeline frames apart at 24 fps. Clip durations sit on a 10 fps grid (multiples of 100 ms; poses held for 1–3 game frames).
- Exaggeration per animation via `character.json` `pose_style` (`actions.stylize`: arms, arm_out, stride, body, squash). Walk and idle use "deutlich" (arms ×1.5, +8° spread, stride ×1.4, body ×1.3, squash ×1.3); run, jump, sprint jump and fall are neutral.
- Game: walk playback is capped at 12 fps (`player.gd` `MAX_LOCOMOTION_FPS`; the feet glide ≈31 % at full walk speed); run stays coupled to ground speed (feet planted).
- Style comparison: `build/variants/styles.json` (neutral, deutlich, stark), rendered with `--blend build/variants/rifthollow_style_<name>.blend`, shown in `compare.html`.

### Known visual issues
- Energy lines on diagonals and sides come from the E/W/N reference views, which do not agree exactly with South. South wins where it sees the surface head-on (`reference_bake.FACING_PRIMARY`).
- The body reads flatter and darker than the reference; the reference has more grey sheen along the edges.
- E/W: the torso is intentionally shallow (user choice: first-attempt body, depth ×1.2 only), so side views read slim.
- Eyes and mouth are projected from the South reference only. E/W show no eye (the reference cheats a profile eye; that is deliberately not copied).
- Chest/shoulder junction has a slight shelf from the skin-modifier branch (accepted at the model gate).

### Known technical issues
- Colours: `character.json` `bands` is the single colour source for the material and the post-processing. The frames contain exactly those 7 colours.
- The Blender MCP sandbox forbids `read_factory_settings`; `master_common.reset_scene()` clears datablocks instead.
- A save fails with "Unable to change object mode while transforming" if a transform is active in the Blender UI. Retry after the UI is idle.

### Parallel-integration concerns (historical, written before the merge of 2026-09-25)
- Game mechanics on this branch (user decision 2026-09-24), now active with the Rifthollow: `asset_loader.gd` `clip_phases()`; `player.gd` reads jump phases (ground windup before the impulse, apex hang) and runs a ledge-fall state machine with height-dependent landing. Characters without `clip_phases` (the current `duskroot_default`) keep the exact legacy 8-frame jump. Godot tests on the branch pass: motion 246, sprite contract 4712, playable 20, art/UI 85, entity 57. The new phase path is exercised only once the Rifthollow is registered (integration).
- Game files changed on this branch (user decision 2026-09-24): `game/art/shaders/character/dr_character_white_glow.gdshader` (new uniform `rift_radius`, the crack aura; `glow_radius` stays the outline halo; the default 6 reproduces the old look), `game/scripts/gameplay/player.gd` (`GLOW_DEFAULTS.rift_radius = 3.0` plus the uniform write), `game/scripts/presentation/animation_showcase.gd` (lab slider). Not yet verified in Godot, only through the WebGL translation. `test_art_ui.gd` checks the shader identifiers, which are all kept.
- Nothing under `game/`, the shared `Documentation/` or `Project_Knowledge/` has been modified. `AGENTS.md` and `docs/animation-pipeline/standard.md` still state the 4-direction rule; they must be amended with the user's 8-direction decision in coordination with the main session.
- Godot integration (import presets, SpriteFrames, live player) is not done. Frames follow the existing standard (256×256 RGBA, alpha 0/255, anchor 128,192, nearest, no mipmaps).

## Architecture

```text
build_master.py (bpy)  geometry → box UV → rig → reference bake (marks) → toon material → rig → render rig → actions → .blend
blender_entry.py        headless: character.json + profile → render_character() → raw logical PNGs + manifest
build.py (Pillow)       raw (2× supersampled) → alpha {0,255} → pixelize (majority, 1-px lines, outline) → palette → NN × the profile's `integer_scale` (1 for the active profile) → frames → strips → sheet → metadata → contact → QA → preview.html
```

| Module | Purpose |
|---|---|
| `profiles/<profile>.json` | The only home of render and export constants; a character names its profile in `character.json` (`profile`). The Rifthollow uses `duskroot_pixel_192` |
| `blender_render_rig.py` | Fixed ortho camera, fixed light rig, direction root rotation, `render_character()`, clay review |
| `characters/rifthollow/character.json` | Blend path, object names, reference hash, per-animation sampling (`sample_frames`, `fps`, `loop`, rationale) |
| `characters/rifthollow/build_master.py` | Reproducible master construction |
| `characters/rifthollow/reference_bake.py` | Projects energy lines and face from the reference views onto the master (marks texture) |
| `characters/rifthollow/actions.py` | Key poses for `RIFTHOLLOW_IDLE`; the planned gaits come from `gaits.py` |
| `characters/rifthollow/poses.py` | Rig stress poses (arms raised, crouch, leg lift, twist, jump/attack anticipation) |
| `pixelpost.py`, `sheets.py`, `qa.py`, `contact.py`, `preview.py` | Post-processing, sheet builder, validation, QA images, HTML preview |
| `creature_sheets.py` | Packs a creature export's runtime frames into sheets of cropped frames beside them (see "Runtime sheets of cropped frames") |
| `compare.py` | `build/sprites/compare.html`: resolution variants (128/160/192/256) × face offsets side by side with the reference; synchronised playback, directions, zoom, backgrounds. Glow = the game shader `dr_character_white_glow.gdshader` translated to WebGL2 at page-build time (defaults from `player.gd`, element palettes from `element_matrix.gd`). Serve `build/sprites/` (launch config `sprite-compare`, port 8765) |
| `dev_iterate.py`, `preview_static.py` | MCP authoring loop (rebuild, then static turnaround and clay) |

Phase 2 reuse: add `characters/<name>/{character.json, build_master.py, actions.py}` (a GLB creature uses the shared creature kit below). The profile, render rig, post-processing, sheets and QA stay unchanged.

## RIFTHOLLOW_MASTER

- Collections: `RIFTHOLLOW` (`RIFTHOLLOW_GEO`: `RIFTHOLLOW_GEO_body`, `RIFTHOLLOW_GEO_head`; `RIFTHOLLOW_RIG`: `RIFTHOLLOW_ROOT` direction root, `RIFTHOLLOW_RIG` armature) and `DUSKROOT_RENDER` (`DUSKROOT_SPRITE_CAMERA`, `DUSKROOT_KEY`, `DUSKROOT_RIM`).
- Body: one skin-modifier quad mesh covering torso, arms and legs, subdivided. Head: separate ellipsoid, egg-tapered, rigid on `HEAD`, underside buried in the neck. No ears (South wins).
- Markings: `textures/rifthollow_marks.png` (128×128, Non-Color, Closest; R = energy lines, G = eyes/mouth). It uses a box UV with four 64×64 sides, about 1 texel per sprite pixel. It is baked by `reference_bake.py`: each bright pixel of the S/N/E/W reference views (sources in `character.json` `marking_sources`) is ray-cast from the identical sprite camera onto the rest mesh, and the hit texel is painted. South paints first and wins; secondary views only paint surfaces they see head-on. UVs stick to the rest mesh, so the lines deform with the rig and match in every direction.
- Material `RH_MAT_skin`: Diffuse → Shader to RGB → constant ramp (deep, shadow, base, light), plus lit-edge sheen, plus energy and face colours from the marks, all through flat Emission. The Standard view transform keeps the band colours exact.
- Rig: `ROOT`, `COG`, `SPINE`, `CHEST`, `NECK`, `HEAD`, and `UPPERARM`/`FOREARM`/`HAND` and `THIGH`/`SHIN`/`FOOT` for `.L`/`.R` (deform). Controls: `IK_FOOT.L/R` (they own the feet, which keeps them planted) and `POLE_KNEE.L/R`; the pole angle is auto-calibrated. Rolls are aligned: local Z points forward on every spine and limb bone. Bone collections are `DEFORM` and `CONTROLS`. `COG` scale gives body squash. Stress poses were verified with clay renders.
- Actions are single and direction-independent: `RIFTHOLLOW_IDLE` (frames 1–36, loop), `RIFTHOLLOW_WALK` and `RIFTHOLLOW_RUN` (walk and run are planned gaits since 2026-10-03: `characters/rifthollow/gaits.py`, 6 poses each since 2026-10-04, see "Rifthollow (runtime v4"; the old hand-keyed walk and run are deleted) and `RIFTHOLLOW_JUMP` (9 clearly different, held key poses (pixel-art timing, no soft in-betweens): 0–1 ground crouch before the impulse (180 ms, user decision 2026-09-24), 2 launch, 3 rise hold, 4 apex hang (|vy| < 1.4 m/s), 5 fall hold, 6–8 landing) and `RIFTHOLLOW_FALL` (ledge fall: 0 enter after 0.12 s airborne, 1 hold, landing 2–3 light from 0.7 m, 4–5 heavy from 2.0 m, none below). Both are in place; physics moves the body. Frame phases travel as `phases` in the metadata and as registry `clip_phases` for the game.

## Rifthollow A4.5 clips (integrated 2026-09-28)

Built on branch `feature/a4.5-ledges-floors-furnishing` for the rope ladder
and the bed (alpha-plan §7.2), approved by the user in pose review round 5
(style **neutral**), integrated in `aafef0d9`.

| Clip | Poses (ms) | Loop | Use in the game |
|---|---|---|---|
| `climb` | 4 × 200 | yes | on the ladder: up plays forward, down backwards, holding still keeps one pose (`Player.play_scripted`, speed 0) |
| `climb_exit` | 4 × 200 | no | at the top the body is carried over the edge in four held positions (`BaseController._update_ladder`) |
| `lie_down` | 4 × 200 + 300 | no | into the bed |
| `sleep` | 2 × 600 | yes | breathing while the screen fades to morning |
| `get_up` | 4 × 200 + 400 | no | out of the bed at the foot end |

- Directions: **four diagonals NE/SE/SW/NW** (facing the ladder, the bed's
  rotations), set per animation in `character.json` (`directions`); the
  render rig takes per-animation `directions` and `extras`
  (`blender_render_rig.py`). 80 new frames; the 336 existing frames are
  bit-identical.
- Poses in `characters/rifthollow/actions.py` (stepped keys, `_limb` for
  sideways arms, lying through a ROOT rotation with a COG lean-back, IK_FOOT
  local +Y forward, `stylize` clamp ±175°). No blanket in any clip (user).
- Export: `godot_export.py` `EXPORT_ANIMATIONS` plus `CLIP_APPROVALS` in the
  provenance. Backup before integration:
  `~/Desktop/Duskroot_Archive/2026-09-28_rifthollow_before_a45_clips.zip`
  (sha256 `a613c723b119f19a4df59f14c5d0d33cc5f17b409fb9919fed469e5ce56465a7`).
- Game: scripted player states (`Player.begin_scripted`, `play_scripted`,
  `scripted_clip_done`, `end_scripted`, `set_depth_radius`) keep physics and
  input untouched while the ladder or bed owns the body.

## Rifthollow clips 2026-09-30 (integrated)

Built and integrated on branch `feature/rifthollow-anims` (commits `5d691fd7`,
`0404b5fe`, `caaefa11`, `44cdd840`, merge `9ec6b35c`); tested and approved by
the user on 2026-09-30. 31 new clips; style levels picked per group in the
clip review page (neutral / deutlich).

| Clip | Poses | Loop | Style | Use in the game |
|---|---|---|---|---|
| `turn` | 4 (2 left, 2 right) | no | neutral | shown per intermediate octant when the facing changes, 100 ms each; replaced by the planned turns (`turn_left`, `turn_right`, `turn_hop`, turn clips) of 2026-10-03 |
| `run_turn` | 4 | no | neutral | 180° turn from a sprint (skid sound) |
| `walk_start`, `walk_stop` | 2 each | no | deutlich | walking transitions; replaced by the planned starts and stops of 2026-10-03 |
| `run_start` | 2 | no | deutlich | sprint start; replaced by the planned start of 2026-10-03 |
| `run_stop` | 3 | no | deutlich | sprint stop (skid sound) |
| `run_to_walk` | 2 | no | deutlich | sprint released into a walk; replaced by the planned gait-change clips of 2026-10-03 |
| `strike_right`, `strike_left` | 4 each (wind-up, contact, follow-through, recover; phases contact 1, cancel 3) | no | deutlich | two-hit combo (`PlayerStrike`), slash and hit leave the hand at the contact frame |
| `idle_look` | 6 | no | deutlich | idle variant |
| `idle_stretch` | 5 | no | deutlich | idle variant (evening: yawn instead) |
| `idle_yawn` | 4 | no | deutlich | idle variant in the evening |
| `idle_hand` | 5 (glow phase 1-2) | no | deutlich | idle variant |
| `idle_shiver` | 4 | loop x3 | deutlich | idle variant in snow or at night |
| `idle_wipe` | 4 | no | deutlich | idle variant in the desert |
| `idle_shake` | 4 | no | deutlich | idle variant in rain |
| `channel` | 2 | yes | deutlich | pose while a Shape/Dissolve stroke is drawn |
| `hurt` | 3 | no | deutlich | gesture on damage |
| `interact` | 3 | no | deutlich | gesture on interaction |
| `wave` | 6 | no | deutlich | emote, key V (`emote_wave`, rebindable) |
| `sit_down`, `sit`, `sit_up` | ground sit | sit only | neutral | key C / pad Y (`PlayerSeat`) |
| `rest_down`, `rest` | lying rest, stand up via `sit_up` | rest only | neutral | rest at night or after a sprint of 6 s or more |
| `sit_edge_down`, `sit_edge`, `sit_edge_up` | edge sit | sit only | neutral | drop of 0.75 m or more within 1 m ahead; the sprite sits on the lip, the body stays |
| `sit_chair_down`, `sit_chair`, `sit_chair_up` | chair sit | sit only | neutral | E at a chair (`BaseController`, scripted like the bed); **4 diagonals only** |

- Modules, all in `tools/blender_pixel/characters/rifthollow/`: `pose_kit.py`
  (shared by the Rifthollow's clip modules) plus three clip modules: `actions_moves.py`
  (turn, transitions, strikes), `actions_life.py` (idles, gestures) and
  `actions_sit.py` (sits). Specs live in `character.json`
  (`pose_style_level` per clip).
- `tools/blender_pixel/clip_review.py` builds the clip review page the user
  picked the styles from.
- Directions: all eight, except the chair clips (four diagonals). 304
  directional clips, 1184 frames in total; the 11 older clips stayed
  bit-identical.
- Backup before integration:
  `~/Desktop/Duskroot_Archive/2026-09-30_rifthollow_before_new_clips.zip`
  (sha256 `a358c47b4090c66aabdf145a0c2796c59625dfe1d62eaaa389483e931b08c380`).
- Export: `godot_export.py` `CLIPS_2026_09_30`; the provenance approvals come
  from `pose_style_level` in `character.json`.
- Game: `PlayerClips` (turn, run turn, transitions, idle variants after 8-14 s
  with context, gestures, channel), `PlayerSeat` (sit, rest, edge sit, chair),
  `PlayerStrike` (combo); details in
  [animation-integration](../../Documentation/domains/characters/animation-integration.md).
  `SpriteAnimationSystem.MAX_SEQUENCE_CLIPS` is 512. Review capture:
  `game/tests/capture_rifthollow_clips.gd`.

## Rifthollow movement clips 2026-10-01 (integrated)

Second clip batch, built on branch `feature/rifthollow-movement`; styles and
looks picked by the user in the clip review page, tested in the game and
approved by the user on 2026-10-01. Nine new clips, all
eight directions:

| Clip | Poses | Loop | Style | Use in the game |
|---|---|---|---|---|
| `wade` | 8 | yes | deutlich | gait in shallow water (lake shore, flooded columns, streams, ponds); high steps, arms out; replaced by the planned wade (6 poses) of 2026-10-03 |
| `wade_idle` | 4 | yes | deutlich | standing in shallow water |
| `trudge` | 8 | yes | deutlich | gait in snow and swamp biomes and on built snow (never on a plate, a floor or a world prop's paving), 85 % speed; a sprint plays `run`; replaced by the planned trudge (6 poses since 2026-10-04) of 2026-10-03 |
| `stagger` | 4 | yes | deutlich | while the stagger status lasts (pixel stars circle the head) |
| `knockback` | 3 | no | deutlich | on a shove of 1 m/s or more, facing the source |
| `death` | 5 | no | neutral | falls onto the back (user 2026-10-01), then the figure dissolves into rift pixels; also the tumble after a fall that costs half the health or more (user 2026-10-08, `PlayerTumble`): forward and then backwards at twice its pace, the figure gets up again |
| `respawn` | 4 | no | neutral | the figure assembles from rift pixels at the respawn point |
| `swim` | 6 | yes | neutral | breaststroke, prone at the surface; reachable once deep water opens (parked) |
| `swim_idle` | 4 | yes | neutral | treading water |

- Module: `tools/blender_pixel/characters/rifthollow/actions_body.py`; specs in
  `character.json`.
- **Swim clips and the water surface:** `"extras": [{"water_level": 0.0}]`
  puts a holdout plane at the anchor height. `blender_render_rig.py` renders
  every frame whole and once more with that surface (`above_water` in the
  manifest); `pixelpost.submerge()` gives the pixels under the surface the
  look named in the spec's `"submerged"`: `{"mode": "tint", "colour", "mix"}`
  (user pick 2026-10-01: the water colour mixed in at 50 %) or
  `{"mode": "dither"}`. The pose styles (deutlich, stark) distort the swim
  poses; the swim clips have one authored version.
- 376 directional clips, 1552 frames in total; every older frame stayed
  bit-identical.
- Backup before integration:
  `~/Desktop/Duskroot_Archive/2026-10-01_rifthollow_before_movement_clips.zip`
  (sha256 `5f36d8c0b84aed0024b6116a5ade6313ba07b332d14b2da7e3f524af04677852`).
- Export: `godot_export.py` `CLIPS_2026_10_01_BODY`; the registry carries
  `wadeCycleMetres` and `trudgeCycleMetres` for the speed-synced gaits.
- Game: `GeneratedWorld.gait_at` / `water_level_at` (gaits wade, stream, pond,
  swim, trudge; `GAIT_SPEED`), `Player.gait`, `PlayerClips` (gait and idle
  clip per gait, knockback, the swim float), `PlayerFate` (death, dissolve,
  respawn), `PlayerBodyFx` (rift pixels and body sounds), `StatusFeedback`
  (stagger stars, knockback dust), `FootstepDust` (splashes, ripple rings,
  trudge chunks, wade and swim step sounds). Review capture:
  `game/tests/capture_rifthollow_clips.gd -- body`.
- Scheduled (user 2026-10-01, the roadmap's creatures track): the swimming
  mechanic, a ledge pull-up and a glide in the movement package after the
  A4.8 merge; a respawn screen with a timer in A5.

## PIXEL_RENDER_PROFILE

The Rifthollow's active profile, `tools/blender_pixel/profiles/duskroot_pixel_192.json`
(named in its `character.json`; the 1552 runtime frames are 192×192). Creatures use
the `duskroot_pixel_creature_*` profiles with the same pixel density.

| Key | Value | Why |
|---|---|---|
| logical / output | 192² native (`integer_scale` 1, no upscale) | User decision 2026-09-24, picked from the 128/160/192/256 comparison (`compare.py`). The game scales the frames through `pixel_size`. Alternatives kept: `duskroot_pixel.json` (128² → 256², NN ×2), `_160`, `_256` |
| camera | ortho, fixed, elevation 25°, `ortho_scale` 2.56 (the frame spans 2.56 m, 0.0133 m per px: the pipeline pixel density) | User choice. 35.264° (the game camera) flattened the head |
| anchor | (96,144): the world origin maps to it through camera shift | The same world framing as the former 256² frame's (128,192) |
| directions | N NE E SE S SW W NW; the character rotates about Z (S 0°, SE 45°, E 90°, … SW 315°) | Brief: 8 real renders, no mirroring |
| EEVEE | 1 sample, film filter 0, Standard view, transparent film, no motion blur | Native low-res composition, no AA |
| supersample | render 2×, reduce with `pixelpost.pixelize` | Body: majority colour per 2×2 block (no point-sampling noise). Energy lines: coverage mask → Zhang-Suen 1-px skeleton, spurs ≤2 px pruned, components <3 px removed. Face: majority |
| post | alpha ≥128 → 255 else 0; palette limit 24, no dither; `outline: inner_dark` (silhouette pixels → `deep`), `outline_width` 2 | Pixel-art look close to the reference: 1-px lines and a dark 2-px contour |

Community techniques adopted: native low-res render with AA off (KitagawaGameDev); Shader-to-RGB and constant ramp NPR (Blender Studio); rotating direction root with a fixed camera (DirectionalSpriteBatchRender, blender_renderActions); packing with rows as directions and columns as frames (blender_directional_spritesheets). Only the concepts were adopted; no third-party code or add-ons are used.

## SPRITESHEET_EXPORT

`build/sprites/<character>/`:

| Path | Contents |
|---|---|
| `renders/raw/<anim>/<dir>/` | Raw Blender output plus `manifest.json` |
| `renders/logical/` | Cleaned and paletted frames at the profile's logical size (Rifthollow: 192²) |
| `exports/frames/<anim>/<dir>/<char>_<anim>_<dir>_NNN.png` | Final frames at the profile's output size (Rifthollow: 192², equal to the logical size) |
| `exports/strips/<char>_<anim>_<dir>_strip.png` | Per-direction strips |
| `exports/sheets/<char>_<anim>_sheet.png` | Rows in canonical direction order; columns are the sampled frames |
| `exports/sheets/<char>_<anim>_glow_sheet.png` | Energy-line mask (white), same layout as the sheet, for the Godot glow shader |
| `exports/metadata/<char>_<anim>.json` | Sheet metadata, all generated from the profile and `character.json` |
| `exports/metadata/<char>_<anim>_qa.json` | QA report: sizes, counts, binary alpha, crop, NN blocks, naming, sheet size, palette, foot drift |
| `exports/contact_sheets/` | Visual QA images |
| `preview.html` | Player: animation and direction selection, play/pause, 1×/2×/4×, cycle directions |

Frame counts: Idle has 6 frames at 4 fps (1.5 s breathing loop). Walk has 8 frames at 12 fps (contact, down, passing and up for each leg). The rationale is recorded in `character.json`.

## Runtime sheets of cropped frames (performance package 6s, 2026-10-11; pilot: the Slime)

In the game every frame of a creature export is a texture of its own (24,824 PNGs; 2.6 GB of RGBA8 when every kind is loaded). `tools/blender_pixel/creature_sheets.py` packs an export's frames into a few pages beside them, and the game reads the pages where they exist. The frames, `library.json` and `provenance.json` stay as exported: the sheets are derived from them and hold the same pixels.

| Topic | State |
|---|---|
| Layout | `<export>/sheets/page_N.png` and `<export>/sheets.json` (schema 1): `margin`, `pages` (file, size, sha256), `frames` (clip -> direction -> a cell a pose `[page, x, y, w, h, frame_x, frame_y]`: the region of the page and where it lies in the frame) and `source` (the frame count, a digest over the frames' sha256, the commit) |
| Cell | the figure's opaque box grown by `MARGIN` = 4 transparent texels and cut to the frame: the halo pass (`dr_creature_crack_halo`, `halo_radius` up to 4) draws and reads that far beside a texel, so with this margin on every cell no halo is clipped and none reads the next cell (no extra gap is needed). Cells with the same pixels are stored once (a Slime form: about 1,040 of 1,320). Shelves, tallest first, in pages of at most `PAGE` = 2048 px (what every GLES3 / WebGL2 device takes); a paletted PNG where the colours fit |
| Checks | after packing and with `--check`: every frame rebuilt from its cell equals its source, nothing opaque but a cell's own figure lies within the margin of its region, and the frames are the ones the sheets were packed from (the digest). A frame whose figure touches its edge, an empty frame or an alpha other than 0 or 255 is refused |
| Import | Godot's defaults for a new PNG (lossless, no mipmaps). After the first import `--pin-import` sets `detect_3d/compress_to=0` in the pages' `.import` files: the editor would reimport a texture it sees in a 3D material with VRAM compression and mipmaps |
| Game | `CreatureSheets` reads the table of its own export only (character, version, variant, frame size); `SpriteAnimationSystem.build_sheet_sequences` builds the kind's shared SpriteFrames of `SheetFrame`s: a texture of the frame's canvas (no texture of its own) naming its page, region and place on the canvas, so the sprite draws the frame's whole canvas exactly as a frame of its own (size, pivot, offset, quad and UVs). Every shader that shows the frame (body, halo pass, shadow twin through `SpriteSunShadow.read_frames`) reads it through the one texel reader `dr_frame_texel.gdshaderinc`, handed by `SpriteAnimationSystem.read_frame`: the texel by integer arithmetic on the canvas, fetched from the page inside the cell. Both kinds of frame go through it, so the sheets' picture is the single frames' pixel for pixel (window A/B 2026-10-16: all six shots identical). A cropped `AtlasTexture` (`cropped_frame`, still behind the Ancients' strips) draws a quad of its region only: measured 2026-10-16, its shadow twin rasterises differently and its float UVs pick the neighbouring texel at texel boundaries below one screen pixel a texel. The frames are handed by `FrameReader` (on the sprite's frame, animation and frames signals, so a playing kind needs no hook; a shader without the reader is refused) and the twin by `SpriteSunShadow.read_frames`; the twin's guard heals a body showing a `SheetFrame` that was not handed it and notes one that cannot read it. `CreatureFrameLoader` loads the pages in place of the frames. A missing table or page, another export's table, an export not released (or no longer holding its release) or the switch off ends in the single frames; a cell that does not fit fails the load |
| Which kinds | every export may be packed (user 2026-10-17); the game reads an export's sheets only once released (sheet system S1, user 2026-10-21): a row in `game/data/creatures/sheet_release.json`, written by `creature_sheets.py --release GATE` after the window A/B (`game/tests/capture_sheet_compare.gd`) was identical in every pass, pins the sha256 of its `sheets.json` and `library.json`; a re-pack or a changed library reads the single frames until it is released again. The project setting `duskroot/creatures/sheets` is the emergency stop (acts at the next load). Tests and tools put a candidate on trial (`CreatureSheets.trial`); `test_creature_sheets.gd` fails on a release that no longer holds |
| Re-export | `creature_export.py` removes an export's sheets with the frames it replaces: pack again, import, pin, check and run the test |
| Test | `game/tests/test_creature_sheets.gd` (in `tools/check.py`): every frame of every clip and direction of the Slime's eight folders, read from its page and laid on the frame's canvas, is the single frame pixel for pixel (the colour under alpha 0 aside: the import's alpha border rewrites it and no shader reads it); the pages' import; the margin against the halo's widest reach; the frame a Slime hands its body, halo and shadow twin through the reader with and without the sheets; the packer's and the game's kinds agree |
| Slime | 9 pages for the 10,560 frames of `v4` and its seven form folders, 30 to 43 % of the frames' texels (389 MB of RGBA8 -> 130 MB). Backup of the folders before: `~/Desktop/Duskroot_Archive/2026-10-11_slime_v4_runtime_before_sheets.zip` (sha256 `8bc1dd6806bcea8b5af7534e791a22ffe5703067e93e113df38892e107178f17`, 23,305 files) |
| Commands | `python3 tools/blender_pixel/creature_sheets.py slime --version v4 --forms`; Godot's import (`--headless --editor --import --quit`, the editor closed); `... --forms --pin-import`; `... --forms --check`; `Godot --headless --path game --script res://tests/test_creature_sheets.gd` |

## Slime v3 (Phase 2, integrated 2026-09-26)

Locomotion and forms since the rework (approved 2026-10-09): see "Slime (runtime v4, approved 2026-10-09)" under
"Planned locomotion" below; the walk clip, the movement weights and the runtime v3 of this section are replaced by
runtime v4.

User decisions 2026-09-25/26, each asked with options:

| Topic | Decision |
|---|---|
| Model | User GLB (`art/blender/creatures/slime/source/slime_source.glb`, no rig in the file), model gate variant C: lower body 7 % bulgier, width 54 px like the reference |
| Eyes | Projected from the South reference (`eye_source: reference`, South-camera UV + `textures/slime_eyes_ref.png`), South pixel-exact |
| Material | Grey gel toon shader (bands = the reference greys); gloss = camera-fixed spots |
| Rig | Blob rig with procedural weights: COG (squash about the ground), BASE/BODY/TOP, LOBE.F/B/L/R |
| Frame | 96x96, 8 directions, profile `duskroot_pixel_creature_96` (same Blender px density as the player), render anchor (48,64), game pivot (48,72) |
| Clips | idle 6/1200 ms (deutlich), walk 8/800 (neutral), attack 11/1100 (deutlich), death 8/1400 (neutral), hurt 3/300 (neutral), spawn 5/700 (deutlich); CONSTANT keys, 10 fps grid |
| Gameplay | Height stays game-driven (`height_px`), attack events re-gridded (takeoff 400, active 600-800, impact 700, recovery 1100); hurt interrupts idle/walk on the ground only; spawn on creation; `OctantFacing` |
| Colour | Palette-ramp shader `game/art/shaders/character/dr_creature_palette_ramp.gdshader`, constants single-sourced in `character.json` `palette_ramp`, tint from `Entity.ELEMENT_TINTS` |
| Old assets | v1/v2 removed 2026-09-26 after in-game approval (archive `~/Desktop/Duskroot_Archive/2026-09-25_slime_moosling_reference.zip`, sha256 `6a5f41bf…`); slime lab removed |

Commands:

```text
Blender --background --factory-startup --python tools/blender_pixel/characters/slime/build_master.py -- --save
python3 tools/blender_pixel/build.py slime static idle walk attack death hurt spawn
python3 tools/blender_pixel/compare.py --creature slime        # build/sprites/compare_slime.html
python3 tools/blender_pixel/creature_export.py slime --version v3
```

Lessons: keep BODY+TOP lean below ~30 deg (more folds the cap into a knob); lobe
weights must be broad. Colour space: see "Frame colours in creature shaders" below.
The Duskroot post filter was removed (see `Documentation/domains/art-and-presentation/post-processing.md`).

## Moosling (Phase 2, integrated 2026-09-26)

Locomotion since the rework (approved 2026-10-02): see "Planned locomotion" below; the walk and flee clips, the
per-direction pivot and the runtime v3 of this section are replaced by runtime v4.

User decisions 2026-09-26, each asked with options (full list in
`tools/blender_pixel/characters/moosling/character.json` "decisions"):

| Topic | Decision |
|---|---|
| Model | User GLB (`art/blender/creatures/moosling/source/moosling_source.glb`), UniRig armature and stray Icosphere dropped, height 81 px (reference South), centred on the ground contact |
| Look | Full colour: baked base colour x toon light steps, snapped to a 32-colour palette derived from the reference (`creature_reference.py moosling --palette 32`, `style.prequantize` in pixelpost); large white flower patches reduced to small groups; cracks = GLB cracks (local-contrast mask, not on saturated moss/antler highlights) + the South reference Y crack projected onto the belly |
| Rig | Own rig: COG, BODY, HEAD, ANTLER.L/R, THIGH/SHIN/FOOT.L/R with foot IK, MOSS.L/R/B; procedural spatial weights (the GLB is a patchwork of ~3200 loose shells, so weights must be smooth functions of position) |
| Frame | 112x112, profile `duskroot_pixel_creature_112` (pipeline pixel density), game PIXEL_SIZE 0.0105 (0.02 until the 2026-09-29 size check), pivot per direction from the rest frame (`library.json` `pivot_by_direction`, 102 S .. 107 E/W) |
| Clips | idle 6x300 ms (neutral), walk waddle 8x100 ms (deutlich, 0.2205 m/loop at the 0.9 m size), tame one-shot joy jump 7 poses 1.0 s (neutral, game lifts 0/3/10/12 px), flee crouched run 6x100 ms (deutlich, 0.2646 m/loop), curious head-tilt loop 8x200 ms (neutral); 8 directions, OctantFacing; CONSTANT keys checked per fcurve |
| Game | Runtime v3 overwritten in place; `moosling.gd` picks idle/walk/flee (WARY)/curious (CURIOUS, standing)/tame; walk and flee playback coupled to ground speed; cracks glow in the element tint (`dr_creature_crack_glow` lit pass + additive pixel halo `dr_creature_crack_halo`); Mooslings are always nature (element palette v2 on main) |

Commands:

```text
Blender --background --factory-startup --python tools/blender_pixel/characters/moosling/build_master.py -- --save
python3 tools/blender_pixel/build.py moosling static idle walk tame flee curious
python3 tools/blender_pixel/compare.py --creature moosling        # launch config sprite-compare-moosling (8767)
python3 tools/blender_pixel/creature_export.py moosling --version v3
Godot --path game --script res://tests/capture_moosling_review.gd -- <tag>   # in-game review shots
```

World lighting (user request 2026-09-26): lit world sprites take the ground normal
(`game/art/shaders/lighting/dr_lighting_sprite_world.gdshaderinc`); new creatures use
`WorldSpriteLight.attach(sprite)` or include the file in their own shader (see
`game/art/shaders/README.md`). The Slime palette-ramp shader uses it too.

Lessons: keep head + body forward pitch below ~8 deg (the moss cap hides the face
mask at the 25 deg camera); exact-colour matches in shaders: see "Frame colours in
creature shaders" below; the side-view antlers reach row 11, so jumps are
game-driven and stretch stays below ~8 %.

### Frame colours in creature shaders (one rule, measured 2026-10-03)

In the Compatibility renderer (the project's renderer) a spatial shader's sampler
returns the **stored sRGB values** of a frame, with and without the `source_color`
hint, and `ALBEDO` and `EMISSION` are read as sRGB: the engine linearises them after
`fragment()`. Measured with Godot 4.5.2 and 4.6 (ImageTexture, imported PNG,
AtlasTexture; lit and unshaded). So a shader compares a frame's exact colour with
the sampled value directly (`c.rgb * 255.0`) and writes sRGB colours to `ALBEDO`.

What the shaders do today:
- `dr_creature_crack_glow` and `dr_creature_crack_halo` match the crack colour on the
  sampled value and also on its `linear_to_srgb` form. Only the first hits in this
  renderer; the second is meant for a renderer that linearises `source_color`
  samplers (Forward+, Mobile; not measured, the project does not use them).
- `dr_creature_palette_ramp` (Slime) applies `linear_to_srgb` to the sampled grey and
  writes `srgb_to_linear(col)` to `ALBEDO`. Both conversions are one too many here
  and partly cancel: the grey reaches the ramp brighter than stored and the result is
  shown darker than the ramp's colour. The Slime look approved in the game
  (2026-09-26) is this shader's output; the ramp constants in `character.json`
  therefore count for the encoded grey, not the stored one. A review page that
  shows a ramp figure must do the same (`gait_review.ramp_colour`). The glow band
  of the Slime's forms (2026-10-09) is written as it is meant to show, into
  `EMISSION` with `ALBEDO` black: unlit, the same by day and by night.

## Fadenfuchs (Phase 2 queue 3, integrated 2026-09-27, wild only)

User decisions 2026-09-26, each asked with options (full list in
`tools/blender_pixel/characters/fadenfuchs/character.json` "decisions"):

| Topic | Decision |
|---|---|
| Identity | Fadenfuchs (`fadenfuchs`), wild, catchable later; no fixed element: each individual rolls one like the Slime (five base elements, sun/moon/star 0.9 %), its cream thread lines glow in that tint |
| Model | User GLB unchanged (`art/blender/creatures/fadenfuchs/source/fox_source.glb`, upright tail), South height 104 px = ears to paws 83 px; UniRig and Icosphere dropped (J-tail reshapes stay documented candidates) |
| Threads | Missing from the GLB texture; transferred part-wise from the user's 8-view reference (`reference/`): flank line torso-relative, tail line on the inner tail edge, painted in 3D near the ray hits, only on dark fur. Band `thread` [250,242,214] |
| Rig | Hybrid: own named rig (COG, spine, neck, head, ears, 4 three-bone legs with paw IK + poles, tail chain); leg weights = UniRig leg share sharpened by smoothstep [0.15,0.5], the rest inverse-distance to the body segments |
| Frame | 128x128, profile `duskroot_pixel_creature_128` (pipeline pixel density), game PIXEL_SIZE 0.0079 (0.02 until the 2026-09-29 size check), pivot per direction from the rest frame |
| Pixel look | "pixeliger" (user 2026-09-27, variant B): the six near-equal dark fur tones read as a 3D render, so `pixelpost.cel_tones` (character.json `style.cel`) maps the fur to three hard tones by fixed luma thresholds, removes lone pixels and adds a 1-px rim light on the silhouette top |
| Sizes | Adult + juvenile (70 %, the same master rendered smaller: `build_master.py --target=juvenile`, own sprite set `v1_juvenile`); 30 % of the spawns are juveniles; they grow up later (A7) |
| Clips | idle 6x300 (neutral), walk lateral sequence 8x100 (deutlich, 0.1493 m/loop at the 0.9 m size), flee gallop 6x100 (stark, 0.7821 m/loop), curious 8x200 (neutral), sit 4+4 and sleep 6+4 (enter + loop, deutlich), jump 7 and fall 6 (physics phases like the player), pounce 9 (mouse jump, deutlich), attack 6 (active/impact events), tame 7 (deutlich) |
| Game | `game/scripts/entities/mobs/fadenfuchs.gd`, spawned by `MobDirector` in ~8 % of the chunks (`fadenfuchs_for`, domain `fadenfuchs`). Idle, wander, curious, flee (WARY), sit/sleep at rest (enter, loop, stand up = enter backwards; a hectic player startles it at once), occasional pounce, jump up 0.4-1.3 m rises and fall off drops (body stays grounded, the sprite follows the jump/fall phases). Threads glow via `dr_creature_crack_glow` + halo with `crack_colour` = the thread band |

Later (user decision 2026-09-26, keep for the taming mechanic): taming comes as its own
mechanic, and with it the companion behaviour (follow, attack against slimes with the
attack events, the tame clip). A second tamed animal swaps the companion slot, but the
previous one is not released: it is stored for now and later parked in the base. The
save state then needs the animal kind (today `mobs.companion` = {spawn_id, element};
the `spawn_id` prefix `fadenfuchs@` already names it).

Commands:

```text
Blender --background --factory-startup --python tools/blender_pixel/characters/fadenfuchs/build_master.py -- --save
Blender --background --factory-startup --python tools/blender_pixel/characters/fadenfuchs/build_master.py -- --save-copy=build/variants/fadenfuchs_juvenile.blend --target=juvenile
python3 tools/blender_pixel/build.py fadenfuchs static idle walk flee curious sit sleep jump fall pounce attack tame
python3 tools/blender_pixel/build.py fadenfuchs static idle walk flee curious sit sleep jump fall pounce attack tame --blend build/variants/fadenfuchs_juvenile.blend --out build/sprites/fadenfuchs_juvenile
python3 tools/blender_pixel/creature_export.py fadenfuchs --version v1
python3 tools/blender_pixel/creature_export.py fadenfuchs --version v1 --variant juvenile
Godot --path game --script res://tests/capture_fadenfuchs_review.gd -- <tag>   # in-game review shots
```

## Fragment mobs (Glutkäfer, Eisschnepfe, Kiesel-Molch; branch `feature/fragment-mobs`, 2026-09-29)

User brief and decisions: `Documentation/domains/entities/fragment-mobs-brief.md`. Sources: the
user's Meshy GLBs (generic UniRig auto-rig, ~20 k faces, 4096² textures, no animations; LFS in
`art/blender/creatures/<id>/source/`) and their 8-view reference sheets.

**Shared creature kit** (the fragment mobs build entirely from it; the Fadenfuchs and Moosling keep their own
body import, texture masks and weights but use its helpers, material and (fox) rig; the Slime and Rifthollow
builders use `master_common.py`. Every approved character was checked structurally and pixel-identical against
its runtime frames after the move, 2026-09-29/30):

| Tool | Role |
|---|---|
| `tools/blender_pixel/creature_master.py` | master scene from character.json: GLB import (sha256 and drop list checked), real-size scaling at the game texel density (`real_scale` m per GLB unit, `game_pixel_size`), centre on the feet / the body / named joints, textures, actions; `--save`, `--save-copy`, `--style` |
| `tools/blender_pixel/creature_material.py` | toon material (light steps x base colour or a flat sRGB colour, glow texels in the exact energy band) and the glow mask from colour rules limited by UniRig weights (`glow`) |
| `tools/blender_pixel/creature_rig.py` | own named rig from UniRig joints and `guide_points` (`rig_setup`: `root_bone`, bones, leg IK with poles at `pole_offset`), `bind` (`weight_map` incl. `_idw` body weights, `weight_regions` to one `bone` or split by inverse distance among `bones`, optionally taking only the weights of the bones named in `from`) |
| `tools/blender_pixel/master_common.py` | helpers for every master builder: scene (`reset_scene`, `ensure_collection`, `move_to_collection`) and direction root (`new_scene`, needs character.json `prefix` and `direction_root`), `save_blend_copy`, texture I/O (`save_png`, `image_pixels`, GLB `base_texture`, `drop_glb_images`), `luma`/`hsv`/`srgb_to_linear`/`band_rgba`, `constant_ramp`, `smoothstep`, `segment_distance`, `calibrate_pole`, `finish_rig`, `assign_weights` |
| `tools/blender_pixel/creature_actions.py` | stepped CONSTANT keying, pose styles (stride on the rig's IK targets), loop keys; poses may carry an unscaled `_add` (flight lift) and an `_fx` part (`split_fx`); the procedural helper `sampled` (a motion function sampled at each key pose's start time); `MIN_KEY_GAP` is `creature_gait.KEY_GAP` |
| `tools/blender_pixel/clip_motion.py` | pure Python, shared by the clip modules of every Ancient (Sylvaroth's `clips_move.py`, `clips_combat.py`, `actions.py` and Gaiathyr's import it directly): the curves `wave`, `envelope`, `ring`; the pose parts `FX_KEY` (`_fx`), `FK_KEY` (`_fk`), `merge`, `fx_pose`, `shown` (an FX entry only while visible, `VISIBLE`), `per_side` (the keyword values for one side out of `_l` / `_r` keys); the effect motions `burst`, `swirl`, `fall`, `shockwave`, `puffs` (dust clouds); `step` (a limb control's step from one spot to another) |
| `tools/blender_pixel/creature_limbs.py` | Blender: limbs on IK controls that a clip may swing free (joint angles under `FK_KEY`, `solve()`, `pin`, the reach check; see "Gaiathyr", row "Stance and limbs") |
| `tools/blender_pixel/creature_fx.py` | environment attacks with self-modelled effects (below): FX models, rigs and weights, the optional triangle budget (checked only when `character.json` has `fx_triangles`), the ground-mask holdout, stepped FX actions, the FX render pass |
| `tools/blender_pixel/fx_materials.py` | FX materials: toon on a flat colour, the exact glow band, and the ground material (the game's terrain textures, top/side, stuck to chunks or live in place) with `set_ground` |
| `tools/blender_pixel/fx_meshes.py` | pure-geometry effect generators built from triangles (numpy, no bpy) |
| `tools/blender_pixel/creature_reference.py` | cuts an 8-view sheet (magenta key or flood fill, `cuts_x`; transparent sheets by `search_boxes`, Fadenfuchs), frames the views at the render's South height, derives the palette (also from a pre-cut `reference_dir`, Moosling) |
| `tools/blender_pixel/model_gate.py` | clay / pixel / reference sheet (`--looks`: look variants) |
| `tools/blender_pixel/style_variants.py` | every clip in neutral / deutlich / stark for the user's choice (compare page `compare.py --creature <id>`, "alle Clips" view) |
| `pixelpost` style keys | `grade`, `chunky`, `outline_mode: outer`, `energy_mode: area` (absent = unchanged output; the fox idle stays pixel-identical) |
| `tools/blender_pixel/creature_cplus.py`, `creature_layers.py`, `terrain_sets.py` | look C+ for animated layers (body and FX, needs the data pass) and its `derive`; the parallel post of every clip's layers into logical frames; the terrain texture sets shared by the FX ground material and the post |

Decisions per gate (full list in each `character.json` "decisions"):

| Gate | Decision |
|---|---|
| Sizes | Glutkäfer 0.54 × 0.84 m (0.94 m wide incl. legs), Eisschnepfe ~0.55 m perched / ~1.6 m span, Kiesel-Molch 1.3 m long; game PIXEL_SIZE 0.0079 (fox density; A7 re-renders every creature at the player's density) |
| Model gate | GLBs unchanged; frames 160 (beetle, anchor row 116), 256 (bird, row 204), 192 (newt, row 140, centred on the body) |
| Look | Glutkäfer C (chunky + contrast grade) with a clear 1-px outer outline like the reference (user); Eisschnepfe and Kiesel-Molch A (standard) |
| Glow (game crack glow in the element tint) | beetle magma cracks + eyes; bird eyes, chest crystal and wing-tip rime; newt eyes only, subtle (glow 0.6) |
| Rig gate | approved from the clay stress sheets (hexapod with mandibles, fore claws and wing-case regions; bird with three-segment wings, feather bones on the hand, tucked legs; newt with snaking spine, three-bone tail) |
| Clips | beetle idle 6, scratch 6, hiss 4, glutsporn 7, magma_spit 10 (since 2026-10-08 its walk and scuttle are planned gaits, it stands on a new stance and has four idle variants, see "Glutkäfer (runtime v2)"); bird perch 6, hop 6, takeoff 6, flap 6, glide 4, dive 7, frostfieder 8, land 5; newt idle 6, walk 8, graze 6, still 1, curl 5 (+ backwards = uncurl), curled 2, ram_windup 4, ram 4, stomp 8 (since 2026-10-06 its walk and ram are planned gaits, see "Kiesel-Molch (runtime v2)"); each hurt 3 and death 8 |
| Flight | flight clips hold the body `flight_lift_m` (0.35 master m) above the anchor; `height_px` is minus that lift, the game adds its own altitude |

Commands:

```text
python3 tools/blender_pixel/creature_reference.py <id> --frame --palette 24 --write
Blender --background --factory-startup --python tools/blender_pixel/characters/<id>/build_master.py -- --save
python3 tools/blender_pixel/build.py <id> static
python3 tools/blender_pixel/model_gate.py <id> [--looks]
python3 tools/blender_pixel/style_variants.py <id> <clip> ...   # neutral / deutlich / stark
python3 tools/blender_pixel/compare.py --creature <id>           # build/sprites/compare_<id>.html
python3 tools/blender_pixel/creature_export.py <id> --version v1
```

## Meshy raw models through the API (user 2026-10-20, branch `feature/meshy-pipeline`)

Meshy delivers only the raw model; the look comes from this pipeline (toon material on the base colour, palette, pixelize, outline). The new creatures, the flying mounts and NPCs get their raw models this way (the Firnhauer is the pilot); the cave creatures and the elementals stay self-modelled. Props, building pieces, portals and small nature props are self-modelled in Blender; Meshy models of them are inspiration only (user 2026-10-20: the downloaded packs did not fit the Duskroot ambience; the first such set: "Element portals" below). The workflow, the commands and the rules are in the skill `.claude/skills/duskroot-meshy/SKILL.md`.

- `tools/meshy/meshy_generate.py`: a batch plan (`Documentation/prompts/meshy/<batch>.json`) → image to 3D from a Codex mockup, **mesh only** per variant → contact sheet → the user's `--pick` → retexture of the pick (base colour 2k, no PBR) → for humanoids optionally Meshy's auto-rig as a joint guide. Each sending run needs `--max-credits` and is refused over the cap or the balance; the task id is saved before polling (a resume never pays twice).
- `tools/meshy/meshy_intake.py`: supplied GLBs (web-UI downloads, attachments) are read as data, described (triangles, rig, size) and archived unchanged with `SHA256SUMS`.
- `tools/meshy/preview_sheet.py`: six Blender Workbench views per GLB (four sides, the three-quarter view textured and as clay) on one contact sheet.
- Originals: `~/Desktop/Duskroot_Archive/source_models/<date>_meshy_<batch>/` and `<date>_intake_<batch>/`. After the user's pick, a creature's GLB goes into `art/blender/creatures/<id>/source/` (LFS) with a `source_model` block in `character.json`, and enters the shared creature kit like the fragment mobs; quadrupeds get the pipeline's own rig from `guide_points`. A prop pack gets a spec in `props/split_sources.py`, then the C+ render in `world_props.py`.
- Meshy GLBs are normalised to about 2 units: `real_scale` comes from the real size. Web-UI downloads hold 0.8–4.5 M triangles and are decimated locally.

## Self-modelled creatures (cave creatures, branch `feature/a48-cave-creatures`, 2026-10-09)

User decision 2026-10-09: the cave creatures (Hohlspinne, Glimmfalter, Erzknacker) and the elementals have no
Meshy model; they are **modelled in Blender by code**, with no triangle limit but efficiently, at the highest
quality. Brief and decisions: `Documentation/domains/entities/cave-creatures-brief.md`.

**How it fits the kit.** `characters/<id>/source_model.py` builds the creature from parts and writes a GLB with
a guide armature (`art/blender/creatures/<id>/source/<id>_source.glb`, LFS, built deterministically: the same
sha256 on every run). The shared creature kit imports that GLB exactly like a Meshy source (mesh `Mesh0`,
joints `<bone>.head` / `.tail`, one vertex group per guide bone, `drop_objects` `Icosphere` and
`SourceArmature`); `creature_master.py`, `creature_rig.py` and `creature_material.py` are unchanged.

| Tool | Role |
|---|---|
| `tools/blender_pixel/creature_source.py` | Blender side: `Source` (parts with a look and a guide bone, `pair` / `both` for mirrored parts, the bake of all looks into one base colour texture, the GLB export), part helpers (`ellipsoid`, `pixel_plates`, `spike`, `shape`, `pressed`, `facet`, `mirrored`, beside the prop kit's `blob`, `limb`, `lathe`, `crystal`) and look helpers: a look is a function (node tree, object-space position) -> colour built from 0/1 masks (`less`, `seams`, `cell_pick`, `dots`, `oval`, `stripes`, `facing`, `both_of`, `either`, `invert`) and `pick` between two tones |
| `tools/blender_pixel/ramp_palette.py` | the palette of a self-modelled creature from character.json `ramps`, the closure check, `--series` to generate a ramp |
| `tools/blender_pixel/ramp_variants.py` | review sheet of colour variants: key ramps and glow bands swapped as the game will do it |

**Flat tones and closed ramps.** A self-modelled texture has no painted shading, so the toon light carries all
of it: character.json `light.steps` are four steps, each 0.55 of the one above (linear: 1, 0.55, 0.3025,
0.166). A look only uses tones from character.json `ramps` (name -> colours, dark to light) whose neighbours
stand one light step apart, so a tone at index i renders at i, i-1, i-2 and i-3 and the post's snap to the
nearest palette colour always lands on the same ramp. `ramp_palette.py <id>` proves it (it names every tone
whose lit colour would leave its ramp) and `--write` stores the palette: every ramp colour plus the reserved
bands. `--series R,G,B --count N [--shift R,G,B]` prints a ramp from its top tone; the shift turns every step
down toward another hue (the stone and chitin ramps turn violet in the shadows). Looks draw shapes with flat
tones (plates, joints, bands, flecks), never gradients.

**Key ramps and the glow band.** What the game recolours per variant wears a key ramp: the exact light series
of one top tone (no shift), which nothing else on the creature comes near. The game swaps those exact colours
step by step (the Erzknacker's ore: copper, iron, silver, Dämmererz; the Hohlspinne's crescent and eyes: the
rift's element). What glows is baked in the glow band's colour and found by the kit's `glow` rules; the game's
creature glow shader already tints that band by element (the Glimmfalter). character.json `variants` lists
them (`ramps`: key ramp -> colours, `bands`: band -> colour, `glow`), and
`ramp_variants.py <id> [--clip C --frame N --views s,se,e --columns N --scale N]` shows them on a mid and a
dark ground. In the game `KeyRamp` swaps them through the creature shader (`swap_from` / `swap_to`); the game reads
the ramps from `game/data/creatures/key_ramps.json`, written by `python3 tools/blender_pixel/key_ramps_export.py`
(run it after any change to a key ramp or its variants; `--check` is part of the full suite).

**Drawn parts.** Where a small figure needs pixel-level control, a flat part is drawn as a table of characters,
one per pixel of the game's texel size, and built by `pixel_plates` as thin squares in flat tones: seen face on
the drawing lands pixel for pixel (the Glimmfalter's wings and antennae). The first Glimmfalter (flat wings
with oval patches) was rejected by the user; the drawn one was approved.

**A reference without a sheet.** `canonical_reference` and `reference_dir` point at the concept blockout view
the user decided on (`art/blender/creatures/<id>/concept/south.png`); the model gate shows it in its
reference row.

State (2026-10-09): all three models, their rigs and all their clips approved by the user; runtime v1 of the
three creatures and their two thrown objects is exported (see "Cave creatures: rigs, gaits and clips" below).
The game side is built (2026-10-10, not seen in the game): see "Cave creatures in the game" below.

| Creature | Frame, size | Model | Open |
|---|---|---|---|
| Erzknacker | 256 px (`duskroot_pixel_creature_256`, anchor row 186); 1.1 m long, 0.91 m wide, 0.38 m high at the back (0.6 m with the crystals) | stone armour in plates with lit edges and pores, crusher mandibles, six stout legs with clawed feet; ore clusters (faceted crystals, growth bands, glints, a druse, a rock socket) and ore in the armour's joints, all in the key ramp `ore` (7 tones); amber eyes glow | the game package |
| Hohlspinne | 256 px; 1.15 m over the leg tips, 0.56 m high | dark chitin with bristle flecks, eight arched legs of three parts, a matt crescent and pale eyes in the key ramp `mark`; nothing glows | the game package |
| Glimmfalter | 128 px (anchor row 112); wingspan 0.45 m | wings and antennae drawn (a crescent on the fore wing, a ring on the hind wing, dots in the edge's scallops, all in the glow band), a modelled furry body; rig and postures built (`poses.py`: it hovers reared up by 58 degrees so its wings face the viewer, its wings beat, it sits with them folded to a roof) | the game package |

Commands:

```text
Blender --background --factory-startup --python tools/blender_pixel/characters/<id>/source_model.py   # the GLB; put its sha256 into character.json
python3 tools/blender_pixel/ramp_palette.py <id> [--write]
Blender --background --factory-startup --python tools/blender_pixel/characters/<id>/build_master.py -- --save
python3 tools/blender_pixel/build.py <id> static        # then model_gate.py <id>, ramp_variants.py <id>
```

### Cave creatures: rigs, gaits and clips (runtime v1, approved 2026-10-09)

User approvals 2026-10-09 (brief, "Rig and animation gates"): both rigs on their stress poses, all clips of the
three creatures, the web lump and the rock splinters.

**Shared tools added for them** (every one is generic; the next many-legged creature copies `characters/erzknacker/`):

| Tool | Role |
|---|---|
| `tools/blender_pixel/creature_reach.py` | pure Python: `Legs.of(character.json, forward_girdles, ...)`: the limbs of `rig_setup.plan` with their rest spots, `foot_offsets`, `planned_feet`, `fit` (a girdle turns toward its planted foot up to `max_bend`, the body comes down for the rest, a foot in the air is carried toward its root: the newt's and the Glutkäfer's rule as one function), `turned`, and `rigid` (the whole pose carried by one rotation and move: a wall, a thread, a roll onto the back). `OFF_GROUND` marks such a pose |
| `tools/blender_pixel/creature_gait_kit.py` | pure Python: `Kit(legs, gaits, strikes, limits, turns, ride, ...)` builds the standard clips of a creature that walks on `creature_gait.py` patterns: `stance`, per gait the loop, `_start`, `_stop_l/_r`, `_left_l/_r`, `_right_l/_r`, the gait changes `<a>_to_<b>_l/_r`, `turn_left/right` and the quick `turn_fast_left/right`; `specs()`, `runtime()` (the gait table), `check()` (`creature_gait.clip_faults` plus the reach of every pose), `report()`. A creature's `gaits.py` holds its numbers and the body's ride and adds its own clips (`Clip` with a `body` overlay: the Erzknacker's `charge_hit`). `Limits.curve_settle` (default 0.5 cycles, unchanged for the older figures): a gait whose feet stand longer than half a cycle (the Firnhauer's four-beat slow, duty 0.75) needs its curves' turn complete at least its stance before the end; a four-beat stop's `brake` must outlast a foot's stance. `creature_master.build` also refuses a planned pose whose IK pole comes within `creature_rig.POLE_CLEAR` (10 %) of the leg of the line root -> foot (`creature_rig.pole_faults`): a pole left at the model's rest knee lay on the Firnhauer's right fore foot's stride and the knee flicked out (2026-10-26); every older planned creature passes |
| `tools/blender_pixel/plan_measure.py` | Blender: measures `rig_setup.plan` on a built master (`--write`), refuses girdles without one shared pivot, prints how far each leg is stretched at rest |
| `tools/blender_pixel/creature_ground.py` | Blender: reports every key pose in which a part of the posed mesh is lower than `--below` under the ground, with the bone that owns the lowest vertex. A sprite has no ground to hide behind |
| `creature_actions.guarded` (character.json `rig_setup.ground_guards`) | as a pose is keyed, each guard turns its `bones` about `axis` by the least angle that keeps its `points` (riding on their bones) `floor` m above the ground, in the listed order (the Erzknacker: head, mandibles, feelers; the Hohlspinne: jaws, feelers). Poses with the key `_off_ground` are left alone. Creatures without the key are keyed exactly as before (proof below) |
| `rig_setup.markers` (`creature_motion.py`, `creature_export.py`) | spots the game needs per pose and cannot read from a sprite: `{name: {"points": [{"bone", "at"}], "clips": [...]}}` -> library.json `markers_m` `{name: {clip: [[left, forward, up] per pose]}}` in game metres (the Erzknacker's `jaws` between the mandible tips: sparks; the Hohlspinne's `spinnerets`: the thread's end and where the web lump leaves) |
| `tools/blender_pixel/creature_thrown.py` | Blender: a creature's small thrown object as its own figure, modelled from triangles (`fx_meshes.py`) on flat tones of the parent's ramps (`fx_bands`), with the parent's light, palette and ramps (checked); a `characters/<id>/build_master.py` holds the model and its poses. The Eisschnepfe's shard stays as it is (cut from the bird's model) |
| `creature_export.py` | a flier without walking clips (the Glimmfalter) still gets its `runtime` (the flight table), `pixel_size` and `ground_anchor` |

**Lessons built into them.** A scaled COG (squash) takes every IK leg off its foot (up to 3 px here): the cave
creatures' pose helpers have no squash. glTF keeps a guide bone's direction but its tail only where it has
exactly one child: a girdle bone is defined from joint to joint. A part thinner than three pixels renders as
outline only (the web lump's loose threads became one thick tapering strand).

| Creature | Rig | Locomotion | Clips | Runtime |
|---|---|---|---|---|
| Erzknacker | COG, BODY, ABDOMEN, THORAX (front and middle legs), HEAD, wing cases, mandibles with tips, feelers, six legs of three bones on IK with poles; the legs stand 64 % stretched | `gaits.py` on the kit: tripod `walk` 0.4 m/s (6 poses) and `charge` 2.0 m/s (4 poses, each tripod stands 0.3 of the cycle), 27 planned clips incl. `charge_hit_l/_r` (the charge's stop with the ram's blow laid over it; gait-table exit `hit`); step sound by distance (`runtime.step_gap_m` 0.4) | `idle`, `idle_scent`, `idle_whet`, `feed` (`spark_ms`), `threaten` (`clack_ms`), `strike`, `ram_windup` (telegraph, then `charge_start`), `shell_in` / `shell_hold` / `shell_out`, `slam` (0.7 s telegraph), `hurt`, `death` | `game/assets/runtime/creatures/erzknacker/v1/`: 40 clips, 1672 frames |
| Hohlspinne | COG under the fore body, PROSOMA (all eight legs), ABDOMEN, jaws with fangs, feelers with tips, eight legs of three bones on IK; the pointed foot hangs on its control | `gaits.py` on the kit: alternating fours, `creep` 0.6 m/s (8 poses) and `scuttle` 2.6 m/s (4 poses, a four stands 0.35 of the cycle), 25 planned clips; no step sound of its own (`step_gap_m` 0) | `idle`, `idle_clean`, `idle_feel`, `bite`, `flinch`, `web_throw` (0.7 s telegraph, the lump leaves on the fling), `hurt`, `death` (on its back), `wall_lurk` and `wall_leap` (head down; `wall_lift_m`: its middle up the wall from the pivot), `descend` and `land` (`hang_lift_m`, `thread_ms`) | `.../hohlspinne/v1/`: 37 clips, 1720 frames |
| Glimmfalter | as at the model gate (no legs on IK: it flies and sits) | none planned: `runtime.flight` (modes `flutter`, `glide`, `scatter`; it turns on the beat) and `pace_mps` (0.7 wandering, 3.0 scattering) for `FragmentFlight` | `flutter` 6, `glide` 3, `scatter` 4, `sit` 4, `takeoff`, `land`, `hurt`, `death` (`fall_ms`, `land_ms`, `dust_ms`); flight clips carry `flight_lift_m` 0.32 (24 px) like the Eisschnepfe's | `.../glimmfalter/v1/`: 8 clips, 288 frames |
| Web lump | `characters/hohlspinne_lump/` (profile `duskroot_pixel_creature_96`) | | `fly` 4 poses: a wound ball of 0.22 m master with a trailing strand; always silk pale (user) | `.../hohlspinne_lump/v1/`: 32 frames |
| Rock splinters | `characters/erzknacker_splinter/` (three splinters in one master, each on its own bone) | | `fly_a`, `fly_b`, `fly_c`, 4 poses each; the game recolours the stone ramp to the ground (user) | `.../erzknacker_splinter/v1/`: 96 frames |

Checked (2026-10-09): `gaits.check()` clean for both walkers (52 planned clips); Blender's reach check clean for
every planned and keyed pose (4 mm); `creature_ground.py`: no pose of the three creatures lower than 3 cm
under the ground (the spider's wall poses reach below their pivot on purpose); exported motion data: a planted
foot drifts at most 0.14 mm (26 and 24 travel clips), the loops' paces are exactly 0.4, 2.0, 0.6 and 2.6 m/s;
the Erzknacker's planning moved into the kit with poses, specs, gait table and check fingerprint-identical;
the action builder's change proved on the Glutkäfer (`walk`, `hurt` and `death` rendered from a rebuilt master
copy: all 136 frames pixel-identical to v2); code review by the reviewer agent done and fixed (a girdle check
that could not fail, one row list shared by a standing clip's travel, a marker export that would have been
dropped silently, dead names, three copies of "show an action on a reset rig" now `creature_rig.show_action`),
after which the planned clips are fingerprint-identical and 800 sample frames of the three creatures and all
128 frames of the thrown objects render pixel-identical from the rebuilt masters; full suite green (11535 checks).
Not seen in the game: everything (the game package of 2026-10-10 built the actors without a Godot window).

**Cave creatures in the game (2026-10-10).** Decisions, values and the full description are in the brief
(`Documentation/domains/entities/cave-creatures-brief.md`, "The game package as built"). On the shared foundation,
nothing private: `erzknacker.gd` and `hohlspinne.gd` walk by `FragmentStride`, `glimmfalter.gd` flies by
`FragmentFlight` with `GlimmfalterSwarm` as the swarm's mind; `RockSplinter` and `WebLump` are `MobProjectile`s;
`FragmentSpawner` spawns all of them from the cave's plan. Added to the foundation for them:
`GaitWalker.exit_by` (a loop's own exit by name, the Erzknacker's `hit`), `FragmentStride.marker(name)` (a
`markers_m` spot of the pose shown, in the world), `MobProjectile.clip` (which clip of its export a thrown object
shows), `FragmentSpawner.drops(..., matter)` and a kind's own `amount`, the particle preset `sparks`, the status
effect `webbed`. Test: `Godot --headless --path game --script res://tests/test_cave_creatures.gd`.

Commands:

```text
Blender --background <master.blend> --python tools/blender_pixel/plan_measure.py -- <id> <limb names> [--write]
python3 tools/blender_pixel/gait_specs.py <id>
Blender --background --factory-startup --python tools/blender_pixel/characters/<id>/build_master.py -- --save
Blender --background <master.blend> --python tools/blender_pixel/creature_ground.py -- <id> [--below 0.03] [clip ...]
python3 tools/blender_pixel/build.py <id> <clips>; python3 tools/blender_pixel/pose_sheet.py <id> <clip> --scale 2
python3 tools/blender_pixel/creature_export.py <id> --version v1
python3 tools/blender_pixel/gait_review.py <id>; python3 tools/blender_pixel/compare.py --creature <id>
Blender --background --factory-startup --python tools/blender_pixel/characters/<thrown id>/build_master.py
```

## Elementals (2026-10-09/10: earth and flame approved and in the game on the test stage)

The caves' mini bosses (decisions: `Documentation/domains/entities/cave-creatures-brief.md`, "Elementals"): floating
figures after the user's image, one per element, each self-modelled with its own shapes. What all of them share
lives in `tools/blender_pixel/elementals/`, so an element brings only its shapes, its two attacks and its effects:

| Module | Role |
|---|---|
| `layout.py` (pure) | the blockout every figure is built on (each part's rest spot and size), the hover height, the guide bones and the rig. **Every part has a bone of its own** in the model's axes (each torso stone, the head with jaw and brows, the hands with three claws and a thumb, the growths, the chips); the hands hang on the COG, not on the torso; the whirl has a bone per tier. `HAND_LAYERS`: the free hands |
| `kit.py`, `whirl.py`, `<element>.py` (Blender) | parts and looks (`hewn` boulders, crystals whose faces wear their own tones, `stone` plates with joints and lit edges), the whirl, the element's own shapes |
| `master.py` (Blender) | the figure's master: the shared creature master, then **each hand cut out of the body mesh as an object of its own** (`<prefix>_GEO_hand_l/_r`, same rig and material) |
| `poses.py` (pure) | pose tools (`track`, `hand`, `hand_to`, `spread`, `mirrored`, `gone`), the whirl, the hover (`drift`) with its second-phase stance, the heap (`rubble`) |
| `clips_life.py`, `clips_move.py`, `clips_fight.py`, `clips_<element>.py` (pure) | the motions as functions of (seconds, phase) |
| `clips.py` (pure) | **the clip list**: which motion, how long, loop or held, phases, the twin of the second phase, the free hands' own clips, the effects' own clips; `specs` (character.json "animations" with each hand's spot per pose), `clip` (key poses with their effect part) and `check` (the rules below) |
| `fx_<element>_motion.py` (pure), `fx_<element>.py` (Blender) | the element's effects: names, sizes, how each clip moves them; the objects |
| `rig.py <id>` | writes `rig_setup`, `layers` and `animations` into character.json (never edited there); refuses while `clips.check` reports a fault |
| `build.py <id> [clips] [--jobs N]` | renders (one Blender process per clip) and posts in look C+; fails when a pose reaches the frame's edge |
| `review.py <id> <name> <label>=clip:<clip> ...` | review stills and GIFs at a whole-number scale on a mid and a dark ground beside the 1.75 m player bar, the clip's hands and effects laid over it |

**The whirl is part of the figure**: modelled with it, on bones of the same rig and rendered into the same frames,
so body, hands and whirl cover each other correctly from every side (a whirl layer of its own would cover the free
hands wrongly; a shader or particles cannot hold the pixel look). It is built for one sector and set three times
round the axis and its looks are flat tones, so the spin shows the same picture after a third of a turn. Rules the
clips are built on (`clips.check`): over every clip each tier turns a **whole number of sectors** and **less than
half a sector per pose** (five sectors in twelve poses is the fastest table; faster, the stepped spin reads
backward), a loop closes, and a clip that returns to the hover ends on the hover's first pose (`poses.beat`: a
whole number of bobs per clip). A clip of N poses is N beats long and hands over to the next clip's first pose.

**The hands are layers** (user 2026-10-09: they move free of the body in every direction, also seeking the
player). character.json `layers` (name -> objects) is a general switch of `blender_render_rig.render_character`:
the character pass leaves those objects out and each layer gets a pass of its own with every other body mesh held
out (frames `<clip>_<layer>`, with the data pass; manifest `layers`). `creature_layers.post_character` posts each in
the body's look with its outline and contour drawn against the body and the other layers of the same pose
(`pixel/main/<clip>_<layer>/`), and the effects see the whole figure. Body, whirl and chips stay one picture. A
character without `layers` renders and posts as before (proved pixel-identical on the Erzknacker's static frames).
Every clip's spec carries `hands_m`: each palm's spot per pose in real metres from the ground under the figure
(to its left, forward, up), so the game takes a hand over and gives it back without a jump. The blow marks the
hand it throws (`free_hand`: the layer and the pose from which it is the game's); the hand's own pictures are the
clips `fist_fly`, `fist_hit` (its last pose holds while it sticks), `fist_pull` and `hand_return`, each for both
hands, rendered as the hand layer alone over the frame's ground point.

**Two phases.** `drift(w, phase)` gives the second stance (reared up, stones farther apart, claws spread) and
`funnel(phase)` the wider, taller, faster whirl; every clip a fight can show then exists a second time as
`p2_<clip>`, sampled from the same motion.

**Effects** (FX layer, look C+, the ground set of the caves: stone): the slam's shock ring, crack stars, debris
and dust, the shell's slabs of ground (they break out round it, lean in, and fly outward with the burst), an
amber pulse, dust under the rush. Two effects are **actors of their own** with clips that show no figure
(`only_fx`): `column` (a rock column of segments with rust bands and amber crystals breaks out, stands and
crumbles; the game sets a row of them toward the player, so the row follows the ground and any aim) and
`splinter` (the thrown amber splinter).

The earth pilot (`characters/elemental_earth`, 384 px creature profile, 1.90 m, look C+): 54 clips, 425 poses.
**Model, clips and effects approved by the user on 2026-10-10** (pixel renders in eight directions, GIFs of every
clip group, a demo of the blow with the fist led as the game will lead it).

```text
python3 tools/blender_pixel/elementals/rig.py elemental_earth
python3 tools/blender_pixel/source_build.py elemental_earth [--no-source]
uv run --with pillow python tools/blender_pixel/elementals/build.py elemental_earth [clips] --jobs 6
uv run --with pillow python tools/blender_pixel/elementals/review.py elemental_earth <name> "Label=clip:slam" --views s,se,e
```

### The game side (earth, 2026-10-10, branch `claude/heuristic-northcutt-04b156`)

User decisions of the fourth round (2026-10-10): attacks are picked **by distance** (near, up to 2.5 m: slam or
blow; middle, up to 6 m: blow or rush; far: splinter throw or rush; never the same twice in a row; 1.6 s between
two attacks, 1.0 s in phase two); **every fourth attack is one of its element, in phase two every second** (near
the shell, otherwise the columns); the columns' row runs **straight or follows the player, picked at random in
both phases** (five columns, seven in phase two, the first 1.5 m ahead, 1.4 m apart, 0.15 s between two, a
following row bends at most 25 degrees per column); three splinters at **9 m/s in a fan of 12 degrees**, 12 m
far, pillars stop them; a hit on the **stuck fist counts 1.5 times** on its health; the shell takes **80 % off**
a hit; the rush throws at **10 m/s**; it **floats and keeps to its level** (water, snow and swamp do not slow it,
a step or drop of 0.4 m or more is a wall); **a test stage first**, the chamber with the cave session; as a heap
after a retreat it is **whole again** (full health, phase one); sounds: grinding stone with a bright resinous
ring for the amber, all generated after a dry run.

| Part | How |
|---|---|
| Export | `python3 tools/blender_pixel/creature_export.py elemental_earth --version v1 --layers` -> `game/assets/runtime/creatures/elemental_earth/v1/` (schema 3, `layered_strips`, 1272 strips, 35 MB; character.json `runtime_group` names the folder, `build_command` the provenance's build line). A figure with character.json `layers` exports each layer as strips of its own (`layers/<layer>/<clip>/<direction>.png`, library.json `layers.frames`), with `hands_m`, `free_hand`, `phases`, `clip_phase`, `turn_deg`, `only_layer` and `only_fx`; a clip marked `only_layer` or `only_fx` has no body strips, a clip marked `"game": false` is not exported, a figure without planned strides is not measured in Blender. The free hands' own clips carry their palm spot too (`clips.specs`). Proof for the shared exporter: Gaiathyr v1 re-exports byte for byte (968 strips and library.json), Sylvaroth v2 pixel for pixel with the same library.json (its committed strips are RGBA from before the palette PNGs) |
| `ElementalActor` | `game/scripts/entities/elementals/elemental_actor.gd`: the body, the stepped clock on the physics step, the state machine (one `_enter_` / `_tick_` / `_end_` method per state, as `FragmentMob`: rest, assemble, ready, turn, glide, the attacks, catch, hit, phase_change, fall_apart, death, dead), `take_hit`, the drops, `as_data` / `restore`. Health through the `Entity` record (640, phase two from half). It glides evenly at 1.6 / 2.3 m/s with the start and stop clips' ramps, slides round a pillar, turns by the 45 degree clips on the spot and faces its way by octant while it glides. `ActorContact` holds it on the ground (no hop, no pace: it floats), its whirl's foot reports a footfall every 0.8 m through `Footfalls`, and the stones of assemble, fall_apart and death land through it too |
| `ElementalFight` | the attack choice and what each attack's pose does: every blow through `WorldImpacts` (`ElementalActor.strike`; its own fists are spared; a `probe` blow is only dealt when somebody stands in it). Values: blow 28, slam 34 (reach 1.72 / 2.18 m by phase), rush 30 (6 m/s over 7 m, a ram arc at every pose, each body once, the player is not solid for it meanwhile), splinter 16, column 26 (a row hits each body once), shell ring 30 (reach 3 m). No dent in the terrain (only Ancients dent) |
| The hands | `ElementalHands` leads both, each an `ElementalHand` (simulation: ATTACHED, FLY, HIT, PULL, RETURN, WAIT), an `ElementalPiece` (its picture) and an `ElementalFist` (its body in `world_actors` while it sticks). The blow lets the hand go at `free_hand.from_pose` on the spot `hands_m` gives (`GaitMotion.ground_offset`, the picture's height through `ElementalPiece.rise`: the sprites are rendered at 25 degrees); it steers at 60 degrees/s for 0.5 s at 9 m/s (phase two: hunts 1.5 s at 4.5 m/s), comes down on the player, on a pillar or at its way's end, strikes on `fist_hit` pose 1, sticks 0.8 s, pulls itself loose and flies back in a bow (0.5 s) to the first pose's spot of `blow_catch`, where it waits until the body plays the catch. One-handed the elemental only rushes or pulls its shell |
| `ElementalPiece` | extends `AncientLook`: one render layer and the effect of the clip it plays, or an effect alone, at its own place with the same glow and a light. Over its body a hand shows the body clip's layer frames 2 mm toward the camera |
| Columns, splinters | `ElementalColumn` (the `column` clip on the ground where the row leads; the blow at its rise; amber light while it stands) and `ElementalSplinter` (the `splinter` loop, an amber light, breaks on what is solid) |
| Light | the amber light at its core and the glow of eyes, core and veins (`AncientLook`, character.json `runtime`), stepped from pose to pose (`BREATH`), dim as a heap, stronger in phase two, a flash on the slam, the shell's burst, the phase change and its death |
| Sounds | 19 events `sfx_cr_elem_earth_*` (sfx-master-plan §4.10), cued by `ElementalActor.sound` where they happen (played when the catalogue has them), the whirl as a loop at the figure while it is up. `ElementalVoice` gives each event its own gain (the takes' mean levels lie between -14 and -30 dB at the same peak; brought to about the Ancients' blows plus 4 dB, approved by the user on the stage, 2026-10-10); the ground's step sound under its whirl is left out, dust and tremor stay |
| Stage | `ElementalStage` (`--stage=elemental`, or `app.developer_stage = ElementalStage.ID` and `ElementalStage.build(app)`): the stone biome, a 9.5 m place free of props, five placeholder pillars on a 4.6 m ring, the heap at its centre, the player outside its 7 m chamber |
| Checked | `game/tests/test_elemental.gd` (in `tools/check.py`, 94 checks): the export's data and strips, waking, the attack choice, every attack's blow and values, the fist's way, the second phase, the retreat, death and drops. Review: `game/tests/capture_elemental_stage.gd` (one scene per part of the fight, a frame per beat) and `tools/blender_pixel/elementals/stage_gifs.py` -> `artifacts/elemental-stage/<scene>.gif`; the whole fight against the player dummy: `capture_promo_clip.gd -- elemental` (`game/tests/promo/promo_elemental.gd`) |
| Open | the drops name ids the matter memory does not know yet (`whirl_core_earth`, `ore:<tier>`): only the stone is credited until the cave finds' ores and the Wirbelkern exist as matter (appending material indices on this branch would collide with the cave finds branch); the chamber and the spawn (cave session; `as_data` / `restore` keep a slain heap); the Dämmerkodex entry; what the Wirbelkern is for; the slam and the shell only come when the player stands within 2.5 m (it closes in to 3.2 m); after a retreat it wakes in the first-phase `assemble` |

### Flame (the Flammenwächter / Flame Warden, 2026-10-10)

The second element, and the pattern for an element whose matter is not solid (decisions: the brief's flame
table). What it adds to the shared code:

| Part | How |
|---|---|
| Fire in the post | `creature_cplus.Look._burn`, switched by character.json `cplus.fire` (`key`: the marker albedo, `tolerance`, `heats`: [colour, width in px] from a flame's rim inward, the last one the glow band): every pixel in the marker tone is layered by how deep it lies inside its flame, and a rim also runs where a nearer flame stands in front (the depth jump of the inner lines). Toon-lit or position-baked heats read as rubber or as crystals; this reads as fire from every side and under every pose. A character without the key posts as before (the earth elemental's frames are unchanged) |
| The model | `elementals/flame.py`: a body part is a `blaze` (a bundle of smooth `tongue`s in the marker tone), the eyes are an `inlay` in the face's surface on the brows' bones (a clip slants and shuts them), the whirl's bands are fire and blaze, embers instead of chips. `kit.py` took `claw` and `marks` from earth |
| Its own life | `clips.ALIVE[element]` = (pose, pose index, clip) -> pose, laid over every clip (`clips._alive`; a clip's first pose stays calm so clips hand over, and `clips.check` passes its goals through it). Flame: `clips_flame.alive` flickers every flame per pose and turns whatever lies in the heap into the **ember bed** (upright, low, eyes shut; the slain one's nearly out). `ELEMENTS[element]` may replace a shared clip (flame's `rest` is a flickering loop) |
| Clips | 62 clips, 452 poses: the shared ones, `ember_rain` (phases scoop, fling, hold, release) and the fire trail as `trail_start` / `trail` / `trail_stop` (the rush's poses, banked into the circle); `clips.check` hands any `<x>_start` over to its loop `<x>` |
| Effects | `fx_flame_motion.py` / `fx_flame.py`: flares, embers, scorch marks, no ring of light (the ring is the earth elemental's and Gaiathyr's, user). Actors of their own: `splinter` (the fireball), `ember` (mark, falling ember, burst; phases mark, burst, fade), `puddle` / `puddle_end`, `ground_fire` / `ground_fire_end`. Since 2026-10-15 the game draws ember, puddle and ground fire as shader fire (below); their v1 strips are no longer shown but still exported and loaded (their removal needs a new export version) |
| Preview | `elementals/preview.py <id>` writes `artifacts/elementals/<id>_preview.html` (self-contained: every posted clip with hands and effects, eight directions, pause and steps); the user wants gates shown this way, opened in the browser (`open <file>`) |
| The game | `ElementalArts` (`game/scripts/entities/elementals/elemental_arts.gd`): **an element's two attacks are a class of its own** (`near`, `far`, `plain`, `led`, `two_handed`, `hit_share`, `blow_effects`, `on_pose`, `step`, `enter` / `tick` / `end`, `stop`); `ElementalFight` and `ElementalActor` name no element's attack any more. `ElementalArtsEarth` holds columns and shell, `ElementalArtsFlame` the ember rain (`ElementalEmber`, `ElementalPuddle` extends the Glutkäfer's `SlagPuddle`: its rule, the elemental's picture) and the fire trail (`ElementalGroundFire`; a ring's stretches share one pause, so a crossing is one hit; it passes a pillar on the inside) |
| Fire in the game | library runtime `fire_heats` (the post's heat colours) makes `AncientLook` wear `dr_creature_fire_glow.gdshader`: fire pixels are unlit and emit (never dark at night or in a cave) and a stepped noise rises through the heats at the 100 ms beat; F9 on the stage switches it (every pass). A stronger, wider light (`light_energy` 1.5, `light_range_m` 6) |
| See-through fire (2026-10-15) | User, after the play test ("Flammen sind teilweise transparent"): the rim heats are see-through, "Mittel" (35 %, 60 %, 85 %, heart opaque; `dr_fire_heat.gdshaderinc`). **Opaque heats draw in the opaque pass and write the sprite depth; see-through ones draw in a blended `next_pass` that only tests it** (Codex's second opinion: one blended pass would lose the depth rule and the player's silhouette; dither was rejected as a look). The body: `dr_creature_fire_fringe.gdshader` after lit and halo (`dr_creature_fire.gdshaderinc` shared), only for figures with `fire_heats` |
| Shader fire (2026-10-15) | Ember rain's impact and the fire trail are drawn by `dr_fire_fx.gdshader` + `dr_fire_fx_fringe.gdshader` on an `ElementalFireCard` (an upright card computed in view space on the screen's texel grid, anchored at its node; a rect per phase): the ember (a smouldering ring tightening round the spot, a falling teardrop, a dome, a column, a ring of flame, sparks), the puddle (crust plates drifting on melt, glowing seams and lip, licking flames, cooling a heat a beat over its last 0.6 s, its light dimming with it), the trail (each stretch owns the screen columns of its segment from the stretch before, its tongues follow the ring's arc length: one wall, never doubled transparency; scorched ground under it). The ring's lights are shared, one in three stretches at 1.5 times the reach (user: "Geteilte Lichter"). Approved in the play test (user 2026-10-15: impact, trail, transparency, fight and sounds "Passt so") |
| Stage, tests | `--stage=elemental --element=flame` (through `ElementalActor.when_loaded`); `game/tests/test_elemental_flame.gd` (61 checks: what is flame's own, its library through the loader, placed_late, look_watch, shader fire, the joined ring, the body's fringe; the shared behaviour stays `test_elemental.gd`'s); `capture_elemental_stage.gd -- --element=flame <scenes>` (it keeps the player alive) |
| Performance | An elemental owns its library while it exists (role `figure`, as `AncientActor`); its effects enter through `ActorContact.enter`; a dark piece light is hidden, not left at zero energy |

```text
python3 tools/blender_pixel/elementals/rig.py elemental_flame
python3 tools/blender_pixel/source_build.py elemental_flame [--no-source]
uv run --with pillow python tools/blender_pixel/elementals/build.py elemental_flame [clips] --jobs 6     # all: about 22 minutes
uv run --with pillow python tools/blender_pixel/elementals/preview.py elemental_flame
uv run --with pillow python tools/blender_pixel/creature_export.py elemental_flame --version v1 --layers
```

Lessons: show the user a body made of the element's own matter first (not a rock body in its colours); check
the tallest poses of **both phases** of a new attack on a still before the full render (`p2_ember_rain`
touched the frame's top with its embers and was rendered again alone).

Next: the other six elements (frost, water, nature, sun, moon, star): a module beside `flame.py` / `earth.py`,
its clips and effects modules, a `characters/elemental_<element>/` folder, its `ElementalArts` class, its
entries in `ElementalActor.VERSIONS`, `MAX_HEALTH`, `DROP_MATTER` and `ElementalVoice.GAIN_DB`. A model change
after a gate is shown as a still first; a full render runs once at the end.

## Ancients: order and production pattern (user 2026-09-30, 2026-10-02)

The eight Ancients are built one after another in the order of `AncientRegistry`, each in its own fresh
session (user 2026-09-30: when one is completely finished it is documented and the next one is handed over,
same pattern). Sylvaroth is the worked example for every step and Gaiathyr the one for a figure with four
ground contacts and clips planned from a timeline; the user's briefing with each Ancient's rig
archetype is [ancients_briefing.md](ancients_briefing.md). No Ancient appears in normal play
([plan §14.3](../../Documentation/plan/ancients.md)): everything below ends on the promo/dev test stage.

| # | Ancient | Force | Archetype (briefing) | State |
|---|---|---|---|---|
| 1 | Sylvaroth | nature | heavy humanoid biped | **complete** (2026-10-02): master, 29 clips, FX layer, C+ look, runtime v2, test stage and script API, 17 sounds, locomotion and world contact. Open: idle, emerge and the attacks move to the 100 ms beat with his fight design |
| 2 | Gaiathyr | earth | colossus on fists and feet (two-armed as delivered, user 2026-10-02) | **complete** (2026-10-04): master, 39 clips at 100 ms, FX layer, C+ look, runtime v1, test stage (`--stage=ancient --ancient=gaiathyr`), four ground contacts, blows with test values, 24 sounds. Open: his fight (the blows are test values), heavy-step variants per surface with the audio package, the size of the export in git (see "Gaiathyr" below) |
| 3 | Nerevyth | water | serpentine leviathan, no legs | **next**: phase 1 handed to a fresh session (2026-10-04); source: back too flat, 15 joints (see "Carried over to the next Ancient" below) |
| 4 | Pyrathos | flame | four-legged volcanic reptile | queued |
| 5 | Iskariel | frost | slender quadruped, antlers | queued |
| 6 | Aurelion | sun | four-winged bird, floating | queued |
| 7 | Selunara | moon | floating moth / manta | queued |
| 8 | Astravae | star | abstract cosmic organism | queued |

The pattern per Ancient. Design, art and scope points are asked, never decided (skill
`duskroot-blender-sprites` §1); each phase is committed after its code check and merged only with the user's OK.

| Phase | What | Sylvaroth reference |
|---|---|---|
| 1. Blender master and review (fresh session, own worktree) | Ask first: size, clip list (movement, combat, calming), gaits, environment attacks and their effects, glow parts. Inspect the source in Blender. `tools/blender_pixel/characters/<id>/` with the rig after the briefing's archetype, a natural stance, procedural-then-stepped clips, locomotion by the locomotion quality rule (gaits as functions of time at 100 ms, start and stop, step turns, `"travel": true`; a character that plans its clips from `gaits.py` and `timeline.py` (Gaiathyr) gets its character.json entries and the runtime gait table from `python3 tools/blender_pixel/gait_specs.py <id>`), the FX layer, the data pass and the C+ look (`creature_cplus.py derive <id> --write`). Review page `ancients_preview.py --render --only <id>` (`--jobs N`: N Blender renders at a time); the user reviews, then the merge | "Ancients pilot: Sylvaroth", "Locomotion" row, "Environment attacks with self-modelled effects"; for a figure with four ground contacts "Gaiathyr" |
| 2. Game integration and sounds (fresh session) | `creature_export.py <id> --version v1 --layers` (layered strips with `feet_m`, `travel_m`, `cues`, `abilities`) into `game/assets/runtime/ancients/<id>/v1/`; `AncientActor` on the test stage (`--stage=ancient --ancient=<id>`; the export version of each Ancient is in `AncientActor.VERSIONS`) with the `runtime` block (gaits, feet, `runtime.feet` for limbs that differ in radius, shadow, weight and step sound, `runtime.travel_clips` for one-shots that carry the body, turns, hit clips); `creature_export.py` saves every strip as a palette PNG with identical pixels when it has at most 256 colours, ground contact through `ActorContact` / `ActorFeet` / `Footfalls`, abilities as blows through `WorldImpacts` with test values; the stage and prop-stage captures as evidence; sounds through the `duskroot-audio` skill (asked, then generated); the TikTok session gets the commit hash | "Sylvaroth in the game", "World contact of every mob", "Abilities act on the world" |
| 3. Documentation and handover | The state table above, [art/blender/ancients/README.md](../../art/blender/ancients/README.md), the canon row ([ancients.md](../../Documentation/domains/narrative-and-cultures/ancients.md)) when the build changed the archetype, `Documentation/plan/ancients.md`, `Project_Knowledge/project-state/`, the progress log, the per-phase audio check, the Ancients lane in `Documentation/roadmap/roadmap.json` (then `build_roadmap.py`, after the merge `--desktop`), the document layer; then the next Ancient goes to a fresh session | this section |

Shared code first: what a new Ancient needs and Sylvaroth's modules already hold (gait machinery, pose parts,
FX motion, the stage and the actor) is lifted into the shared modules instead of copied (`creature_gait.py`
for the planned gaits, `clip_motion.py` for the curves, effect motions and pose merging, `creature_limbs.py` for
limbs on IK controls that a clip swings free); a change to the shared creature kit needs the pixel-identity
check of every approved character. Sylvaroth's locomotion and
world contact were added after his first version (2026-10-01/02); for the other seven both are part of
phases 1 and 2 from the start.

### Carried over to the next Ancient (Nerevyth; user decisions 2026-10-04)

- **Capture tools:** `game/tests/capture_ancient_stage.gd` is still sized for Sylvaroth: the strides mode cuts a
  slow walk at `STRIDE_MAX_CELLS` (160 poses) and the contact mode's `CONTACT_CELL` (200 x 120 px) is too small
  for Gaiathyr. They are adapted with Nerevyth's phase 2 (user 2026-10-04: not before), per Ancient like the
  stage glade.
- **`ancient_actor.gd` is at 590 lines:** the next addition splits it by responsibility first (CLAUDE.md, Code standards).
- **Export size:** Gaiathyr's runtime export weighs 127 MB in git (Sylvaroth 47 MB). Left as it is for now (user
  2026-10-04); the question returns when more Ancients arrive and is asked then, not decided.
- **Nerevyth's source:** the back is too flat and the source has only 15 joints for a serpent body
  ([art/blender/ancients/README.md](../../art/blender/ancients/README.md) "Known fixes before the rebuild"); the
  briefing's archetype is a serpentine leviathan without legs (16 to 24 spine bones, fins), so the locomotion
  quality rule and the ground contact need their own answer for a body without feet: asked in phase 1.

## Ancients pilot: Sylvaroth (branch `feature/ancients-pilot`, 2026-09-30, Blender master only)

User decisions 2026-09-30 (the user's "rig and animate the 8 Ancients" briefing, reshaped in two question
rounds): **Blender masters, sprites later** (no GLB export to Godot: the 2.5D sprite rule stands); **pilot
first** (Sylvaroth built completely, not integrated; the other seven after the user's review); **new rigs
after the briefing** (its bone names and archetypes); **procedural motion, then stepped** (harmonics, eased
phase envelopes, lagged follow-through and damped springs, sampled at each key pose and keyed CONSTANT);
Sylvaroth **~6 m** tall; **cracks + chest crystal glow**.

| Item | State |
|---|---|
| Files | `tools/blender_pixel/characters/sylvaroth/`: character.json, build_master.py, actions.py (registry, rig stress), poses.py (pose parts, stance; the FX motions are in the shared `tools/blender_pixel/clip_motion.py`), clips_move.py (movement and the gaits, see "Locomotion" below), clips_combat.py, fx.py (effect models); `tools/blender_pixel/creature_motion.py` (feet and travel per key pose); master `art/blender/ancients/sylvaroth/sylvaroth_master.blend` + `textures/` |
| Rig | 38 bones: Root, Hips, Spine_01..03, Chest, Neck, Head, Antler_L/R_01..03, Clavicle/Shoulder/Elbow/Wrist/Fingers_L/R, Thigh/Knee/Ankle_L/R with foot IK Root_Foot_L/R and Knee_Pole_L/R, Dangle_Cape_L/R, Dangle_Tabard_01/02. Limbs weighted from the UniRig groups, the body by inverse distance, antlers / cape / tabard by weight regions |
| Clips | on a natural stance (user 2026-09-30: never the A-pose), 17 clips: Stance; movement Idle_Ambient (4.0 s loop), Walk_Heavy (3.2 s loop), Charge (1.2 s loop), Turn_Left/Right_90, Emerge, Submerge, Stagger, Calm (the end of a boss fight: calming, not death); combat Resonance_Awaken, Attack_Primordial (slam), Swipe_Combo, Root_Spikes, Thorn_Volley, Roar, Hit_React; FX layer on 11 of them; rationale per clip in character.json |
| Pixel look | user 2026-09-30 ("die Pixelart-Texturierung wie den Duskroot-Stil integrieren"): every frame also renders a **data pass** (`character.json` `data_pass`; `blender_render_rig.render_data`: Raw, R = the toon light input, G/B = 16-bit view depth; the manifest's `data` holds the encoding and `flat_light`, the toon light of an unshadowed flat ground). `creature_layers.post_character` posts every clip in parallel into `build/sprites/<id>/pixel/`: the body in its look (`style` `post`; while the user compares, each `style_variants` entry with its `post`: A creature standard = `pixelpost` with the derived `palette`, B **C+** = `creature_cplus.py`, C chunky + outer outline like the Glutkäfer; `build.py` sheets take only `pixelpost` looks), the FX layer always in C+. `creature_cplus.py derive <id> --write` takes the C+ materials, the tone cuts (and, for a creature-post look, the palette) from the stance. **Sylvaroth: look B, C+ like the props** (user 2026-09-30, from A/B/C); density kept at 0.030 (user) |
| Review | `python3 tools/blender_pixel/ancients_preview.py [--render | --post] [--only <id>,...]` -> `build/sprites/ancients_preview.html` (serve `build/sprites/` over http, e.g. a local launch config on port 8770): all eight Ancients from `AncientRegistry` as tabs, built ones with every clip in 8 directions (stepped at `frame_durations_ms`, pose strip with the semantics), rest pose, rig bones and the clay rig-stress sheet (`clay_framing` in character.json); unbuilt ones with their source reference. Pixel sprites drawn unsmoothed at 1-4x, look selector, FX toggle, ground selector |
| Open for the sprite phase | pose_style per clip, `ground_cycle_m`, sheets and export (`game_pixel_size` 0.030 confirmed by the user 2026-09-30: the 6 m figure ~200 px, one sprite pixel about one ground texel) |

## Sylvaroth in the game: test stage and script API (branch `feature/sylvaroth-integration`, 2026-09-30/10-01)

Promo/dev only (alpha-plan §14.3: no Ancient in normal play). User decisions 2026-09-30: a **small bounded test
stage generated in the normal grass biome**, where the TikTok captures steer him by script; torn soil wears the
**baked ground set** under him; glow in the **mint of the review plus a green chest light**; **only the body**
casts the sun/moon shadow; he **tramples cover and leaves prints** like every mob; sounds **wood, stone and
organic with a mystic layer**. 2026-10-01: in the final promo shot only the Ancient is visible (the Rifthollow
hidden). Locomotion, ground contact and abilities that act on the world (user decisions 2026-10-01) are built on branch
`feature/actor-world-contact`, merged into main 2026-10-02. Locomotion plays at the world's 100 ms beat like the Moosling (it
fits the world's style and does not look like stop-motion; still pixel art); only locomotion for now (walk,
charge, quarter turns and the new gaits), idle, emerge and the attacks stay as approved until the user
decides; he has real depth: ground contact and motion in space; no promo or sequence video until the user
asks (Blender frames and review images are allowed).

| Part | How |
|---|---|
| Frames | the reviewed pilot pixel frames, reproduced from the pilot's raw renders (`ancients_preview.py --post`): 3110 of 3368 hash-identical; the stone ground set re-rendered (`build.render_raw(..., fx_ground="stone")`) because the game's `stone_top.png` changed after the pilot |
| Export | `python3 tools/blender_pixel/creature_export.py sylvaroth --version v2 --layers` -> `game/assets/runtime/ancients/sylvaroth/v2/` (schema 3, `layout: layered_strips`): one strip of cropped frames per clip and direction (body) and per clip, ground set and direction (FX, 640 canvas); `library.json` holds per frame `[strip_x, crop_x, crop_y, w, h]` (null = empty), `visible_px`, timing, semantics, `cues` (character.json animation `cues`: semantic -> sound ids), `abilities` ({clip: {pose index: [blows]}} from character.json `abilities`, see "Abilities"), `feet_m` {clip: [per pose [[left, forward, up] per foot]]} and `travel_m` {clip: [per pose]} in game metres (written by `tools/blender_pixel/creature_motion.py`, which runs in Blender on the master without a render), `camera_elevation_deg` and the character.json `runtime` block (`ground_cycle_m` is gone); `provenance.json` holds the sha256 of every strip and of its source frames. 504 strips, 45 MB. v1 is removed from the game (backup `~/Desktop/Duskroot_Archive/2026-10-01_sylvaroth_v1_runtime_and_pixel_frames.zip`, sha256 `702b5239...`; master before the locomotion change: `~/Desktop/Duskroot_Archive/2026-10-01_sylvaroth_master_before_locomotion.blend`). The 344 strips of clips that were not re-sampled are hash-identical between v1 and v2; the rebuilt master reproduces untouched clips pixel-identically (checked on idle_ambient, stagger, hit_react: 320 frames) |
| Runtime | `AncientActor` (`game/scripts/entities/ancients/ancient_actor.gd`): body and FX as two AnimatedSprite3D driven by one stepped clock, walk and ground contact, all stepped in `_physics_process` (no timers, deterministic under `--fixed-fps`; stepping in `_process` made the cover field read the actor's place one frame late and the grass flickered at the feet). `AncientLook` (`ancient_look.gd`) holds the sprites, the glow, the chest light and the sun shadow: AtlasTextures whose margin restores the canvas (pivot unchanged); crack glow + halo shaders in the band colour (`crack_white` 0), the FX layer with `ground_depth` (every FX pixel takes the depth of the ground point under the foot of its own texel column: upright spikes sort at their base, rings like the ground), green OmniLight at the chest (height follows the visible figure), crystal pulse, SpriteSunShadow (body only), GroundCoverField actor while the figure stands on the ground. The per-foot contact shadow is `ActorFeet` (see "Ground contact") |
| Script API | `AncientActor.spawn(app, id, at, face, hidden)`, `play(clip)`, `clip_finished(clip)`, `is_done()`, `face(dir)`, `hold(pose)`, `freeze()`, `release()`, `walk_to(target, then, gait)` / `walk_path(points, then, gait)` + `arrived` and `blocked(at)`, `gaits()`, `pulse_crystal(count, interval_s)`, `speed`, `glow`, `shown`, `cue(id, semantic, at)`; quarter turns end facing two octants left/right in the stance (`runtime.turns`). Changes for the TikTok session (2026-10-01): data root v2 (since Gaiathyr's phase 2 `AncientActor.data_root(id)` reads the export version per Ancient from `AncientActor.VERSIONS`: sylvaroth v2, gaiathyr v1; the old `DATA_ROOT % id` is gone); `walk_to` takes a gait; `runtime.gaits` + `runtime.default_gait` replace `runtime.walk_clip`; a new cue semantic "footfall" (id empty) fires per foot set down; `actor.contact_shadow` no longer exists (`actor.feet`). World contact (WP2, 2026-10-01): a stride that meets a cliff, a solid prop, a piece or a deep-water lid ends the walk through the gait's stop and emits `blocked(at)` before `arrived` (see "Locomotion" and "World contact of every mob"). Abilities (WP3, 2026-10-01): `take_hit(amount, from, element, push, attacker)` (a blow met him), and the signal `struck(blow, report)` (one of his blows was resolved by `WorldImpacts`; `AncientBlows` deals them; the signal `hit` was removed, no listener) (see "Abilities") |
| Locomotion | Blender: `tools/blender_pixel/characters/sylvaroth/clips_move.py` has one parametric `Gait` (WALK = the reviewed Walk_Heavy values, SLOW, MARCH), `gait_at`, `gait_start_at` (stance -> the gait's mid-step pose -> its own half step to the left strike) and `gait_stop_at` (after the left or right strike: roll over the striking foot, the other sets down into the stance); the quarter turns are four steps of an eighth turn so a foot never turns on the ground. `actions.py` registers per gait the loop, `_start`, `_stop_l`, `_stop_r`, checks that the character.json clip lengths equal the motion's, and has `travel(anim)`: master metres the body moves per key pose, so the planted foot stays put. Every locomotion clip is stepped at 100 ms per pose and carries `"travel": true`. Clips (29 in total, 17 before): `walk_heavy` 32 poses (3.2 s, 3.24 m per loop, 1.01 m/s), `walk_heavy_start` 13, `walk_heavy_stop_l/_r` 13 each; `walk_slow` 40 (4.0 s, 1.95 m, 0.49 m/s, stance share 0.6), `walk_slow_start` 13, `walk_slow_stop_l/_r` 17; `march` 20 (2.0 s, 4.14 m, 2.07 m/s), `march_start` 10, `march_stop_l/_r` 10; `charge` 12 (1.2 s, 5.62 m, 4.69 m/s); `turn_left_90` / `turn_right_90` 18 (1.8 s). Game: gaits come from library.json `runtime.gaits` (walk, slow, march, charge). `walk_to` / `walk_path` turn in quarter turns toward the way while it is two or more octants off, play the gait's start, its loop for a whole number of half cycles and the stop that begins on the strike reached; the strides are fitted to the distance (stretch at most 1.3). The body moves only at a pose change, by `travel_m` of the pose left, so the planted foot never slides. Toward and away from the camera a stride covers sin(25 deg)/sin(35.26 deg) = 0.73 of the ground, because the sprites are rendered at 25 deg and the game looks at 35.26 deg: the feet stay planted on screen in the four screen-cardinal directions, diagonals are approximate. Collision (WP2, 2026-10-01): each stride is tested with `test_move` against cliffs, solid props, pieces and deep-water lids; a hit ends the walk through the gait's stop and `blocked(at)` is emitted before `arrived`. Open: a 45 degree facing snap at a walk's start when the way is one octant off (Sylvaroth has no 45 degree turn clip; the actor now picks the widest turn clip that does not turn past the way, so Gaiathyr, who has 45 and 90 degree clips, does not snap); charge has no start or stop clips; idle, emerge and the attacks keep their approved slower beats (the user decides later) |
| Ground contact | The body follows the ground every step (also under rift edits); the sprite eases after a height step. `ActorFeet` (`game/scripts/entities/contact/actor_feet.gd`, shared by actors): each foot is its own contact from `feet_m`: a contact shadow that shrinks as the foot lifts, its own push slot in the cover (GroundCoverField) and a footfall when it sets down. character.json `runtime` values: `foot_radius_m` 0.45, `foot_shadow_m` [1.1, 0.55], `footfall_weight` 8, `footfall_surface_db` 4, `depth_half_width_m` 1.6, `push_radius_m` 0.4 (the body's own small push); `contact_shadow_m` is gone. `Footfalls` (`game/scripts/presentation/footfalls.gd`, shared presenter, group "footfalls", `Footfalls.of(node).land(at, weight, radius, heading, volume_db)`): the surface's step sound (GroundSurface), a puff in the ground's colours or a splash (PixelParticles; preset "stomp" from weight 3 up), the print and flattened cover (`GroundCoverField.footfall`) and a tremor (`CameraTremor`, `game/scripts/presentation/camera_tremor.gd`: a short vertical kick of the view in whole screen pixels, fading with distance; it has an `enabled` flag but no settings entry yet, accessibility). The player's strides (`FootstepDust`) report through Footfalls with unchanged behaviour. `GroundCoverField` metas: `DEPTH_WIDTH_META` (an actor sets its sprite's half width) and `OWN_FOOTFALLS_META` (the actor reports its own footfalls: no distance-based prints and trail) |
| Abilities | what his clips do to the world on the stage (WP3, user 2026-10-01; never in normal play; see "Abilities act on the world"): character.json `abilities` lists per clip and frame semantic (pose) the blows, in game metres from his ground centre as the sprite shows it; `creature_export.py` writes them into library.json `abilities` (per clip and pose) and `AncientActor` fires each at its pose. **All numbers are test values; his fight is designed with the encounter.** Slam (`attack_primordial`, pose `impact`): reach 5 m, damage 50, push 11, stagger 1.2 s, a dent of radius 2.4 m x 2 steps, props rock within 16 m. Swipe combo (`swipe_combo`): two arcs of 150 deg, reach 3.2 m, damage 30, push 8. Root spikes (`root_spikes`): the stomp (reach 2.4 m, damage 15, stagger) and five spikes along 2.0 to 7.4 m ahead (damage 35, push 7, each a dent of 0.8 m x 1 step; one volley: each body is hit once). Thorn volley (`thorn_volley`): three bands out to 7.3 m in a 70 deg fan, damage 18, one volley. Roar (`roar`): reach 8 m, no damage, push 7, stagger 1 s, props rock within 20 m. Charge (`charge`): a ram arc at each foot strike, damage 40, push 12. Emerge and submerge shake the ground and props. `AncientBlows` (`game/scripts/entities/ancients/ancient_blows.gd`, split out of `AncientActor`) deals the blows, volleys included. Hit reactions: `AncientActor.take_hit` standing plays `hit_react`, or `stagger` from 30 damage (`runtime.hit_clip`, `stagger_clip`, `stagger_damage`); walking or in the middle of a clip he does not react, and a held pose (a capture still) does not either; he takes no damage. `creature_export.py` validates `abilities` (a positive `reach_m` per blow, clip names must exist) |
| Stage | `AncientStage` (`--stage=ancient [--ancient=<id>]`, or a script sets `app.developer_stage = AncientStage.ID` before `app.open_world(null)`): seed 1, `TerracedWorldGenerator.forced_climate = "grass"` (generator identity carries it), streaming pinned to the spawn anchor, the player within 28 m, mobs disabled, a 6.5 m prop-free glade round `AncientStage.spot(app)` (8 m screen-up of the centre). The Animation Lab (F6) has an "Ancients" tab (clip, direction, crystal pulse, walk, glow) |
| Evidence | `tests/capture_ancient_stage.gd -- sheets` (every clip x 8 directions x pose at 1 texel = 1 px, night and noon), `-- sequence` (the promo choreography through the API, every frame + events.json with the cues), `-- strides` (per gait and direction one cell per pose at a fixed camera), `-- contact` (48 consecutive game frames cropped round the feet: frame differences only at pose changes and at the grass wind step) and `-- blows` (per clip a strip of stills of his blows, see "Abilities act on the world"; `--steady` for steady shots: view tremor off and the player out of the blows, `AncientStage.steady(app)`); `tests/capture_prop_stage.gd -- ancients` for the size check (unchanged: reads 6.58 m, target 6). The Animation Lab (F6) tab "Ancients" has a gait picker and "Gehen (hin und zurück)", which walks toward the picked direction in the picked gait and back. The user approved the new gaits on 2026-10-01 ("Die Animationen sind sehr gut geworden") and wants this quality for all other Ancients and for all mobs and characters |
| Sounds | 17 events `sfx_cr_sylv_*` (Documentation/audio/sfx-master-plan.md §4.10), cued per pose semantic and played positionally through `AudioDirector` |

## Gaiathyr (Ancient 2, complete 2026-10-04)

**Gaiathyr is complete as the second Ancient (2026-10-04)** and plays on the promo/dev test stage only.
Phase 1 (Blender master, clips, FX layer, pixel look, review page) was built on branch
`claude/amazing-neumann-ff3c25` and approved by the user on 2026-10-03 (the clips, the look, the start and stop
lengths, the chest core); phase 2 (game integration and sounds) was built on 2026-10-04 on branch
`claude/peaceful-shaw-dea9e4` (commits `4cbf35963` integration, `dc2f32fe8` sounds) and merged into main the same
day (`9f0f0a02a`); phase 3 (documentation, handover of Nerevyth) closed him on 2026-10-04. The decisions in the
table are the user's of 2026-10-02, 2026-10-03 and 2026-10-04. The pattern is Sylvaroth's ("Ancients: order and
production pattern"); Gaiathyr is the worked example for a figure with four ground contacts.

| Item | State |
|---|---|
| Decisions | user 2026-10-02: the model **stays two-armed as delivered** (the briefing's four-armed rig does not apply); size **6 m** to the crystal tip in the knuckle stance (about 5.5 m wide, 4.3 m deep); sprite density `game_pixel_size` **0.030** like Sylvaroth; body look **C+**, FX layer C+; **knuckle-walker on fists and feet, four ground contacts**; glow = the amber mineral veins, the chest core and the crystals; **every clip at the world's 100 ms beat from the start**, idle and attacks too; modelled angular dust clouds on the heavy impacts in the ground's colours; the FX polygon limit lifted (see "Environment attacks") |
| Source | `art/blender/ancients/gaiathyr/source/gaiathyr_source.glb` (hash in [art/blender/ancients/README.md](../../art/blender/ancients/README.md)). It is **not four-armed**: a colossus on fists and feet (gorilla-like), two huge arms, two short pillar legs, no lower utility arms. It faces -Y; 1.70 GLB units to the crystal tip, 1.56 wide, 1.22 deep; 25 UniRig joints; a stray object `Icosphere`. The briefing's four-armed rig ([ancients_briefing.md](ancients_briefing.md) §1.2) therefore does not apply |
| Files | `tools/blender_pixel/characters/gaiathyr/`: `character.json`; `build_master.py`; `poses.py` (pose parts, bone axes, the measured rest spots); `gaits.py` (the planned locomotion: four limbs, loops, starts, stops, turns; `specs()`, `runtime()`, `check()`); `timeline.py` (every authored clip's length, pose semantics and effect objects; every mark and clip length lies on the 100 ms beat, checked when the module loads; a pose's `frame_semantics` is the mark that begins on it, the following poses count on: `beat_R`, `beat_R.1`); `clips_move.py` and `clips_combat.py` (the authored clips as functions of time), `clips.py` (their registry); `fx_layout.py` (names and sizes of the effect objects, pure) and `fx.py` (builds them in Blender); `actions.py` (registry, rig stress, keying). Shared modules: `creature_gait.py`, `clip_motion.py`, `creature_limbs.py`. Master `art/blender/ancients/gaiathyr/gaiathyr_master.blend` + `textures/` (base, glow mask). Profile `tools/blender_pixel/profiles/duskroot_pixel_creature_384.json` (384 px frame, anchor 192,292; the 320 px frame clipped the reared attacks); FX canvas 768 px |
| Rig | own rig after the briefing's hierarchy from the UniRig guide joints: `Root`; `Body` (a control at the ground centre: the whole body's place, height and yaw), `Pelvis`, `Lower_Spine`, `Upper_Spine`, `Broad_Head`, `Jaw`; `Clavicle`, `Shoulder`, `Elbow`, `Fist` L/R; `Thigh`, `Knee`, `Ankle` L/R; the ground controls `Root_Fist_L/R` and `Root_Foot_L/R` with the poles `Elbow_Pole_L/R` and `Knee_Pole_L/R`. The source's rest pose already is the natural knuckle stance; the clips stand on it crouched by 0.1 m (master) so the limbs have slack |
| Stance and limbs | knuckle-walker on fists and feet, four ground contacts. All four limbs are on IK; the fists are ground contacts like the feet: `rig_setup.legs` lists fist L, fist R, foot L, foot R (the planner's limb order, and the order of `feet_m` in the later export). A limb a clip swings free (a fist leaving the ground) is authored as joint angles under `FK_KEY`; `creature_limbs.solve()` poses the rig with them, reads where the limb's end is and writes that as the control's and the pole's keys (`pin` blends toward a planted spot, so a fist leaves the ground and lands without a jump); it checks that the IK shows the authored pose (5 mm) and that no control is further from its limb's root than the limb is long (the reach check: an overstretched limb would tear its end off); a build reports every such fault at once |
| Locomotion | planned with `creature_gait.py` in `gaits.py` (planted limbs hold by construction): a **four-beat** footfall (left foot, left fist, right foot, right fist; three limbs always stand) for the slow stride, the walk and the march; the **charge is a gallop** (both fists, then both feet). Every gait has its loop, a start out of the stance and a stop after each side's strike (`_stop_l`, `_stop_r`; the charge: after the fists' and after the feet's); the four-beat stops run their step clock faster (`stop(..., cycles=)`), the starts set every limb that lands down where the loop has it (`start(..., join=True)`). On the spot he turns in steps of 45 degrees, the limbs in diagonal pairs (`step_turn` with limbs that step together); a 90 degree turn is two 45 degree stages (`rounds`). The gaits are in the table below. **Start and stop lengths follow from the planted limbs, not from a free choice**: a limb that stands through a start must end where the loop has it, so the body has to cover the gait's reach meanwhile (kept as built, user 2026-10-03). `gait_specs.py` writes every clip's character.json entry (`"travel": true`, 100 ms per pose) and the runtime gait table (`slow`, `walk`, `march`, `charge`, default gait `walk`, `turns`, `rest_clip` stance, `idle_clip` `idle_ambient`) |
| Clips | 39 clips, 882 poses, all at 100 ms: `stance`; `idle_ambient` 4.0 s loop; the four gaits with `_start`, `_stop_l`, `_stop_r` each (16 clips); `turn_left_45` / `turn_right_45` (0.8 s) and `turn_left_90` / `turn_right_90` (1.6 s); `emerge` 4.0 s; `submerge` 3.2 s; `stagger` 1.6 s; `hit_react` 0.6 s; `calm` 4.4 s (the end of a boss fight: calming, never death); `rock_shell_close` 1.2 s, `rock_shell_hold` 1.6 s loop, `rock_shell_open` 1.4 s; `tectonic_leap` 3.0 s (travels about 4 m); `resonance_awaken` 5.0 s; `attack_primordial` 4.0 s (two-fist slam, tectonic shockwave); `fist_combo` 3.0 s; `basalt_pillars` 3.6 s; `boulder_throw` 3.6 s; `crystal_volley` 3.2 s; `roar` 3.5 s (with a quake); `chest_drum` 3.0 s |
| Effects | the FX layer (mandatory for every Ancient, see "Environment attacks"): what is torn out of the ground wears the ground (debris, the shockwave's slabs and cracked ring, the mound, crack stars, the boulder, the slabs of the rock shell, rubble at the columns' feet); his own matter keeps its materials: hexagonal basalt columns with glowing seams, amber crystal shards, stone chips, the amber light ring; **modelled angular dust clouds** on the heavy impacts in the ground's colours (user 2026-10-02). Ground sets of the review: grass (default), stone, snow, desert, swamp. **No polygon limit** (user 2026-10-02), built efficiently: about 25k triangles for all effect objects together, no `fx_triangles` budget entry. Only the shockwave is rigged (a ring bone that widens, one bone per slab) |
| Pixel look | **C+ body** (`style` `post` `cplus`, like Sylvaroth and the props; user 2026-10-02) and C+ FX layer; `creature_cplus.py derive gaiathyr --write` takes the derived materials from the rendered stance. Glow (character.json `glow`): the amber mineral veins, the chest core and the crystals. The baked texture has no bright chest core, so the glow rules take the orange seams of the chest front and the face as the core (rule `chest_core_and_face`; kept so, user 2026-10-03); elsewhere the brightest saturated orange glows (rule `crystals_and_veins`: the crystals' lit facets and the brightest veins, the brown strata bands stay stone). The dust clouds take the ground set's dust tone in the post (`fx_ground.dust`, see "Environment attacks") |
| Review | `python3 tools/blender_pixel/ancients_preview.py --only gaiathyr --jobs 5` renders what is missing, posts the clips it rendered and builds the page `build/sprites/ancients_preview.html` (`--render` renders everything again, `--post` posts every clip again, e.g. after a change of the C+ look); serve `build/sprites/` over http on port 8770. The page shows every clip in 8 directions with the look selector, the FX toggle and the ground selector (see "Ancients pilot: Sylvaroth", row "Review") |
| Commands | `python3 tools/blender_pixel/gait_specs.py gaiathyr` (writes every clip's character.json entry and the runtime gait table; refuses while `gaits.check()` reports a fault); `Blender --background --factory-startup --python tools/blender_pixel/characters/gaiathyr/build_master.py -- --save`; `python3 tools/blender_pixel/creature_cplus.py derive gaiathyr --write` (after the stance is rendered); `python3 tools/blender_pixel/ancients_preview.py --only gaiathyr --jobs 5` |
| Checked (2026-10-02) | `gaits.check()` clean: no planted limb slides inside a clip, where two clips meet or where a loop closes, and the stops end on the rest spots. Motion data (`creature_motion.py` on the master): with the travel applied a planted limb drifts at most 0.09 mm (master) in all 17 travel clips. The reach check passes for all 882 poses. Identity of the approved characters after the shared changes: Sylvaroth's master rebuilt with the changed tools is identical to the committed master (48 meshes with weights, 22 armatures, 5 materials, 74 objects, 137 actions) and all his action keys are identical; the Moosling's 48 planned clips sample identically (checked again after the code review's fixes, same results). Code review (Sonnet): five clip defects fixed (the chest drum's beats moved onto the beat so every beat has its own landing pose; the fist combo's third blow lifts from where the fists lay and the clip ends with both fists on their rest spots; the fists step back after emerging instead of sliding; the crystal shards' buried tips are masked), duplicated code lifted into the shared modules, re-export shims removed |
| In the game | Export: `python3 tools/blender_pixel/creature_export.py gaiathyr --version v1 --layers` -> `game/assets/runtime/ancients/gaiathyr/v1/` (schema 3, layered strips): 968 strips for the 39 clips, body 384 px frame, FX canvas 768 px, five ground sets (grass, stone, snow, desert, swamp), `feet_m` for four limbs in the order fist L, fist R, foot L, foot R, `travel_m` for the 16 gait clips and `tectonic_leap`. Made from the reviewed phase-1 pixel frames (26,200 frames, taken unchanged from the phase-1 worktree's `build/sprites/gaiathyr/pixel`; the master's sha256 is identical to main's), nothing was re-rendered. `creature_export.py` now saves every strip as a palette PNG with identical pixels when it has at most 256 colours (`_indexed`, it verifies the pixels and stops on a difference): the export is 127 MB instead of 398 MB; Godot loads them as RGBA8 with alpha. Sylvaroth's v2 export was not re-exported (a re-export would have the same pixels but different file hashes). `AncientActor` (`ancient_actor.gd`, 590 lines): `VERSIONS` + `AncientActor.data_root(id)`; `runtime.feet` (optional list per limb in feet order: `radius_m`, `shadow_m`, `weight`, `cue`) applied through `ActorFeet.shape(index, radius, weight, shadow_m)` (radius and weight now live on each `ActorFeet.Foot`); a limb's step sound plays where that limb lands (the cue semantic "footfall" carries the limb's sound id for Gaiathyr, an empty id for Sylvaroth); a walk's turn picks the widest turn clip that does not turn past the way (45 and 90 degree clips: no facing snap at a walk's start); `runtime.travel_clips` (one-shots that carry the body forward by `travel_m` when played with `play()`, here `tectonic_leap`: about 4.05 m of stride; something solid in the way keeps him in place). Start on the stage: `--stage=ancient --ancient=gaiathyr` |
| Runtime values | character.json `runtime` (confirmed by the user 2026-10-04 on the captures: glow and light "passt so"): body radius 2.0 m, height 6.0 m, push radius 0.6 m, depth half width 2.8 m; fists: radius 0.7 m, shadow 1.7 x 0.9 m, footfall weight 10; feet: radius 0.55 m, shadow 1.3 x 0.7 m, weight 7 (user 2026-10-04); footfall surface trim 4 dB; chest core 3.6 m high, 1.0 m forward, amber light energy 1.2, range 9 m; glow 0.75, halo 2 px / 0.3; pulse cue `sfx_cr_gaia_core`; hit clip `hit_react`, stagger clip `stagger` from 30 damage. Inside the rock shell a blow does not move him (he only reacts in stance and idle) |
| Blows (test values) | character.json `abilities`; all numbers are test values (user 2026-10-04: the session's proposal accepted; his fight is designed with the encounter). `attack_primordial`: `impact` 2.5 m ahead, reach 3.5 m, damage 60, push 12, stagger 1.2 s, props rock within 18 m, dent 3.0 m x 2 steps; `shockwave_hold` ring 3.5 to 7.5 m, damage 25, push 9 (one volley: each body once). `fist_combo`: `hit_R` / `hit_L` reach 1.6 m, damage 30, push 7; `hit_both` reach 2.2 m, damage 45, push 10. `basalt_pillars`: `ram` reach 1.5 m, damage 20, push 5, stagger 0.8 s; five columns at 3.8 / 5.4 / 7.0 / 8.6 / 10.0 m ahead, reach 1.1 m, damage 35, push 8, one volley, no dent. `boulder_throw`: `tear_out` 2.6 m ahead, no damage, push 4, dent 1.4 m x 1 step; `boulder_lands` 7.9 m ahead, reach 2.2 m, damage 55, push 11, dent 1.6 m x 1 step. `crystal_volley`: `shards_land` 70 degree fan from 4.5 to 9.7 m, damage 20, push 3. `roar`: `quake` reach 6.8 m, no damage, push 7, stagger 1 s, props rock within 20 m. `chest_drum`: `beat_both` pressure wave 5 m, no damage, push 4. `rock_shell_close`: `plates_rise` 3.5 m, no damage, push 6. `tectonic_leap`: `impact` reach 6 m at the landing point, damage 50, push 11, stagger 1.2 s, dent 2.4 m x 2 steps. `charge`: a ram arc of 140 degrees, reach 2.2 m, at the fists' strike, damage 45, push 13. `emerge` / `submerge`: shake the ground, push 4 to 5, no damage. User decisions 2026-10-04: dents only for the two-fist slam, the leap and the boulder throw (not the columns, not the fist combo); rock shell and chest drum both act (push without damage) |
| Sounds | 24 events `sfx_cr_gaia_*` (step_fist, step_foot, breath_in, breath_out, grind, emerge, submerge, stir, pulse, core, roar, slam, fist, pillars, boulder_tear, boulder_land, shards, shards_land, drum, shell_close, shell_open, leap, hurt, calm), 84 takes (rows in Documentation/audio/sfx-master-plan.md §4.10; catalogue now 299 events). Character "stone with a deep voice" (user 2026-10-04: grinding rock, rumbling earth, a deep mineral hum and low crystal ring, roar and breath with a deep throaty animal voice); variations: steps 4, voice (breath in and out, roar, hurt, calm) 5, the rest 3 (user 2026-10-04). Generated with a new ElevenLabs key the user placed himself, about 1,700 credits; the chest drum takes came out near-silent twice, the prompt was changed to a rock-on-rock knock and the three takes were raised to the import level for the listening page; the user signed off all 84 takes (the six takes flagged "bright", crystal and column sounds, stay). Hook: steps per limb where it lands (`runtime.feet` cue), everything else by the clips' pose semantics (character.json animation `cues`) |
| Checked (2026-10-04) | A headless scratch check on the stage (deleted afterwards), 0 faults: he spawns from v1, four ground contacts with weights 10/10/7/7, every gait (slow, walk, march, charge) walked east, south and north-east and arrived on the goal, planted limbs move at most by the stride fit, turns of 45 / 90 / 135 degrees pick `turn_*_45`, `turn_*_90`, or 90 then 45, every clip's blows are dealt (charge per loop), the dents of slam, leap and boulder throw are accepted by the terrain authority, the leap carries him, flinch / stagger / no reaction in the rock shell, every cue is one of his sound ids, Sylvaroth spawns and walks as before. Size check `capture_prop_stage.gd -- ancients`: Gaiathyr reads 5.80 m (target 6, ok), Sylvaroth 6.58 m as before. Stage captures (`capture_ancient_stage.gd -- <mode> ancient=gaiathyr`): sheets for all 39 clips night and noon, strides for the four gaits east and south, contact, blows (`--steady`) for 12 clips. `tools/check.py` was not run (the project has no test suites for this area). Sonnet code review of the integration diff: no bugs, two small fixes applied |
| Stage glade | user 2026-10-04: the prop-free glade depends on the Ancient the stage is laid out for (`AncientStage.CLEARINGS_M`: Gaiathyr 11 m for his column line and boulder, else `CLEARING_M` 6.5 m). `App.developer_ancient` names it (`--ancient=<id>` at launch, or a script sets it before `open_world(null)`, as `capture_ancient_stage.gd` does); checked headless: he walks 9 m east without a stop |
| Open | Nothing blocks him: all three phases are done (2026-10-04). Left open on purpose: **his fight** (all blow numbers are test values; it is designed with the encounter); **heavy-step variants per surface** come later with the audio package (not decided); **the export weighs 127 MB in git** (left for now, user 2026-10-04; asked again when more Ancients arrive). Carried to Nerevyth: the capture tools' sizes and the split of `ancient_actor.gd` (see "Carried over to the next Ancient") |

Gaiathyr's gaits (clip names with their pose counts at 100 ms; the pace is the game's):

| Gait | Loop clip | Pace | Cycle | Footfall | Start | Stops (`_stop_l`, `_stop_r`) |
|---|---|---|---|---|---|---|
| `slow` | `walk_slow`, 40 poses | 0.45 m/s | 4.0 s | four-beat | 24 poses (2.4 s) | 24 poses (2.4 s) each |
| `walk` (default) | `walk_heavy`, 32 poses | 0.9 m/s | 3.2 s | four-beat | 18 poses (1.8 s) | 18 poses (1.8 s) each |
| `march` | `march`, 20 poses | 1.8 m/s | 2.0 s | four-beat | 10 poses (1.0 s) | 12 poses (1.2 s) each |
| `charge` | `charge`, 10 poses | 4.2 m/s | 1.0 s | gallop | 8 poses (0.8 s) | 12 poses (1.2 s) each |

Turns on the spot: `turn_left_45` / `turn_right_45` 8 poses, `turn_left_90` / `turn_right_90` 16 poses.

## Planned locomotion: the step planner and the gait walker (locomotion rework, user 2026-10-02)

The locomotion rework package (branch `claude/charming-yalow-d31da3`) brings the Rifthollow and the six mobs to the
locomotion quality rule (CLAUDE.md; [creatures §8.2](../../Documentation/plan/creatures.md)). Its shared foundation
and the **Moosling pilot** are built and approved (user 2026-10-02); the **Rifthollow** follows, approved 2026-10-03/04 (merged into
main 2026-10-04; walk, run, wade and trudge with 6 poses and the figure drawn on the body, user 2026-10-04); the other figures follow one by one
(Fadenfuchs: approved 2026-10-04; Kiesel-Molch: approved 2026-10-06; Glutkäfer: approved 2026-10-08; Eisschnepfe: approved 2026-10-09; Slime: approved 2026-10-09, the last figure, so the package is complete), each with its own questions, review and approval.

User decisions 2026-10-02 (binding for every figure of the package unless a figure's review says otherwise):

- every gait gets a start out of the stance, a stop after the left and the right strike, gait-change clips and
  curve clips to both sides; on the spot a figure turns in 45 degree steps; in motion its facing changes only at a
  foot's strike, at most 45 degrees per step;
- **the body steps on with each pose** (like Sylvaroth; no gliding between two poses), for all mobs;
- the review is a browser page (old beside new, original size, eight directions, 100 ms playback) plus stride strips
  from the game; open choices are built switchable, decided by the user, and the losers are deleted;
- the step sound of the small mobs is decided per figure.

| Part | How |
|---|---|
| Step planner | `tools/blender_pixel/creature_gait.py` (pure Python, any leg count): a clip is a `Motion`, the body's travel and heading as functions of time plus each foot's steps. A foot keeps its world spot while it is planted and swings from its lift to its landing, so planted feet hold by construction. `Pattern(period, speed, stance, lift, strikes)` describes a gait's footfalls; `loop`, `start` (out of the rest), `stop` (after a given strike, braking), `change` (from one gait into another on a strike, with a free cycle clock; `change_fits` says what fits), `curve` (an eighth turn about the planted foot while walking; `cycles=` spreads it over more than one cycle for a long body, see "Kiesel-Molch"; `slow=` lets the pace dip while the body turns, for a wide body on short legs, see "Glutkäfer"), `step_turn` (an eighth turn on the spot), `settle` (a stop out of any phase of a cycle) and `veer` (the way turns at once and the body's yaw follows until the next strike) build the motions; `_plan` takes the body's way as its own parameter `course` (the Rifthollow's physics-driven body); `step_turn` takes limbs that step together (an `order` entry may be a tuple) and `rounds` (every limb steps that many times: a 90 degree turn in two 45 degree stages), `stop(..., cycles=)` lets a many-legged stop run its step clock faster, and `start(..., join=True)` sets every limb that lands during a start down where the loop has it at the clip's end (a many-legged start, in which several limbs step). Gaiathyr (fists and feet: four limbs, a four-beat walk and a gallop, turns in diagonal pairs) is the worked example for a four-limbed figure, see "Gaiathyr". The shared constants are `BEAT` (0.1 s per key pose), `KEY_GAP` (2 timeline frames between key poses) and `JOIN_EPS`; `clip_faults(clips, loop_of)` is the one check of a figure's planned clips (no slide inside a clip, none where clips meet or a loop closes, one-shots end standing on the rest spots), used by the `gaits.check()` of the Moosling and Gaiathyr. The pace is integrated exactly (power-shaped ramps solved for a target travel); a landing reaches half of the body's travel during the coming stance. `gap()` measures how far the feet planted in both of two poses are apart where clips meet, `slide()` the drift of a planted foot; a foot in the air at a join may be aimed at another landing than the clip before had it (no key pose shows that moment). `game_per_master(char, profile)` converts the game's paces into master metres |
| Character side | `characters/<id>/gaits.py` (pure): the gaits as data (`Gait`: pace, period, reach, lift, how the body rides it, `hop_turn`), the clip list (`<gait>`, `<gait>_start`, `<gait>_stop_l/_r`, `<gait>_left_l/_r`, `<gait>_right_l/_r`, `<a>_to_<b>_l/_r`, `turn_left`, `turn_right`, `turn_hop`, `stance`), `pose_at(clip, t)` (the planned feet plus the body's ride), `travel(clip)`, `specs()`, `runtime()` and `check()` (no slide inside a clip, none where two clips meet or a loop closes, stops end on the rest spots). `characters/<id>/poses.py` holds the pose helpers (`p`, `turned`, `planned_feet`); `actions.py` keys the planned clips beside the hand-keyed ones through `creature_actions` |
| Specs | `python3 tools/blender_pixel/gait_specs.py <id> [--check]` writes the generated clip specs (`"travel": true`, 100 ms per pose) into character.json `animations` and the gait table into `runtime`; it refuses to write while `gaits.check()` reports a fault, and removes generated clips that no longer exist |
| Export | `creature_export.py` schema 2 (the mobs' loose frames) now carries the motion data of a creature with `travel` clips, like the layered export of the Ancients: `feet_m`, `travel_m`, `travel_side_m` (the body's way to its right per pose: curves), `pixel_size`, `camera_elevation_deg`, `ground_anchor` (the frame pixel of the figure's ground centre, which the feet are measured from) and the character.json `runtime` block. Creatures without `travel` clips export as before |
| Gait table | library.json `runtime`: `gaits.<gait>` = `speed_mps`, `loop`, `start`, `hop_turn`, `exits` {loop pose a foot strikes on: `stop`, `left`, `right`, `to` {gait: clip}}; `enters` {one-shot clip: [gait, loop pose it leads into]}; `turns` {clip: octants, -1 = left; `OctantFacing.DIRECTIONS` runs clockwise}; `stand_turns` {`left`, `right`, `hop`, `hop_pose`; or `fast_left`, `fast_right` for a creature that turns in quick steps instead of a hop}; `rest_clip`; `foot_radius_m`, `footfall_surface_db`, `foot_planted_m` |
| One pivot | the Moosling stands on **one pivot in every direction** (library.json `pivot`; user 2026-10-02; asked again for each further figure, it is not a standard): its feet keep their place on the ground through a turn. `GaitMotion.ground_centre` reads that one pivot. The older per-direction pivot (`pivot_by_direction`, the lowest row of each rest frame; still used by the mobs not reworked yet) made a foot jump up to 4 px at each 45 degree turn. The feet are measured from the frame's ground anchor, the sprite stands on its pivot row (3 rows below for the 112 px creature profile): `GaitMotion.ground_centre` |
| `GaitMotion` | `game/scripts/entities/contact/gait_motion.gd` (shared by `AncientActor` and the mobs): the motion data read in the world: `depth_share` (sprites are rendered at 25 degrees, the game looks steeper: a stride in depth covers less ground), `ground_offset`, `gain`, `ground_centre`, `foot_spots`, `clip_travel`, `pose_travel` |
| `GaitWalker` | `game/scripts/entities/contact/gait_walker.gd` (pure rules on clip, pose and facing): plays the gait table at the 100 ms beat and tells its owner how far the body moves with each pose change. Out of the rest it turns on the spot and starts the gait; a turn of two octants or more is one hop when the creature is in a hurry (the gait it sets out in has `hop_turn`), else it turns in steps (user 2026-10-02). In the loop, on each pose a foot strikes on, it may stop, change the gait or curve one octant; a way three octants or more off the facing is a stop and a turn; a gait change without its own clip goes through the stop. The body walks along its facing's axis, so the feet stay planted in all eight directions; the way wanted only picks the facing. `stop_reach(gait)` is the way it still makes when told to stop (a creature looks that far ahead for lava: `ActorContact.lava_ahead(direction, reach)`). `lead(way, gait, look)` / `release()` let a stage, a capture or the Animation Lab lead the creature (group `gait_walkers`) |
| `ActorFeet` for small mobs | no foot shadows and no cover slots of their own (the body's shadow and push cover them; the owner is marked with `GroundCoverField.OWN_PRINTS_META`: the body keeps its trail, the feet press the prints); `step_gap_m`: the creature's own step sound is heard every so many metres (prints, dust and splashes fall with every foot); `planted_m`: how close to its rest height a foot of the data stands (planned gaits: exactly 0, so a tight value); `place(..., body_lift)`: the feet are in the air with a hopping or falling body |
| Animation Lab | F6, tab "Gangarten": a demo walk of the nearest creature that walks by its gaits (gait, direction, there and back) |
| Review page | `python3 tools/blender_pixel/gait_review.py <id>` -> `build/gait_review/<id>/index.html` (launch config `gait-review`, port 8772): replays the exported runtime the way the walker does (loop, start and stop, curves, gait changes, turns on the spot) in eight directions with the body's travel applied; the marks show where a foot stands by the motion data, a grid lies on the ground every 25 cm. Before a figure's approval its old look runs beside it as the game played it (character.json `gait_review`: old version, clip and playback rate per gait) |
| Evidence | `game/tests/capture_gait_review.gd -- [strides|contact|scenario] [creature=<id>] [--cover]` on the grass stage with the creature led by script: stride strips per gait and direction (one cell per pose, each row's view fixed on the ground), contact sheets of consecutive game frames, a scenario smoke run that prints every clip the walk shows -> `artifacts/gait-review/<id>/` |
| Lesson | a pose helper must never hand out a shared pose dict: the first build of the turns wrote the head's look into the module's stance and each later clip inherited it (found by the code review; `poses.turned` and `gaits.pose_at` now always return new dicts) |

### Moosling (runtime v4, approved 2026-10-02)

| Topic | State |
|---|---|
| Decisions | user 2026-10-02: speeds stay, four gaits; the waddle has 6 poses (picked over a 4-pose variant); the body steps with each pose; its own step sound every 0.3 m of the way (not every foot); one pivot for all directions; on the spot it turns in steps when it is calm and with the hop when it is in a hurry; the companion's follow distances stay as built; no new sounds for the hop turn and the sprint |
| Gaits | `walk` waddle 0.58 m/s (6 poses, 0.348 m per cycle), `trot` 1.1 m/s behind the player (4 poses, short flights), `flee` 1.65 m/s (4 poses, crouched, the moss blown back), `sprint` 4.4 m/s (4 poses, bounding; its stop runs out over 6 poses). Per gait: start (2 or 3 poses), stop after the left and the right strike, curves left and right on either strike (one cycle each), changes walk <-> trot, walk <-> flee, trot <-> sprint (2 poses); `turn_left` / `turn_right` (4 poses per 45 degrees), `turn_hop` (4 poses, the game lifts 5 px and turns in the air), `stance`. 48 planned clips, 162 poses, all at 100 ms; trot, flee and sprint have `hop_turn` |
| Master | `characters/moosling/poses.py`, `gaits.py`; `actions.py` keeps idle, tame and curious as hand-keyed tables (hash-identical to v3). `game_pivot_by_direction` is gone from character.json |
| Runtime | `game/assets/runtime/creatures/moosling/v4/`; v3 is removed from the repo. Backups: `~/Desktop/Duskroot_Archive/2026-10-02_moosling_master_before_locomotion.blend`, `2026-10-02_moosling_v3_runtime.zip` (sha256 `65a756f8ea025c266f82d09c3638774914bc8fa1a55f3f7288a0668577f42a0a`, 608 files) |
| Game | `moosling.gd` walks by `GaitWalker`: its mind (`_think`) only says where it wants to go in which gait (wander and curious approach: walk; wary: flee; companion: trot, sprint), `_walk` moves the body by the walker's travel through `ActorContact` (wading and trudging slow the beat). A companion sets out beyond 3.2 m, trots up to 2.0 m and sprints beyond 4.5 m until it is back within 3.2 m (before: speed scaled with the distance). Curious, it steps up to 2.4 m and sets out again only beyond 2.9 m. Near lava it only waddles (it looks ahead as far as its gait needs to stop), at the edge it takes no step. Each foot lands by itself (`ActorFeet`: print, dust, surface sound); after a hop or a fall the contact's landing speaks for the feet |
| Checked | `gaits.check()` clean; exported motion data: a planted foot drifts at most 0.1 mm in all 46 travel clips; after the code-review fixes only `turn_left` and `turn_right` changed against the first approved frames (the head no longer keeps turning; re-approved 2026-10-02), the other 49 clips hash-identical; scenario run in the real game (start, curve, trot, sprint, back, reversal by a hop turn, flee, stop, calm turns in steps) without errors; prop stage "creatures": day pixel-identical to the baseline before the package, night identical except the player's pulsing glow (channel difference 1), no differing pixel at the Moosling |
| Commands | `python3 tools/blender_pixel/gait_specs.py moosling`; `Blender --background --factory-startup --python tools/blender_pixel/characters/moosling/build_master.py -- --save`; `python3 tools/blender_pixel/build.py moosling <clips>`; `python3 tools/blender_pixel/creature_export.py moosling --version v4`; `python3 tools/blender_pixel/gait_review.py moosling` |

### Fadenfuchs (runtime v2, approved 2026-10-04)

Third figure of the package and the first four-legged mob; built on branch `claude/great-mclaren-a7a115`, in main since 2026-10-06, approved by the user 2026-10-04 on the review pages (gaits, changes, turns; the nine keyed clips with the tail wave).

| Topic | State |
|---|---|
| Decisions | user 2026-10-04, each asked with options: walk 0.3 m/s stays (the curious approach walks at it too, before 0.24), a **trot** of 1.0 m/s is new (wander legs of 3 m or more now, the companion's follow later), the gallop of the flight stays 2.6 m/s; walk with 8 poses (picked over 6) and gallop with 6 poses (picked over a 4-pose bound; both were built side by side for the review, the losers are deleted); on the spot it turns in steps when calm and with the hop when in a hurry; **one pivot** for every direction (the profile's frame anchor 64,112, also the ground centre of the feet data; `game_pivot_by_direction` is gone); its own step sound every 0.3 m of the way; the **juvenile** walks the same clips at 70 % of the pace (same 100 ms beat; before 85 %); the pounce clip stays, the game moves the body pose by pose in its three air poses (0.9 m); no Godot window for this package (no prop-stage baseline) |
| Tail | the user found the tail stiff ("the bones are missing"). The rig already had five tail bones, but the clips bent all of them by the same angle, so it swung as one rod. A test sheet (today, 5 bones with a wave, 8 bones with a wave) showed no difference between 5 and 8 at this pixel size; the user chose **5 bones with a wave, also in the standing clips**: `poses.tail_wave` runs a wave from the root to the tip (each bone later and further than the one before) in every planned gait, and `actions.TAIL_WAVES` lays it over the nine keyed clips (idle, curious, sit, sleep, jump, fall, pounce, attack, tame), which were re-rendered and approved again (old beside new) |
| Gaits | `characters/fadenfuchs/gaits.py`, four paws in the order hind left, front left, hind right, front right. `walk`: a four-beat walk, 8 poses, each paw stands half the cycle (two paws always on the ground), 0.24 m per cycle. `trot`: diagonal pairs, 4 poses, a short flight between the pairs, 0.4 m per cycle. `flee`: a gallop of 6 poses, every paw strikes on its own pose (hind left, hind right, flight, front left, front right, flight), 1.56 m per cycle; the back arches and stretches, ears flat, the tail streams back. Per gait: start (walk 4 poses, trot and gallop 2), stops after either exit strike (walk 4, trot 2, gallop 9 poses: it runs out), curves left and right on either strike; changes walk <-> trot, trot <-> flee, walk <-> flee (2 or 4 poses); `turn_left` / `turn_right` (4 poses per 45 degrees, the diagonal pairs step round one after the other), `turn_hop`, `stance`. 40 planned clips, 173 poses, all at 100 ms |
| Reach | the front legs stand almost stretched at rest (98 % of their length), so a paw ahead of its rest spot is out of reach for a level body. Two answers: the shoulder glides with its paw (`poses.shoulder_glide`: the front leg's root bone moves up to 5 cm forward), and the body comes down until every leg reaches its paw (`poses.body_drop`), which is the gaits' bob (walk about 2 cm at each front strike). `gaits.check()` refuses a pose out of reach; `build_master.check_plan` compares the rig points the plan works with (character.json `rig_setup.plan`) with the built rig, and `creature_rig.ik_misses` measures in Blender that every leg's tip is on its paw control in every planned pose (1.5 mm) |
| Planner | `creature_gait.change(..., join=True)` (every limb that lands in a change is set down where the new gait has it) and `_plan(lead_phase=)` (the phase in the gait a change starts in: with two limbs striking together in one gait and apart in the other, the scheduling gait's phase does not name it). `gaits._change` takes the cycle-clock run nearest to both gaits' rates that joins both loops without a slide and keeps the paws in reach. The planned motions of Moosling, Rifthollow and Gaiathyr sample identically before and after (fingerprint of every pose and travel) |
| Master | `characters/fadenfuchs/poses.py` (pose helpers, tail wave, body turned about the ground centre, reach), `gaits.py`; `actions.py` keeps the nine keyed clips and uses the shared `creature_actions`. The old keyed `walk` and `flee` are deleted; the names hold the planned clips. The juvenile is the same master built at 70 %: its planned poses' offsets shrink with it (`actions.PLAN_SCALE`), the export scales the travel, the paces and the paw radius |
| Runtime | `game/assets/runtime/creatures/fadenfuchs/v2/` and `v2_juvenile/` (49 clips, 1920 frames each); v1 is removed from the repo. Backups: `~/Desktop/Duskroot_Archive/2026-10-04_fadenfuchs_master_before_locomotion.blend` (sha256 `5eab60e22ea67acf40e2973bc28273d75ada08481769b45f2157451e466f58aa`), `2026-10-04_fadenfuchs_v1_runtime.zip` (sha256 `079740349d3d785bf3579345bdd65a7218fb5aafde7198608eefe9695c1aad30`, 2796 files) |
| Game | `fadenfuchs.gd` walks by `GaitWalker`: its mind only says where it wants to go in which gait (wander: walk, from 3 m on the trot; curious approach: walk, up to 3.0 m and again only beyond 3.5 m; wary: flee), `ActorContact` moves it, `ActorFeet` lands each paw (print, dust, splash; its own step sound every 0.3 m). Sit, sleep, curious and idle play while the walk rests; the pounce leaps along its facing. Both sprite sets are built once and shared (`Fadenfuchs.sprite_set`). Removed: the speed constants, the cycle-metres playback, the per-direction pivot |
| Checked | `gaits.check()` clean; before the tail wave was added, the nine keyed clips rendered hash-identical to v1 from the rebuilt master (536 frames), so the action builder change alone changed nothing; exported motion data: a planted paw drifts at most 0.15 mm in all travel clips of the adult and the juvenile (the export rounds to 0.1 mm). headless `game/tests/test_fadenfuchs_gaits.gd` (adult and juvenile led over flat ground outside a world): the paces measured match the gait table (0.3 / 1.0 / 2.6 m/s, juvenile 0.21 / 0.7 / 1.82), the walk shows only planned clips, the gait changes use their own clips, a reversal in flight is the hop turn, the sit ends, the pounce leaps 0.9 m (juvenile 0.63) and ends; Sonnet code review done and fixed (the pounce no longer leaps toward lava, the reach check leaves the master in its rest pose; 160 frames re-rendered from the rebuilt master are identical to the export). Not seen in the game (no Godot window in this package, user 2026-10-04): the walk in the world, the trot on wander legs, the pounce's stepped leap, the hop turn out of a rest, landings on steps, the one pivot against the old standing position (the sprite stands a few pixels lower in some directions: the front paws now reach below the body's ground point as the perspective has it). Open for the user's play test |
| Commands | `python3 tools/blender_pixel/gait_specs.py fadenfuchs`; `Blender --background --factory-startup --python tools/blender_pixel/characters/fadenfuchs/build_master.py -- --save` (juvenile: `--save-copy=build/variants/fadenfuchs_juvenile.blend --target=juvenile`); `python3 tools/blender_pixel/build.py fadenfuchs static <clips>` (juvenile: `--blend ... --out build/sprites/fadenfuchs_juvenile`); `python3 tools/blender_pixel/creature_export.py fadenfuchs --version v2 [--variant juvenile]`; `python3 tools/blender_pixel/gait_review.py fadenfuchs` |

### Kiesel-Molch (runtime v2, approved 2026-10-06)

Fourth figure of the package and the first fragment mob (it fights); built on branch `claude/relaxed-wright-e276c2`, picked and approved by the user 2026-10-06 on the review pages.

| Topic | State |
|---|---|
| Decisions | user 2026-10-06, each asked with options: the walk stays 0.5 m/s, **8 poses** (picked over a 6-pose variant; both were built for the review); the **ram sprint is a planned gait** of 2.0 m/s, a **bound** of 4 poses (picked over a running trot in diagonal pairs; the old keyed `ram` loop, played about 3.4 times faster than its 100 ms poses, is gone); the ram **runs along the eight directions** toward where the player stood and corrects an octant at a time on a strike, the newt turns to the player before it scrapes and no longer turns while scraping (dodging got a little easier); calm it turns in steps, **in a fight a turn of 90 degrees or more is a heavy hop**; **an individual's pace follows its size** (0.85 to 1.3: walk 0.43 to 0.65 m/s, ram 1.7 to 2.6 m/s; before every size had the same pace and its clip ran slower or faster); **one pivot** for every direction (the profile's frame anchor 96,140, the ground centre under the body; before the lowest pixel row per direction, 9 to 24 px lower; `game_pivot_by_direction` is gone); its creep sound every **0.6 m** of the way, on the foot set down there, now also while it circles and sprints; the **tail waves** in the gaits and in `idle` and `graze` (both re-rendered and approved old beside new); **walk <-> ram get change clips** (kept for later behaviour: today the scrape stands between the two); no Godot window for this package |
| Gaits | `characters/kieselmolch/gaits.py`, four feet in the order front left, front right, hind left, hind right. `walk`: a creep in diagonal pairs, 8 poses, two feet always down, 0.4 m per cycle; the chest turns with the front feet and the hips with the hind feet (the trunk bends into a C from side to side), the tail carries the wave on. `ram`: a bound, 4 poses, every strike on its own pose (front pair, flight, hind pair, flight), 0.8 m per cycle; the back arches and stretches, the skull low. Per gait: start (walk 4 poses, ram 2), stops after either exit strike (walk 4, ram 6 poses: it runs out), curves left and right on either strike; changes walk <-> ram (4 poses each); `turn_left` / `turn_right` (4 poses per 45 degrees, diagonal pairs), `turn_hop` (4 poses, the game lifts 5 px and turns in the air), `stance`. 24 planned clips, 139 poses, all at 100 ms; the ram has `hop_turn` |
| Curves | a long body on short legs cannot turn an octant within one stance (a shoulder sweeps 0.36 m, a leg reaches 0.23 m): `creature_gait.curve(..., cycles=)` spreads the turn over 1.5 cycles (walk 12 poses, ram 6), each foot landing along the way as it is then; the default of one cycle is unchanged for the other figures |
| Reach | legs of 0.37 m (front, 83 % stretched at rest) and 0.40 m (hind, 92 %). `gaits._fit` fits every planned pose: a girdle (CHEST, HIPS) turns up to 30 degrees toward its planted foot once the body would have to come down more than the gait's `bob` (the spine gives, so the body's visible turn runs behind its way in a curve), the body comes down for the rest (walk about 6 cm master at each strike), and a foot in the air that its leg cannot reach is carried toward its shoulder or hip (`poses.carried`; a planted foot is never moved). `gaits.check()` refuses a pose out of reach; the shared kit compares `rig_setup.plan` with the built rig (`creature_rig.plan_faults`) and measures every planned pose in Blender (`creature_rig.ik_misses`, 1.5 mm), both called by `creature_master.build` for any creature whose character.json has `rig_setup.plan` and whose `actions.py` has `planned_frames()` |
| Master | `characters/kieselmolch/poses.py` (pose helpers moved out of `actions.py`, the tail wave, the body turned about the ground centre, the reach model), `gaits.py`; `actions.py` keeps the nine keyed clips (idle, graze, still, curl, curled, ram_windup, stomp, hurt, death). The old keyed `walk` and `ram` are deleted; the names hold the planned clips |
| Runtime | `game/assets/runtime/creatures/kieselmolch/v2/` (33 clips, 1456 frames); v1 is removed from the repo. Backups: `~/Desktop/Duskroot_Archive/2026-10-06_kieselmolch_master_before_locomotion.blend` (sha256 `4dd2007d2b0ac5a7c3c61cb665fbf58357b24ef382d5920aa63c5e5ed3e6db38`), `2026-10-06_kieselmolch_v1_runtime.zip` (sha256 `c00c7578b51b24f05755a90480dd973f70667f849d59fc2d55aceb47c15ee2db`, 982 files) |
| Game | `FragmentStride` (`game/scripts/entities/mobs/fragment_stride.gd`, new): the walk of a fragment creature whose export brings gaits (`GaitWalker`, `ActorFeet`, the body moved through `ActorContact`; lava seen as far ahead as the gait needs to stop; strides, feet and pace scaled by the individual's size; `blocked_m`: the way a rock or a wall took, pose after pose). `FragmentMob` builds it when library.json has `runtime.gaits` (`stride`, `walker`; `walk(way, gait, delta, look, hurried, may_hop)`, `turn_to`, `show_pose`); `drive` breaks a walk off (a recoil, an attack, death). The Glutkäfer walks by its gaits since 2026-10-08, the Eisschnepfe hops by them since 2026-10-09 (and flies by `FragmentFlight`). `GaitWalker` gained `halt()` and `step(..., hurried)` (a fighter that only looks turns by the hop). `kieselmolch.gd`: the mind says where to go in which gait (wander: walk; circling a held stomp: walk along its way, then it turns back to the player; ram: toward the point 1.5 m beyond where the player stood); the windup scrapes with a fixed facing; `ram_out` lets the sprint run out by its stop clip; a ram blocked for 0.15 m in a row crashes (the skull's blow on the ground, props rock) and stands. Removed: `WALK_SPEED`, `RAM_SPEED`, the stall speeds, the cycle-metres playback of its walk and ram, the per-direction pivot |
| Checked | `gaits.check()` clean; Blender's reach check clean for every planned pose; before any pose changed, all 11 clips of v1 rendered pixel-identical from the master rebuilt with the moved helpers (440 frames); in v2 the seven untouched clips (still, curl, curled, ram_windup, stomp, hurt, death) are pixel-identical to v1 (248 frames) and the final `walk` / `ram` clips pixel-identical to the reviewed `walk8` / `ram_bound` (1328 frames); exported motion data: a planted foot drifts at most 0.14 mm in all 22 travel clips; the planned motions of Moosling, Rifthollow, Gaiathyr and Fadenfuchs fingerprint-identical before and after the planner change; headless `game/tests/test_kieselmolch_gaits.gd` (sizes 1.0 and 1.25, led over flat ground): paces match the table times the size, only planned clips, changes by their clips, the hop turn in a hurry and in a fight but not when calm, wander to a point, a fight through windup, ram and `ram_out`. Not seen in the game (no Godot window, user 2026-10-06): the one pivot against the old standing position, the ram's aim and its corrections against a moving player, the hop turn, the crash into a prop, hops over terrain steps, circling a held stomp. Open for the user's play test |
| Commands | `python3 tools/blender_pixel/gait_specs.py kieselmolch`; `Blender --background --factory-startup --python tools/blender_pixel/characters/kieselmolch/build_master.py -- --save`; `python3 tools/blender_pixel/build.py kieselmolch static <clips>`; `python3 tools/blender_pixel/creature_export.py kieselmolch --version v2`; `python3 tools/blender_pixel/gait_review.py kieselmolch`; `Godot --headless --path game --script res://tests/test_kieselmolch_gaits.gd` |

### Glutkäfer (runtime v2, approved 2026-10-08)

Fifth figure of the package, the first hexapod and the second fragment mob; built on branch `claude/peaceful-stonebraker-60b8a2`, picked and approved by the user 2026-10-08 on the review pages.

| Topic | State |
|---|---|
| Decisions | user 2026-10-06/08, each asked with options: the patrol stays 0.3 m/s, a tripod **walk of 6 poses** (picked over 8; both were built for the review); the chase stays 0.43 m/s and gets its own hurried gait, a **scuttle of 4 poses** (picked over 6; before: the walk clip played 1.2 times faster); calm it turns in steps (4 poses an octant), **in a fight a turn of 90 degrees or more runs in quick steps** (2 poses an octant, picked over a hop); the **bite stands** (no lunge glide of 8.6 cm; its reach grew from 0.35 to 0.44 m); **one pivot** for every direction (the profile's frame anchor 80,116; before the lowest pixel row per direction, 15 to 28 px lower; `game_pivot_by_direction` is gone); its skitter sound every **0.5 m** of the way, on the foot set down there; **an individual's pace follows its size** (0.85 to 1.3: walk 0.26 to 0.39 m/s, scuttle 0.37 to 0.56 m/s); no Godot window for this package. Asked mid-session ("mind the bones for naturalness, and several idle animations"): the **rig is extended**, the **idle is reworked and gets four variants**, each with its own sound |
| Stance | the GLB's legs stand almost stretched at rest (96 to 98 % of their length): a front foot reached 1.6 cm ahead of its rest spot, a hind foot 1.4 cm behind it, and the old keyed walk overstretched the middle legs. The user picked **stance A** from a test sheet (today, A, B): every clip stands 3 cm lower with the feet drawn in (front 6 cm back, hind 5 cm forward, middle 2 cm in; `poses.STANCE_DROP`, `STANCE_FEET`), pose values are offsets from it. All keyed clips (idle, scratch, hiss, glutsporn, magma_spit, hurt, death) were re-rendered on it and approved old beside new; their poses are unchanged except the idle |
| Rig | `rig_setup` gained `ABDOMEN` (the abdomen's rear half, on BODY; a weight region with `"from": ["BODY"]` hands it only BODY's weights there, so legs and wing cases keep theirs) and `MANDIBLE_TIP.L/.R` (from the UniRig middle joint); the foot bones `LEG_*_FOOT.*` hang on their IK controls and are keyed in the swing (`poses.FOOT_TRAIL`). The fore claws stay one bone (user). Unposed, the new bones leave every older pose as it was (proof below) |
| Gaits | `characters/glutkaefer/gaits.py`, six feet in the order front, middle, hind, each left then right; the tripods (front and hind foot of one side with the middle foot of the other) alternate, each standing half the cycle. `walk`: 6 poses, 0.18 m per cycle. `scuttle`: 4 poses, 0.172 m per cycle, low and leaning in, `hop_turn` (the walker's mark of a hurried gait). Per gait: start (walk 3 poses, scuttle 2), stops after either tripod's strike (3 and 2 poses), curves left and right on either strike; changes walk <-> scuttle (4 poses each); `turn_left` / `turn_right` (4 poses per 45 degrees, each tripod steps round twice), `turn_fast_left` / `turn_fast_right` (2 poses per 45 degrees, each tripod once), `stance`. 25 planned clips, 168 poses, all at 100 ms. The body rides the gait with every bone: thorax and body sway over the standing tripod, the head turns back, the abdomen swings and pumps a little later, the mandibles chatter and their tips curl, the fore claws paddle in turn, the wing cases rattle in the scuttle, each foot segment trails in its swing |
| Curves and turns | a wide body on short legs: an octant sweeps a leg's root about 0.37 m, a leg reaches about 0.1 m either way. `creature_gait.curve(..., slow=)` (new) lets the pace dip while the body turns and be back when the turn is complete, so the steps shorten meanwhile; `gaits._curve` takes the shortest curve the legs can follow, of those the one that slows least, a gentle drop of the body before a deep one and no twist of thorax or body beyond 5 degrees if a longer curve can do without: the walk's curves last 2 to 3 cycles (12 to 18 poses), the scuttle's 3 cycles (12 poses). The turns on the spot are sampled in the **middle of their beats** (`Clip.offset`), where one tripod is in the air and the other stands near the middle of its reach; sampled on the beat, the standing tripod's roots would be 22 degrees off their feet |
| Reach | legs of 0.29 to 0.31 m. `gaits._fit` fits every planned pose like the newt's: thorax (front and middle legs) or body (hind legs) turn up to 14 degrees toward their planted feet once the body would have to come down more than the gait's `bob`, the body comes down for the rest (at most 8 cm below the rig's rest height), a foot in the air that its leg cannot reach is carried toward its root. The shared kit checks `rig_setup.plan` and every planned pose in Blender (`plan_faults`, `ik_misses`). The keyed clips are not in that check: a squashed pose (COG scale) misses its IK targets by up to 10 mm (under one pixel), and the rearing attacks lift their front feet as approved |
| Idle | `idle` (6 poses x 200 ms, reworked: the abdomen pumps, the mandible tips feel, the head tilts, the fore claws flex in turn) and four one-shot variants: `idle_sense` (8 poses, 1.4 s: it scents, the head swings to both sides), `idle_groom` (8 poses, 1.6 s: each fore claw drawn through the mandibles), `idle_vent` (7 poses, 1.1 s: the wing cases open, flutter twice and close), `idle_fidget` (6 poses, 0.6 s: it lifts and sets down its feet on their own spots) |
| Master | `characters/glutkaefer/poses.py` (the stance, the compact pose `p`, the body turned about the ground centre, the reach model), `gaits.py`; `actions.py` keeps the eleven keyed clips. The old keyed `walk` is deleted; the name holds the planned clip |
| Runtime | `game/assets/runtime/creatures/glutkaefer/v2/` (36 clips, 1928 frames); v1 is removed from the repo. Backups: `~/Desktop/Duskroot_Archive/2026-10-06_glutkaefer_master_before_locomotion.blend` (sha256 `d01a471308d587b74dc071f8fd80a55dbec82effa6f20a7c8e9a3c3a65393d5c`), `2026-10-06_glutkaefer_v1_runtime.zip` (sha256 `c94d41f920311f27f83e1e4ed6d87dfa752c842847c714d26f7ea727dcb445da`, 907 files). The Dämmerkodex entry points to `glutkaefer/v2` |
| Game | `glutkaefer.gd` walks by `FragmentStride`: the mind only says where to go in which gait (patrol and the way home: walk; chase: scuttle; circling a held bite: walk). A patrol leg ends near its point, past it, blocked or timed out; then it scratches (30 %), **pauses** (30 %: one or two breaths of its idle, then one idle variant with its sound) or sets out on the next leg. Noticing the player it first lets its walk run out and turns to the player (state `alert`), then hisses; it bites and spits only standing and turned, waits at the player while its bite cools down and sets out again when the player is 0.2 m beyond its bite. `GaitWalker` gained the quick step turn: a creature whose `stand_turns` has `fast_left` / `fast_right` and no `hop` turns a wide turn in a hurry with them, through to its end (`_quick`); creatures without these keys are unchanged. Sounds: `sfx_cr_glut_sense`, `_groom`, `_vent`, `_fidget` with the idle variants, `sfx_cr_glut_turn` once per quick turn. Removed: `PATROL_SPEED`, `CHASE_SPEED`, `MOVING_SPEED`, the cycle-metres playback of its walk, the bite's lunge, the per-direction pivot |
| Checked | before anything changed, all 8 clips of v1 rendered byte-identical from the rebuilt master (416 frames); with the rig extension and the helpers moved to `poses.py` but without the stance, the 7 kept clips rendered pixel-identical to v1 (352 frames; 19 files differ in their PNG encoding only), so the stance alone changed them; `gaits.check()` clean, Blender's reach check clean for every planned pose; the final `walk` / `scuttle` clips, `turn_left`, `idle_groom` and `stance` re-rendered pixel-identical to the reviewed `walk6` / `scuttle4` build (1344 frames); exported motion data: a planted foot drifts at most 0.14 mm in all travel clips; the planned motions of Moosling, Rifthollow, Gaiathyr, Fadenfuchs and Kiesel-Molch fingerprint-identical before and after the planner change; headless `game/tests/test_glutkaefer_gaits.gd` (sizes 1.0 and 1.25, led over flat ground): paces match the table times the size, only planned clips, changes by their clips, a curve, calm turns in steps and a reversal in a hurry in quick steps, a patrol leg, a fight through alert, hiss, chase and bite with every blow dealt standing, a pause with an idle variant, a blow that breaks the walk off; the newt's and the fox's gait tests still pass; code review by the reviewer agent done and fixed (the pause's breath count was rolled every tick, a stand-off in the bite's waiting band, a missing blocked-way exit on the way home, stale comments). Not seen in the game (no Godot window, user 2026-10-06): the one pivot against the old standing position, curves and the chase against a moving player, the quick turn, hops over terrain steps, wading in lava, the new sounds in the mix. Open for the user's play test |
| Commands | `python3 tools/blender_pixel/gait_specs.py glutkaefer`; `Blender --background --factory-startup --python tools/blender_pixel/characters/glutkaefer/build_master.py -- --save`; `python3 tools/blender_pixel/build.py glutkaefer static <clips>`; `python3 tools/blender_pixel/creature_export.py glutkaefer --version v2`; `python3 tools/blender_pixel/gait_review.py glutkaefer`; `Godot --headless --path game --script res://tests/test_glutkaefer_gaits.gd` |

### Slime (runtime v4, approved 2026-10-09)

Seventh and last figure of the package, the first body without feet; built on branch `feature/slime-locomotion-variety`, picked and approved by the user 2026-10-09 on the review pages. With it the locomotion rework package is complete. The same package gave the Slime its first four forms (slime variety, user 2026-10-09).

| Topic | State |
|---|---|
| Decisions | user 2026-10-09, each asked with options. **The rule for a body without feet: the way lies in the air alone** (on the ground the base stands; picked over a creep gait beside the hops and over a body that flies on smoothly). **Two gaits**: the calm hop as before (8 poses with a rest, 0.76 m in 0.8 s, 0.95 m/s) and a chain for the chase (6 poses, the landing's squash is the next crouch, 0.76 m in 0.6 s, 1.27 m/s; the Slime chases a third faster than before). **The lunge keeps its poses, timing, events and length** (1.52 m for the normal class). **A size class's hops follow its body** (0.74 / 1.0 / 1.45: 0.56 / 0.76 / 1.10 m, so 0.70 / 0.95 / 1.38 m/s calm) and **its lunge follows its reach** (0.85 / 1.0 / 1.2: 1.29 / 1.52 / 1.82 m; before, 1.52 m for all, and a large one could not reach its foe from the far end of its range). **Turning**: in motion the facing changes at a takeoff alone, an octant per hop (curve clips); on the spot a small hop per octant, in a fight one high hop to its foe. **Sound**: hop and landing as before, pitched by the size (a small one higher), the chain by its landings alone. More bones, idle variants and attack variants: yes (movement variants: no). One pivot as before (48,72). No Godot window for this package |
| Hops | `characters/slime/gaits.py`, no step planner (nothing to plant): each hop is written as a function of its phase (`_air`, `_rise`, `_flight`) and sampled at the 100 ms beat; a clip is its key poses, their heights (`height_px`, the game's lift, stepped with the pose) and the game metres the body moves when each pose ends. `hop`: crouch, takeoff, three poses of flight, landing, recover, rest; the way lies in the four steps from the takeoff to the landing (19 cm each). `bound`: squash, takeoff, three poses of flight, touch. Each with a start, a stop, curves to both sides (the body twists over the standing base in the crouch and the takeoff, the base follows in the air; the way runs along the facing it turns to) and a change into the other gait (one landing). `turn_left` / `turn_right` (a hop of 3 poses round an octant), `turn_hop` (4 poses; the game turns the facing on its apex, `stand_turns.hop_pose` 2). `attack`, `attack_low`, `attack_high`: the lunge and its two looks, the way in the five steps of the flight (30 cm each). 18 clips with a way or a turn, 95 poses. `check()` is the rule for a body without feet: no way between two poses that stand, no turn of the base on the ground, no clip that ends in the air, entered poses on the ground, the loops' paces, the curves' lengths. The table is the walker's (`runtime.gaits`, one exit pose per gait: the pose a hop begins with) |
| Rig | two kinds of swing-after bones on the blob rig: `CAP` (the tip of `TOP`) and `SKIRT.F/B/L/R` (the base's rim at the ground), each taking its weights from the bone it hangs on. `poses.py` (new, pure Python) holds the pose helper `p()` with `yaw`, `twist`, `cap`, `cap_side`, `cap_k`, `foot`, `back`, `side` and the keyed pose lists; `actions.py` keys them |
| Keyed clips | new: `idle_look`, `idle_bubble`, `idle_melt`, `idle_shiver` (one-shots in a pause), `spit` (9 poses, 1.0 s: 0.5 s of swelling, the lump leaves on pose 4). `idle`, `hurt`, `spawn`, `death` and the lunge's poses are unchanged; the `walk` clip and its pose list are deleted |
| Lump | `characters/slime_lump/` (the second attack, the gel spit; a small figure of its own like the Eisschnepfe's shard): `build_master.py` opens the Slime's master, keeps its gel material, light and camera and models a ball with a trailing tail on two bones; it refuses a character.json whose look keys differ from the Slime's. Runtime `game/assets/runtime/creatures/slime_lump/v1/` (`fly`, 4 poses, 8 directions), coloured in the game by the Slime's element through the same palette ramp |
| Forms | user 2026-10-09: a silhouette per element ("am Element"), built "mixed by form". `character.json` `forms` is the one table (how a form is built, and its `game` block: what the game dresses it with; exported as `library.json` `forms` of the plain Slime). A form is the same rig and clips, built as a copy of the master (`build_master.py --form=<id> --save-copy=build/variants/slime_<id>.blend`), rendered to `build/sprites/slime_<id>` and exported unscaled to `v4_<id>/` (`creature_export.py slime --version v4 --variant <id>`). Built: **sprout** (nature; five leaves modelled on the tip on the bone `SPROUT`, which hangs on `CAP`: `actions.SWING` adds the tip's swing to it, it keeps its size while the body squashes and is pressed flat where the body stretches, so the tallest pose stays in the frame), **magma** (flame; a crust in its own dark bands without gloss, the cracks the cell borders of a Voronoi texture on the rest shape, in the band `hot`), **puddle** (water; the body 0.6 times as high and 66 px wide, its death and spawn puddles capped by `max_spread`), **halo** (sun; the plain frames with a ring of light, no render). Second batch (user 2026-10-09, picked on a test sheet, each a full set `v4_<id>`): **spikes** (frost; nine ice crystals over the top and the back on the bone `SPIKES`, picked over a crown round the tip), **stone** (earth; a shell of flat facets that follows the body's top on the bone `STONE`, never drawn in), **core** (star; `material` `core`: a texel shows the core where its view ray passes the core's centre, so it glows through the gel from every side, in the glow band with a paler ring, its height following the squash by a driver), **crystal** (moon; `facets`: the body cut down to 90 flat facets with jagged corners, toned by the light alone). `_tip_bone`, `_tip_object` and `_flat_material` are shared by everything that rides on the body. Put back: the drop shape (`forms_later`, built by `reshape` `tip`); later: animal ears and tail, antennae and wings, the propeller; event slimes later still. **Rest clips** (user 2026-10-09, for the leaf slime's night rest, in every set): `sleep_start` (4 poses), `sleep` (6 poses of 300 ms, a loop), `sleep_stop` (5 poses); the eyes shut through the control bone `LID` (a second eye mask `slime_eyes_shut.png`, blended in by a driver; all 4800 older frames stayed byte-identical), the sprout hangs (`poses.resting`). **Spawn and habitat** are built (`SlimeHabitat`; `Documentation/plan/creatures.md` §8.2) |
| Colours | the forms brought new bands: `crust_deep` 12, `crust` 20, `crust_hi` 30 (below the gel's darkest) and `hot` 200. The game's ramp shader encodes the sampled grey once more ("Frame colours in creature shaders"), so `palette_ramp` counts for the encoded grey: `glow_lo` 226 to `glow_hi` 232 is `hot` (stored 200, encoded 229). The review pages show exactly the shader's unlit output (`gait_review.ramp_colour`); the first test sheet of this session did not and looked paler than the game |
| Shaders | `dr_creature_palette_ramp`: a glow band (`glow_lo`, `glow_hi`) drawn unlit in `glow_colour`, by day and by night; with `glow_flow` the glow runs down the band in waves between `glow_ember` and `glow_colour`, a step every 100 ms and `glow_steps` levels (user: the magma cracks flow by a shader). `dr_creature_crack_halo`: `halo_source` 1 surrounds the frame's silhouette and draws outside it alone (the sun form's ring), 2 a grey band of a ramp frame (the magma cracks' seam); 0 is the fragment mobs' crack colour as before |
| Runtime | `game/assets/runtime/creatures/slime/v4/` (27 clips, 150 poses, 1200 frames) and `v4_sprout/`, `v4_magma/`, `v4_puddle/` (1200 frames each); v3 is removed from the repo. Backups: `~/Desktop/Duskroot_Archive/2026-10-09_slime_master_before_locomotion.blend` (sha256 `cd0ee7a9f33ca766a3bbf7032f16dee1d3239af24e691624f48c8dc8b94cb838`), `2026-10-09_slime_v3_runtime.zip` (sha256 `3f12eab6d681e9f013abad117e758ccbfc7ca4e513d810708513e56bf63fb780`, 713 files). The Dämmerkodex entry points to `slime/v4` |
| Game | `SlimeMotion` hops by a `GaitWalker` (one shared library and set of frames per form through `FragmentMob._library`): its driver says a way and a gait (`request_walk`), a look (`look_toward`, hurried in a fight) or an act (`request_attack` with one of `LUNGES`, `request_spit`); an act starts from the stance once the facing is the aim's octant, and breaks a hop off on the ground only (never in a curve or a turn, whose poses show the body turned in the facing it leaves). The lunge flies along its aim (free of the eight directions: no base stands in its flight) by `travel_m` times `lunge_scale`. `SlimeBrain`: wander and return in `hop`, chase in `bound`, an idle variant in 60 % of the pauses, the lunge's look rolled (half plain, a quarter each), the lunge's pause counted from where it begins, the spit (test values: chasing from 4 to 7 m, 6 damage, every 5 s). `MobProjectile` (new) is the shared base of `IceShard` and `GelLump` (straight or in a throw's arc). `SlimeForm` (new) reads the table, picks the form's export (the plain one where a form has none or its export is missing) and dresses the Slime: glow band, ring of light, a real `OmniLight3D` (user: the sun form emits real light, a form that glows lights fittingly: sun 3.2 m, magma 1.6 m at the normal size; it shines within 24 m of the camera). Element effects (test values): a frost Slime's touch and spit chill (35 % for 1 s), a flame Slime's lunge leaves embers where it lands (a small `SlagPuddle`, 2 s, 60 % of the slag's burn), the puddle form runs flat under 35 % of the player's blows on the ground and takes nothing from them. `AudioDirector.play` gained `pitch`. Sounds (7 new events, approved on the listening page): the spit's swelling and fling and the idle variants by `SlimeMotion.POSE_SOUNDS`, the lump's burst, the duck, the sprout's leaves and the magma crust's sizzle where their lunge lands (`SlimeForm.LAND_SOUNDS`; user: with every hop too dense). Removed: `movement_weights` as the Slime's motion, `WALK_SPEED`, `ATTACK_SPEED`, the lerped height, the facing that snapped at any time |
| Review tools | `gait_review.py` shows a figure whose loop is left on one pose alone (one stop row, one curve row per side), the old hop as the game played it (`weights_mps`: movement weights and the lerped height) and a ramp figure in an element's colour (`gait_review.tint`). `runtime_clips_page.py` (new): clips of runtime exports in the game's colours, old beside new with a pixel count, and a creature's forms dressed as the game dresses them (`character.json` `clips_page`) |
| Checked | before anything changed, all 6 clips of v3 rendered pixel-identical from the rebuilt master (328 frames); with `CAP` and `SKIRT` added and nothing posed, 262 of 264 frames were pixel-identical (one frame of idle and one of attack differ by one pixel; shown old beside new and approved); after the forms' bands joined the palette, all 1200 frames of v4 rendered pixel-identical again; `gaits.check()` clean; render QA passed for every clip of every form (it caught the sprout leaving the frame in the highest takeoff and the puddle's death puddle wider than the frame; both fixed); headless `game/tests/test_slime_gaits.gd` (the three size classes led over flat ground: the base never moves while it stands, the paces match the table times the size, small hops when calm, the high hop in a fight and out of a reversal, curves, changes, only planned clips, the lunge only turned to its foe and as long as its reach says, the spit and the lump's arc, an idle variant, a flinch on the ground only, a death in the air; then every form: its frames, every clip and the gait table of the plain Slime, its light and ring, the element effects); the Eisschnepfe's gait test still passes (the shard on `MobProjectile`); the shared planner is untouched; code review by the reviewer agent done and fixed (the lunge's last leap did not count as a hit: a foe at the far end of its range was landed on without damage; a duck was cut after one frame as soon as the mind gave chase; a slime dressed anew kept the glow of the form before; test checks that could not fail); the mobs' gait tests print the full suite's summary line and are part of it. Not seen in the game (no Godot window, user 2026-10-09): everything in motion in the world (hops on slopes and steps, the chain against a moving player, the turn hop, the lunge by reach), both shaders' real output (the flowing glow, the ring), the lights at night, the embers, the duck, the sounds' pitch |
| Commands | `python3 tools/blender_pixel/characters/slime/gaits.py`; `python3 tools/blender_pixel/gait_specs.py slime`; `Blender --background --factory-startup --python tools/blender_pixel/characters/slime/build_master.py -- --save` (a form: `-- --form=<id> --save-copy=build/variants/slime_<id>.blend`); `python3 tools/blender_pixel/build.py slime static <clips>` (a form: `--blend build/variants/slime_<id>.blend --out build/sprites/slime_<id>`); `python3 tools/blender_pixel/creature_export.py slime --version v4` (a form: `--variant <id>`); the lump: `Blender --background --factory-startup --python tools/blender_pixel/characters/slime_lump/build_master.py`, `python3 tools/blender_pixel/build.py slime_lump fly`, `python3 tools/blender_pixel/creature_export.py slime_lump --version v1`; `python3 tools/blender_pixel/gait_review.py slime`; `python3 tools/blender_pixel/runtime_clips_page.py slime`; `Godot --headless --path game --script res://tests/test_slime_gaits.gd` |

### Eisschnepfe (runtime v2, approved 2026-10-09)

Sixth figure of the package, the first flier and the first hopper on two feet; built on branch `claude/bold-greider-c32efc`, picked and approved by the user 2026-10-08/09 on the review pages.

| Topic | State |
|---|---|
| Decisions | user 2026-10-08/09, each asked with options: the hop stays 0.8 m/s, a **long hop of 6 poses** (0.48 m; picked over a sparrow hop of 4 poses and 0.32 m, both were built for the review); **in the air the body flies on smoothly** and only the wing poses keep the 100 ms beat (stepping with each pose would be 30 cm a pose in flight and 1 m in the dive); **the height follows the clip at the ground**: the feet leave it on the takeoff's spring pose and meet it on the landing's touch pose, with a climb after the takeoff and a sink before the landing (the landing takes about 1.5 s instead of 0.7 s; before, the touch pose showed about 2 m up); on the ground it **turns with hops** (an octant per small hop, one hop when startled; picked over single steps); in the air **banked curve clips** of an octant and a quick turn in the hover (picked over turning on the beat without clips); **one pivot** for every direction (the profile's frame anchor 160,236; before the lowest pixel row per direction, 2 px higher to 24 px lower; `game_pivot_by_direction` is gone); a hop's landing is heard by the ground alone; **an individual's pace follows its size on the ground and in the air** (0.85 to 1.3: hop 0.68 to 1.04 m/s, flight 2.55 to 3.9 m/s, dive 8.5 to 13 m/s; the user picked this over an equal flight speed); no Godot window for this package. Asked mid-session ("the wings need more bones for better movement, and more variance in movement and attack"): the **wing rig is extended**, the perch gets **four variants**, the flight a **hover of its own, change clips and three variants**, both attacks are **reworked with variants** and there is a **third attack**, the Eissplitter-Salve |
| Stance | the GLB's feet stand staggered and its left leg 93 % stretched: the left foot reached 1.3 cm (game) ahead of its rest spot, the right 7.1 cm. The user picked **stance B** from a test sheet (today, A, B): the feet side by side (left 3.75 cm master back, right forward) and the body 3 cm lower (`poses.STANCE_FEET`, `STANCE_DROP`); pose values are offsets from it. hurt and death were re-rendered on it and approved old beside new |
| Rig | each wing has 10 bones instead of 3: `WING_UPPER` keeps its place and the shoulder's weights, `WING_ARM` (the upper arm joint) hangs on it and carries `WING_FORE` > `WING_HAND`; on the hand `ALULA` (the thumb feather) and the crystal feather groups `FEATHER_INNER`, `_MID`, `_TIP`, each with its `_END` segment (the four feather chains of the UniRig guide; the user picked groups over single feathers). `poses.wing(upper, arm, fore, hand, fan, lift, end)` poses a wing: `fan` spreads the groups, `lift` and `end` bend the feathers against the stroke |
| Ground | `characters/eisschnepfe/gaits.py`, two feet that strike together. `hop`: 6 poses, the feet stand a fifth of the cycle (land, push) while the body passes over them and fly the rest; the body comes down as it lands (the legs are 0.28 and 0.29 m: `gaits._fit` lowers it until both reach), leans into the push with a flick of the wings and pitches up about its hips before it lands; feet in the air are drawn up under the body, never closer than the leg folds (`poses.carried`, plan `fold`: the thigh is short). Start 3 poses, stop 2, one-hop curves to both sides (the body turns over the feet it landed on and on through the air, the feet turn only in the air); `turn_left` / `turn_right` (a small hop of 3 poses round an octant), `turn_hop` (4 poses, the game turns the facing in its air: `stand_turns.hop`), `stance`. 9 planned clips, 34 poses, all at 100 ms. The body moves 8 cm (game) per pose throughout, also over the planted feet |
| Flight | no foot stands, so nothing is planned by the step planner: the clips are written in `actions.py`, the wing beat as a function of its phase (`stroke`, `flap_pose`: half the cycle down with the feathers bending up against the air, half up with the wrist folded and the feathers laid together) sampled at the beat. Loops: `flap` 6, `climb` 6 (steep, continues the takeoff's beat), `glide` 8 x 100 ms (before 4 x 200), `hover` 4 (upright, short beats reaching forward, feet hanging), `sink` 4 (wings in a high V, feet let down). One-shots: `takeoff` 6, `land` 6, banked curves `flap_left/right` 6 and `glide_left/right` 4 (an octant each, the head leads), `hover_turn_left/right` 2, `flap_to_glide` / `glide_to_flap` 3, the variants `fly_dip`, `fly_cry`, `fly_shake`. A bank rolls the bird about its own middle and carries the feet round with it (`poses.lifted`), a curve turns the feet with the body (`poses.turned(feet=True)`). Flight clips hold the body `flight_lift_m` above the anchor as before |
| Perch and attacks | `perch` (6 x 300 ms, reworked: the feather tips settle) and four one-shot variants `perch_preen`, `perch_shake`, `perch_stretch`, `perch_listen`. `frostfieder` (both wings) and `frostfieder_left` / `_right` (one wing comes round like a blade), `dive` and `dive_spiral` (the same stoop with a twist: onto the left wing, then over onto the right; a full corkscrew did not read in two poses), all with the timing and impact events of v1. `eissplitter` (10 poses: 0.6 s telegraph in which the feathers fan out step by step, then both wings fling) |
| Shard | `characters/eisschnepfe_shard/` (user: a real crystal feather from the model, picked over a sprite drawn in code and over particles alone): `build_master.py` cuts one wing-tip feather group out of the bird's master, lays it along the flight direction at 0.3 m master (18 cm in the game) on one bone that spins it, and keeps the bird's material, light and palette (it refuses a character.json whose look keys differ from the bird's); rendered and exported by the usual tools on profile `duskroot_pixel_creature_96` into `game/assets/runtime/creatures/eisschnepfe_shard/v1/` (clip `fly`, 4 poses, 8 directions) |
| Runtime | `game/assets/runtime/creatures/eisschnepfe/v2/` (41 clips, 1704 frames); v1 is removed from the repo. Backups: `~/Desktop/Duskroot_Archive/2026-10-08_eisschnepfe_master_before_locomotion.blend` (sha256 `ab908c84957480837534654af95b819b52dc10a3ee494c1215bec8335a543cfa`), `2026-10-08_eisschnepfe_v1_runtime.zip` (sha256 `462e9bde741cd11cb9c24bdfc51c2051b0290d0cb0bd87437b8d1cee5177046f`, 1037 files). `runtime.flight` in character.json is the flight table (per way of flying its loop and curve clips, the changes, the variants). The Dämmerkodex entry points to `eisschnepfe/v2` |
| Game | `FragmentFlight` (`game/scripts/entities/mobs/fragment_flight.gd`, new): plays a flier's wing clips from `runtime.flight` at the beat; the mind says how it flies (flap, glide, hover, climb, sink) and where it looks, the facing turns one octant where a clip ends (by the mode's curve clip, or on the beat for a mode without one), `beat` marks the step a loop begins on, `show_variant` asks for a variant on the next beat. The body flies on by `FragmentMob.drive(..., turn = false)` (new last parameter: it keeps its facing). `eisschnepfe.gd`: hops by `FragmentStride` (a hop under way ends before it takes off; startled it turns to its prey with `turn_hop`, at most 1.5 s), `takeoff` > `climb` > `circle` (glide; every 3 to 6 s a variant or 1.2 s of wing beats) > `home` (it stops over its perch) > `descend` (sink at 2.2 m/s to 0.5 m) > `land` (the height is gone on the touch pose); hunting it flaps up, hovers at its prey and starts every attack on a beat of its wings, facing it (one hover beat of 0.4 s between two wing beats; a chosen dive holds its height until that beat). Eissplitter-Salve (test values): hovering 4 to 8 m away, with 50 % per beat and a 6 s cooldown, it flings 3 shards in a fan of 12 degrees; `IceShard` (`ice_shard.gd`, new, the first flying object in the game; spawned by `FragmentSpawner` on the bird's `shards_flung`) flies at 9 m/s to the spot its prey stood on, hits only the player (8 damage times the bird's size, chilled 35 % for 1 s, through `WorldImpacts`), the ground answers where it shatters, rime particles are its trail and its shatter. Sounds: 13 new `sfx_cr_snipe_*` events (`CLIP_SOUNDS`, `BEAT_SOUND`, the salvo's impact sound, `IceShard.SHATTER_SOUND`). Removed: the ground-coupled `hop` playback, `HOP_SPEED`, `LAND_SECONDS`, the per-direction pivot, every `face()` in the air |
| Checked | before anything changed, all 10 clips of v1 rendered pixel-identical from the rebuilt master (472 frames); with the wing rig extended and nothing posed, 470 of 472 frames were pixel-identical (two frames differ by one pixel each); `gaits.check()` clean, Blender's reach check clean for every planned pose; the final `hop` clips are pixel-identical to the reviewed `hop6` (184 frames); exported motion data: a planted foot drifts at most 0.14 mm; the shared planner is unchanged (the planned motions of Moosling, Rifthollow, Gaiathyr, Fadenfuchs, Kiesel-Molch and Glutkäfer fingerprint-identical); headless `game/tests/test_eisschnepfe_gaits.gd` (sizes 1.0 and 1.25, led over flat ground): the hop's pace matches the table times the size, only planned clips on the ground, a curve, calm turns by small hops and the startled one by `turn_hop`, a hop to a spot, a perch variant, alarm through alert, takeoff and climb, the hover and a wing beat, the circle with banked curves at cruise height, the way down through sink and land, a dive, a salvo of three shards and a shard's flight, a blow on the ground; over the whole run the facing in the air turns one octant where a clip ends, attacks start facing the prey, the touch pose shows on the ground and the takeoff gains no height; the newt's and the beetle's gait tests still pass; code review by the reviewer agent done and fixed (a test check that could not fail, a stale beat after `halt`, the wobble over the perch, a height pop at the dive's start, an alert without an end). Not seen in the game (no Godot window, user 2026-10-08): the whole flight (start, landing, curves, hover, the body flying on between poses), the one pivot, the hop on slopes and steps, the salvo's flight and how it is dodged, the new sounds in the mix. Open for the user's play test. Known limits: in a banked curve the bank axis lags the heading by the yaw already turned; the knee poles stay on the ground in flight clips as in v1 |
| Commands | `python3 tools/blender_pixel/gait_specs.py eisschnepfe`; `Blender --background --factory-startup --python tools/blender_pixel/characters/eisschnepfe/build_master.py -- --save`; `python3 tools/blender_pixel/build.py eisschnepfe static <clips>`; `python3 tools/blender_pixel/creature_export.py eisschnepfe --version v2`; the shard: `Blender --background --factory-startup --python tools/blender_pixel/characters/eisschnepfe_shard/build_master.py`, `python3 tools/blender_pixel/build.py eisschnepfe_shard fly`, `python3 tools/blender_pixel/creature_export.py eisschnepfe_shard --version v1`; `Godot --headless --path game --script res://tests/test_eisschnepfe_gaits.gd` |

### Rifthollow (runtime v4, approved 2026-10-04)

The player's figure, second of the package; branch `claude/practical-vaughan-4f0ada`, built 2026-10-02/03, approved by the
user 2026-10-03, merged into main 2026-10-04; its walk, run and trudge got 6 poses and the figure is drawn on the body (runtime v4, picked by the user in the game 2026-10-04). A physics-driven figure: the body is not led by a `GaitWalker`.

| Topic | State |
|---|---|
| Decisions | user 2026-10-02/03: paces stay (walk 1.9 m/s, run 3.9 m/s; physics, movement and input untouched). The legs are short (hip to ankle 0.36 game m): every planned gait strikes at most `REACH` 0.125 master m (about 27 degrees off the upright) ahead of the rest spot and the hips drop until each leg reaches its foot (`_hip_drop`, `MAX_STRETCH` 0.99; `check()` refuses a pose out of reach); consequence: no true walk at 1.9 m/s, a float between two steps (no pose shows it). Built switchable, picked in the game, losers deleted: walk, run and trudge 6 poses a cycle at the 100 ms beat (user 2026-10-04, after the 4-pose gaits of 2026-10-03 read as jerky), the trudge follows the walk, wade 6 poses; the figure is drawn on the body and moves on with it between two poses (glide; the pick of 2026-10-03, "the figure steps with each pose", is withdrawn for the player: the camera follows the body, so a figure standing still per pose read as a camera that jumps, 19 cm per pose walking, 39 cm running); turns of 90 degrees or more are a hop (picked over step turns; the step turn stays for one octant from the stance). Stops out of every loop pose (the physics stops the body after 9 cm), planned with the physics' braking way. Turns by an octant out of every loop pose (2026-10-03, "fix the curve slide"): the way turns at once, the body yaw follows until the next strike (`creature_gait.veer`); a clip only where a foot stands into the next pose, otherwise the next loop pose shows in the new facing; a turn wished for late in a pose (more than half covered) turns out of the next pose. Gait-change clips: one pose per change, all 12 ordered pairs of walk, run, wade and trudge, on either strike (24 clips); in the air (a flight pose of the run) the gait changes without a clip. The approved sprint skids `run_stop` and `run_turn` stay pixel-identical (the run has no planned stops; a reversal of 135 degrees or more while sprinting is the skid turn). Step sound at every foot's strike, each foot with its own print, dust and splash. One pivot: the figure already stood on one anchor (96,144) in every direction, which is also the ground centre of its feet data; nothing changed |
| Gaits | `characters/rifthollow/gaits.py`: walk 6 poses (stance 0.383: 153 ms on the ground, 147 ms afloat a step), run 6 poses (75 ms on the ground, 225 ms afloat), wade 6 poses at 1.045 m/s (`WorldGait.SHALLOW_SPEED`; pond and stream water show it at their own paces), trudge 6 poses at 1.615 m/s (`TRUDGE_SPEED`; 180 ms on the ground, 120 ms afloat). The beat is planned for the diagonals (100 ms); the physics is equally fast in every direction while a stride in depth covers less ground (sprites rendered at 25 degrees, the game camera at 35.26), so a pose lasts about 114 ms sideways and 84 ms in depth. 69 planned clips, 143 poses: 4 loops, 4 starts matched to the physics' acceleration, 18 stops (walk, wade and trudge: one out of each of their 6 loop poses; the run skids), 16 turn clips, 24 change clips; a change out of the sprint lasts at most two beats (`SPRINT_CHANGE`); the steps on the ground are as long as with the 4-pose gaits (`REACH`), `turn_left`, `turn_right`, `turn_hop` |
| Master | `characters/rifthollow/gaits.py` (gaits, clips, `pose_at`, `travel`, `lead`, `beats`, `specs`, `runtime`, `check`); `pose_kit.py` holds the pure pose helpers (`stylize`, idle poses, the leg measures `FOOT_OUT`, `HIP_OUT`, `HIP_UP`, `ANKLE_UP`, `LEG`, checked against the rig by `actions.py`; `ankles`, `planned_feet`); `creature_motion.py` resets the rig before measuring each clip (an action that does not key every bone inherited the clip before); `creature_gait.py` gained `settle`, `veer` and the `course` parameter of `_plan` (the Moosling's planned poses are byte-identical, fingerprint checked). Replaced keyed clips, deleted with their pose code: `walk`, `run`, `wade`, `trudge`, `walk_start`, `walk_stop`, `run_start`, `run_to_walk`, `turn`; the names `walk`, `run`, `wade`, `trudge`, `walk_start`, `run_start` now hold the planned clips |
| Final picks (2026-10-04) | After playing the game three times (4 poses stepping, 6 poses stepping, 6 poses gliding) the user picked 6 poses a cycle for the walk, the run and the trudge (the wade keeps its 6) and the figure drawn on the body ("glide"), and approved the result. Consequence accepted by the user: on the screen a planted foot slides by the pose's way within a pose (up to 19 cm walking, 39 cm running). The feet's ground contact (prints, dust, splash, step sound through `ActorFeet`/`Footfalls`) still falls on the planned spots: `PlayerStride` keeps a ground spot that moves on by each pose's planned way (`_anchor`, `foot_spots()`); only the drawing changed (`PlayerStride.offset()` is removed). The 4-pose gaits, the developer switches (`PlayerStride.six_poses`, `PlayerStride.glide`, Animation Lab tab "Gangarten") and the temporary names `walk6`, `run6`, `trudge6` are deleted. For mobs the rule "the body steps on with each pose" is unchanged |
| Runtime | `game/assets/runtime/characters/rifthollow/v4/` (2026-10-04): 2360 frames, 856 directional clips (111 clips; `SpriteAnimationSystem.MAX_SEQUENCE_CLIPS` 1024); v1, v2 and v3 are removed from the repo (v3 was the intermediate version of 2026-10-04 that held the 4- and 6-pose gaits side by side behind the developer switches). Backups in `~/Desktop/Duskroot_Archive/`: `2026-10-04_rifthollow_v2_runtime.zip` sha256 `257c115b…`, `2026-10-04_rifthollow_master_before_six_poses.blend` sha256 `9418be2a…`, `2026-10-04_rifthollow_v3_runtime.zip` sha256 `35db561e…`, `2026-10-04_rifthollow_master_v3_four_and_six_poses.blend` sha256 `448223fc…`. `godot_export.py` exports the planned clips and `motion.json` (registry "motion": `feet_m`, `travel_m`, `travel_side_m`, `lead_m`, `beat_m`, the runtime gait table, `rest_feet_m`); it refuses data in which a planted foot drifts more than 0.5 mm. `character.json` gained `game_frame_metres` (3.4, the single source of the game scale), `rig_setup.legs` and `runtime` (`rest_clip` idle, foot radius 0.09, planted 0.002) |
| Game | `PlayerStride` (`game/scripts/gameplay/player_stride.gd`, new): advances a pose when the body has covered the pose's way along the figure's way; the figure is drawn on the body and moves on with it between two poses, while a ground spot moves on by each pose's planned way for the feet's ground contact (`_anchor`, `foot_spots()`). `Player`: `ActorFeet` (per-foot footfalls; airborne feet set down quietly, the landing keeps its own sound), the run shows from a stand when sprinting and stays through a reversal (`RUN_FROM_PACE`), the player's frames are built once and shared (`Player.shared_sprite_frames`, warmed up by the App while the title shows: about 1 s of loading no longer falls inside a world's 10 s start deadline). `PlayerClips` keeps only the overlays (gestures, idle variants, channel pose, knockback) and the gait state; turns, transitions and the stall tracking moved to `PlayerStride`. `FootstepDust` keeps landings, water entry, idle ripples and swim strokes (strides are the feet's). Swim plays its clip at 1x (deep water is still parked). Removed: `MAX_LOCOMOTION_FPS`, `FPS_CAPPED_LOCOMOTION`, `LOCOMOTION_STATES`, the cycle-metres playback and the registry `walkCycleMetres`, `runCycleMetres`, `wadeCycleMetres`, `trudgeCycleMetres`, `walkAnimationRate`. `GaitWalker.looping()` added. The Animation Lab's "Clips" tab lists the planned clips |
| Checked | Validation 2026-10-04: `gaits.check()` clean for all 69 clips; the final clips plan identically to the 6-pose clips the user played in v3 (poses, travel, lead, beats compared); every one of the 2360 frames of v4 is bit-identical to its frame in v3 (the renamed clips compared against their `…6` names), so the 42 approved keyed clips (1216 frames) are still bit-identical to v1/v2; render QA passed for every re-rendered clip; the export's planted-foot drift check and the review page's row check pass; headless Godot import without script errors; two Sonnet code reviews (no bug; stale comments and small nits fixed). The user played the game three times on 2026-10-04 and approved the last ("Ruckeln ist weg - 6 Posen. Passt jetzt alles."). Not checked: trudging on snow and the swim gait's rest (review fix) were still not seen deliberately. The in-game slide measurements of 2026-10-03 (a standing foot 4 mm walking straight, 29 mm per step on diagonals, 50 mm for a 45 degree turn, 38 mm for a change into the run) described the withdrawn stepping variant and no longer describe what the screen shows; they still describe the ground-contact spots. Earlier (2026-10-03): wading seen in the generated world; prop stage "creatures": day pixel-identical to the baseline before the package, night only the player's pulsing glow (channel difference 1) |
| Commands | `python3 tools/blender_pixel/gait_specs.py rifthollow`; `Blender --background --factory-startup --python tools/blender_pixel/characters/rifthollow/build_master.py -- --save`; `python3 tools/blender_pixel/build.py rifthollow static <clips>`; `python3 tools/blender_pixel/godot_export.py rifthollow --version v4 --activate`; `python3 tools/blender_pixel/gait_review.py rifthollow`; `Godot --path game --script res://tests/capture_gait_review.gd -- strides|scenario creature=rifthollow` |

### Rifthollow (runtime v5, 2026-10-10): the way through a rift

Two keyed clips for stepping through a rift gate (A4.8 caves; form "a genie drawn into its lamp", user 2026-10-09; poses approved in all eight directions 2026-10-10): `rift_pull` (6 poses of 100 ms: caught, the legs run into a tail, swaying over a thin tail, drawn down, going in, the last puff) and `rift_throw` (6 poses, 100/100/100/200/200/200 ms: a wisp, billowing out, filling out, snapped free in the air, the crouch, coming up). Both play in place over the sprite's ground point, which is the rift's middle while the tail stands in it.

| Point | State |
|---|---|
| Poses | `characters/rifthollow/actions_rift.py`, helper `_genie(thin, long, body, sway, arms, head, turn)`. **Even scales only**: the legs' IK does not solve under an uneven parent scale (the first draft scaled the COG thin and long: the legs missed the feet and sheared, which drew an arrowhead at the tail's tip and crossed legs). The COG shrinks evenly to a waist (`thin ** WAIST`), each `THIGH` thins and stretches along its own axes (the shin inherits it), both IK feet stand in the rift's middle at `thin * TIP` of their size, the hips stand `OVER_REACH` out of the stretched legs' reach so the legs are straight, `SPINE` scales the upper body back to `body`, `ROOT` rolls the figure about the rift (the sway) and the spine leans back by `COUNTER` of it |
| Runtime | `game/assets/runtime/characters/rifthollow/v5/` (2456 frames, 872 directional clips, 113 clips); the registry pointed to it until v6 (2026-10-16), which replaced it; v4 is removed from the repo (user 2026-10-10). Backups in `~/Desktop/Duskroot_Archive/`: `2026-10-10_rifthollow_master_before_rift_clips.blend` sha256 `6f013e58cf81a79ff12983de18808f1778ecded8e7ce73909f296172f4bcff3f`, `2026-10-10_rifthollow_v4_runtime.zip` sha256 `88b52695f2f835df834a5292ce9f76c6d70a5488dd00f14c38401cc1eecccc4b` (4723 files, read back), all sums in `2026-10-10_rifthollow_before_rift_clips.sha256` |
| Game | `RiftPassage` (`game/scripts/presentation/rift_passage.gd`) carries the held body with the pose shown: to the rift while `rift_pull` plays (`PULL_WAY`), from the rift to the landing in a small arc while `rift_throw` plays (`THROW_WAY`, `THROW_LIFT`; the contact shadow stays on the ground). `WorldSpaces` runs it as the states `PULLING` (before the raster closes) and `THROWING` (after it has opened); the figure is hidden in between. A missing clip fails closed: the raster alone is the way |
| Checked | the master was rebuilt and every one of the 113 clips rendered fresh (render QA passed for all); all 2360 frames of v4 are pixel-identical in v5 (decoded pixels), `motion.json` is identical but for its version; headless import without errors; `game/tests/test_cave_travel.gd` (the pull comes first and the raster waits, the figure is gone while the raster runs and thrown out after it, the body's place and its shadow pose by pose, the way without the clips) |
| Cost | a fresh worktree has no `build/`: the export needs every clip rendered (about 35 minutes for 113 clips beside other sessions) |
| Commands | `Blender --background --python-expr "import runpy; ns=runpy.run_path('tools/blender_pixel/characters/rifthollow/build_master.py', run_name='x'); ns['build'](save=True)"`; `python3 tools/blender_pixel/build.py rifthollow <clips>`; `python3 tools/blender_pixel/godot_export.py rifthollow --version v5 --activate`; a mock without touching the master: `build(save=False, save_copy=build/rift_mock/rifthollow_rift.blend)` and `build.py rifthollow rift_pull rift_throw --blend build/rift_mock/rifthollow_rift.blend --out build/rift_mock/out` |

### Rifthollow (runtime v6, 2026-10-16): cast clips and the hold walk (spells v1)

Package 2 of spells v1 (`Documentation/plan/spells.md` §4): the body clips every spell plays, the element effect sits at the hand (hand anchors below). User decisions 2026-10-16: a palm thrust for the bolt, both hands forward for the hold, a two-fist slam with a deep crouch, style "deutlich", the timing below, the hold walk with its own set and changes with the walk only, planned at about half the walk's pace; all four groups approved in review round 1 (`~/Downloads/Inspo/spells/cast_clips_r1/`).

| Clip | Poses (ms) | Phases | Shape |
|---|---|---|---|
| `cast_flick_right`, `cast_flick_left` | 4 × 100 | contact 1, cancel 3 | the hand pulled back to the hip, a palm thrust straight ahead at chest height (the bolt leaves the hand), the follow-through, the recovery; alternating hands like the strike. The front foot steps out in the air in the wind-up and back in the air in the recovery (`FLICK_STEP`, `FLICK_LIFT`), so no foot slides |
| `cast_charge_in` | 100, 100 | — | both hands gathered at the hips, then pushed out into the hold |
| `cast_charge_hold` (loop) | 200, 200 | — | both arms forward and wide (`HOLD_SWEEP`), pushed out and drawn in (the glow's pulse); Rissentladung's charging, Rissschild's guard and Glutatem's breath share it |
| `cast_charge_release` | 100, 100, 200 | contact 0, cancel 2 | the push with straight arms, the recoil, the recovery |
| `cast_slam` | 100, 200, 100, 200, 200 | contact 3, cancel 4 | the arms sweep up, the fists held beside the head up on the toes (the arms cannot reach over the head), the swing down, a deep crouch with the fists on the ground in front of the feet, the recovery |
| `cast_hold_walk` and its set | 100 each | — | a planned gait (`gaits.py` `"cast_hold_walk"`, `HOLD_SPEED` 1.0 m/s, 6 poses, the arms of `HOLD_STANCE`, the first pose of `cast_charge_hold`): loop, start, a stop out of every pose, turns by an octant out of poses 0, 1, 3 and 4, `walk_to_cast_hold_walk_l/r` and `cast_hold_walk_to_walk_l/r`, the held step turns `cast_hold_turn_left/right`; 22 clips |

| Point | State |
|---|---|
| Feet | the charge clips and the slam keep both feet on their rest spots (up on the toes in the slam's hold), so the hold walk starts out of the hold pose and its stops and held turns end in it; the flick steps in the air |
| Hold walk | planned at 1.0 m/s instead of the 0.95 m/s asked for (user 2026-10-16, two steps): at 0.95 m/s both feet stand at a strike (double support), which `creature_gait` does not join at a start, turn or change (9–14 cm jumps); at 0.98 m/s every clip planned cleanly, but a foot that had just lifted stood 1.9 mm high at a key pose, counted as planted (`foot_planted_m` 2 mm) and drifted 2.2 mm, which `godot_export.py` refuses; at 1.0 m/s the lowest swinging foot at a key pose stands 5.2 mm high (the approved gaits: 10 mm and more), 9 ms afloat a step. A spell's own slow factor keeps the feet in step (`PlayerStride` advances a pose by the way covered); at 0.95 m/s a pose lasts 105 ms. `CHANGES_WITH` limits its change clips to the walk; out of the run, wading or trudging `PlayerStride` switches gaits on a strike without a clip (its existing fallback). `motion.json` `runtime.held_turns` names the held step turns; the walk's exits gain `"to": {"cast_hold_walk": …}`. A turn of one beat before a strike lasts to the strike after it (`_clips`, a clip of one beat has no key pose; the older gaits have none, their 69 clips plan byte-identically) |
| Not built | no held hop for turns of 90 degrees or more (the game chains held step turns); no change clips between the hold walk and the run, wading or trudging (user 2026-10-16) |
| Clip cap | `SpriteAnimationSystem.MAX_SEQUENCE_CLIPS` 1024 → 2048 (user 2026-10-16): the Rifthollow ships 1096 directional clips |
| Runtime | `game/assets/runtime/characters/rifthollow/v6/` (2976 frames, 1096 directional clips, 141 clips, `motion.json`, `hands.json`); the registry points to it; v5 is removed from the repo (user 2026-10-16). Backups in `~/Desktop/Duskroot_Archive/`: `2026-10-16_rifthollow_master_before_cast_clips.blend` sha256 `2dbdad136a56858a193535680997bfcb16b33c1d645bdbf43eb6b0c28040fc8b`, `2026-10-16_rifthollow_v5_runtime.zip` sha256 `9133d767d7ea3c82e4778baba2f428f655dc8446388d7f08bad4e57c723a1d79` (4914 files, read back), both sums in `2026-10-16_rifthollow_before_cast_clips.sha256` |
| Checked | the master rebuilt and every clip rendered fresh (render QA passed for all 142 renders); all 2456 frames of v5 are pixel-identical in v6 (decoded pixels; one pixel of `turn_left` south-east frame 0 flipped in one render run and was identical again when rendered anew); `motion.json` changes only in `version` and the gait table's additions; the registry changes only the `characters:rifthollow` entry; the six keyed cast clips (160 frames) are pixel-identical to review round 1; the hand anchors pass `hand_anchor_data.check` (520 poses) |
| Commands | `python3 tools/blender_pixel/gait_specs.py rifthollow`; the master and `build.py` as for v5; `python3 tools/blender_pixel/godot_export.py rifthollow --version v6 --activate`; a mock for review: `build(save=False, save_copy='build/cast_mock/rifthollow_cast.blend')`, `build.py rifthollow <clips> --blend build/cast_mock/rifthollow_cast.blend --out build/cast_mock/out`, `hand_anchor_data.py rifthollow --blend build/cast_mock/rifthollow_cast.blend --exports build/cast_mock/out/exports` |

### Rifthollow (runtime v7, 2026-10-24/25; v8 2026-10-29): pull-up and glide

Movement package II's rest (user answers 2026-10-24; mechanics `PlayerLedge`, `PlayerGlide`, world.md §3.2 row "Movement package"). Review 1 showed that hands raised over the big head vanish in its silhouette (the ladder's lesson): the hands grip out beside it. Review 2 approved all four groups (`~/Downloads/Inspo/movement/pullup_glide_r2/`); the climbing figure went where the body began each pose (user pick 2026-10-25 on the game capture, `~/Downloads/Inspo/movement/pullup_glide_game/`) until the play test of 2026-10-27 found it jerky; since 2026-10-29 it goes with the body, eased in each phase (variant C), and the pull-ups run at the 100 ms beat (variant A: the approved poses with in-betweens mixed from them by `pose_kit.between`, `LOW_STEPS` / `HIGH_STEPS`; analysis and variants `~/Downloads/Inspo/movement/pullup_variants_r1/`, approved by the user on the game capture `~/Downloads/Inspo/movement/pullup_ac_game_r1/`), runtime v8.

| Clip | Poses (ms) | Phases | Shape |
|---|---|---|---|
| `pullup_low` (NE, SE, SW, NW) | 10 x 100 (v7: 200, 300, 200, 100) | grab 0-1, pull 2-5, mantle 6-9 | hands on the edge at chest height, the push up, a knee on the edge, standing (tier 1); approved poses 0, 5, 7, 9 |
| `pullup_high` (NE, SE, SW, NW) | 13 x 100 (v7: 100, 200, 100, 200, 200, 200, 100) | grab 0, hang 1-3, pull 4-8, mantle 9-12 | the grab out of the jump, the hang with a small swing (upper arms out, forearms up beside the head), the pull with the feet up the wall, the chin over the edge, a knee, standing (tiers 2, 3); approved poses 0, 1, 3, 5, 8, 10, 12 |
| `glide_threads_in`, `glide_threads` (8 directions) | 100, 100; loop 4 x 200 | — | the arms out beside the head with the forearms up hold an umbrella of rift threads (the effect comes after spells v1) |
| `glide_wings_in`, `glide_wings` (8 directions) | 100, 100; loop 4 x 200 | — | the body leans in, the arms spread wide under wings of rift energy, lifting and falling like a slow beat |

| Point | State |
|---|---|
| Poses | `characters/rifthollow/actions_climb.py` (`KEYS`), specs in `character.json`, clip list `CLIPS_2026_10_24_CLIMB` in `godot_export.py`; style neutral |
| Hang depth | measured on the master (`HAND.L/R` tails): 0.45 m (low grab) and 0.92 m (hang) over the ground, 0.0177 / 0.0133 game m per master m, so `PlayerLedge.HANG_DROPS` 0.6 / 1.22 m |
| Runtime | `game/assets/runtime/characters/rifthollow/v8/` (3164 frames, 1136 directional clips, 147 clips; 2026-10-29, the pull-ups at the 100 ms beat); the registry points to it; v7 is removed from the repo (user 2026-10-29), as v6 was (user 2026-10-24). Backups for v8 in `~/Desktop/Duskroot_Archive/`: `2026-10-29_rifthollow_master_before_fine_pullups.blend` (sha256 in its `.sha256`), `2026-10-29_rifthollow_v7_runtime.zip` (6235 files, read back byte for byte, sha256 in its `.sha256`). For v7: Backups in `~/Desktop/Duskroot_Archive/`: `2026-10-24_rifthollow_master_before_climb_clips.blend` sha256 `d1abebb33fbeda1b6a2eb88349a398a99cbc07a68988e644fe7f2b99761ee2d0`, `2026-10-24_rifthollow_v6_runtime.zip` sha256 `6f0b41fc18a59d7a9d3deae8c7abd9acf1ac5abc3905d5db54c0be286bb726d0` (5955 files, read back), both sums in `2026-10-24_rifthollow_before_climb_clips.sha256` |
| Checked | v7: the master rebuilt and every clip rendered fresh (render QA passed for all 147); all 2976 frames of v6 are pixel-identical in v7 (decoded pixels), `motion.json` changes only in `version`, `hands.json` unchanged; the registry changes only the `characters:rifthollow` entry; five readers of v6's frames (a test, three spell tools, a UI concept tool) point to v7. v8: the master rebuilt (only the pull-up actions changed), the two pull-ups rendered fresh (render QA passed); their frames are pixel-identical to the reviewed mock render, the approved poses among them to v7's; the build's other 3072 exported frames and v8's are pixel-identical to v7 (decoded pixels), `motion.json` and `hands.json` change only in `version`, the registry only the `characters:rifthollow` entry; seven readers of v7's frames (two tests, a capture, three spell tools, a UI concept tool) point to v8 |
| Not done | the player's runtime is not packed into 6s sheets yet (its loader reads single frames) |
| Flight (2026-10-29) | Movement package III added `fly_beat` (4 x 100), `fly_hold` (loop 4 x 200), `fly_dive` (100, 200; phases fold 0, dive 1) and `fly_land` (200, 100, 200; phases flare 0, touch 1-2, `flare_height_m` 1.0) in eight directions to **v8 without a new version** (user 2026-10-29): poses `characters/rifthollow/actions_fly.py`, clip list `CLIPS_2026_10_29_FLY`, `hand_anchors` clips `fly_*`; style neutral picked on a mock test sheet (deutlich and stark hid the raised arms behind the head). The master rebuilt and every clip rendered fresh (QA ok for all 152 renders): all 3164 v8 frames pixel-identical; `motion.json` unchanged, `hands.json` gained the four clips (old entries equal); backups `~/Desktop/Duskroot_Archive/2026-10-29_rifthollow_before_flight_clips/` (SHA256SUMS). `gait_specs.py` re-sorts `character.json`'s animations: the order was put back by hand |
| Commands | as for v6; mock review: `build(save=False, save_copy='build/pullup_mock/rifthollow_pullup.blend')`, `build.py rifthollow pullup_low pullup_high glide_threads_in glide_threads glide_wings_in glide_wings --blend build/pullup_mock/rifthollow_pullup.blend --out build/pullup_mock/out`; `godot_export.py rifthollow --version v7 --activate`; v8: `build_master.py -- --save`, `build.py rifthollow pullup_low pullup_high`, `godot_export.py rifthollow --version v8 --activate` (mock review: a scratch copy of `tools/blender_pixel` with the in-betweens, `build_master.build(save=False, save_copy=...)`, `build.py ... --blend <copy>`; the game capture with `capture_pullup_glide.gd -- --climb-only --fine-frames=<dir> --window-screen=<n>`) |

## Hand anchors (pipeline feature, spells v1, 2026-10-16)

Where each hand is in every exported frame, so the game can set the hand glow and a projectile's launch point without guessing from the sprite. `character.json` `"hand_anchors"`: `points` (`{hand: bone}`, the point is the bone's tail: for the Rifthollow `HAND.L`/`HAND.R`, the middle of the round hand), `clips` (fnmatch patterns over the animations: `cast_*`, `walk_to_cast_hold_walk_*`, `glide_*`), `hidden_margin_m` (0.11: the hand's own surface lies within this of its middle).

| Part | How |
|---|---|
| Measure | `hand_anchors.py` runs inside Blender on the master (no render): per clip, direction (`set_direction`) and sample frame (each clip shown from the rest pose, `creature_rig.show_action`) it projects each point through the sprite camera (`world_to_camera_view`). Before measuring it projects the world origin and refuses unless it lands on the profile's `frame_anchor` (0.05 px), so the camera is the one the frames came from |
| Fields | per hand `[x, y, depth, front]`: `x`, `y` output pixels from the frame's top-left corner (the PNG's own coordinates, a pixel's centre at +0.5; 0.1 px); `depth` output pixels in front of the pivot's plane toward the camera (negative: behind it); `front` 1 where the camera sees the point (an orthographic ray from the camera reaches it within `hidden_margin_m`), 0 where the body covers it |
| File | `<version>/hands.json` (schema 1): `frame_size`, `pivot`, `pixel_size` (game metres per pixel), `hands`, `clips` → `{clip: {direction name: [{"left": [x, y, depth, front], "right": [...]} per runtime frame]}}`; the registry entry names it (`"hand_anchors": "res://…/hands.json"`, beside `clip_phases`), the provenance carries `hands_sha256`. In the game a billboard sprite places a point at `((x - pivot.x), (pivot.y - y)) * pixel_size` in its plane and `depth * pixel_size` toward the camera (`PlayerCast.on_billboard`). Runtime v7's `hands.json` gained the four glide clips' anchors on 2026-10-27 (glide effects, user: measured on the master and v7 extended): `hand_anchor_data.py rifthollow --write <anchors.json>` measured them (the document written from it with `hand_anchor_data.document` and `dumps`) (616 poses of 32 clips, no fault against the exported frames), every earlier entry stayed byte-equal, the frames are unchanged; the old file is backed up as `~/Desktop/Duskroot_Archive/2026-10-27_rifthollow_v7_hands_before_glide_anchors.json` (sha256 beside it) and the provenance's `hands_sha256` follows |
| Check | `hand_anchor_data.check` (run by `godot_export.py`, which refuses on a fault, and by `python3 tools/blender_pixel/hand_anchor_data.py <id> [--blend <mock>] [--exports <dir>]`): the anchored clips, directions and pose counts match the exported frames, every anchor lies inside its frame, and a hand the camera sees lies on the figure (an opaque pixel within `REACH_PX` 1.5) |
| Review | the review sheets of round 1 drew the anchors over the frames (cyan left, magenta right, a ring where hidden); 520 poses of 28 clips, no fault |

## Light from inside (user 2026-10-31, pilot: the Firnhauer)

A body part that shines from within keeps its structure instead of turning into the flat energy band (`cplus`
`inner_glow`: `blue_over_red`, `ramp`, `luma`, `heart`). `creature_material.inner_glow_ids` numbers each loose shell
whose base colour is ice (mesh attribute `glow_id`, set in `firn_master.py`); a mesh with the attribute renders a
`_glowid` pass per frame (`blender_render_rig.render_glow_ids`, manifest `glow_ids`); `creature_cplus` lights a
numbered pixel from its painted facet and its depth inside the crystal, whatever the sun does, its inner lines the
darkest step; `creature_layers` keeps the numbers per frame under `pixel/glow_id/<clip>/<dir>/` (red low byte, green
high byte), the map the game steps each crystal by. `runtime.glow` holds the flicker and the one real light
(`characters/firnhauer/glow_preview.py` previews them before the integration).

## Coded pages (user 2026-10-31, pilot: the Firnhauer)

A figure of its size would take 6.58 GiB of RGBA8 if every pose were loaded (10,048 frames, mean crop 419 x 419), and
its frames hold few colours. `tools/blender_pixel/coded_sheets.py` (run with `uv run`: numpy, Pillow) packs a layered
export's strips into greyscale pages of one byte a texel with a palette per page, in load units named by character.json
`load_groups` (the base, `group:<name>`; further ground sets `set:<ground>`, the depth images `depth`). On a "lit" page
a code from 128 up is a pixel lit from inside: its tone of cplus `inner_glow` `ramp` and its crystal's flicker group (one
of 16), so no second map doubles the memory; an effect's pages use every code for colours. The strips
(`creature_export.py <id> --version v1 --layers --strips-to <folder>`) stay in the dated archive outside `game/`
(`~/Desktop/Duskroot_Archive/2026-10-31_firnhauer_strips`), the game holds only the pages: `pages_only`, no fallback to
single frames, a kind whose pages are not released stays away. After packing every cell is rebuilt from its page against
its strip (`--check` repeats it). Measured: adult base 1.48 GiB, `group:fight` 0.52, `group:riding` 0.03, `set:stone`
0.01, `depth` 1.97 (only for riding), 632 MB on disk; calf 0.20 GiB, 56 MB. The pages are in Git LFS.

After Godot's import, `coded_sheets.py <id> --version v1 --pin-import` switches the editor's 3D detection off in every
page's `.import` file and `--release "<gate>"` checks the pages against the archived strips and writes the release row
(every unit's table and the library pinned, `game/data/creatures/sheet_release.json`). `--refresh-runtime` copies the
character's `runtime` block and ground anchor into an export that is not released yet; a released one is refused (a new
version instead).

## Coded pages in the game (user 2026-11-01: the technique and a test stage; pilot: the Firnhauer)

| Part | How |
|---|---|
| Texel reader | `dr_frame_texel.gdshaderinc` stays the one way a creature shader reads a frame: on a coded page (`frame_coded`) the texel's byte indexes the page's palette (`frame_palette`, 256 x 1, built by `CreatureSheets.palettes`); `frame_lit` marks a page whose codes from 128 up are pixels lit from inside, `dr_frame_lit_gain` gives such a pixel its flicker group's gain (`frame_group_gain[16]`). Chosen over unpacking the pages to RGBA at load (four times the memory) |
| Measured | in a window (`tests/capture_firnhauer_pages.gd`, 2026-11-01): 36 cells of the base, `group:fight` and `set:stone` drawn from the coded page and from the same pixels decoded on the CPU, 0 pixels differ; the pages import as one byte a texel (L8) |
| Load units | `LookContract.coded`: a clip lies in one unit (library.json `load_units`), each unit has its table (`sheets_<unit>.json`) and builds as a library of its own (`CreatureLibraries.part`); a coded export on single frames is refused (fails closed) |
| Figure | `FirnhauerFigure` (a `LayeredFigure`): its looks hold a unit's frames like an Ancient's ground set (`hold_unit`, `CreatureLook.wear`) and swap them with the pose; a clip of a unit not held shows the rest pose. Each of the 16 flicker groups steps on its own every `runtime.glow.flicker_ms` to the calm or the threat gains (`threat_clips`). Its one real light stands at the crest and reaches `calm_range_m` / `threat_range_m` along the ground; its own sprites lie on a render layer the light leaves out |
| Body | `FirnhauerActor` (a `Creature`): `ActorContact`, `GaitWalker`, `ActorFeet` with a cover slot per foot, `Footfalls`; `want_unit` asks for a load unit under the actor's name and `let_go_of_unit` lets `CreatureLibraries` release it. No mind yet: it walks where it is led and plays the clip it is told |
| Stage | `--stage=firnhauer --play` (`FirnhauerStage`, `FirnhauerTour`): mother, juvenile and calf on flat snow walk every gait and play every clip, a load unit asked for before its first clip or gait and let go after its last. F9 next step, F10 an octant on, F11 the effects on stone. Review pictures: `tests/capture_firnhauer_stage.gd -- --out=<folder> [--biome=stone] [stand clips walk]` |
| Runtime keys | character.json `runtime`: `body_radius_m`, `body_height_m`, `push_radius_m`, `depth_half_width_m`, `cover_sink_m`, `foot_radius_m`, `foot_step_gap_m`, `footfall_weight`, `footfall_surface_db`, `glow.halo_strength`; `fx_no_shadow` gives the FX layer `dr_creature_fx_glow.gdshader` (its pixels below the foot row lie under the ground plane and took the terrain's shadow); `light_lift_m` moves the body's lit pass that far along the view ray (the same fault on the legs of a long body). Both are switched on per export (the next row) |
| Light keys per export | The Firnhauer v1 (`light_lift_m` 1.3), its juvenile v1 (0.9) and its calf v1 (0.55) carry both keys (user 2026-11-01). Sylvaroth v3, Gaiathyr v2, `elemental_earth` v2 and `elemental_flame` v2 carry `fx_no_shadow` alone (user 2026-11-10, from the review pictures of `tests/capture_layered_light.gd`: every held pose shot four times in one process with the clocks stopped, with and without each key, on level ground in a glade of its own, by day and by night). A figure of fire takes the key through the fire pair's twins `dr_creature_fire_fx_glow.gdshader` and `dr_creature_fire_fx_fringe.gdshader` (the pair's bodies are the includes `dr_creature_fire_glow.gdshaderinc` and `dr_creature_fire_fringe.gdshaderinc`; `CreatureLookProfile.materials` chooses them). An FX layer with the key takes no shadow at all, its own body's included. No lift for those four: the lift moves the whole quad, so every body pixel reads its light and its shadows that far toward the camera and higher, falls into the shadow of its own shadow twin and above its own core light (its normal is the ground's). Measured at the furthest lift the sprite depth rule holds (the body radius over the view's cosine): Sylvaroth at 1.20 m 71 to 191 pixels brighter below the foot row against 4,000 to 6,800 darker above it, Gaiathyr at 2.40 m 325 to 632 against 6,400 to 12,100, the hovering earth elemental at 0.65 m 11,400 to 13,800 darker; only the Elementals' heaps (rest, fall apart, death) show dark body pixels, and they stay as approved. A lift per pixel through `LIGHT_VERTEX` cannot move the sun's shadow in GL Compatibility: the scene shader computes `shadow_coord` in its vertex stage. The four exports kept their version: the key is in the `runtime` of `character.json` and of the released `library.json`, the release rows pin the changed `library.json` (pages and tables unchanged), and the libraries before it lie in `~/Desktop/Duskroot_Archive/2026-11-10_library_json_before_fx_no_shadow` |
| Decided | user 2026-11-01 on the stage: sink in snow 0.15 m (adult) and 0.10 m (calf), the light 3 m at strength 1.4 calm and 5 m at 1.6 in threat, the crystals' halo stays (0.35 and 0.2) |
| Open | herd, drops and spawn come with phase A7; the adult fits no door or tunnel |

## A creature on another's master (user 2026-11-01, approved 2026-11-10: the Firnhauer juvenile)

The juvenile (1.8 m) is the adult's master, unchanged, rendered smaller as a creature of its own:
`characters/firnhauer_juvenile/from_adult.py` writes its `character.json` (the adult's with what differs: no riding,
the `runtime` block's paces and metres at its size, a small light of 2 m and 3.5 m) and its profile
(`duskroot_pixel_firnhauer_juvenile_640`: the adult's lens widened by 2.6 / 1.8 on a 640 px frame, the ground centre
on a whole pixel); `test_from_adult.py` holds both files to the adult's as it is now and, where both stances are
rendered, the picture to that size round its anchor. Its `actions.py` hands on the adult's `travel`, which the export
turns into game metres at its own size, so a planted foot stays planted. Every pose, effect, anchor and crystal number
of the adult holds; nothing is keyed or measured again.

`blender_render_rig.render_character` aims the camera by the character's profile at every render (before, only the FX
pass did, and a body rendered through the lens its master was built with: the juvenile's first batch came out at 0.714
instead of 0.692 with its anchor between two rows; for a creature on its own master nothing changes).

Commands: `from_adult.py`, then `gait_preview.py firnhauer_juvenile render <clips>` (all 104 game clips; its batch
driver ran detached, two clips a call), `creature_export.py firnhauer_juvenile --version v1 --layers --strips-to
<archive>`, `coded_sheets.py` pack, `--check`, Godot's import, `--pin-import`, `--release`. Measured: base 0.74 GiB,
`group:fight` 0.26, `set:stone` 0.01 if loaded, 292 pages, 241 MB on disk (Git LFS); strips in
`~/Desktop/Duskroot_Archive/2026-11-09_firnhauer_juvenile_strips`. In a window its coded pages read as the adult's do
(36 cells, 0 pixels differ, 2026-11-10).

## Mount readiness (decided 2026-10-27, pilot: the Firnhauer)

Binding for every rideable kind (user 2026-10-27, `Documentation/plan/after-alpha.md` §1): a mount's clips are rendered once and the riding system (post-alpha) joins rider and saddle to them without a new render of the mount.

| Part | Decision |
|---|---|
| Seat anchor | per clip, direction and pose the seat's position, depth, pitch and roll, measured on the master without a render (the hand anchors' way: projected through the sprite camera, the origin check first) |
| Depth image | every exported frame of the mount carries a depth image of its own pixels, written by the post from the data pass (no extra render); the game draws the mount's pixels that lie in front of the rider over the rider |
| Rider and saddle | sprites of their own laid at the anchor, rendered once per mount kind at the **mount's density**, per direction and tilt step; a tilt picks a pose, a sprite is never rotated; the rider faces independent of the mount (acting in the saddle) |
| Rider motion | **pose classes from the seat's data** (user 2026-10-27, on the proof): per mount frame one of 5 lean x 5 sway x 3 bob riding poses, leaned with the seat's pitch, swayed with its roll (both turned into the rider's facing), stretched or sunk in as the seat falls or rises; a step per 2.5 deg pitch, 0.75 deg roll, 0.3 cm rise. Chosen over rider clips per gait |
| Mount-up | per kind; the Firnhauer lifts the rider with its trunk (a second anchor at the trunk scoop) |

Built on `feature/firnhauer-pilot` (2026-10-27), the proof approved by the user:

| Part | How |
|---|---|
| Switch | character.json `mount`: `mesh` (the skinned body), `seat` (`at_m` the rest point in master metres facing south, `radius_m` the skin patch that carries it, `note`), `rest_clip`, `depth_step_px`, `clips` (fnmatch) and `except` (review clips never exported) |
| Seat anchor | `seat_anchors.py` inside Blender on the master, no render: the body's vertices within `radius_m` of the seat are fitted rigidly (Kabsch) from the rest pose to each posed frame; the fit carries the point and turns its axes. Per clip, direction and pose `[x, y, depth]` (the hand anchors' units: output px from the top-left, px toward the camera from the pivot's plane) and per pose `[pitch, roll]` in degrees (front up, right side up; relative to the rest pose, the same in every direction) and the worst fit. Firnhauer: every exported clip (103) in a few seconds; the seat sits on the neck at y -1.70 (moved 15 cm back from the proof's spot, user 2026-10-29: further forward the patch also hangs on the head and bent up to 12.6 cm in the clips with big head motions), worst fit 6.2 cm (ice spikes). Further anchors at a bone's end: `mount` `points` (the Firnhauer's trunk scoop, `SCOOP` tail, in `mount_up` and `dismount`), `[x, y, depth]` per clip, direction and pose |
| Check and file | `seat_anchor_data.py <id>` measures and checks against the posted frames: every mounted clip measured, the skin bending at most `FIT_RMS_M` 7 cm round its fit, each seat inside its frame and within `REACH_PX` 6 of an opaque pixel, a depth image beside every frame; every point on the figure; `document()` is the export's `<version>/seat.json` (schema 1: per clip `tilt` and per direction name `[x, y, depth]`, `rest_tilt`, `depth_step_px`, `points`); the export wires it in with the Firnhauer's export package |
| Depth image | `mount_depth.py`, written by `creature_layers.post_character` for a character with `mount` into `pixel/depth/<clip>/<dir>/` beside each frame: 8-bit, `ZERO` 128 + depth px / `depth_step_px` (Firnhauer 4: +-508 px), `EMPTY` 0 where the frame is transparent; outline pixels take the nearest depth within `FILL_REACH_PX` 4; a depth out of range fails the post. The re-rendered proof clips (584 frames) stayed pixel-identical to the approved ones |
| Rider density | profile `duskroot_pixel_rider_0079`: the Rifthollow's camera and framing at 0.0079 game m per pixel (432 px, anchor 216/324) |
| Mount clips | a clip that mounts or dismounts names per pose what the rider does (spec `game` `rider`: `ground`, `step`, `lift`, `climb`, `settle`, `seat`; the riding system picks the rider's pose and anchor by it: the scoop anchor up to the climb, the seat from settling on); the Firnhauer's trunk lifts the rider from in front of the head over the tusks to the seat (`mount_up`, `dismount`, events `step_on_ms`, `step_off_ms`) |
| Proof | `characters/firnhauer/rider_proof.py render|page` (stand-in rider `rider_standin.py`: the chair sit as a straddle gripping the crest, 75 pose classes, and a pose per lift phase on the idle (standing, a foot on the step, crouched gripping the trunk, a leg swinging over the neck), never saved into the Rifthollow's master; the mount clips place it per pose by `rider`, facing the mount until it climbs): composites each pose per pixel by the two depth images, the rider facing with the mount or turned, a mask of the mount's pixels in front of the rider; `build/rider_proof/firnhauer/index.html` (Safari). Tests: `test_mount_readiness.py`, `characters/firnhauer/test_rider_proof.py` |

## Spell effects (spells v1, package 3, 2026-10-17)

The element effects of the spells (`Documentation/plan/spells.md` §1, §5): an own core per element after the
concept's candidate 2 (`~/Downloads/Inspo/spells/2026-10-16_codex_spells_A_r1_c2.png`), impacts after sheet B
(`..._B_r1_c1.png`) in phases like the earth elemental's column, and Erdstoß's earth spikes. Kit
`tools/blender_pixel/spells/`; review pictures and pages `~/Downloads/Inspo/spells/cores_r1/`, `cores_r2/`,
`r3/`, `r4_final/`. All approved by the user on 2026-10-17 in four rounds (art gate: "Ja, exportieren").

**Sprite sheets for every animation (binding, user 2026-10-17):** "Das wird dann eine verbindliche Regel für
alle Animationen, da ich meinen Grafikspeicher nicht fluten will." Every animation export ships packed sheets
after the Slime 6s schema (`creature_sheets.py`: `sheets.json`, `sheets/page_N.png`, cells cropped to the figure
with the margin, identical cells once, pages of at most 2048 px, lossless, no mipmaps, `--pin-import` after the
first import); the single frames stay beside them as their source until the game reads sheets everywhere
(`CreatureSheets`, switched on per kind on the user's word). The spell libraries are the first exports packed
so beyond the Slime.

User decisions (2026-10-17, AskUserQuestion): pixel density **chunky** (every texel 2 × 2 creature pixels:
0.0158 m, about the player's 0.0177 m; at the default zoom a creature texel is about 0.6 screen pixels,
computed from the camera's 21 m over a 1600 px window); core **40 px** (about 0.32 m); trails are **puffs plus
the game's particles**, "mehr Variation … Highend-Indie-Niveau, sofern performant" (three puff forms per
element); every element gets a **launch burst** (stronger, in its own shape), an **impact with its own spark
crown** (never the elementals' pulse ring), a **ground mark** and a **flight aura** drawn **half transparent**;
the flame's mark **burns** (real fire like the flame elemental's trail); Erdstoß's spikes in the **earth
colours**.

| Part | How |
|---|---|
| Modelling | each pose is built fresh as triangles by a function of the clip's share (`geom.py` primitives: blobs, swept tubes, crystals, stars, leaves, faceted rocks and spikes, cubes); no rig and no interpolation, so a stepped clip is its poses; loops close on whole symmetry sectors and whole wave periods. Parts that must face the viewer (crescents, glints, the star, the aura's arcs) are built per direction from the view vector (`render.to_camera`) |
| Data render | `render.py` (Blender, the creature render rig: 25 degree orthographic camera, key and rim light, eight directions) writes no picture but data: R = the heat of a glowing part (times its facing, so a round body is hot in its middle) or the toon light of a solid one, G = the post class, B = the view depth, alpha = coverage (Raw view transform, one sample, no filter). Impacts and spikes hold out what lies below the ground (a holdout plane at z = 0) |
| Post | `post.py`: 2 × 2 samples to a texel (the nearest opaque one wins), the texel banded into its class's tones of the element's **approved icon ramp** (`tools/ability_icons/ramps.json`: outline, five symbol tones, glint; smoke and ash in its neutral ramp), a dark rim on a silhouette's edge (not on parts too thin to have an inside), a line where a nearer part overlaps, lone texels cleaned, mist and smoke thinned to a checkerboard (see-through without blending), each texel shown 2 × 2. A part reaching the frame's edge fails the build |
| Classes | `look.py`: GLOW (heat bands, dark rim), LIT (toon light: ice, rock, vine), SPARK (glint), DARK (a body that does not glow), LEAF, DUST, HALO (the aura, no rim), MIST and SMOKE (dithered), ASH; per element its cuts (`LOOKS`) |
| Bolt libraries | `bolt_<element>/v1/` (eight): frame 96 × 128 round the anchor (48, 64) that `MobProjectile.ANCHOR` fixes (the core in the middle; the game reads the frame's height from library.json); clips `fly` (the core, 6 poses, loop), `aura` (6, loop: arcs of the element's light circling the core with its motes), `trail_a`, `trail_b`, `trail_c` (the puffs, played once), `launch` (5: the element's flash, then its pieces in a cone ahead) |
| Impact libraries | `impact_<element>/v1/` (eight): frame 192 × 192, the ground centre at (96, 152); `hit` (8: flash at the bolt's height 0.7 m, rise, peak, stand, crumble; phases in library.json) and `mark` (5: held 1.2 s, then four steps of 0.3 s; the flame's 17: it burns 1 s and dies down before its ash fades) |
| Erdstoß | `erdstoss_spikes/v1/`: the impact's frame; `spike_a`, `spike_b` (clusters of faceted spikes; phases crack, rise, stand, crumble) |
| library.json | schema 2 as the creature exports (FragmentMob loads it) plus `kind`, `element`, `pixel_size` 0.0079, `texel` 2, `phases`, `runtime` (bolt: `trail_clips`, `trail_step_m` 0.35, `aura_clip`, `aura_alpha` 0.5, `launch_clip`; impact: `hit_height_m`, `mark_clip`; flame: `fire_heats`, its six heat tones from the rim inward, so the game can draw it with the flame elemental's fire shaders: unlit, flickering, see-through rims). A clip's trailing poses that are empty in every direction are not exported |
| Trail rhythm | proposed to the game: a puff every 0.35 m of the way, the three forms in turn; one every 0.04 s (ElementBolt's particle rhythm) left beads on a string at 14 m/s |
| Review tools | `preview.py` (a self-contained page: every clip in a chosen direction on grass, cave, snow or sand, all eight directions of one, pause and steps), `flight.py` (the whole spell as the game plays it: the cast, the burst at the hand from `hands.json`, the core at 14 m/s with aura and puffs, the impact and the mark at its range), `stage.py` (sizes beside the player), `review.py` (sheets and GIFs); the user opens the pages with `open` |

```text
python3 tools/blender_pixel/spells/build.py [library ...] [--clips fly,hit] [--jobs 3]
python3 tools/blender_pixel/spells/export.py [library ...] --version v1     # frames, library.json, provenance, sheets
.tools/Godot.app/Contents/MacOS/Godot --path game --headless --editor --import --quit
python3 tools/blender_pixel/spells/export.py [library ...] --version v1 --pin-import
```

Lessons: a frame whose height is not the profile's needs its own camera aim (`render.aim`: the orthographic
scale and the shifts follow the frame's larger side); a review page that draws every build into one canvas size
squashes the others (the round 2 page did, `preview.py` now sizes each cell by its frames); a solid lump of mist
or smoke reads as a stone, a checkerboard of it reads as haze; Blender batches spoil the performance contact's
readings: read the board's locks before a heavy batch.

## Spell effects, feel pass 2 (spells v1, 2026-10-18)

The user's playtest of 2026-10-18 rejected the shader-card fire breath, Erdstoß, Bruchwelle and the bolts' trail
puffs ("look like snakes, not real pixel-art VFX of indie classics") and gave references
(`~/Downloads/4b4e5e95992d5d5514909f386e303c6e.jpg`, Rappenem's "how to draw a pixel art flame": base shape,
sub-shapes, three glow layers, darker shade, colour variation, sparks; `930cf1b7…`, `c8fbce3a…`: Rappenem's spell
sheets, the fire-breath plume, comets, explosions with smoke and debris; `719d112f…`: projectile trails;
`8154cdd1…`: painted fire, splash, rock). Decided: fire and earth become Blender flipbooks the game composes
(this kit), lightning and shield stay geometry (the game). Review pages `~/Downloads/Inspo/spells/feel2_r1/`,
`feel2_r2/` (`zusammengesetzt.html` plays everything as the game would, `einzelclips.html` every clip in eight
directions). The user's picks (AskUserQuestion, 2026-10-18): the bolt trail **A** (a short comet tail in the fly
clip and loose sparks, over a long tail breaking up alone), Erdstoß's stone **with veins of earth light**,
Glutatem "passt so", the rift smoke and the rim dust "passt"; art gate of round 2: "Ja, exportieren".

| Part | How |
|---|---|
| Billows | `billow.py`: a cauliflower of lobes, each hottest (or lit) in its own middle, so the post bands every lobe into its own layers; flame tongues, embers, sprays. New post classes (`look.py`): FIRE (heat bands, a line where a nearer lobe overlaps), FUME / FUME_THIN (warm smoke lit from above in the element's dark ground tones; the thin one a checkerboard without edge), CLOUD / CLOUD_THIN (dust in the element's middle tones), ROCK (stone whose shadow reaches the element's dark ground tone) |
| Shade | a per-vertex `shade` in `geom.Mesh` darkens a lit part (dirt at a spike's foot, strata); the data render writes light × (1 − shade). The class code is G = class × 8 / 255 (32 classes). Both leave package 3's renders bit-identical (checked on impact_earth hit, bolt_frost and bolt_flame fly and trail) |
| Glutatem | `glutatem/v1/` (`breath.py`): frame 360 × 288, the hands at (180, 192); `tongue` (6, loop: a white-hot jet cone with licks and billows riding out, 1.25 m), `ball_a/b/c` (10, once: a fire ball growing from a white-hot knot over yellow and orange billows to red, its top lobes cooling to dark red smoke that rises and goes thin, sparks). `runtime`: `fire_heats`, the tongue and ball clips and the stream the user approved (two balls a beat, 0.7 s travel from 0.25 m to 2.6 m eased out, ±25°, each ball drawn in the direction nearest its heading, sorted by ground point, the newer on top) |
| Erdstoß | `erdstoss_spikes/v2/` (`thrust.py`): frame 256 × 224, the ground centre at (128, 168); `spike_a/b/c` (10, once; phases crack [0], rise [1, 2], stand [3–6], crumble [7–9], the blow at rise[0]): faceted ROCK spikes with a shoulder and a chipped point, dirt at the foot, strata, one darker stone, veins of earth light flaring on the rise and fading as they stand, an overshoot on the rise, thrown stones, dust bursting and rolling out; `cracks` (6, once, 100, 100, 1600, 300, 300, 300 ms): a pit and six cracks with branches and a lit lip, upturned plates |
| Riss-Rauch | `rift_smoke/v1/` (`smoke.py`): frame 288 × 304, the ground point at (144, 240); `burst` (11, once, the last three 200 ms): a star of rift light and a short column where the line strikes, sparks, a dark teal cloud lit cyan from inside, rolling out and rising into a column, motes, thinning |
| Bruchwelle | `break_dust/v1/` (`smoke.py`): frame 224 × 208, the ground point at (112, 160); `burst_a` (broad), `burst_b` (tall) (8, once): a crack bursting, stones flying, a dust plume leaning outward, rolling out, thinning |
| Bolts | `bolt_<element>/v2/` (`comets.py`): frame 256 × 192, the core's middle at (128, 96) (the pivot in library.json; MobProjectile.ANCHOR fixed v1's 48, 64); `fly` (6, loop: package 3's core with a comet tail of its matter 3.2 core radii long, its end breaking into bits), `aura` and `launch` (package 3's, in the larger frame), `spark_a`, `spark_b` (5, once: a loose spark of the element). The trail puffs (`trails.py`) and the flight page (`flight.py`) are gone; `compose.py`'s bolt scene replaces the page. `runtime`: `spark_clips`, `spark_step_m` [0.3, 0.7], `spark_side_m` 0.12, `aura_clip`, `aura_alpha` 0.5, `launch_clip`; flame: `fire_heats` |
| Review | `compose.py`: one page playing every scene as the game would (the caster's cast clips, hands from hands.json, the stream, the clusters, the rim, the bolt at 14 m/s), the view following each scene |

Every library ships packed sprite sheets (6s schema). Approved v1 libraries stay in place; the bolts' and spikes'
v1 is backed up in `~/Desktop/Duskroot_Archive/2026-10-18_spells_v1_bolts_and_spikes_before_feel_pass_2.zip`.

Lessons: a single round lump of smoke or dust reads as a stone; a cluster of small lobes, the thin ones drawn as a
checkerboard without an edge, reads as a cloud. A stream of sprites leaves gaps near the hand if they start small
and fast: a long jet at the hand and two balls a beat close it. A review page must follow its scene: targets 6 m
ahead fall off a canvas centred on the caster.

```text
uv run --with pillow --with numpy python tools/blender_pixel/spells/build.py glutatem erdstoss_spikes rift_smoke break_dust bolt_<element> ... --jobs 4
uv run --with pillow --with numpy python tools/blender_pixel/spells/compose.py <out.html> build/spells
uv run --with pillow --with numpy python tools/blender_pixel/spells/export.py bolt_<element> ... erdstoss_spikes --version v2
uv run --with pillow --with numpy python tools/blender_pixel/spells/export.py glutatem rift_smoke break_dust --version v1
```

## World contact of every mob (`ActorContact`, user 2026-10-01)

Work package 2 of the world-contact work (alpha plan, [creatures §8.2](../../Documentation/plan/creatures.md)), committed
(`949b9180`) on branch `feature/actor-world-contact`, merged into main 2026-10-02; `main` (the Rifthollow movement batch) is merged into the
branch (`31414518`). One rule for how a mob's body meets the world: the simulation is `ActorContact`, what is seen and
heard follows its signals.

| Part | How |
|---|---|
| `ActorContact` | `game/scripts/entities/contact/actor_contact.gd` (new, shared, simulation only): one per mob body. It keeps the body on the ground under it every physics step, also when a rift edit moves that ground |
| Steps and falls | walking toward a rise of 0.4 m or more that `MobFooting` lets it climb (about 1 m without a plate overhead) the body gathers 0.1 s and hops (the sprite flies an arc, `lift()`), but only where the way is free (`test_move`: a step that is part of a cliff, or has a rock on it, is a wall: no hop); a drop of 0.4 m or more is fallen with gravity, and a body killed in the air comes down; smaller steps are eased by the sprite at 1.5 m/s (below the ground cover's landing speed; a rise that was not hopped is eased over at most 0.4 m). An attack's own movement (a fragment mob's bite lunge or ram) does not break off for a hop (`settle` with `may_hop` off). Signal `touched_down(drop, hopped)` |
| Water | `pace()` is the player's rule (`WorldGait`, since `main` is merged in: wading at a lake shore 0.55, a pond or lava 0.7, trudging through snow and swamp 0.85); signal `entered_water` |
| Lava | `in_lava()` / `lava_ahead()` (`WorldRoot.lava_at`, `GeneratedWorld.lava_cell`). Fragment mobs as before (burn by their flame factor, stop at the edge unless immune); the Slime now burns (`DuskrootWorld.LAVA_DPS`) and keeps out of lava, a flame slime is at home in lava since 2026-10-09 and neither burns nor stops) and is not immune; Moosling and Fadenfuchs keep out of lava but take no damage (they have no hurt or death path) |
| World registry | every body joins the group `world_actors` with its radius in the meta `body_radius`; `WorldRoot.of(node)` (group `world_root`) finds the world. Terrain edits: the occupants are the player (0.32 m) and every body in the group with its real body radius (before: 0.35 m for every body, and the Ancient was not counted) |
| Mobs on it | Moosling; Fadenfuchs (its former private hop and fall code became the shared rule; it keeps its jump and fall clip frames); the fragment mobs (`FragmentMob.drive`; the `lava_probe` / `lava_ground` callables are gone); the Slime (`SlimeBrain` owns the contact, `SlimeMotion` takes `pace` and `ground_lift`); the Ancient (the same `ActorContact`, without hops; `AncientActor` tests each stride with `test_move` against cliffs, solid props, pieces and deep-water lids, ends the walk through the gait's stop and emits `blocked(at)` before `arrived`) |
| Companion | the tamed Moosling jumps to the player only beyond 30 m (was 22 m, and also whenever it was stuck for 1.2 s or the player stood on another level); blocked by a cliff or wall it now waits 2 s and tries again |
| Seen and heard | every creature stride (`CreatureVoice`) also reports a footfall to `Footfalls` (the surface's step sound 6 dB under the creature's own, a small puff in the ground's colours or a splash); a landing after a hop or fall plays the surface sound 4 dB louder with a puff that grows with the drop; stepping into lake water plays `sfx_wx_splash_enter` with a splash (`Footfalls.follow(body, contact, weight)`); the Slime's landing after each hop reports a footfall; since `main` is merged in, `Footfalls` also carries the gait presentation for everyone (gait step sounds, wading splashes and water rings, the trudge kick-up) and `FootstepDust` reports the player's strides through it with main's values |
| Footfall weights | 1 is the Rifthollow: Moosling 0.4, Fadenfuchs 0.3 (scaled by its variant), Slime 0.5 x its size class, fragment mobs by kind x their size (Kiesel-Molch 0.8, Eisschnepfe 0.3, Glutkäfer 0.4), Sylvaroth 8 |
| Checked | prop stage "creatures", day and night: images pixel-identical to the baseline before the package (all nine creature entries standing). A scratch run with the real game: Kiesel-Molch and Glutkäfer hop a 0.5 m step (phases WINDUP, JUMP, landing reported); all six mob kinds run 4 s with their AI without errors; pace 1.0 on dry ground and 0.7 in a pond; the occupants list carries the real radii; the Ancient marching into the forest is blocked, takes the stop clip and emits `arrived` |
| Open (known limits) | ponds slow a body but do not count as water for the splash (the same as for the player); Moosling and Fadenfuchs cannot burn; `MobFooting.HEADROOM` (1.0 m) still assumes mobs no taller than the large slime (the 6 m Ancient would pass under a plate); mobs do not collide with each other; mobs without jump clips hop with their walk clip |

## Abilities act on the world (`WorldImpacts`, user 2026-10-01)

Work package 3 of the world-contact work (alpha plan, [creatures §8.2](../../Documentation/plan/creatures.md)), built on
top of work package 2 on branch `feature/actor-world-contact`: built, reviewed and committed on the branch (2026-10-02),
merged into main 2026-10-02. Every ability of every actor (the player's slash, a mob's bite, ram or stomp, an Ancient's slam) is
a blow: one rule for who is hit, what the world answers and what it keeps. The decisions are the user's of 2026-10-01 and
2026-10-02 and binding.

| Part | How |
|---|---|
| Decisions 2026-10-01 | abilities act on the world also as gameplay. **Terrain:** only heavy blows (Ancients, future big mobs) dent the terrain, permanently like rift edits, and plots with a rift core stay protected; what small mobs leave are marks that regenerate with time (flattened cover, prints). **Props** only rock (nothing breaks); trees shed leaves. **Hits:** an Ancient's blows hit the player and every mob in reach (test stage only); the Ancient reacts to hits (flinch, stagger) but has no health; mob attacks can hit other mobs, but mobs avoid striking each other; hit mobs and the player fly back visibly by the blow's force. **Water and lava** answer (splash, sparks) |
| Decisions 2026-10-02 | (1) the player is thrown back only by a hard blow, a light one nudges (see "Knockback"); (2) mobs do not strike each other on purpose, but nobody blocks for good (`BlowHold`, see "Mobs avoid each other"); (3) a creature hit by anyone but the player flinches and then goes on with what it was doing, only the player's blow turns it on the player (see "Mobs avoid each other"); (4) steady shots for captures (`AncientStage.steady(app)`: view tremor off, the player out of the blows; dust, scars and rocking props stay; `capture_ancient_stage.gd` takes `--steady`; in the game and on the stage tremor and knockback stay on) |
| `WorldImpacts` | `game/scripts/entities/contact/world_impacts.gd` (new, shared, a Node under the world, `WorldImpacts.of(node)`): every ability is a blow, plain data: `at`, `reach` (`inner` spares what is closer), `forward` + `arc_cos` (+ `near`), `damage` + `element`, `effects` (status effects on a player), `push` (knockback, m/s), `source` / `name`, `sure` (bodies hit whatever the area says), `spare`, `player` / `mobs`, `weight` (Footfalls weights), `ground`, `shake` (props rock within), `dent` {radius, steps}. `area(source, reach, forward, arc_cos, near)` builds a blow's area; `dealing(node)` is `of(node)` with a one-time warning when the scene has no `WorldImpacts` (a stage or tool without them: blows do nothing) |
| Resolution | `strike(blow)` (host side) applies damage, status effects and the push (knockback or nudge) to the player through the `DuskrootWorld` authority, calls the creatures' own `take_hit(amount, from, element, push, attacker)` (the peaceful Moosling and Fadenfuchs too since 2026-10-15: hurt, thrown back and startled, never defeated, `EnduringVitals`; a body whose `spared_by(source)` is true stays out of the blow: a tamed companion and its player), submits a dent to the terrain authority and emits `landed(blow, report)` with the report `{hit, player}`; `bystanders(blow)` lists the creatures a blow would hit. Dead creatures leave the group `world_actors` (`ActorContact.leave`, called by `FragmentMob._die` and `SlimeBrain._die`): blows pass over a corpse, the slash plays no hit sound on one, no mob holds its blow for one. Hidden bodies (a stage's switched-off fauna) are skipped by blows and by the terrain-edit occupancy |
| Terrain dents | the world actor touches no column on any rift-core plot, the player's own included (`StructureAuthority.terrain_locked`); props and structures stay protected too. `TerrainEditAuthority.submit` refuses the actor name "world" (`TerrainEditAuthority.WORLD_ACTOR`, reason `unknown_actor`); only host code edits as the world, through `submit_as_world` (only op "set" with fit "cut", no props), reached by `GeneratedWorld.submit_world_edit(intent)`. World intents cost and yield nothing and reach from their own centre; a dent is a bowl (deepest in the middle) cut with style "soft"; it is saved with the world like any edit; `WorldSounds` ignores world-actor edits |
| Knockback | `ActorContact.knock(from, push)` is the one place a blow throws a body (every creature uses it); `ActorContact.launch(velocity)` is a shove fading over `ActorContact.PUSH_SECONDS` (0.3 s) that keeps the height of a body already in the air; from 3 m/s the body leaves the ground in a low arc and lands with a footfall. The player (user 2026-10-02): a push of 5 m/s or more (`WorldImpacts.THROW_MIN_PUSH`) applies the status effect "knockback" for 0.3 s with the knockback clip (main's clip plays from 1 m/s); a lighter blow applies the quiet status effect "nudge" for 0.15 s (`WorldImpacts.NUDGE_SECONDS`): a small step of about 0.2 m, the hurt gesture stays, no knockback clip, no cue, no dust (`StatusEffects.DEFS` flag "quiet", `StatusEffects.quiet(id)`, `push_velocity(thrown_only)`, `PlayerStatusBody.read`, `StatusFeedback`). Hard today: the Kiesel-Molch's ram (its own knockback effect, 15 m/s), the Eisschnepfe's dive (5.8 m/s at size 1), all of Sylvaroth's blows (7 to 12 m/s). Light: a slime's touch (3 m/s times its reach), the Glutkäfer's bite (3.6), the wing beat (2.6), the Kiesel-Molch's stomp (2.0, plus its stagger). `ActorContact.occupants(tree, player)` gives the terrain-edit occupants (moved out of app.gd) |
| Mob attacks | `FragmentMob.strike(damage, effects, reach, arc_cos, answer)` (the old `struck` signal and the spawner's `_on_struck` are gone): it meets the player it struck at and every creature in the blow's area; default push 0.2 m/s per point of damage; `answer` `{"spare_player": true}` deals the blow without the player. Glutkäfer bite; its slag puddle splats on the ground (cover swept, puff or splash). Eisschnepfe dive (sweeps the ground) and wing beat. Kiesel-Molch ram (push 15 m/s for creatures; its own knockback effect for the player), stomp (weight 3: tremor, earth ring, cover scarred, props rock within 4 m) and a ram that ends at something solid (the tree it hit rocks). The stomp and the dive strike the ground (tremor, scar, rocking props) whether or not they meet the player. Slime lunge contact (push 3 m/s x its reach). `FragmentMob.blocks_edits()` is now `grounded()` |
| Rift tool slash | `RiftToolFight` (`game/scripts/gameplay/rift_tool_fight.gd`, new, split out of `RiftTool`, reached as `RiftTool.fight`): the slash is a blow through `WorldImpacts`: `REACH` 1.94 m, `ARC_COS` 0.34, `NEAR` 0.4 m, `DAMAGE` 22, `PUSH` 4.5 m/s, `WEIGHT` 1.0, every creature in reach (since 2026-10-15 the Moosling and the Fadenfuchs too: hurt, never defeated; a tamed companion is spared), the cover in the arc swept. It hits only bodies on the player's level (within `MobFooting.CLIMB`), slimes included. `MobDirector.hit_arc` no longer exists |
| Mobs avoid each other | **`BlowHold`** (`game/scripts/entities/contact/blow_hold.gd`, new): a creature holds its blow while another stands in it, waits `BlowHold.WAIT_SECONDS` (0.6 s), then circles its target to the side away from whoever stands in the way until the blow is clear. `FragmentMob.strike_clear(reach, arc_cos, delta)` and `circle_player(speed, delta, clip)` do it for the Glutkäfer bite, the Eisschnepfe wing beat and the Kiesel-Molch stomp; `SlimeBrain` holds its lunge by a narrow lane (`_lane`: an arc, `LANE_ARC_COS` 0.94, `LANE_NEAR` 2 body radii, built with `WorldImpacts.area`) and hops round. **Flinch:** a creature hit by anyone but the player (another creature's blow, an Ancient's) flinches (hurt clip, thrown back) and then goes on with what it was doing: `FragmentMob._flinch` with the per-creature table `flinch_resume` (state -> the state resumed; an attack it was in the middle of resumes in the pursuit state; "" = it does not flinch there: the curled Kiesel-Molch). Only the player's blow turns a creature on the player (`_on_hurt`): the Molch curls and turns hostile only by the player's blows, the Eisschnepfe's hunt is woken only by them. A slime keeps its state as before |
| Sylvaroth (test stage only) | his blows come from character.json `abilities`, exported into library.json `abilities` per clip and pose (the numbers are in the row "Abilities" of "Sylvaroth in the game") and dealt by `AncientBlows`; `AncientActor.take_hit`: standing, he plays hit_react, or stagger from 30 damage; walking, in the middle of a clip or in a held pose he does not react; he takes no damage; the signal `struck(blow, report)` (the signal `hit` was removed). A creature's flinch (above) also applies when his blow hits it. All numbers are test values; his fight is designed with the encounter |
| Seen and heard | `Footfalls.watch(impacts)`: a light blow sweeps the cover it covers flat for a moment (`GroundCoverField.sweep`) with a puff; from weight 3 it leaves a scar in the cover (`GroundCoverField.scar`: the cover lies flat and stands up again over 40 s; a snow or sand layer takes a round print and throws a burst), a ring of earth puffs (splash in water, sparks in lava), the surface thud and a tremor. Props within the blow's shake radius rock for 1.2 s (`WorldPropScatter.shake`: up to four shakes, the wind shader's `shakes` uniforms; stiff props tremble at 0.3; the shader clamps a row's shift to the quad's spare texels, wind plus shake) and the nearest six tree crowns shed a handful of leaves (`TreeLeafEmitter.burst`). Prop shakes end with the world (`Footfalls._exit_tree` -> `WorldPropScatter.shake_clear()`). Stepping or striking in lava now throws sparks (also for the player's strides, which splashed in water colours before). A light blow's nudge has no dust or sound of its own |
| Sounds | blows play the existing surface step sound of the ground (+4 dB for a heavy one) and the creatures' own attack cues; the open sound questions are in [sfx-backlog.md](../../Documentation/audio/sfx-backlog.md) |
| Checked (2026-10-02) | a stage check with 64 assertions passes: all changed scripts load; a forged world intent is refused; a dent lowers free ground; no column of a plot changes while the ground beside it does; a light blow nudges 0.20 m, a hard one throws 1.30 m; slimes side by side attack, a slime in line blocks, waits and sidesteps; a corpse is no bystander; a Glutkäfer with a Moosling in its bite waits, circles about 2 s and bites; a Kiesel-Molch flinches and resumes after a stranger's blow and turns hostile after the player's, its missed stomp still strikes the ground; Sylvaroth flinches, a walk with a one-shot clip after a flinch finishes, a held pose stays, the slash makes him flinch, his slam dents and hurts; shakes clear; the steady switch. Prop-stage images of four presets (creatures, world, furniture, ancients), day and night, are pixel-identical to before. `tests/capture_ancient_stage.gd -- blows` (per clip a strip of stills: each blow as it lands, a moment later, and the ground after the clip) runs for all eight clips with blows |
| Open (known limits) | a creature hurt by another creature does not fight back (mobs only know the player as a target; offered 2026-10-02, not chosen, it would be its own package); with a bystander right beside the player a circle blow (stomp, wing beat) finds no free side and the creature keeps circling; the slag puddle still affects only the player; ponds do not splash; no knockback clip for mobs (they fly in their current pose; the fox shows its fall frames from its clip's `min_height`); the Ancient does not react to hits while walking; Sylvaroth's blow values are test values until his encounter is designed; water has no ripple shader for blows (particles only); `CameraTremor` has no settings entry; the locomotion rework package for the Rifthollow and the existing mobs and the new sounds of the blows are still to do (user 2026-10-02) |

## Environment attacks with self-modelled effects (FX layer, user 2026-09-30)

A fixed, optional pipeline component (user decision 2026-09-30): **mandatory for every Ancient**; for the
player, mobs and animals the workflow asks which clips get one (skill `duskroot-blender-sprites` §4C).

| Part | How |
|---|---|
| Modelling | designed from references and built from triangles (user 2026-09-30) with `fx_meshes.py` (pure geometry: `root_spike`, `shock_ring`, `energy_ring` (with `thickness=`), `earth_mound`, `faceted_rock`, `thorn`, `spore`, `leaf`, `slash_blade`, `tube`, `icosphere`, `crack_star`, `basalt_column`, `crystal_shard`, `dust_puff`, `ground_slab`, `ice_spike`, `frost_sheet`); **no polygon limit** (user 2026-10-02: the Blender-rendered effects are built efficiently; this replaces the 5–10k triangles per effect group of 2026-09-30 for new work); a character may keep a budget in `character.json` `fx_triangles` and `creature_fx.check_budget` then checks it (Sylvaroth keeps his approved 5–10k per group; Gaiathyr has no entry, about 25k triangles for all effect objects together); flat `fx_bands` colours toon-lit like the body, glowing parts in the exact energy band; collection `<prefix>_FX`, parented to the direction root |
| Ground | what is torn out of the ground wears the ground (user 2026-09-30): `creature_fx.ground_material` samples the game's terrain textures (`game/assets/runtime/world/pack/terrain/<set>_top.png` on faces that faced up at rest, `<set>_side.png` on the others; beach uses the desert side) with the terrain shader's mapping (32 texels per game metre, screen-aligned, depth x 0.7071): torn-out chunks sample their own rest position (attribute `fx_rest`, plus a per-object patch offset) so the texture sticks to them as they tip or fly, ground that stays in place (`FxModel.live_parts`, face flag `fx_ground_live`: the crack ring, the mound) samples where it is; top flag `fx_ground_top`; `character.json` `fx_ground` (`default`, `preview_sets`), clips with ground parts set `fx_ground: true`; `blender_entry.py --fx-ground <set>` / `build.render_raw(..., fx_ground=)` re-render only the FX layer per set (`<anim>_ground_<set>`). Sprite phase: the game samples the real ground under the attack (a ground layer with the rest-position data) instead of a baked set |
| Dust clouds | modelled angular dust clouds on the heavy impacts, in the ground's colours (user 2026-10-02; Gaiathyr): `fx_meshes.dust_puff` lumps in a marker colour (an `fx_bands` entry), moved by `clip_motion.puffs`; `creature_cplus.py` turns the marker into the ground set's dust tone in the post, so they need no own render material per set: character.json `fx_ground.dust` with `band` (the marker colour in `fx_bands`), `lighten` (how far its value is brightened, most of its colour kept: earth-brown on grass, white on snow, sand on desert) and `from_side` (the sets whose dust is the soil of the side texture: grass, swamp). Dust is soft in the post: no deep tone, no inner lines and no outline of its own, so a cloud never reads as a rock |
| Rigs | where the motion needs it (user 2026-09-30): `FxModel` bones, each owning a geometry part (chains split it by inverse distance); the armature is the animated object. Sylvaroth: spike chains (curl, sway), a ring bone plus one bone per soil slab (widen, burst up, tip over), mound root chains (writhe), leaf stem/tip (flutter), swipe-trail chains from the head (the tail unrolls) |
| Animation | a clip pose's `_fx` part (loc, rot deg, scale, `bones`; scale 0 = hidden), one stepped action per object `<Action>__<object>`; the clip lists its objects in `character.json` `fx`; `ground_mask: true` adds a holdout plane below the ground |
| Render | `blender_render_rig.render_character`: character pass (FX hidden) plus FX pass per frame into `<anim>_fx/` on a canvas `fx_canvas_scale` x the frame (same texel density, frame centred), body meshes (`<prefix>_GEO`) as holdout; with `data_pass` each pass also renders its data pass (`<anim>_data/`, `<anim>_fx_data/`); the manifest's `fx` block holds `frames`, `data`, `canvas_scale`, `frame_offset` |
| Pixel look | **C+, the binding prop look** (user 2026-09-30), animated like the Dämmerkodex (`creature_cplus.py`): per logical pixel the albedo (toon colour over its light step), the tone from the light over the flat-ground light at fixed cuts (no flicker between frames), `world_props.ramp` five-tone ramps, inner lines at depth jumps, one tone darker at the foot, the navy outline. Own parts: their `fx_bands` colour leaned like a C+ material; ground-torn parts: the exact terrain texel colour of the set with `ground_cuts`, so flat ground stays the ground's own colour; parts at the ground (`ground_px`, ground parts up to `ground_part_px`) carry no outline. Against the body: the effect's outline only where it is in front, the body's contour over effects behind it |
| Own band looks (2026-10-29, Firnhauer) | an own FX band may render in a marker colour far from the preview sets' texels and wear its look colour from character.json `fx_looks` (ice, snow and frost lie too close to the snow set's blue texels otherwise); bands listed in `fx_soft` are soft like dust (no outline, no deep tone: the frost cloud, snow powder) |
| Lasting marks (2026-10-29, Firnhauer) | marks that outlive the clip (the stomp's crack star, the frost crust) are `only_fx` clips with `phases` the game lays on the ground as a ground effect (a hold, then heal or thaw); their FX pass hides the figure instead of holding it out (`creature_fx.fx_pass(alone=)`), so the stance at the origin covers nothing |
| Anchors (2026-10-29, Firnhauer) | where a mob's effects start is measured per key pose on the master (`characters/firnhauer/fx_anchors.py` -> character.json `fx_anchors`: trunk tip and root, tusks' lowest and foremost points, forefeet, crest top); the timelines (`fx_clips.py`) read it, and a walking clip keeps its thrown pieces where they flew (`travel`); `clip_motion.burst(gravity=)` for a density other than the Ancients' |
| Open (sprite phase) | FX sheets and export, the game shader (glow, element tint, the real ground under the attack), its draw order against the world |

## World props (Phase 2 queue 4, built 2026-09-27, review pending)

Sources: the user's `Trees.glb` (20 trees, one merged 7.7 M-face mesh) and
`Rocks+Bushes.glb` (1.5 M faces) are split per object by
`tools/blender_pixel/props/split_sources.py` (vertex raster on the layout plane,
8-connected blobs; trees without dilation because the crowns nearly touch),
decimated (trees 60 k, rocks/bushes 20 k faces) and committed as one GLB per set
with shared textures (Git LFS): `art/blender/props/{trees,rocks_bushes}/source/`
plus `*_split.json` (per object: faces, size, placement). The originals stay in
the archive (`art/blender/SOURCE_MODELS.md`).

User decisions 2026-09-27 (each asked with options):

| Topic | Decision |
|---|---|
| Scope | Queue 4 now (A4 runs in another session) |
| Pack props | **All 2D pack props removed** (user 2026-09-27: "die bestehenden 2D werden komplett entfernt. Lediglich die Ancient Props/Kristalle bleiben erhalten"): trees, bushes, plants, rocks, pebbles and wood; backup `~/Desktop/Duskroot_Archive/2026-09-27_pack_2d_props.zip` (sha256 `e3d58a7c…`, 571 files: sprites, depth maps, manifest, registry, old tools). The new props share the pack's former weight sums per biome and category (`world_props.PACK_WEIGHTS`); the cover layer stays empty until C+ ground cover exists. `tools/tile_pack/build.py` slices only terrain and particles, `catalog.py` writes only biomes and particles and keeps the registry's props |
| Look | **C+** (binding for ALL props, also future and non-replaced ones; `Documentation/domains/art-and-presentation/prop-and-ground-decisions.md` 2026-09-27) |
| Scaling | Uniform only, never one axis; no random scatter scale (24 px/m grid) |
| Sizes | Like the pack: firs 6.5–8 m, oaks/willows/magic 6–6.5 m, autumn/blossom/dead 5–5.5 m; rocks one factor (model × 11, 0.3–2.1 m); bushes 0.9–1.6 m |
| Tree biomes | grass 03/04/05/08/09 · grove 07/10–13 · forest 00/01/03/04/05 · stone 00/01/15 · snow 01/02 · desert 15/16 · swamp 06/15/17 · magic 14/18/19 |
| Rock caps | Per biome on upward stone faces: moss (grass, forest), swamp moss, snow, sand dust (desert), bare (stone, magic); no rocks in the grove (as in the pack) |
| Crystal rocks | 10 objects (00/14/18/26/31/36/37/39/46/50): prism facets detected geometrically (large planar, tall narrow side facets + adjacent tips) and exported as a mask; the prop shader tints them with the biome's element (`WorldRemnants.BIOME_FORCE`: stone earth, snow frost, magic nature) and lets them glow. Magic often (40 % of the rock weight), stone and snow rarely (5 %) |
| Rock + plant groups | Rock variants (moss/swamp only): 03/35/42/49/52 |
| Review 1 (user 2026-09-27) | "Trunks too green, crystals not clean, rocks washed out/muddy, more texture/structure": lower trunk (below 42 % of the height) turns bark brown, warm bark tones share one hue (willow 06, wisteria 14 and swamp tree 17 keep their hanging leaves); stone gets a harder ramp, crease seams from the normal map, texture cracks and finer depth seams (deep-shadow tone, real gaps in line colour); crystal masks take whole prism shells (facet share > 0.3) plus a pixel closing; tree collision is the trunk (lowest 5 % of the height, max 45 % of the sprite width) |
| Ancient traces | Kept (user) and moved to C+: `split_sources.py -- ancient_traces` (x splits) and the same post as stone without caps; ids, heights, runtime folder and `ancient` field unchanged; glowing veins (lava on footprint/vent, violet on the meteor) keep fixed bright ramps. `ancient_traces.py` retired (it read the pack ramps) |
| Magic biome | Stays built but not generated (user: "So lassen") |

Outputs: `game/assets/runtime/world/props/blender/` (236 sprites `bp_*`, each
with a normal map `_n.png` — camera-space normals, depth in alpha — and on
crystals `_crystal.png`), the six traces in
`game/assets/runtime/world/props/ancient_traces/` (+ `_n.png`), catalogue
entries in `biome_props.json` (status review; 242 props, no pack entries).

Commands:

```text
Blender --background --factory-startup --python tools/blender_pixel/props/split_sources.py -- trees
Blender --background --factory-startup --python tools/blender_pixel/props/split_sources.py -- rocks_bushes
Blender --background --factory-startup --python tools/blender_pixel/props/split_sources.py -- ancient_traces
python3 tools/blender_pixel/props/world_props.py build [--post-only | --depth-only] [--only trees_03,rocks_bushes_07]
Godot --path game --script res://tests/capture_props_review.gd -- <tag>   # one shot per biome + crystal/tree and trace line-ups
Godot --path game --script res://tests/capture_cover_props.gd             # every prop of a biome group in its standing cover (COVER_BIOMES=swamp, COVER_ONLY=id,id)
python3 tools/blender_pixel/props/contour_seat.py --ids ruin_rubble --strict  # seat check: bottom contour's true height (SEATED / CHECK / HANGS), no Blender or Godot; --strict for new low props
```

Seat step for rocks (2026-10-02, `world_props.py`): after the uniform scale
the build measures each rock's base (`base_height`: the lowest vertex per
6 cm footprint cell, cells whose lowest vertex is above `SEAT_REACH_M` 0.25 m
ignored, lower quartile). A loose part (splinter, pebble, leaf tip) reaching
under the base would otherwise lift the whole model when the lowest vertex is
put on the ground. A base higher than `SEAT_MIN_M` (2 cm) is lowered to the
ground plus `SEAT_ROOT_M` (2 cm) and everything under the ground is cut away
(`seat_in_ground`, a plane cut in Blender); a base above `SEAT_MAX_M`
(0.15 m) stops the build; rocks at or below 2 cm render unchanged. Crystal
facets are judged on the whole model before the cut, since the cut splits
loose parts and would change the crystal mask. The sink is recorded per
sprite in `provenance.json` as `seat_sink_m`. Only the category rock is
seated (bushes, trees and Ancient traces are not).

Tree look (2026-10-02, `tree_look.py`, `world_props.py`): the ten reworked
trees (`bp_tree_00`, `01`, `02`, `03`, `04`, `08`, `09`, `10`, `17`, `18`) take
their tones from a light of their own instead of the props' nearly frontal sun
(`PROP_LIGHT`). A job with `"top_light"` renders an extra light pass
`<name>_toplight` with `tree_look.TOP_LIGHT` (a sun from the upper left,
steeper than `PROP_LIGHT`); `load_passes` reads it as the optional key
`"toplight"`, and `post()` calls `tree_look.stylise` for a tree listed in
`tree_look.REWORKED` (`LOOKS` holds the per-tree values, `look_of` resolves
them). Broadleaf crowns get clear clumps (light on top, dark underneath, dark
gaps, light at the upper left to dark at the lower right, a wide five-tone
ramp); conifers get the calmer variant (more lights, hardly any hue swing) and
skip the bark rule `world_props.bark`. Trunk and roots keep the C+ look with
the frontal light. A reworked tree needs a full build, because of the top
light pass; `--post-only` works only while that pass exists in
`build/props/world`. The ten trees were rebuilt in place (same ids, backup in
`~/Desktop/Duskroot_Archive/2026-10-02_trees_before_rework/`):

```text
python3 tools/blender_pixel/props/world_props.py build --only trees_00,trees_01,trees_02,trees_03,trees_04,trees_08,trees_09,trees_10,trees_17,trees_18
```

`build --only a,b` keeps the biome weights (`biomes`, `crystal_elements`) and
the list position of the catalogue's existing entries; before, a partial
build shared the weights out among the built props only. A prop the catalogue
does not know yet still needs a full build for its weights. A biome without
a force (ash) leaves its crystals untinted in the catalogue instead of failing
the build. The 17 hanging rock sprites were rebuilt this way (backup in
`~/Desktop/Duskroot_Archive/2026-10-02_rocks_before_seat/`):

```text
python3 tools/blender_pixel/props/world_props.py build --only rocks_bushes_03,rocks_bushes_18,rocks_bushes_20,rocks_bushes_42,rocks_bushes_49,rocks_bushes_50,rocks_bushes_52
```

Known review points: the magic biome is built but not generated yet, so its
trees and most crystals are not seen in normal play; flowers and ferns
(flora set) and charred stumps (woodland set) exist since 2026-10-02; there are
still no logs; the unregistered folders `game/assets/runtime/world/props/{barrels_crates_a,fence_a,fence_post_a,lantern_post_a,log_mossy_a,log_mossy_b,signpost_a,stump_*}` are not used by the catalogue (kept, user to decide).

### Furniture (A4.5, batch 1 built 2026-09-29)

`tools/blender_pixel/props/furniture_props.py` models the furniture in
Blender (boxes, prisms, octahedra, box-projected UVs) at the game's sizes and
the approved mockup look B, writes its 16 px patterns (MaterialLooks planks
palettes with 0.25 m boards and 2 px seams, flat linen/blanket/brass), exports
`art/blender/props/furniture/source/furniture_split.glb` (+ `.json`, always
every piece; `--only` limits the renders) and renders each piece in its four
placement rotations through `world_props.py`'s Blender pass (per-job
`source`, `render_name`, `yaw_deg`, `pivot`; the pivot is the footprint
centre). Post: `world_props.stylise` in category `furniture`
(FURNITURE_CLUSTERS 10, FURNITURE_HIGHPASS 30, FURNITURE_LIGHT_MARGIN 0.02 so
evenly lit cloth and table tops do not speckle), outline and crop, glow masks
for the rift crystal and the lamp shade (glow zones `rift`, `warm`).

Outputs: `game/assets/runtime/structures/furniture/<piece>_r<rot>.png`
(+ `_n.png`, `_glow.png`) and `furniture.json` (anchor, size, true depth,
model height per rotation), read by `FurnitureSprites`; `StructurePieces`
draws them through `WorldPropScatter.sprite` (pieces without sprites keep
their block look). Review sheet: `build/props/furniture/sheet_furniture.png`.

Batch 1 (user-approved 2026-09-29): bed (look B, stands on its four posts,
mattress top 0.35 m for the sleep clips), table, chair, floor lamp 1.5 m.
Batch 2 follows: shelf, rug, plant, picture, lantern, crystal lamp, rift
shelf, and a chest after the user's references (`art/references/inspo/`).

```text
python3 tools/blender_pixel/props/furniture_props.py build [--post-only] [--only bed,chair]
Godot --path game --script res://tests/capture_prop_stage.gd -- furniture   # ~3 s: props beside the player, day/night, size report
```

### Self-modelled prop sets: ruins and flora (2026-10-02, review pending)

World props batch 1 (user decisions 2026-10-01/02:
[prop-and-ground-decisions.md](../../Documentation/domains/art-and-presentation/prop-and-ground-decisions.md#2026-10-02--world-props-batch-1-ruins-and-nature-fillers-user-decisions);
log: [world-props-batch1.md](../../Documentation/progress/world-props-batch1.md)).
In main since 2026-10-02 (the props keep status `review`). Both
sets are modelled in Blender from primitives (hard limit 10,000 triangles per
prop) and rendered in the binding C+ look; there is no external original, and
no Meshy credits are spent.

Tools in `tools/blender_pixel/props/`:

| File | Role |
|---|---|
| `model_kit.py` | Shared Blender modelling kit: materials from pattern textures, box-projected UVs, part builders (blocks, blobs, blades, lathed bodies, limbs as tubes through points, crystals), GLB export with a triangle limit. `furniture_props.py` uses it too (its GLB is byte-identical) |
| `prop_sets.py` | Shared build steps of self-modelled sets: render jobs per turn, C+ post per biome cap, hewn-stone look, the game's grey stone look, magic look, crystal and glow masks, colliders per turn, catalogue entries, biome guards, contact sheet |
| `prop_sheet.py` | The contact sheet of a set's sprites (last step of a build) |
| `ruin_props.py` | Prop table and pattern textures of the ruins |
| `ruin_models.py` | The ruins' Blender models |
| `flora_props.py` | Plants and round bushes |
| `flora_bare.py` | Tables and builders of the bare biomes' plants (stone, snow, desert, ash; 2026-10-02), built through `flora_props.py` |
| `tree_props.py` | Set tool of the woodland set (self-modelled trees, stumps, berry bush): materials, bark and leaf patterns, looks, prop table |
| `tree_models.py` | The woodland set's Blender models |
| `aquatic_props.py` | Set tool of the water plants (2026-10-08): flat colours, habitats, depth ranges, weights per climate, magic and frosted variants, sway per plant; catalogue layer `water` (spec key `water` of `prop_sets.py`: habitat, depth, special, lying) |
| `aquatic_models.py` | The water plants' Blender models (bank, floating, submerged, coral forms, winter stands); the flora set builds its ember shrub and bell shrub from two of its shapes |
| `water_overview.py` | Draws the water plants `game/tests/export_water_plants.gd` exported on a raster of ground and water with the water shader's tones (density review, no game start) |
| `world_props.py` | Gained the ash and magic caps (ruins only; the rocks keep `ROCK_CAPS`) and a `look` hook in `stylise`; since 2026-10-02 also `share_pack_weights` (see the woodland set below) |

```text
python3 tools/blender_pixel/props/ruin_props.py build [--post-only] [--review-only] [--only id,id]
python3 tools/blender_pixel/props/flora_props.py build [--post-only] [--review-only] [--only id,id]
python3 tools/blender_pixel/props/tree_props.py build [--post-only] [--review-only] [--only id,id]
```

`--review-only` writes sprites and a sheet to `build/props/<set>/review/` only
(mockups); a whole-set build replaces the set's runtime sprites and catalogue
entries and removes only the sprites (with their imports) of props and turns
that no longer exist. A set's catalogue entries stay one block at its place
in the registry, sorted by id, whichever props were built last.

Sources (Git LFS, see `art/blender/SOURCE_MODELS.md`):
`art/blender/props/ruins/source/ruins_split.glb` (29 objects, at most 4,858
triangles each) and `art/blender/props/flora/source/flora_split.glb` (29
objects, at most 3,360 triangles), each with `<set>_split.json` and pattern
textures in `source/tex/`.

Outputs: `game/assets/runtime/world/props/ruins/` (637 catalogue entries: 25
props, seven caps, up to four turns; ids `ruin_<name>[_r<turn>]_<cap>`, each
with a normal map `_n.png`, glowing ones with `_crystal.png`;
`provenance.json`) and `game/assets/runtime/world/props/flora/` (160 entries:
12 plants in four turns plus 11 magic variants in four turns, the blue
flower in two (pale, and `flower_blue_mossy` with the violet moss on its
blossoms: prop table field `capped`), and the 17 plants of the bare biomes
in four turns; ids `flora_<name>_r<turn>[_<cap>]`; glowing blossoms with
`_glow.png`). All entries
have status `review` in `game/assets/registry/biome_props.json`. The ruins
carry no scatter weights (`RuinSites` places them); the plants stand on the
scatter's cover layer, in their own hash domain.

The prop table's main fields (full list in the `prop_sets.py` docstring):

| Field | Meaning |
|---|---|
| `yaws` | Model turns in degrees, one sprite each (0, 45, 90, 135; never mirrored, catalogue `mirror` false) |
| `solids` | Collision boxes in the model's frame, turned with every yaw (catalogue `colliders`, e.g. an arch's legs) |
| `caps` | Biome caps, one sprite each: moss, swamp moss, snow, sand dust, ash dust, bare, magic |
| `grey_caps` | Caps under which hewn stone takes the game's stone tones (bare, sand, ash) instead of the ruins' blue-grey |
| `flat` | Lies on the ground (the plaza): catalogue `flat`, a walkable ground quad, no foot shading |
| `layer` | Scatter layer (default main; the plants use cover) |
| `biomes` | Scatter weight per biome for a sprite without a cap (default none: placed, not scattered) |
| `cap_weights` | Scatter weight of a capped sprite in its cap's biomes |
| `dusted` | Plants: the cap settles on every up face (snow on leaves, sand and ash dust), `cap_share` of them; glowing faces and the flat colours in `dust_free` (blossoms) stay free |
| `glow` | Plants: the faces in the given flat colours keep their colour and glow with the given strength (`_glow.png`, catalogue `glow_mask`, `glow_strength`) |

Biome guards (user 2026-10-02): the biome table `BIOMES` in
`tools/tile_pack/catalog.py` names each biome's `ruin_cap` (a cap of
`world_props.CAPS`) and its `cover_density` (0.0: no plants there; every
generated biome has plants since 2026-10-02);
`prop_sets.py` refuses a build when a biome has no ruin cap or element
(`world_props.BIOME_FORCE`), or when a biome's cover density and its cover
props disagree (checked before a whole-set build writes anything). The game
reads the cap from the catalogue (`WorldPropCatalog.ruin_cap`).

Rubble sits in the ground (the seat rule and its check
`tools/blender_pixel/props/contour_seat.py`): `ruin_models.py` builds each
rubble block `RUBBLE_ROOT` deeper than its height and cuts it at the ground
line; the fallen shaft sinks until its underside lies under the ground.
`contour_seat.py --ids ruin_rubble --strict` must exit 0 after a rubble
rebuild.

Magic variants (built, not generated yet; approved on mockups): ruins in the
blue-grey stone with a violet moss cap (moss and ivy violet); ten of the
twelve plants have a magic variant with violet leaves and pale blossoms that
glow softly like the magic cover's tips (catalogue `glow_mask`,
`glow_strength`); the red and yellow flowers have none.

Plants of the bare biomes (user 2026-10-02; decisions:
[prop-and-ground-decisions.md](../../Documentation/domains/art-and-presentation/prop-and-ground-decisions.md#2026-10-02--plants-for-the-bare-biomes-stone-snow-desert-ash-user-decisions);
log: [bare-biome-plants.md](../../Documentation/progress/bare-biome-plants.md)):
`flora_bare.py` holds four kinds per biome (17 models, the cacti are one
kind in two), 68 catalogue entries in four turns: `flora_<name>_r<turn>` in
stone, `..._snow`, `..._sand`, `..._ash` in the others (every plant there is
`dusted` with its biome's cap). Five of them glow (`glow`). Only the cacti
are solid (no `footprint` entry: measured) and stand still (`wind` 0). The
flat colours of a plant must stay out of the glow key's edge range
(`prop_sets.EDGE_HUE`, `EDGE_SAT`: cyan to teal), or their faces count as
the blended edge of a glow face and lose their colour; `flora_props.py`
refuses such a table. The seat check skips the cover layer; the cacti, the
only hard-based plants, are measured with its functions (their bodies meet
the ground at full width).

Game code: `game/scripts/world/props/ruin_sites.gd` (`RuinSites`),
`terrain_landmarks.gd`, `world_prop_field.gd`, `world_prop_scatter.gd`,
`world_prop_catalog.gd`, `cover/ground_cover_props.gd`. Review tools:
`game/tests/capture_ruin_sites.gd`, `capture_cover_props.gd`,
`capture_prop_stage.gd` (presets `ruins`, `ruins_gate`, `ruins_walls`,
`ruins_turns`, `flora`, and `flora_stone`, `flora_snow`, `flora_desert`,
`flora_ash` on each biome's own ground).

### Woodland set: self-modelled trees (2026-10-02, review pending)

Own Blender models of 17 trees, stumps and berry bushes, built on branch
`claude/reverent-stonebraker-7154da` and in main since 2026-10-02 (decisions in
[prop-and-ground-decisions.md](../../Documentation/domains/art-and-presentation/prop-and-ground-decisions.md#2026-10-02--tree-rework-the-self-modelled-trees-woodland-set)).
Built like the ruins and flora with `model_kit.py` and `prop_sets.py`, with
these differences:

- **No triangle limit** for trees (user 2026-10-02); `Kit.export(...,
  max_triangles)` takes the limit as an argument. The largest model has about
  28k triangles.
- **Part `limb`** in `model_kit.py`: trunks, branches and roots, with optional
  bark ridges and a broken end (charred stumps).
- **Spec key `look`** in the prop table: a spec with a `look` renders the extra
  top light pass (`tree_look.TOP_LIGHT`) and is post-processed by
  `tree_look.stylise`. A prop of the category "tree" collides with its trunk;
  `depth_strength` is set per spec. `tree_look.py` gained the look options
  `texture` (tone step from the leaf pattern), `bark_clusters` (the trunk's
  colours found apart from the crown's), `bark_tones` (tones of a trunk whose
  hue is not a bark brown: pale, lilac, charred) and `accents` (colours a
  crown keeps: berries). The ten reworked GLB trees are unchanged by this.
- **Three turns per model** (`yaws` 0, 120, 240), each its own sprite, never
  mirrored: ids `wood_<model>_r0..r2`, catalogue `mirror` false.
- **Scatter weights:** `world_props.share_pack_weights` makes every main-layer
  tree and bush of a biome, whichever tool built it, share the pack's weight
  sum of its category there (`PACK_WEIGHTS`): equal per model, a model's share
  split over its turns, whole numbers by largest remainder, at least 1.
  `world_props.post` and `prop_sets.write_catalogue` both call it. The ash
  fields have no pack tree sum; the charred stumps carry their own weight.

Models: `conifer_slim_a`, `conifer_slim_b`, `conifer_young`,
`broadleaf_round_a`, `broadleaf_oak_a`, `broadleaf_young`, `birch_a`,
`egg_tree`, `weeping_a`, `palm_a`, `bare_a`, `bare_b`, `charred_a`,
`charred_b`, `charred_c`, `berry_bush_a`, `berry_bush_b`. Source
`art/blender/props/woodland/source/woodland_split.glb` (+ `.json`, `tex/`);
runtime `game/assets/runtime/world/props/woodland/` (51 sprites, normal maps,
`provenance.json`); 51 catalogue entries in
`game/assets/registry/biome_props.json` (status review). A crown is a dark core
covered with leaf tufts, a conifer a stack of serrated bough tiers with needle
sprays showing the trunk under the lowest boughs, a bare tree a forking limb,
the palm fronds of a rib with leaflets, the weeping tree strands hung from the
crown's rim, the berry bush low leaf masses with berries.

`bp_tree_05`, `15`, `16` and `bp_bush_44` were replaced by it (removed from
`world_props.TREES` and `BUSHES`; backup
`~/Desktop/Duskroot_Archive/2026-10-02_trees_05_15_16_bush_44_replaced/`).

```text
python3 tools/blender_pixel/props/tree_props.py build [--post-only] [--review-only] [--only id,id]
python3 tools/blender_pixel/props/contour_seat.py --ids wood_   # 51 sprites: 45 seated, 6 to check, 0 hang
```

Checked: the prop stage size check of the 17 models (2026-10-02, one turn
each): factor 1.01 for the fifteen trees and stumps, 1.04 and 1.05 for the two
berry bushes, all ok.

Not yet done: the cover checks of the berry bush and a look in the game (game
starts not released).

**Groves (forest composition, 2026-10-03, on `claude/reverent-stonebraker-7154da`,
merged into main 2026-10-03).** The woodland set's trees stand in stands with clearings between
them. Tooling: `tools/tile_pack/catalog.py` (`GROVES`, `GROVE_OCTAVES`,
`GROVE_EDGE`, `grove_threshold`) writes each biome's `groves`
`{cell_m, cover, threshold}` and the top-level `grove_field` into
`game/assets/registry/biome_props.json`; `game/tests/export_grove_scatter.gd`
dumps the scatter of a 5x3 chunk strip (seed 4242) headless, and
`tools/blender_pixel/props/grove_overview.py` renders `overview_<biome>.png`
from it with the real sprites. Groves are active only when
`WorldDescriptor.GENERATOR_VERSION >= 4` (dormant in main until the A4.8 branch
is merged; density stays as in the mockup, user 2026-10-03, looked at again once A4.8 is in). Decisions and mechanism:
[prop-and-ground-decisions.md](../../Documentation/domains/art-and-presentation/prop-and-ground-decisions.md#2026-10-03--forest-composition-groves-user-decisions).

```text
python3 tools/tile_pack/catalog.py   # rewrites biomes, groves and grove_field (keeps the registry's props)
Godot --headless --path game --script res://tests/export_grove_scatter.gd -- forest,grass
python3 tools/blender_pixel/props/grove_overview.py
```

The remaining GLB trees (`bp_tree_00..19` without 05, 15, 16) cannot be turned:
their models have a front only (relief models from image-to-3D), and turned
they show flat slabs and wrongly coloured backs. User decision 2026-10-02: they
stay as they are, unturned and mirrored at random by `world_props.py`;
variety in forests comes from the 17 self-modelled models with three turns each.

**Volcanic set: basalt and slag props for the ash fields (2026-10-03/04, review
pending, merged into main 2026-10-04).** Seven
self-modelled models (basalt column cluster tall and low, toppled columns with a
stump, slag boulder with embers, slag boulder cold, slag heap, spatter cone with
a glowing vent) in three turns each (0, 120, 240 degrees, never mirrored): 21
sprites `volc_*`, category rock, biome ash only. Set tool
`tools/blender_pixel/props/volcanic_props.py`, Blender side `volcanic_models.py`,
built on `model_kit.py` and `prop_sets.py` like the ruins and the woodland set.
Source `art/blender/props/volcanic/source/`; runtime
`game/assets/runtime/world/props/volcanic/` (21 sprites with normal maps, 9 glow
masks, `provenance.json`). Basalt takes Gaiathyr's FX tone (84, 82, 96, second
tone (70, 68, 82)) through the C+ hewn ramp and the ash cap. Embers (cracks in
the slag pattern, ember cores, the cone's vent floor) carry the flat colour
EMBER (255, 138, 40) and use the `glow` spec of `prop_sets.py` (`glow_mask`,
`glow_strength` 0.8); the spec's new option `"unlit": True` shows the glow faces
in their flat colour, unshaded (the crystal mask stays for flat key faces: a
first try with it left teal edge pixels). Columns and the cone are built from
below the ground and cut at it, slag lumps have their centres near the ground.
Colliders: column clusters and the cone have solids, the heap none, the others
the measured footprint. Scatter: the set replaces half of the ash fields' rocks
at unchanged density (volcanic weight 189 beside the rocks' and crystals' 190;
charred stumps 8 per turn, `tree_props.ASH_WEIGHT`). Yield (user 2026-10-04,
6c8e2e1c8): the prop spec key `matter` (catalogue field `matter`, validated with
`MaterialRegistry.buildable`, read by `MaterialRegistry.prop_yield` for category
rock) lets a prop yield another material than stone when dissolved; the nine
basalt entries carry `"matter": "basalt"`, slag and all other rocks yield stone.
Decisions:
[prop-and-ground-decisions.md](../../Documentation/domains/art-and-presentation/prop-and-ground-decisions.md#2026-10-03--basalt-and-slag-props-for-the-ash-fields-user-decisions).

```text
python3 tools/blender_pixel/props/volcanic_props.py build [--post-only] [--review-only] [--only id,id]
python3 tools/blender_pixel/props/contour_seat.py --ids volc_   # 21 sprites: 18 seated, 3 to check (the slag heap), 0 hang
```

**Old rocks in the ruins' stone tone (2026-10-04, commit 0205b69d0; merged into
main 2026-10-04; magic rocks and flame crystals below, commit 18dfb4be1, merged
into main 2026-10-04).** User decision on a mockup: "C: voller Ruinen-Ton". In the
biomes where the ruins are blue-grey, the old rocks (`bp_rock_*`) and the stone
of the snow crystal rocks (`bp_crystal_*_snow`) take the ruins' stone under the
caps in `world_props.RUIN_STONE_CAPS` ("moss", "swamp", "snow", and since the
magic rocks "magic"); under sand and bare they keep the game's stone tones, like
the ruins (`grey_caps`). `world_props.RUIN_STONE` (100, 114, 148) is the single source of
the ruins' stone colour (`ruin_props.STONE` takes it).
`world_props.ruin_stone_ramp` lets a grey rock material keep its luma and take
`RUIN_STONE`'s hue and saturation (plants and crystal glints keep their own
ramp); `world_props.cool_stone_ramp` is the light tone that keeps the cool hue
(moved from `prop_sets.hewn_ramp`, which now calls it; the ruins' ramps are
unchanged, checked on 5011 colours). Colour only: alpha, normal maps, crystal
masks, anchors and the registry stay, `provenance.json` hashes are updated (127
sprites). Build: `world_props.py build --only <all rock objects>` (a render of
all 51 rock models when no cached passes exist), then `--post-only`. Backup of
the old sprites: `~/Desktop/Duskroot_Archive/2026-10-04_rocks_before_recolour/`.
Magic rocks (2026-10-04, "Ja, mit violettem Moos", mockup
`artifacts/rock-recolour/mockup_rocks_magic_v1.png`, check picture
`artifacts/rock-recolour/built_rocks_magic.png`): the three rocks the magic
biome scatters (`MAGIC_ROCKS` = 02, 20, 25) and the ten crystal rocks get their
own sprites under the magic cap (`MAGIC_CAP`, `CRYSTAL_CAPS`): the ruins'
blue-grey stone with the ruins' violet moss cap (`CAPS["magic"]`, colour (98, 80,
163), cover 0.75). 13 new registry entries `bp_rock_{02,20,25}_magic` and
`bp_crystal_*_magic` (39 new sprite files incl. normal maps and crystal masks);
the 13 `*_bare` entries lose the magic biome; weights unchanged (magic rocks 6,
magic crystals 10; stone and ash 180 rocks + 10 crystals each); registry total
1120 props; seat check of the new sprites: none hangs. Flame crystals (user
2026-10-02, applied 2026-10-04): the nine bare crystal rocks with a mask carry
`crystal_elements` `ash: flame` (`BIOME_FORCE["ash"]`), so in the ash fields
their prisms are tinted and lit with the flame element. Crystals take their
biomes from `CAPS` like rocks (bare: stone; magic: magic; snow: snow). Partial
builds: a `--only` build that holds every prop of a category now writes fresh
weights for that category (before, a partial build always kept the old `biomes`
and `crystal_elements`). `RETIRED = [44]` excludes the old bush model 44
(removed 2026-10-02) from the job list, where a full build would have turned it
into a rock. Decisions:
[prop-and-ground-decisions.md](../../Documentation/domains/art-and-presentation/prop-and-ground-decisions.md#2026-10-04--old-rocks-in-the-ruins-stone-tone-user-decisions).

Checked without a game start: the catalogue loads headless (1107 props), the
seat check above. Not yet done (no game start released): the prop stage size
check, the cover check, the in-game look, the night glow.

### Element portals (2026-10-20/21, approved, not placed)

One portal per element as a dungeon entrance after the alpha release (user
2026-10-20; concept sheet r2 in
`~/Downloads/Inspo/ruins_monuments/element_portals_2026-10-20/` is the
reference). Each is the ruins' rune gate grown to about 5 × 4.75 m: two posts
with glyph panels, a lintel and a raised keystone on a two-step plinth, with
the element grown into the stone. Self-modelled in Blender, at most 20,000
triangles each (the user doubled the props' limit for them); the Meshy portal
pack is inspiration only. Earth and flame were the pilots (`7766d7db6`); all
eight were approved on 2026-10-21 (`f3893da05`, branch `feature/meshy-pipeline`).

| File | Role |
|---|---|
| `tools/blender_pixel/props/portal_props.py` | Set tool: prop table (one prop per element, two post colliders), decor patterns, the keystone symbols, the colour guard. Builds only `--review-only` until the placement package |
| `portal_models.py` | The portals' Blender models: plinth, posts, glyph panels, lintel, keystone, veil face and the element decor (veins, crystals, roots, moss, shells, icicles, snow, straw, vines, flowers); per element `LOOKS`, `TEXTURED`, `clusters()`, `glow_colours()` |
| `test_portal_props.py`, `test_prop_veil.py` | 13 checks without Blender: no element colour looks like a shader key, every element has its veil, decal and clusters, every textured part has a pattern, the symbols are the UI's at their size; the veil and decal steps of `prop_sets.py` |
| `art/blender/props/portals/source/` | `portals_split.glb` + `.json` (8 objects, 8,816 to 11,176 triangles) and the patterns in `tex/` |

The look (user decisions 2026-10-20/21):

- **Shaders do the element colour, in the prop's own sprite (one draw).** The
  posts' glyphs are clean mitred outlines in `prop_sets.KEY`, the crystal mask
  the prop shader tints. The opening is one face in `VEIL_KEY`: prop spec
  `veil` turns it into a `_veil.png` mask beside the sprite, and the sprite
  keeps `VEIL_FILL` there for the shader's animated veil.
- **The keystone carries the real UI element symbol**
  (`game/assets/runtime/ui/element_symbols/v1`, size `large`, the title book's
  detail), cut 1:1 into `tex/symbol_<element>.png`. Prop spec `decal`: faces in
  `DECAL_KEY` mark the place, `take_decal` neutralises the mark with a 2 px rim,
  and `paste_decal` pastes the image centred on it after the look; with
  `"glow": true` its pixels join the glow mask.
- **Dense, textured decor.** Stone, bark and leaf patterns per element
  (`TEXTURED`); the crystals take the basalt facet pattern. Only the veins glow
  flat (unlit, `_glow.png`); the crystals shine by the real light of the
  placement.
- **Colour guard.** `portal_props.key_like_colours` checks every pixel of
  every pattern against the shader keys, the decal key and the vein colours;
  a build stops on a clash (the first water blue lost its drips to `key_edge`).
- **C+ clusters per portal**: 4 stone tones, the element's own colours and 1
  for the symbol (spec key `clusters`), the star 2 more (`EXTRA_CLUSTERS`).
  Trap: median cut sorts brightness-normalised colours, so a dark violet-navy
  rock and violet crystals fall into one box; the star's rock is a neutral
  grey for that reason.

```text
python3 tools/blender_pixel/props/portal_props.py build --review-only
python3 -m unittest discover -s tools/blender_pixel/props -p "test_p*.py"
```

Sprites and the sheet go to `build/props/portals/review/` only. Open, each
the user's call: the placement in the game with the veil shader, the glyph
tint and a real light (hidden while it is off), and what a portal does.

### Fish palette (2026-10-23, models and clips approved, review only, not in the game)

User request 2026-10-23: a larger palette of fish with colour and shape variety for water life, self-modelled
in Blender, "no AI slop". Decided in three question rounds and the review (memory
`project_duskroot_fish_palette`): 13 kinds with 2-4 colour morphs each (30 morphs) for fresh water, caves and
the magic biome; sizes readable-exaggerated (small kinds 35 cm, middle 40-70 cm, large 1-1.5 m) at the
player's sprite density (0.0177 m per px); animated swimmers (stills first, then a stepped swim cycle in
eight directions with 6s-schema sheets); schools, jumpers and bottom fish planned in; fetched CC0 models
were reference only (`art/blender/SOURCE_MODELS.md`). After the first round looked "too normal, the Duskroot
touch is missing", the user picked direction D on a mock-up: like the new creatures, each kind is stylised
(signature exaggerated, never chibi) and carries ONE element built into the body as a material; only flame,
frost, sun, moon and star glow. The palette, its names and the clips were approved ("Freigegeben").

| Kind | Species | Element | Morphs (real variant) |
|---|---|---|---|
| Glutforelle | trout | flame | Schlacke (brown trout), Funkenband (rainbow), Goldglut (golden trout) |
| Schieferbarsch | perch | earth | Schiefer (perch), Sandstein (golden perch) |
| Frosthecht | pike | frost | Raureif (spotted), Eisband (barred), Gletscher (silver pike) |
| Moosrücken | carp | nature | Moos (wild), Steinspiegel (mirror), Herbstkoi (Kohaku), Goldlaub (Yamabuki) |
| Nebelwels | wels catfish | water | Tiefe (marbled), Nebel (leucistic) |
| Sonnensegel | grayling | sun | Abendrot (spawning male), Mittag (silver) |
| Mohnfeder | rudd | nature | Mohn (wild), Goldmohn (golden rudd) |
| Mondsteinstör | sterlet | moon | Nacht (grey), Mondbleich (albino) |
| Kieselgroppe | bullhead | earth | Bachkiesel (mottled), Kies (pale gravel) |
| Kristallsalmler | blind cave tetra | frost | Rosenquarz (pink), Perlquarz (pearl) |
| Tropfsteinschmerle | Danube cave loach | earth | Rosensinter (rose), Ockersinter (ochre) |
| Mondschleier | veiltail betta | moon | Nachtblau (royal blue), Mondweiß (platinum) |
| Sternlaterne | lanternfish | star | Nachthimmel (blue), Silberlicht (silver) |

| Part | What |
|---|---|
| Tools | `tools/blender_pixel/fish/`: `anatomy.py` (plain Python geometry: a loft of superellipse sections from the dorsal, ventral and width curves over the standard length; fins built from their rays, so a forked, rounded, sail or veil fin is the same code; eyes, barbels, growth rows), `species.py` (the 13 real anatomies: body depth, head length, fin positions as shares of SL), `duskroot.py` (the kinds: `stylise` = deeper body, thinner peduncle, longer fins, plus each kind's signature and element growths: slag, slate, ice crystals, moss, pebbles, moonstone scutes, dripstone, crystals in the cave tetra's orbits), `looks.py` (markings placed by anatomy: zones, spots with halos, bars, bands, koi patches, mottling, mirror scales, photophores, fin rays, rims, blotches), `morphs.py` (the morphs' flat colours; glow colours from `ElementMatrix.PALETTES`), `character.py` (the pipeline values of a morph: profile per size, toon light, bands, C+ settings; the energy band is the one tone named `glow`), `preview.py` (a quick clay or colour preview without Blender), `swim.py` (the clips as stepped key poses: each pose bends the rest mesh along the body axis by a travelling wave per swimming style, a C-bend, yaw, pitch and fanned pectorals; no armature), `render_blender.py` (Blender: flat colours as a corner colour attribute on `creature_material.build_material`, the profile's camera and light rig, toon frame + data pass per direction and pose; kinds of 1 m and more in `duskroot_pixel_creature_192`, the rest in `_128`, one density), `review.py` (the creatures' C+ post: `creature_cplus.Frame` and `Look` with the morph's colours as materials and cuts from the morph's own eight rest views, kept for its clips; the still sheets), `review_clips.py` (the clips' C+ post, a review export in the runtime layout packed by `creature_sheets.pack` into 6s sheets, the clip sheet, the GIFs and their page `clips.html`). The render driver writes only under `build/fish/` (it refuses any other `--out`) |
| Clips | the locomotion rule read for fish (user 2026-10-23): glide + stepped poses, as the Eisschnepfe flies: the body glides on at its pace, the poses change on the 100 ms beat. Every kind: `swim` (6 x 100 ms, loop), `sprint` (4 x 100 ms, loop), `hover` (4 x 200 ms, fanning pectorals), `swim_start`, `swim_stop`, `turn_left` / `turn_right` (45 degrees, 3 poses each), `snap`; the jumpers (Glutforelle, Sonnensegel, Mondschleier) `jump` with the phases takeoff, rise_hold, apex, fall_hold, entry (in place, the game lifts the body); the bottom fish (Nebelwels, Mondsteinstör, Kieselgroppe, Tropfsteinschmerle) `rest` (4 x 300 ms). Paces in body lengths per second per swimming style (`swim.Style`). All 30 morphs: 7,496 frames, one 6s page per morph |
| Commands | `Blender --background --factory-startup --python tools/blender_pixel/fish/render_blender.py -- --kind <kind> --out build/fish/raw [--morph <m>] [--clips]` (one kind per run; read the coord board before each), then `python3 tools/blender_pixel/fish/review.py post [<kind>] [--morph <m>]` and `... sheets`, then `python3 tools/blender_pixel/fish/review_clips.py <kind> [--morph <m> | --all-morphs]`; checks without Blender: `python3 -m unittest discover -s tools/blender_pixel/fish -p "test_fish.py"` |
| Output | `build/fish/pixel/<kind>/<morph>/` (rest frames and `clips/<clip>/<dir>_<i>.png`), `build/fish/export/<kind>/<morph>/` (`<clip>/<direction>/frame_NN.png`, `library.json` with timings, loops, paces, phases, turns; `sheets/page_0.png` + `sheets.json`), `build/fish/sheets/<kind>.png` (eight directions on a mid and a dark ground), `<kind>_clips.png`, `gif/<kind>_<clip>.gif`, `clips.html` and `overview.png` (every morph at game size beside the Rifthollow and the water plants) |
| Runtime export (F1, 2026-10-25) | `python3 tools/blender_pixel/fish/export_fish.py [<kind>...] [--source build/fish/export] [--version v1] [--out DIR]` writes `game/assets/runtime/creatures/fish_<kind>/<version>/` (the first morph) and `<version>_<morph>/` (the forms): the frames copied as they are, `library.json` schema 2 (`forms`, the pivot at the body's axis, `runtime.swim`, `glow`), `provenance.json` (sha256 of every frame and of the review library) and the 6s sheets (`creature_sheets.pack`); it refuses an existing folder (a new version instead) and a review library of another kind; `--out` is a trial. Then a Godot import and `creature_sheets.py fish_<kind> --version v1 --forms --pin-import` and `--check`. Backup of the source: `~/Desktop/Duskroot_Archive/2026-10-25_fish_review_export.zip` (sha256 `fec50dc9952c3fb8d29c61b02cf8fd3b3372414a23f0bd92b9fab083d3d5924e`, 7,496 frames). v1: 30 folders, every frame byte-identical to the review export, 0 sheet faults |
| Sheets released (F2b, 2026-10-25) | all 30 folders on the user's word after the window A/B `capture_sheet_compare.gd -- --kind=fish_<kind>` (every form, 336 shots identical; rows in `game/data/creatures/sheet_release.json`, `Documentation/plan/creatures.md` §8.1c) |
| Not done | spawning in water and schools as game logic (F3-F4), the real light of the glowing kinds and the underwater look (F5) |

### Speech and emote bubbles (2026-10-24, approved 2026-10-25, in the game as v1)

Plan and decisions: `Documentation/plan/speech-bubbles.md`. The look of a third-party reference sheet
(kept outside the repository, never copied) rebuilt as geometry in the HUD's colours.

| Part | State |
|---|---|
| Tools | `tools/blender_pixel/bubbles/`: `bubbles.json` (grid: 0.01 m per px, supersample 8; the HUD ramps per material; glyph parts, grow scales, loop frames; the emote bubble and the 9-slice template), `outlines.py` (plain Python geometry in px: outlines, tubes, the crystal mesh, `cells` for letters under 6 px that need whole-pixel strokes), `shapes.py` (Blender: a flat outline is a slab whose front edge a Bevel modifier rounds, so the silhouette stays the outline and sharp tips stay sharp; flat shading keeps one light along a straight edge), `render.py` (Blender: the shared render rig with the camera at elevation 0, the key turned to the upper left as the HUD's parts are lit, no rim light, no cast shadows; per piece an id pass and the shared data pass), `post.py` (majority material, tone from the light against a face looking at the camera, lone tones folded, `pixelpost.outer_outline`: near-black round glyphs, the light paper round the bubbles; the 9-slice cut with checks that its edges repeat and the tail ends in plain edge; the packed sheet + runtime manifest), `review.py` (the review sheet, composed as the game will: glyphs in the field, the 9-slice grown round Pixelify text in both languages, the interact key in the small bubble) |
| Command | `python3 tools/blender_pixel/bubbles/build.py [--only <glyph> ...] [--no-render]` (read the coord board first) |
| Output | `build/bubbles/raw/`, `frames/`, `sheet.png` + `manifest.json` (the runtime format), `review.png` |
| Game | Approved by the user 2026-10-25 on the review sheet: `game/assets/runtime/ui/bubbles/v1/` (`sheet.png`, `manifest.json`, `provenance.json` with the hashes), backup `~/Desktop/Duskroot_Archive/2026-10-25_speech_bubbles_v1/` (with `SHA256SUMS`). Read by `BubbleArt`; a change is a new reviewed version, never an overwrite of v1 |

### Title scene models (2026-10-15, built, unused)

The scene of the user's ChatGPT title mockup was rebuilt in Blender for more
depth (user 2026-10-15). The user set the models aside the same day, and the
title uses the snapped ChatGPT pictures instead. The models stay as assets
and nothing in the game loads them.

| File | Role |
|---|---|
| `tools/blender_pixel/props/title_props.py` | Set tool. It always builds `--review-only`: the models are no world props and get no catalogue entries. Holds the stone tones, the grass and roof patterns and the prop table; sprites go to `build/props/title/review/` |
| `title_models.py` | The altar (a rugged rim of hewn blocks with gaps, paving rings, a rune inlay in the key colour), five floating rune stones with glyphs, and two rock pillar clusters with rubble |
| `title_islands.py` | Two floating islands. Each has a grass slab over hanging basalt spikes (deepest under the middle, with runes on front spikes), conifers (`tree_models.conifer`, scaled down), cottages with lit windows, gates or a tower, and a streaked waterfall. The right island carries an aqueduct on piers that hang on rock clumps. Windows and water use unlit glow colours (`_glow.png`) |
| `art/blender/props/title/source/` | `title_split.glb` + `.json` (no triangle limit) and the pattern textures |

For these models `prop_sets.py` gained the spec key `clusters`: how many
colour ramps the C+ look keeps apart. `world_props.stylise` reads it from the
look; without the key nothing changes.

```text
python3 tools/blender_pixel/props/title_props.py build --review-only
```

### Title scene and menu codex v2 (2026-10-15, in the game)

The title is the user's ChatGPT mockup as real pixel art: a stone altar
with a rune circle under the closed codex, floating rune stones, floating
islands with ruins left and right (user 2026-10-15, "Passt so").

User 2026-10-16: the book no longer rests oblique and the altar is gone (its
part stays unused in the v1 export); the closed book hovers front-on and
rocks (menu codex export v3), the logo is larger (0.23 of the height).

| Part | State |
|---|---|
| Scene parts | `tools/title_scene/title_scene_parts.py` (sources in `tools/title_scene/sources/`, `--export` / `--check`; `tools/check.py` runs the check) → `game/assets/runtime/ui/title_scene/v1`: the parts and a `_mask` per part (R runes, G water, B windows); backup zip in `~/Desktop/Duskroot_Archive/`. One shared palette for all parts (weighted k-means in Lab: 26 body tones, a fixed cyan for the book's rune levels, warm windows, violet water ramps, one outline colour (5,9,24)); cells by the median of their middle, the magenta fringe dropped, low-contrast specks cleaned |
| Game | `TitleScene`: layers with stepped motion on the beat (stones bob, runes pulse with the book's glow, islands drift, waterfalls flow in `dr_ui_title_part.gdshader`); since 2026-10-16 without the altar, the book bobs 3 art px over 5 s; the title keeps 2 px per book pixel at 1080p |
| Cover | `cover_wreath.py`: the eight Ancients' element symbols in a bronze wreath round the refined crystal (engraved ring, rune circle), stone cracks from the crystal to each element and on to the border; dark slate `art/blender/ui/dusk_codex/slate/slate_dark_240x160.png` (variant B, chosen by the user); `codex.json` "2026-10-15 grade" puts slate, bronze and gilt in the scene's indigo. Sources before the rebuild: `~/Desktop/Duskroot_Archive/2026-10-15_dusk_codex_v1_sources/` |
| Menu codex export v2 | `game/assets/runtime/ui/dusk_codex_menu/v2`: the graded cover, the clips `rest_oblique` (the idle closed book in a 3/4 view) and `face` (turning it to the front before it opens); the menu variant's ribbon hangs short without its bead (`variants.menu.ribbon_hang` 2, `bead` false), so the open codex keeps 3 px per book pixel at 1080p. `CodexBook` v2: `show_rest()`, `resting()`, `open()` plays FACE first, `opening_seconds()`, `rest_box`, the altar's `underglow` |
| Menu codex export v3 | `game/assets/runtime/ui/dusk_codex_menu/v3` (user 2026-10-16): the clip `hover` replaces `rest_oblique` and `face` (both gone from `codex.json`; v2 keeps them): eight stepped poses over 5 s, 10° about the upright with 6° forward at the turns (`tilt` [pitch, roll, yaw]; yaw turns the book in the picture plane, roll shows the fore-edge, a negative pitch the lower page block), variant A of two; frames 0 and 4 face front, pixel-identical to `static_closed`, and the manifest lists them as `front_frames` (`export_menu.front_frames`). Every other clip is pixel-identical to v2. `CodexBook`: loads only the clips it plays (`PLAYED`), `show_rest()` hovers, `open()` first swings on to the next front pose a beat a pose (`steps_to_front()`); the altar's `underglow` is gone. Backup: `~/Desktop/Duskroot_Archive/2026-10-16_dusk_codex_menu_v3/` |
