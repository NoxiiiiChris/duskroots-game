---
name: duskroot-blender-sprites
description: Build or change Duskroot character, mob and animal sprite animations with the Blender pixel pipeline (3D master -> rig -> stepped Blender Actions -> 8-direction pixel render -> frames/strips/sheets -> Godot). Use for any new animation (punch, sit, sleep, attack, ...), any new character/mob/animal (Phase 2), pose/style tweaks, and their game integration.
---

# Duskroot Blender pixel sprites

Canonical specification: `docs/pipeline/DUSKROOT_BLENDER_PIXEL_PIPELINE.md` (never shorten or rewrite it).
Implementation state, decisions, commands and merge notes: `docs/pipeline/README.md`. Read both first.
Tools: `tools/blender_pixel/`. Reference implementation: `characters/rifthollow/` (the binding player).

## 0. Session start (always)

1. The pipeline is merged into `main` (2026-09-25). Work in `../Farming` (the main checkout). Another Claude session may develop the game there at the same time: for larger clip or creature work, create your own branch plus worktree (`git worktree add ../Farming-<topic> -b feature/<topic>`) and merge main into it before merging back. Never touch another session's uncommitted files.
2. Run `git status`, `git log --oneline -5` and `git worktree list`. Never rebase, reset, stash or restore foreign changes; stage only your own paths.
3. Blender: MCP (`mcp__Blender__*`) for authoring, CLI (`/Applications/Blender.app/Contents/MacOS/Blender --background`) for reproducible builds. Godot: `.tools/Godot.app/Contents/MacOS/Godot --path game ...` (in a worktree: `../Farming/.tools/...`). Never run a headless import in a checkout whose Godot editor is open; use the Godot MCP or a worktree instead.

## 1. The user decides, you ask

The user wants questions, not autonomous decisions, on anything visual or gameplay-relevant: pose style level, frame counts, directions, speeds, timing, which clips, environment attacks and their effects (section 4C), integration scope, archiving. Use AskUserQuestion with concrete options (plus a recommendation). Show results in the comparison page and the running game before calling anything done.

## 2. Binding animation style (user, 2026-09-25)

- Every exported frame is its own key pose. Keys are CONSTANT (stepped), at least 2 timeline frames apart at 24 fps (`actions.build_action` enforces CONSTANT).
- Durations on a 10 fps grid (multiples of 100 ms), so poses hold for 1–3 game frames. Clips play at 8–12 fps; no interpolated in-betweens.
- Exaggerated, readable silhouettes with negative space. The exaggeration comes from a per-animation `pose_style` in `character.json`, applied by `actions.stylize` (`arms`, `arm_out`, `stride`, `body`, `squash`). The Rifthollow uses "deutlich" (`arms` 1.5, `arm_out` 8, `stride` 1.4, `body` 1.3, `squash` 1.3) for walk and idle; everything else is neutral. When in doubt, render neutral, deutlich and stark and let the user pick (`build/variants/styles.json`).
- Few, clearly different, held poses beat smooth motion (jump: 9 poses; fall: 6; run: 6; walk: 8; idle: 6). Squash and stretch stay at 2–3 px.
- Airborne or held states are driven by game physics through `phases` metadata (jump: `ground`, `takeoff`, `rise_hold`, `apex`, `fall_hold`, `landing`, `step`; fall: `enter`, `hold`, `land_light`, `land_heavy`, `min_height`, `heavy_height`). Animate in place; the game moves the body.
- Clips stand on a natural **stance**, never on the rig's rest pose: a GLB's T- or A-pose exists for rigging only (user 2026-09-30, "a permanent T-pose looks ridiculous"). Pose helpers add the stance, so clip values are offsets from it; keep a one-pose `stance` clip as the review rest pose.
- Walking is planned, not keyed, and its poses are 100 ms each (section 4D); the Rifthollow's walk, run, wade and trudge are planned gaits too (`characters/rifthollow/gaits.py`, approved 2026-10-03), the old hand-keyed ones are deleted.
- Game playback: the player's gaits are played by `PlayerStride` (`game/scripts/gameplay/player_stride.gd`): it advances a pose when the body has covered the pose's way, and the figure steps with each pose (no fps cap, no cycle-metres playback). Landings plant the feet (no slide); steps are hopped, not teleported.
- **Locomotion quality rule (binding, user 2026-10-01/02, AGENTS.md):** everything that walks (every Ancient, mob and player character) meets it from its first version. Gaits are authored as functions of time and sampled at the world's 100 ms beat (`characters/sylvaroth/clips_move.py` is the reference: `Gait`, `walk_at`, start and stop clips through the gait's own mid-step pose); every gait has start and stop transitions; turns happen in steps so a foot never turns or slides on the ground; `character.json` sets `"travel": true` and the export carries the motion data (`feet_m`, `travel_m`; `creature_motion.py`). In the game the body moves only as far as the planted foot travels and each foot has its own ground contact (`ActorFeet`, `Footfalls`; `AncientActor` is the reference). A body that does not walk on feet (a hopping slime, a flier) still follows the beat, the transitions and the no-slide rule; ask the user how the rule reads for it.

## 3. Look (fixed by the user)

Profile `profiles/duskroot_pixel_192.json`: native 192×192 frame, anchor (96,144), camera elevation 25°, orthographic, 8 directions rendered from 3D (no mirroring), 2× supersample, majority downsample, 1-px thinned energy lines, 2-px dark inner outline, character palette `bands` in `character.json`. Energy lines are glow sources (the game shader `dr_character_white_glow.gdshader` with `rift_radius` 1 and `glow_radius` 3); they are not gloss. Markings are projected from the approved reference views (`reference_bake.py`, South wins).

## 4. Workflows

### A. New animation for an existing character
1. Add key poses in `characters/<char>/actions.py` (one pose per exported frame, keys ≥2 frames apart) and register the action in `ACTION_KEYS`.
2. Add the spec in `character.json` `animations`: `action`, `frame_start`/`frame_end`, `sample_frames` (= key frames), `fps` 10, `loop`, `frame_durations_ms` (10 fps grid), optional `pose_style`, `phases`, `frame_semantics`, `ground_cycle_m`, `frame_count_rationale`.
3. Rebuild the master: `Blender --background --python-expr "import runpy; ns=runpy.run_path('tools/blender_pixel/characters/<char>/build_master.py', run_name='x'); ns['build'](save=True)"`.
4. Render and QA: `python3 tools/blender_pixel/build.py <char> <anim> ...` (QA must pass). Review in `python3 tools/blender_pixel/compare.py` (launch config `sprite-compare`, port 8765).
5. Ask the user for approval, then integrate (section 5).
If the new clip is an attack, a special or any action that reaches into the surroundings, ask whether it gets an environment attack with effects (section 4C) before building it (mandatory for Ancients).

### B0. Queued rebuilds: Slime (done 2026-09-26) and Moosling (user decision 2026-09-25)
- **Slime v3 is the worked example for mobs**: `characters/slime/` (GLB import, blob rig, `actions.py` with `_p()` poses, `character.json` `game` blocks and `palette_ramp`), `creature_compare.py` (`compare.py --creature <id>`, launch config `sprite-compare-slime` on port 8766 serves the worktree), `creature_export.py` (library.json schema 2), `dr_creature_palette_ramp.gdshader`. Details in docs/pipeline/README.md "Slime v3".
- Both are rebuilt with this pipeline. Binding design reference: their current runtime idle frames, **South canonical**. Hash-locked copies with provenance: `game/assets/references/creatures/slime_v2_idle/` (8 views, 96×96, pivot 48,72) and `.../moosling_v3_idle/` (4 views, 112×112, pivot 56,102). The previous approach (runtime assets, mob scripts, slime lab, Moosling integration contract) is archived as reference in `~/Desktop/Duskroot_Archive/2026-09-25_slime_moosling_reference.zip` (sha256 `6a5f41bf…`).
- The old runtime files **stay in the game until each rebuild is integrated**; only then remove them (external backup already exists).
- Their gameplay contracts live in code and must be preserved or consciously changed with the user: Slime `slime_motion.gd`/`slime_brain.gd` (`library.json`: `timing_ms`, `height_px`, `movement_weights`, attack `events` timing), Moosling `moosling.gd` (companion, 4 directions). Read them before planning clips.
- Ask first: directions (Slime 8 today, Moosling 4), frame size and pivot (keep the current values or move to the pipeline standard), clip list per mob (Slime: idle, walk, attack, death; Moosling: idle, walk), style level per clip, and whether the Slime keeps its tint shader (`body_tint`, eye glow).

### B. New character, mob or animal (Phase 2)
1. Ask first: reference images (South is canonical), size, directions (player 8; mobs so far 4, see Moosling), clip list, frame counts, style level, gameplay role, and **environment attacks with effects** (section 4C): always part of an Ancient; for the player, mobs and animals ask which clips get them.
2. A GLB creature uses the shared creature kit (`creature_master.py` + `creature_material.py` + `creature_rig.py`, see `docs/pipeline/README.md`): `character.json`, a thin `build_master.py` that calls `creature_master.main`, `actions.py` (copy `characters/glutkaefer/`). A hand-built body copies the structure of `characters/rifthollow/`. Every builder takes scene, texture, colour, ramp, IK-pole, rig-finishing and weight helpers from `master_common.py` instead of copying them. Keep the shared modules unchanged (`blender_render_rig`, `pixelpost`, `sheets`, `qa`, `build`, `compare`); a change to `master_common` or the creature kit needs a pixel-identity check of every approved character that uses it.
3. Gates in this order, each shown to the user: clay and pixel turnaround next to the reference (model gate), rig stress poses, static 8-direction sheet, then each animation.
4. From its first version a new creature meets both binding rules of AGENTS.md: the locomotion quality rule (section 2) and the world contact rule (section 5). Plan its gaits, start/stop clips, turns and its abilities' blows with the clip list in step 1; neither is a later rework.

### C. Environment attacks with self-modelled effects (FX layer, user 2026-09-30)
A fixed, optional pipeline component: **mandatory for every Ancient**, and for the player, mobs and animals the workflow asks (sections 4A/4B) which clips get one. Worked example: `characters/sylvaroth/` (root spikes, shockwave, thorn and spore volley, swipe trails, leaf swirls, emerge mound).
1. Effects are **modelled in Blender**, never painted or AI-generated, and designed in detail from **triangles** (user 2026-09-30): the creature's `fx.py` builds `FxModel`s with the generators in `fx_meshes.py` (materials in `fx_materials.py`) (`root_spike`, `shock_ring`, `energy_ring`, `earth_mound`, `faceted_rock`, `thorn`, `spore`, `leaf`, `slash_blade`, plus `tube` and `icosphere`), toon-lit on flat `character.json` `fx_bands` colours or in the exact energy band (the game's glow source), in the `<prefix>_FX` collection parented to the direction root. Look for references first (stylized game VFX) and keep **5–10k triangles per effect group** (`fx_triangles`; `creature_fx.check_budget` fails the build outside).
2. **What is torn out of the ground wears the ground** (user 2026-09-30, "sensibly and correctly"): soil clumps, slabs, crack rings, mounds and debris use `creature_fx.ground_material` — the game's terrain textures (`<set>_top.png` on faces that faced up at rest, `<set>_side.png` on the others), sampled like `terrain_texel.gdshaderinc` (32 texels per game metre, screen-aligned, depth squashed): torn-out chunks at their own rest position (the texture sticks to them as they move), ground that stays in place (`FxModel.live_parts`, e.g. a widening crack ring or a heaving mound) where it is. The creature's own parts (bark, leaves, glow) keep their materials. Clips with such parts set `fx_ground: true`; the review renders every `fx_ground.preview_sets` set; in the game the ground under the attack is sampled (sprite phase).
3. **Rig an effect when its motion needs it** (user 2026-09-30): give the `FxModel` bones (a chain for spikes, roots, leaves and swipe trails, one bone per piece for slabs); each bone owns its geometry part, bones sharing a part split it by inverse distance. The armature is the animated object, its mesh follows. Rigid chunks (rocks, thorns, spores) stay unrigged.
4. Clip poses carry an `_fx` part (`{object: {"loc", "rot", "scale", "bones": {bone: channels}}}`, direction-root space, scale 0 = hidden); `creature_actions.split_fx` separates it and `creature_fx.build_fx_actions` keys one stepped action per object (`<Action>__<object>`, bones included). List a clip's objects in its `character.json` spec `fx`; `ground_mask: true` holds out everything below the ground (bodies emerging, spikes rising).
5. `blender_render_rig.render_character` renders a second **FX pass** per frame into `<anim>_fx/` on a canvas `fx_canvas_scale` times the frame (same texel density, the character frame centred), every body mesh as holdout, so the figure still covers what is behind it. The manifest carries `fx` (`frames`, `canvas_scale`, `frame_offset`).
6. **The FX layer wears look C+**, the binding prop look (user 2026-09-30: "die Pixelart-Texturierung wie den Duskroot-Stil"): set `character.json` `data_pass: true` (each frame also renders the Raw data pass: toon light input, 16-bit view depth) and a `cplus` block (`clusters`, `ground_cuts`, `line_jump_px`, `deep_jump_px`, `foot_px`, `ground_px`, `ground_part_px`), run `creature_cplus.py derive <id> --write` on the rendered stance, and post with `creature_layers.post_character`. Ground-torn parts keep the exact terrain texel colours (flat ground stays the ground's colour), parts at the ground stand in it without outline, the effect's outline and the body's contour follow who is in front. The body's look is the user's pick: offer `style_variants` (each with a `post`: creature standard, C+, chunky), render all three, then keep the chosen one as `style` `post` and drop the variants (Sylvaroth: C+).
7. Review with the character composited under its FX layer (`ancients_preview.py` for the Ancients: pixel sprites, look selector). Open for the sprite phase: FX sheets and export and the game shader (glow, element tint, the real ground under the attack).

### D. Locomotion: everything that walks (binding quality standard, user 2026-10-01/02)
The rule (AGENTS.md "Locomotion quality rule"): every figure that walks moves at the world's 100 ms beat with gaits authored as **functions of time**, has start and stop transitions, turns in steps so a foot never turns or slides on the ground, exports its motion data with the sprites, and in the game its feet stay planted with each foot its own ground contact. References: Sylvaroth (hand-written gait functions, `characters/sylvaroth/clips_move.py`) and the **Moosling (worked example for mobs, approved 2026-10-02)**: `characters/moosling/gaits.py`, `poses.py`, `game/scripts/entities/mobs/moosling.gd`; for a physics-driven figure (the player, which no `GaitWalker` leads) the **Rifthollow (approved 2026-10-03)**: `characters/rifthollow/gaits.py`, `game/scripts/gameplay/player_stride.gd`. Details: docs/pipeline/README.md "Planned locomotion".

**Never hand-key a walking pose.** Plan it with `creature_gait.py` (pure Python, any leg count): planted feet hold by construction, and `gaits.check()` proves it.

1. **Ask first, with concrete numbers** (AskUserQuestion): the gaits and their paces (today's speeds stay unless the user changes them), poses per cycle (offer two variants in the review when unsure), which gait changes get their own clip, how it turns on the spot (steps, a hop, both and when), the step sound (every foot or by distance), and for a figure that does not simply walk (hopper, flier, galloper, rammer) how the rule is read for it. Already decided for all mobs (user 2026-10-02): the body **steps on with each pose** (no gliding); every gait gets start, stop after either strike, gait-change clips and curve clips to both sides; standing turns in 45 degree steps; in motion the facing changes only at a foot's strike, 45 degrees per step. **Ask per figure** whether it stands on one pivot in every direction (the Moosling does; user 2026-10-02: not a standard, each figure is asked).
2. **Back up** the master and the runtime version before touching them (dated, outside `game/`, sha256 noted). Take the prop-stage baseline (`capture_prop_stage.gd -- creatures --tag=<before>`).
3. **`characters/<id>/gaits.py`** (copy the Moosling's): `Gait` data per gait, `CLIPS` (`<gait>`, `_start`, `_stop_l/_r`, `_left_l/_r`, `_right_l/_r`, `<a>_to_<b>_l/_r`, `turn_left/right`, optional `turn_hop`, `stance`), `pose_at`, `travel`, `specs`, `runtime`, `check`. `poses.py` holds the pose helpers; hand-keyed clips (idle, gestures) stay in `actions.py` untouched. Then `python3 tools/blender_pixel/gait_specs.py <id>` (writes the clip specs and the gait table into character.json; refuses while `check()` reports a fault).
4. Rebuild the master, render every clip (`build.py`, QA must pass), export a **new runtime version** (`creature_export.py <id> --version vN+1`; never overwrite the approved one). Prove with a hash compare that the clips that were not meant to change are identical to the old version.
5. **Game:** the mob's mind only says where it wants to go in which gait; `GaitWalker` plays the gait table and returns the body's travel per pose change, `ActorContact` moves it, `ActorFeet` lands each foot (`planted_m` from `runtime.foot_planted_m`, `step_gap_m` for the step sound), `GaitMotion.ground_centre` places the feet under the sprite. Join the group `GaitWalker.GROUP`. Look ahead for lava by `walker.stop_reach(gait)`. No private copy of any of this.
6. **Review:** `python3 tools/blender_pixel/gait_review.py <id>` (old beside new through a character.json `gait_review` block; launch config `gait-review`, port 8772), `capture_gait_review.gd -- strides|contact|scenario creature=<id>`, the prop stage against the baseline, and the Animation Lab (F6, tab "Gangarten") for the user's own look. Open choices are built switchable and decided by the user.
7. **After the approval, in the same package:** delete the old runtime version (backup verified), the losing variants and their switches, the `gait_review` block; update docs/pipeline/README.md, the plan, the roadmap and the memory.

Quality gates (all must hold before the review):
- `gaits.check()` clean: no slide inside a clip, none where two clips meet or a loop closes, stops end on the rest spots.
- Exported data: with `travel_m` / `travel_side_m` applied, a planted foot (`up` 0) of `feet_m` drifts at most 0.1 mm in every clip.
- Every locomotion pose is 100 ms, keys CONSTANT; the paces measured in the game match the gaits (`scenario`).
- The scenario run shows only planned clips: start, loop, curve, change, stop, turn; no clip is cut off outside a strike pose.
- Standing figures unchanged where nothing was meant to change (prop stage diff; the player's pulsing glow differs by one channel step at night).

Lessons (Rifthollow, the player):
- A physics-driven body cannot follow a `GaitWalker`: advance poses by the body's way along the figure's way (`PlayerStride`); the beat is then direction-dependent, so plan it for the diagonals.
- Plan stops out of every pose, turns out of every pose with the way turning at once and the body following (`veer`), and starts matched to the physics' acceleration (`beat_m`: a start's poses are taken in the middle of their beats).
- Measure on the master after resetting the rig (`creature_motion`), check the exported data for planted drift, and check the review page's rows (`gait_review` `_row_drift`).
- Two poses in a row with a foot on the ground at two different spots read as a slide even when the plan steps between them: sample stops so the closing foot shows in the air.
- Short legs: limit the reach and drop the hips (no stretched leg; `gaits.py` `_hip_drop`, `check()` refuses a pose out of reach).
- An action that keys only some bones inherits the clip before when measured or rendered without a reset.

Lessons (Moosling pilot):
- A pose helper must never hand out a shared dict: a stance dict mutated by one clip leaked into every later clip (the head kept turning through the turn clips). Return new dicts; let the code review probe it.
- The per-direction pivot of the first rebuilds (`pivot_by_direction`, the rest frame's lowest row) shifts the sprite 3 to 8 px against the feet data and makes a foot jump at every turn. A walking figure uses the one `pivot` and the exported `ground_anchor`.
- Planned feet stand at exactly 0 and swing at 8 mm or more at a key pose: set `runtime.foot_planted_m` tight (0.002), or a low swing counts as a footfall.
- A flight gait (stance below half the cycle) needs `reach`; a fast gait's stop runs out over more steps (`brake_travel: False`); a change into a slower gait with a longer stance may not fit (`change_fits`). A gait pair without its own change clip goes through stop and start.
- Body and way turn together in a curve, about the planted foot; a foot only turns in the air. The body walks along its facing's axis in the game, so the way wanted only picks the facing.
- `SpriteAnimationSystem.MAX_SEQUENCE_CLIPS` is 512: clips x directions must stay below (Moosling: 51 x 8); share one library and one SpriteFrames per mob kind (static), they are read-only.
- A changed input invalidates its review: clips re-rendered after a fix are shown to the user again, even after an approval.
- zsh does not split `$CLIPS`: use `${=CLIPS}` when passing a clip list to `build.py`.

## 5. Game integration

- **Player** (registry path): `python3 tools/blender_pixel/godot_export.py <char> --version v1 [--activate]` writes `game/assets/runtime/characters/<char>/<version>/` plus provenance with sha256 and the registry entry (`clip_phases`) and, for planned gaits, `motion.json` (`feet_m`, `travel_m`, `travel_side_m`, `lead_m`, `beat_m`, the runtime gait table; it refuses data in which a planted foot drifts more than 0.5 mm; the Rifthollow is at v2). It keeps `.import` files and UIDs stable. Then run a Godot import (editor closed, or in a worktree) and commit the new `.png.import` files.
- **Mobs and animals** use their own `library.json` loader (`game/assets/runtime/creatures/<id>/vN/`, see `moosling.gd` and `slime_motion.gd`: `frame_size`, `pivot`, `directions`, `timing_ms`). Export with `python3 tools/blender_pixel/creature_export.py <id> --version vN` (clips = animations with a `game` block; frames, library.json, provenance). Ask about directions and replacing versus adding assets first.
- World lighting (user 2026-09-26): lit mob/animal/prop sprites are lit like the ground (include `game/art/shaders/lighting/dr_lighting_sprite_world.gdshaderinc` in the creature shader, or `WorldSpriteLight.attach(sprite)` for plain full-colour sprites). Never `SpriteBase3D.shaded = true` (camera-facing normal = dark, grey sprites); `test_art_ui` guards it. Verify in game at noon and night with `tests/capture_moosling_review.gd` as the pattern.
- **World contact rule (binding, user 2026-10-01/02, AGENTS.md; `Documentation/plan/creatures.md` §8.2, `docs/pipeline/README.md` "World contact of every mob" and "Abilities act on the world"):** no creature brings its own copy of these. Its body stands in the world through `ActorContact` (ground also under rift edits, steps hopped, drops fallen, wading, trudging and lava by the player's rules, `knock` for knockback, `leave` when it dies, its real radius for terrain edits); strides, landings and footfalls are shown and heard through `Footfalls`; every ability is a blow through `WorldImpacts` (`FragmentMob.strike`, or `character.json` `abilities` per clip and pose for an Ancient, dealt by `AncientBlows`); a fighter implements `take_hit(amount, from, element, push, attacker)`, a peaceful creature `knocked(from, push)`. A blow at the player is held while another creature stands in it and the creature then circles to a free side (`BlowHold`); a creature hit by anyone but the player flinches and resumes (`flinch_resume`).
- Missing clips must fail closed in the game (see punch, sit and sleep in `player.gd`) until they are authored.

## 6. Verification

- Pipeline QA runs on every build (`build.py`). Godot suites run individually (`--script res://tests/<suite>.gd`). `tools/check.py` is the full suite (green since 2026-09-28); if it fails, compare against the last main commit before blaming your change.
- Launch the game for the user: `../Farming/.tools/Godot.app/Contents/MacOS/Godot --path game` (run in the background).

## 7. Gotchas

- MCP forbids `read_factory_settings`; `master_common.reset_scene()` clears data instead. MCP saves fail while a transform is active in the UI; use the CLI build.
- Build outputs live in `build/` (git-ignored). `build.py` clears the stale frames of each animation; `--post-only` reuses raw renders.
- IK_FOOT local +Y points forward; bone rolls are aligned (local Z forward on limbs).
- FX need the body meshes in the `<prefix>_GEO` collection (the holdout pass finds them there) and every FX object keyed in a clip listed in that clip's `fx` (build_fx_actions fails otherwise).
- Never duplicate constants: colours in `character.json` `bands`, render values in the profile, phases in `character.json`.
- Before every commit: `git status`, stage only your paths, and check that nothing from `../Farming` leaks in.
