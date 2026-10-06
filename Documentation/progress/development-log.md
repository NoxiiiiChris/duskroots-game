# Development log

## 2026-10-04 — Locomotion rework: Fadenfuchs

Branch `claude/great-mclaren-a7a115` (not yet merged into main); approved by the
user 2026-10-04 on the review pages. Third figure of the locomotion rework
package (after the Moosling and the Rifthollow) and the first four-legged mob.
Next: the Kiesel-Molch, in a fresh session, then Glutkäfer, Eisschnepfe, Slime.

- User decisions (each asked with options): walk 0.3 m/s (four-beat, 8 poses;
  the curious approach walks at it too, before 0.24), a new trot of 1.0 m/s
  (diagonal pairs, 4 poses; wander legs of 3 m or more, later the companion's
  follow), the gallop of the flight at 2.6 m/s (6 poses); on the spot it turns
  in steps when calm and with a hop when in a hurry; one pivot for every
  direction; its own step sound every 0.3 m of the way, a print, dust or splash
  with every paw; the juvenile walks the same clips at 70 % of the pace (before
  85 %); the pounce clip stays and the game moves the body pose by pose in its
  three air poses (0.9 m), never toward lava.
- 40 planned clips, 173 poses, all at 100 ms: starts, stops after either exit
  strike, curves, gait changes walk-trot, trot-flee and walk-flee, step turns of
  45 degrees (diagonal pairs), the hop turn.
- Tail: the user found it stiff; it now runs a wave from root to tip (5 bones
  stay, 8 showed no difference) in every gait and in the nine keyed clips (idle,
  curious, sit, sleep, jump, fall, pounce, attack, tame), re-rendered and
  approved again.
- Runtime `game/assets/runtime/creatures/fadenfuchs/v2` and `v2_juvenile` (49
  clips, 1920 frames each); v1 removed from the repo; backups in
  `~/Desktop/Duskroot_Archive/` (`2026-10-04_fadenfuchs_master_before_locomotion.blend`,
  `2026-10-04_fadenfuchs_v1_runtime.zip`, sha256 `079740349d3d785bf3579345bdd65a7218fb5aafde7198608eefe9695c1aad30`).
- Game: `fadenfuchs.gd` walks by `GaitWalker` with `ActorContact` and
  `ActorFeet` (per-paw contact); the speed constants and the per-direction pivot
  are removed. New headless test `game/tests/test_fadenfuchs_gaits.gd` (adult and
  juvenile) passes.
- Shared tools: `creature_gait.py` gained `change(join=)` and a lead phase for
  many-legged gait changes (the planned motions of Moosling, Rifthollow and
  Gaiathyr unchanged, fingerprint checked); `creature_rig.ik_misses`;
  `creature_export` scales a size variant's paces and foot radius; a stale
  duplicated block was removed from `gait_review.py`.
- Verification limits: by user decision 2026-10-04 no Godot window in this
  package (no prop-stage baseline, no captures). Open for the user's play test:
  the walk in the generated world, the trot on wander legs, the pounce's stepped
  leap, the hop turn out of a rest, landings on steps, the one pivot against the
  old standing position. Details in
  `docs/pipeline/README.md` "Fadenfuchs (runtime v2".
- Open question to the user (audio, asked, not decided): own sounds for the
  fox's hop turn and its gallop (today its step sound by distance and the
  surface's footfall per paw).

## 2026-10-04 — Rifthollow: 6-pose gaits and a figure drawn on the body (runtime v4)

The user found the 4-pose walk and run jerky in the game and asked for 6 poses
at the same 100 ms beat. Both were built switchable (`walk6`, `run6`,
`trudge6` beside the 4-pose gaits, runtime v3, `PlayerStride.six_poses`); it
still read as jerky with the figure stepping with each pose, because the camera
follows the body and a figure standing still per pose reads as a camera that
jumps (19 cm per pose walking, 39 cm running). A second switch
(`PlayerStride.glide`) drew the figure on the body; the user played the game
three times (4 poses stepping, 6 poses stepping, 6 poses gliding) and approved
the last ("Ruckeln ist weg - 6 Posen. Passt jetzt alles."). The losers were
then deleted.

- Final state: walk, run and trudge 6 poses a cycle (the wade keeps its 6);
  walk 153 ms on the ground and 147 ms afloat a step, run 75 and 225 ms, wade
  278 and 22 ms at 1.045 m/s, trudge 180 and 120 ms at 1.615 m/s; the steps on
  the ground are as long as before (`REACH` 0.125 master m). 69 planned clips,
  143 poses; a change out of the sprint lasts at most two beats
  (`SPRINT_CHANGE`).
- Accepted by the user: on the screen a planted foot slides by the pose's way
  within a pose (up to 19 cm walking, 39 cm running). The feet's ground contact
  (prints, dust, splash, step sound) still falls on the planned spots:
  `PlayerStride` keeps a ground spot that moves on by each pose's planned way
  (`_anchor`, `foot_spots()`); `PlayerStride.offset()` is removed. For mobs the
  body still steps on with each pose.
- Runtime v4: 2360 frames, 856 directional clips (111 clips),
  `MAX_SEQUENCE_CLIPS` 1024; v1, v2 and v3 removed from the repo (backups with
  sha256 in `~/Desktop/Duskroot_Archive/`: v2 runtime zip, the master before
  six poses, v3 runtime zip, the master with 4 and 6 poses). Deleted: the 4-pose
  gaits, both switches, the Animation Lab tab "Gangarten", the temporary names.
- Checked: `gaits.check()` clean for all 69 clips; the final clips plan
  identically to the 6-pose clips played in v3; all 2360 frames bit-identical
  to v3; the export's drift check and the review page's row check pass;
  headless import without script errors; two Sonnet code reviews (no bug).
  Not seen deliberately: trudging on snow, the swim gait's rest.
- Lesson: a figure the camera follows must be drawn on the body; see the skill
  `duskroot-blender-sprites` section 4D.

## 2026-10-04 — Gaiathyr phase 3: documented as complete, Nerevyth handed over

Branch `claude/bold-cartwright-02d7b3`; documentation only, no code, no asset
and no sound changed.

- Gaiathyr is complete as the second Ancient: the state table and his section
  in `docs/pipeline/README.md`, `art/blender/ancients/README.md`, plan §14.6 /
  §14.7, the roadmap's Ancients lane, the project state and the document layer
  say so. The canon row already names him a colossus on fists and feet
  (two-armed, user 2026-10-02); no four-armed statement is left outside the
  user's verbatim briefing, which carries the exception at its top.
- Open points recorded, nothing changed (user 2026-10-04): the export's 127 MB
  in git, the capture tools sized for Sylvaroth (adapted with Nerevyth),
  `ancient_actor.gd` at 590 lines (split with the next addition), heavy-step
  variants per surface, his fight (test values).
- Audio check: no new sound events.
- Nerevyth (water, serpentine leviathan without legs) is handed to a fresh
  session for its phase 1.

## 2026-10-04 — Gaiathyr phase 2: game integration and sounds (merged into main)

Built on branch `claude/peaceful-shaw-dea9e4` (commits `4cbf35963` integration,
`dc2f32fe8` sounds); merged into main on 2026-10-04 with the user's OK.

- Runtime export `creature_export.py gaiathyr --version v1 --layers` into
  `game/assets/runtime/ancients/gaiathyr/v1/` (schema 3): 968 strips for the 39 clips, body 384 px, FX canvas 768 px, five ground sets, `feet_m` for
  four limbs, `travel_m` for the 16 gait clips and `tectonic_leap`. Made from the
  reviewed phase-1 pixel frames (26,200, unchanged; the master's sha256 equals
  main's), nothing re-rendered. Strips are saved as palette PNGs with identical
  pixels when they have at most 256 colours (verified): 127 MB instead of 398 MB.
  Sylvaroth's v2 export is untouched.
- `AncientActor` (590 lines): `VERSIONS` and `data_root(id)`; `runtime.feet` per
  limb (radius, shadow, weight, step sound) through `ActorFeet.shape`; a limb's
  step sound where it lands; a walk's turn picks the widest turn clip that fits
  (no facing snap for Gaiathyr); `runtime.travel_clips` (the leap carries him
  about 4.05 m). Stage: `--stage=ancient --ancient=gaiathyr`.
- User decisions 2026-10-04: runtime values confirmed on the captures (glow and
  light "passt so"); fists weight 10, feet 7; the session's proposal for the test
  values of all blows accepted; dents only for the slam, the leap and the boulder
  throw; rock shell and chest drum both act (push, no damage). Sounds: "stone
  with a deep voice"; 24 events `sfx_cr_gaia_*`, 84 takes (steps 4, voice 5, the
  rest 3 variations), all signed off and imported (catalogue 299 events).
- Checked: a headless scratch check on the stage (deleted afterwards), 0 faults
  (spawn from v1, four contacts 10/10/7/7, every gait walked in three directions,
  turns, blows, dents accepted by the terrain authority, leap, flinch / stagger /
  no reaction in the rock shell, cues, Sylvaroth unchanged); size check
  Gaiathyr 5.80 m (target 6), Sylvaroth 6.58 m as before; stage captures (sheets,
  strides, contact, blows). `tools/check.py` not run. Sonnet code review: no bugs,
  two small fixes applied.
- Stage glade (user decision 2026-10-04): the test stage's prop-free glade depends
  on the Ancient (`AncientStage.CLEARINGS_M`: Gaiathyr 11 m, every other Ancient
  `CLEARING_M` 6.5 m; `App.developer_ancient` names it, `--ancient=<id>` or a
  script before `open_world(null)`); checked headless: he walks 9 m east without
  a stop.
- Open then (phase 3 is done, see the entry above): `ancient_actor.gd` is at
  590 lines (split with the next addition); the export weighs 127 MB in git.

## 2026-10-03 — Locomotion rework: Rifthollow

Branch `claude/practical-vaughan-4f0ada`, built 2026-10-02/03; approved by the
user 2026-10-03 (commit `54157882`, Sonnet code review before it), merged into
main 2026-10-04. Second figure of the
locomotion rework package (after the Moosling); the player's character now
meets the locomotion quality rule. Next: the Fadenfuchs, in a fresh session.

- User decisions: paces stay (walk 1.9, run 3.9 m/s; physics, movement and
  input untouched). The legs are short (hip to ankle 0.36 game m): every
  planned gait strikes at most 0.125 master m ahead of the rest spot and the
  hips drop until each leg reaches its foot (no true walk at 1.9 m/s, a float
  of about 50 ms between two steps). Picked in the game, losers deleted: walk 4
  poses (over 6), run 4 poses (over 6), trudge follows the walk, wade 6 poses,
  the figure steps with each pose (over gliding), turns of 90 degrees or more
  are a hop (over step turns). Stops out of every loop pose, turns by an octant
  out of every loop pose (the way turns at once, the body yaw follows until the
  next strike), 24 gait-change clips (all ordered pairs of walk, run, wade,
  trudge), the approved sprint skids `run_stop` and `run_turn` unchanged, a
  step sound and print, dust and splash at every foot's strike.
- Pipeline: `creature_gait.py` gained `settle`, `veer` and the `course`
  parameter of `_plan` (the Moosling's planned poses byte-identical); new
  `characters/rifthollow/gaits.py`; `pose_kit.py` holds the pure pose helpers;
  `creature_motion.py` resets the rig before measuring each clip;
  `godot_export.py` exports the planned clips and `motion.json`;
  `character.json` gained `game_frame_metres`, `rig_setup.legs` and `runtime`;
  `gait_review.py` builds the player's page. Replaced keyed clips deleted with
  their pose code: walk, run, wade, trudge, walk_start, walk_stop, run_start,
  run_to_walk, turn.
- Runtime v2: 65 planned clips, 104 poses, 2048 frames, 824 directional clips
  (`SpriteAnimationSystem.MAX_SEQUENCE_CLIPS` 1536); v1 removed from the repo.
- Game: new `PlayerStride` (advances poses by the body's way; turns,
  transitions and the stall tracking moved here from `PlayerClips`, which keeps
  the overlays), `ActorFeet` on the player, shared player frames warmed up
  while the title shows, `FootstepDust` keeps landings, water entry, idle
  ripples and swim strokes; removed `MAX_LOCOMOTION_FPS`,
  `FPS_CAPPED_LOCOMOTION`, `LOCOMOTION_STATES`, the cycle-metres playback and
  the registry's walk, run, wade and trudge cycle metres and
  `walkAnimationRate`.
- Validated: in the game a standing foot stays within 4 mm walking straight, in
  stops, turns on the spot and the hop; 29 mm per step on diagonals; at most
  50 mm in a 45 degree turn; wading seen in the generated world; 42 approved
  keyed clips bit-identical to v1; prop stage identical to the baseline (night:
  only the player's glow). Details in
  `Project_Knowledge/project-state/history/2026-10-06/06-validation-status.md`.
- Open: the Fadenfuchs next; trudging and the swim gait's rest not seen in the
  game yet (the user's play test); known limits: a standing foot moves 29 mm per step on diagonals.
## 2026-10-03 — Gaiathyr phase 1 approved and merged

The user approved Gaiathyr's phase 1 (the 39 clips, the look) and kept the
start and stop lengths as built (slow 2.4 s, walk 1.8 s, march 1.0 / 1.2 s,
charge 0.8 / 1.2 s: they follow from the planted limbs) and the chest core from
the chest and face seams. Merged into main.

- Pixel review of every clip before the hand-over: the dust clouds read as pale
  rocks, so the C+ post draws dust soft (no outline, no deep tone, no inner
  lines) in a tone that keeps the ground's colour (earth-brown on grass, white
  on snow, sand on desert); the boulder flew past the FX canvas in the side
  views and now lands 3.5 m master (about 8 m) ahead.
- `ancients_preview.py` posts only the clips whose pixel frames are older than
  their renders (`--post` posts all), so a re-render of a few clips no longer
  posts all 39 again.
- A second Sonnet review of these changes; Sylvaroth's C+ post is identical
  with the changed `creature_cplus.py` (224 frames).
- Next: phase 2 in its own session (runtime export, `AncientActor` on the test
  stage, ground contact, blows with test values, sounds).

## 2026-10-02 — Gaiathyr phase 1: Blender master, clips, FX layer, pixel look

Branch `claude/amazing-neumann-ff3c25`; the second Ancient's phase 1
(Blender master, clips, FX layer, pixel look, review page). State at the time:
not merged, awaiting the user's review, not in the game (approved and merged
2026-10-03, on the test stage since 2026-10-04, see the entries above).

- Source finding and user decisions: the source GLB is not four-armed but a
  colossus on fists and feet (two huge arms, two short pillar legs, no lower
  utility arms); the user decided that it stays two-armed as delivered (the
  briefing's four-armed rig does not apply). 6 m to the crystal tip in the
  knuckle stance, sprite density 0.030, body and FX look C+. Knuckle-walker with
  four ground contacts: a four-beat footfall (slow 0.45, walk 0.9, march 1.8
  m/s) and a gallop for the charge (4.2 m/s). Glow: amber veins, chest core and
  crystals. Every clip at the world's 100 ms beat from the start, idle and
  attacks too. Modelled angular dust clouds in the ground's colours.
- FX polygon limit lifted (user): Blender-rendered effects have no polygon
  limit, but are built efficiently; this replaces the 5-10k triangles per
  effect group of 2026-09-30 for new work (Sylvaroth keeps his budget in his
  character.json).
- Master and clips: own rig with all four limbs on IK (fists are ground
  contacts like the feet), 39 clips / 882 poses (gaits with starts and stops,
  turns of 45 and 90 degrees, emerge, submerge, stagger, hit_react, calm, rock
  shell, tectonic leap, resonance awaken, slam, fist combo, basalt pillars,
  boulder throw, crystal volley, roar, chest drum); code in
  `tools/blender_pixel/characters/gaiathyr/`, master in
  `art/blender/ancients/gaiathyr/`, profile `duskroot_pixel_creature_384.json`.
  Review page: `ancients_preview.py --only gaiathyr --jobs 5`.
- Shared code: new `clip_motion.py` (curves, FX motions, pose merging, lifted
  out of Sylvaroth's modules, which import it) and `creature_limbs.py` (limbs
  on IK controls swung free, with a reach check); `creature_gait.py` gains
  `clip_faults`, `step_turn` groups and `rounds`, `stop(cycles=)`,
  `start(join=True)`; `fx_meshes.py` new generators; `creature_cplus.py` dust
  tone by ground set; `ancients_preview.py --jobs N`. Sylvaroth's rebuilt master
  and keys and the Moosling's 48 planned clips are identical to before.
- Validated: planner self-check clean, a planted limb drifts at most 0.09 mm in
  all 17 travel clips, reach check passes for all 882 poses, Sonnet code review
  fixed before the review (details in
  `Project_Knowledge/project-state/history/2026-10-06/06-validation-status.md`).
- Open: the user's review of the clips, the start and stop lengths to confirm
  (the 1.0 to 1.5 s first proposed is not reachable for the slow stride and the
  walk), the merge; then phase 2 in its own session (runtime export,
  `AncientActor` on the test stage, ground contact, blows with test values,
  sounds).

## 2026-10-02 — Locomotion rework: foundation and Moosling

Branch `claude/charming-yalow-d31da3`, commit `76d1353b`; approved by the user
2026-10-02. The locomotion rework package (Rifthollow, Slime, Moosling,
Fadenfuchs, Glutkäfer, Eisschnepfe, Kiesel-Molch) is now worked figure by
figure, each in its own session with its own questions, review and approval.
Order: shared foundation + Moosling (done), then Rifthollow, Fadenfuchs,
Kiesel-Molch, Glutkäfer, Eisschnepfe, Slime (open).

- Foundation: step planner `tools/blender_pixel/creature_gait.py` (gaits as
  functions of time, planted feet by construction, self-checks), `gait_specs.py`,
  `creature_export.py` schema 2 with motion data (`feet_m`, `travel_m`, gait
  table), `gait_review.py` (browser review page); in the game `GaitMotion`,
  `GaitWalker`, `ActorFeet` extended for small mobs, `ActorContact.lava_ahead`,
  Animation Lab tab "Gangarten", `capture_gait_review.gd`.
- User decisions for all figures: start and stop clips, gait-change and curve
  clips to both sides, standing turns in 45 degree steps, facing changes only
  at a foot's strike, the body steps on with each pose, one pivot per figure,
  review by compare page plus stride strips, open choices switchable (losers
  deleted), step sound of small mobs per figure, both planted-feet variants
  for the Rifthollow behind a developer switch.
- Moosling v4 (v3 removed; backups in `~/Desktop/Duskroot_Archive/`): four
  gaits at the old speeds, 6-pose waddle, step sound every 0.3 m, hop turn when
  in a hurry, new companion distances (3.2 / 2.0 / 4.5 m), 48 planned
  locomotion clips; near lava it only waddles and stops at the edge.
- Validated: planner self-check clean, planted foot drift at most 0.1 mm,
  scenario run in the real game, prop stage identical to the baseline, Sonnet
  code review fixed before the commit (details in
  `Project_Knowledge/project-state/history/2026-10-06/06-validation-status.md`).
- Open: Rifthollow next (own session); known limits: a gait pair without its
  own change clip goes through stop and start (Moosling: trot to flee), a way
  less than about 30 degrees off the facing does not curve, the mobs not
  reworked yet keep their per-direction pivot until their turn.

## 2026-09-30 — Archive follow-up: the Codex-era rest, carried-over rules

User decisions after the plan restructure (same branch, second package):

- Archived as well: the Architecture v2 matrix, the Codex-era changelog,
  milestone, validation and session-handoff logs (`archive/progress/`), the
  R0-R4 evidence (`archive/rebaseline/`), two Codex prompts, the Codex test
  strategy (`Tests/README.md` -> `archive/Tests-README.md`) and the 15
  per-domain `milestones.md` files (`archive/domains/`); the project-state
  pages 01, 02, 04, 05, 07 and 08 moved to
  `Project_Knowledge/project-state/history/2026-09-23/` (new index there).
  Relative links were rebased; every archived document carries an
  "Archived 2026-09-30" banner (the project-state pages the usual "Moved
  here" note); active pages call the archived R4 contract "Archived
  contract and evidence". The unreferenced root `idle_south_spritesheet.png` was
  deleted. `asset-pipeline/` stays (the registry is still read at runtime).
- Kept with their precedence banner (user): the master prompt, the technical
  design paper and the AI development contract.
- Carried over from the archive (user): the Godot licence and third-party
  notices ship with every exported build (A9 exit criterion in the
  roadmap); the engineering "never" rules on saves and approved assets,
  float32 world addresses and topology rerolls are in `AGENTS.md`.
- `tools/check.py`: the naming audit now excludes only the archived
  execution record; the other exclusions were dead.

## 2026-09-30 — Plan restructure: roadmap, plan files, archive

User decisions in four question rounds (branch `claude/keen-margulis-6512f6`):

- The single-file alpha plan became the roadmap `Documentation/alpha-plan.md`,
  generated from `Documentation/roadmap/roadmap.json` by
  `tools/roadmap/build_roadmap.py` (its `--check` runs in `tools/check.py`).
  The decisions and specifications moved into `Documentation/plan/*.md` with
  their section numbers; the old plan is
  `Documentation/archive/alpha-plan-2026-09-30.md`.
- `~/Desktop/Duskroot-Roadmap.html` shows the roadmap to the user and keeps
  the user's notes, saved into the file itself; `--notes` prints them.
- Order: A4.8 (with the former A4.6 caves as part 4), A4.9 magic and ash,
  A5, A5.5, A6, A7, A7.5, A8.5 visual finish, A9 closed Playtest (private
  builds, Spring 2027), the final performance test, the alpha release (Steam
  Playtest app, store page, AI disclosure, Valve review). The resonance
  system and the avatars follow the alpha release; the tracks run as lanes.
- Clean-up: eleven retired Codex-era, Sprite-Fusion and prompt documents
  moved to `Documentation/archive/` (index `archive/README.md`, relative
  links rebased); M0-M8 is no longer used; the routers were rewritten; the
  three Codex-era documents that `tools/check.py` requires carry a precedence
  banner; archived prompts leave the typography filename rule and the
  archived execution record stays excluded from the naming audit; the
  project-state pages were split into current pages and `history/2026-09-23/`.
  The A5.5 decisions came from their planning branch into `plan/qol.md` §15.3.
  The Desktop page refuses to save over a newer rebuild (build stamp) and
  shows notes whose stage, phase or track is gone.

## 2026-10-01 — Rifthollow movement batch: gaits, status, death, respawn, swim

Built on `feature/rifthollow-movement` (commits `0db900d4`, `dbe8c1e9`,
`74dc160f`, `c9f261c4`, merge of main `7ffabfe2`); tested and approved by
the user and merged into `main` on 2026-10-01.
Nine clips through the Blender pixel pipeline (`actions_body.py`): wade,
wade idle, trudge, stagger, knockback (deutlich), death and respawn
(neutral), swim and swim idle. The user rejected two first versions: the
death now falls onto the back instead of curling up, and the swim is a prone
breaststroke with the body under water visible (tinted) instead of an
upright dog-paddle cut at the waterline. Swim clips render every frame whole
and once more with a holdout water surface; `pixelpost.submerge()` tints
what lies under it. Game: `WorldGait` (gaits and speed factors, trudging at
85 %), `Player.read_ground`, gait clips in `PlayerClips`, `PlayerFate`
(death, ordered pixel dissolve in the sprite shader, respawn on the
session's timer), `PlayerBodyFx`, stagger stars and knockback dust in
`StatusFeedback`, splashes, rings and chunks in `FootstepDust`,
`PlayerAirPoses` split out of `player.gd` (1119 -> 1083 lines), the gait
logic out of `generated_world.gd`. Five sound events (17 takes) imported
directly on the user's decision. Verified with
`game/tests/capture_rifthollow_clips.gd -- body` in the generated world
(wade, trudge, stagger, knockback, death, dissolve, respawn; no script
errors); every older runtime frame stayed bit-identical. Sonnet reviewed the
diff; the accepted findings (a death in a scripted state never respawned,
the stepped fade did not show, presentation wrote the facing, files over 600
lines grew) are fixed. Scheduled by the user the same day (roadmap,
creatures track): cliff drops with fall damage in A4.8, the movement package
(swimming, ledge pull-up, glide) after the A4.8 merge and before A5, the
respawn screen with a timer in A5, the pull-up and glide unlocks in A6.

## 2026-09-30 — Rifthollow animation package: 31 clips and their integration

Built on `feature/rifthollow-anims` (commits `5d691fd7`, `0404b5fe`,
`caaefa11`, `44cdd840`, merge `9ec6b35c`), merged into `main` 2026-09-30.
Blender pixel pipeline: 31 new Rifthollow clips (turn, run turn, walk/run
start and stop, run-to-walk, strike right/left, six idle variants, channel,
hurt, interact, wave, ground/rest/edge/chair sits) in
`tools/blender_pixel/characters/rifthollow/` (`actions_moves.py`,
`actions_life.py`, `actions_sit.py` on the shared `pose_kit.py`); the user
picked the style per group on the clip review page (`clip_review.py`): turn,
run turn and all sits neutral, everything else deutlich. 304 directional
clips, 1184 frames; the 11 older clips stayed bit-identical; backup
`~/Desktop/Duskroot_Archive/2026-09-30_rifthollow_before_new_clips.zip`.
Game: `PlayerClips` (turn, transitions, idle variants with rain, snow/night,
desert and evening context, gestures, channel pose), `PlayerSeat` (sit key
C / pad Y, rest, edge sit, chair at E), `PlayerStrike` (two-hit combo;
the rift tool's slash and hit fire at the contact frame). The dead punch path
(`start_punch`, `attack_started`/`attack_ended`, the `MobDirector` punch hit)
and the dead player `sleeping` state were removed;
`SpriteAnimationSystem.MAX_SEQUENCE_CLIPS` went from 128 to 512. Sounds: 32
events / 96 takes (sit, rise and skid per surface, chair, stretch, shiver;
yawn reuses `sfx_vox_yawn`), hook `Player.body_sound(kind)`. User test fixes:
stopping after a walk no longer keeps a slow walk clip, the wave hand sits
beside the head, the edge sit works on mountain cliffs. Wave has key V only
(pad binding later). Physics, movement and input are unchanged. Details:
[docs/pipeline/README.md](../../docs/pipeline/README.md#rifthollow-clips-2026-09-30-integrated).

## 2026-09-30 — Terrain job queue: evicted chunks drop their waiting jobs

Bug fix on `fix/terrain-job-eviction` (from `main` `6d7c8a5e`; the merge
awaits the user's approval). The main-thread job queue of `GeneratedWorld`
kept a chunk's waiting jobs after the chunk was evicted. When the queue
lagged behind fast hops, a later floor, sides or prop job received the
freed chunk body ("Lambda capture ... was freed", then script errors in
`TerrainPresenter.attach_floor`/`attach_sides`), and a waiting "visual" job
built a body for a chunk the streaming runtime no longer tracked; when that
chunk was requested again, the stale body failed the token check and the
world fell back to the bootstrap floor with "Stale collision completion"
(the unexplained A4.7 note). Now every queued job names its chunk
(`queue_job(name, chunk, job, first)`) and `_detach` drops the evicted
chunk's waiting jobs together with the state of a dropped edit swap
(`_swapping`, `_edit_started`), the pattern `GroundCoverField.forget`
already used for cover builds. The body guards in the staging, swap and
prop jobs went as dead code; `_collect_rebuilds` checks that the body still
exists before it uses it. Staging order, collision readiness, physics,
movement and input are unchanged. Verification:
[validation status](../../Project_Knowledge/project-state/history/2026-10-06/06-validation-status.md).

## 2026-09-30 — Performance deferred to the final test before the alpha release

A4.7 was merged into `main` on 2026-09-30 (`c68c8cdc`); its phase-end check
read 18-21 ms per frame (60 fps missed). A performance session then measured
the frame (no game change): a 1280x800 window renders 1280x800 pixels on both
screens (the A4.7 figure of ~7 M pixels came from an enlarged window), the
frame time does not depend on the resolution, the shadow atlas size dominates
the shadow cost, and the main thread waits most of each frame in the GL
renderer's timestamp query. The user then deferred performance: no performance
checks during development (frame rate, edit latency, world start), one final
performance test between the closed Playtest of A9 and the alpha release
(CLAUDE.md §4 rule 5, alpha-plan §11); the 10 s start fail-safe in the code
stays active. With that the user closed A4.7; A4.8 Depth and water follows
directly. Findings, method and levers: [performance.md](performance.md).

## 2026-09-30 — A4.7 phase end, stone moss and water rework

Work packages on `claude/intelligent-rhodes-d40d41` (not merged; `main` merged
into it as `5ac3ebde`): `98b7122d` (generator version 7 / world descriptor 3,
stream traces never climb out of hollows, new headless test
`test_terrain_v6.gd`, `tools/check.py` rebuilt lean), `9bb5c66b` (stone moss:
the ground-cover session's world moss field unchanged, painted as low stepped
mounds on a moss-free rock tile), `de0b88f9` (after the user's water review:
all water at lake level is the lake's and streams fall into it, beds under
the water per biome, falls as wide as their water, lakes in the streams'
style, ground cover off bare ground and pool fronts) and `12c50c40` (the prop
tussock rule kept for the pool-front clearing). Verified: `test_terrain_v6`
41/41, world start ~4.1 s, mesher near mouths and falls 113-223 ms per chunk
(debug build), cover cost about +1-2 ms per 8 m quadrant; the user approved the
moss ("Passt so") and the water ("Sieht gut aus"). Decided in user interviews
for later phases (none built, all after the A4.7 merge): water behaviour when
editing, A4.8 Depth (gorges, craters, mountain lakes, depth up to 16 m) and
one package for the magic and ash biomes. Remaining: the performance check on
a quiet machine, then the user's merge approval. Details:
[alpha-a47-terrain.md](alpha-a47-terrain.md).

## 2026-09-29 — A4.7 mountains, ledges, landmarks and connected water

Two work packages on `claude/intelligent-rhodes-d40d41` (not merged):
`d6b4b362` (taller, more frequent and varied mountains with passes and rock
stairs, ledges/overhangs, rock needles and mesas; edit limit 48 m) and
`eeb117e9` (streams end in dug basins, plunge pools, waterfall curtain and
spray, faint night shimmer; end ponds removed). Details:
[alpha-a47-terrain.md](alpha-a47-terrain.md). Both had a Sonnet review;
phase-end items (test, `check.py`, performance check, merge) remain open.

## 2026-09-23 — Item-8 direction-batch correction

The user clarified the provider workflow: generate the complete native
eight-view `direction-set` batch, retain all eight raw outputs, and later
integrate only the four cardinal views. The adapter now accepts the documented
single-input/no-prompt request and keeps direction labels unverified until
visual assignment. The character skills and shared pipeline contracts now
distinguish provider output from integration selection. No paid generation,
asset, registry, promotion, Godot or R4 operation occurred. Item 9 remains the
sole `NEXT`.

## 2026-09-23 — Sprite-Fusion migration item 8

Added one central `tools/sprite_fusion/` development adapter using the current
official `POST /generate` JSON/SSE contract. Offline dry-run is the default;
the explicit live path is implemented but was not invoked. Official
`direction-set` returns eight views and is blocked for the four-cardinal
project target. Existing safe-ID, atomic JSON and PNG checks are reused;
output staging is isolated from registry, promotion and Godot runtime. No
asset, credit, provider, secret configuration or R4 operation occurred. Item 9
is the sole `NEXT`.

## 2026-09-22 — Sprite-Fusion migration item 7

Migrated the four existing character/variant/QA/integration skill entries,
shared animation contract, job templates and pipeline routing to a future
complete-reference, North/South/East/West Sprite-Fusion workflow. The existing
eight-view foundation, scripts, schemas and approvals remain hash-bound legacy
evidence; no prior approval transfers to future outputs. Documented the gated
future world-asset skill contract in the existing 0/500 programme. Per-clip
motion-derived frame count, timing, phases and loop; technical QA, individual
visual review, human approval, exact hashes, external backup, promotion and
rollback remain required. No asset, runtime, registry, import, UID, save,
provider or adapter was changed. Item 8 is the sole `NEXT`.

## 2026-09-21 — Sprite-Fusion migration item 6

Mapped the accepted Sprite-Fusion presentation target into the existing
M0–M8, R4 and W0–W3 plan/status surfaces without creating a second roadmap or
promoting any milestone. R4 retains its deterministic data, admission,
lifecycle, streaming, collision, traversal, persistence and safe-spawn
contracts; W0–W3 remain `Planned` at 0/500 and item 18 retains provider
migration ownership.

Recorded the binding four-cardinal future output contract (`N/S/E/W`) while
preserving normalized diagonal movement and the active `quality_v5`
eight-direction files. Also recorded the user-approved isolated-work boundary
for R4 repair/verification: no concurrent shared-checkout or canonical-surface
writes, serialized integration, and the post-Graphics-1 correction first. No
runtime, source, provider, skill, adapter, asset, registry, import, UID or save
implementation changed. Item 7 is the sole `NEXT`.

## 2026-09-20 — Sprite-Fusion migration item 5

Repaired the active contradictions classified by inventory rows `DOC-04`,
`DOC-05`, `DOC-06`, `DOC-10` and `DOC-13`. Core briefs, R3 diagnostic
boundaries, domain current-state/milestone wording, animation export rules and
art/test routes now use the binding 2D-sprite-driven spatial 2.5D terminology.
Legacy PixelLab/GPT Image and Blender/GLB material is labelled retained
implementation, migration input or diagnostic/reference evidence rather than
target authority. No historical log/snapshot, runtime, source, asset, skill,
adapter, registry, import, UID or provider operation changed. Item 6 is `NEXT`.

## 2026-09-20 — Sprite-Fusion migration item 4

Completed the evidence-backed repository-wide
[KEEP/MIGRATE/REPAIR/DELETE inventory](../archive/rebaseline/sprite-fusion-migration-inventory-2026-09-20.md).
It traces concrete documentation, runtime/presentation symbols, provider and
asset paths, skills, adapters, registries, imports and UIDs. Visible 3D
production remnants are separated from valid Node3D/world-space, height,
collision, navigation, lighting, camera and invisible-proxy infrastructure.
No classified repair, migration, deletion, implementation, reimport or API
operation occurred. Item 5 is `NEXT`.

## 2026-09-20 — Sprite-Fusion migration item 3

Recorded the binding 2D-sprite-driven 2.5D/Paper-Mario-like presentation in the
existing global architecture and domain decision hierarchy. Sprite Fusion is
central where applicable; static assets do not gain a blanket eight-direction
requirement. Node3D/world space and other invisible spatial systems remain
valid technical infrastructure. True visible 3D is non-default and requires a
later concrete documented technical exception. No runtime, asset, skill,
adapter, registry, provider/API or promotion change was made. Item 4 is `NEXT`.

## 2026-09-20 — Sprite-Fusion migration item 2

Persisted the supplied specification unchanged as
`Documentation/sprite-fusion-migration.md` and linked that canonical file from
`AGENTS.md`, `Documentation/README.md` and
`Project_Knowledge/project-state/README.md`. The existing clean-world checklist
now marks item 2 complete and item 3 `NEXT`. No architecture decision, runtime,
asset, skill, adapter, provider, registry or API implementation was performed.

## 2026-09-20 — Sprite-Fusion migration item 1

Reconciled the checkout after the interrupted R4 visible-slice task. The
opt-in nine-chunk technical source is retained, but its failed focused and
graphical evidence plus missing aggregate keep R3/R4 `Partially Implemented`.
Normal startup remains `BootstrapWorld`; no generated production world is
claimed. Active `duskroot_default`/`quality_v5`, the registry and the complete
normal Idle/South Rifthollow reference are hash-frozen in the
[migration baseline](../archive/rebaseline/sprite-fusion-migration-baseline-2026-09-20.md).

The existing clean-world plan now owns one 20-item chronological migration
checklist; item 1 is complete and item 2 is next. No runtime, asset, provider,
skill or API implementation changed. Future animation production must choose
individual frame counts and durations from each motion; only explicit user
counts override that rule.

## 2026-09-12 — Documentation-only Entity/Mob rebaseline

Canonical design and execution documents now agree on the shared Entity model,
PlayerEntity element state, Moosling M4, Slime M6, visible R4 slice and bounded
validation/session process. Runtime implementation remains `Planned`; no source,
scene, asset, import or save mutation occurred. Next writer must implement the
R4 visible world slice before Entity/Mob activation.

## 2026-09-12 — Request Envelope v1 completed bounded checkpoint

Isolated immutable typed Envelope exact5/7/4 preserves the complete Ledger and
generator snapshots and emits only started tickets in lexical order. Canonical
seed/config/world/generator/ticket/coordinate binding and full-field reconstruction;
no new generation execution or worker/production/save effect. Private local Ledger
validation explicitly accepted: immediate-step semantics, not historical origin,
wire deserialization, authenticity or authority. Public bootstrap/Epoch1 comparison;
full test replays require complete input histories. Synthetic epochs prove only
local validity. Freeze17 leaves every earlier contract/source/test/UID/golden intact.

Oracle1 PASS46 chains/258 full snapshots/638 requests+2synthetic epoch fixtures.
Import1 session30134 Exit0/3.464s. Focused1 terminal Exit0/0.542s was compile FAIL;
93/0 partial count is NOT PASS. Original source/log preserved. Coordinator approved
ONLY one Dictionary annotation and Focused2: session59778 Exit0,5,922/0 PASS7.541s.
Audit1 session78758 Exit1 was external helper false positive: direct-call scan
missed sort_custom(_ticket_before). Original verifier/tooltrace retained; no
redirected Audit1 log existed, exported excerpt is explicitly a tooltrace excerpt.
Coordinator approved ONLY callable-reference counting plus Audit2, Exit0/3.575s.
No source/test/UID/runner/golden repair for this audit. Actual pre-aggregate hashes
and verifier PASS were written BEFORE runUTC20:08:25. No unconditional continuation
after failed audit, no fabricated pre-run evidence or unauthorized retry.

Exactly ONE Aggregate1 session82313 Exit0: **136,420 Godot /27 Python PASS**,
29.393s Python/430.585s whole run; import/Asset Lab smoke PASS.
New Envelope5,922/0 and frozen Ledger6,840/0 included;90s/Suite unchanged.
Source unchanged since Focused2 and throughout aggregate.25,998 current entries;
25,993/25,994 old entries unchanged, only runner+1 suite and4 new source/test/UIDs,
zero deletions.74 tracked R4 hashes=73 source/test/UID plus separately audited runner.
17 frozen contracts,69 old algorithm/source/test/UID hashes,37 acceptance rows
and Shell decisions/eight phase suffixes preserved. No production caller or
proven dead code removed. WORLD-008 and all earlier failures stay open/retained.

R3/R4 remain partial; HEIGHT-01/LIGHT-01 FAIL, fullGEN-01/03,TERRAIN-02,ART-03
NOT_RUN. Checker4/receiver24 deferred; world art Planned0/500,MooslingM4.
All Shell runtime after acceptedR4/M2, multiplayerM7,hardware/exportM8.
No R3 graphics/animation/asset/physics/input/camera/Save work. Aggregate and static
PASS do not establish visual/traversal/streaming/save/multiplayer/hardware/export
or human acceptance. Per-file recovery only against newer legitimate work.
Checkpoint: `/Users/christiandreger/Desktop/Duskroot_Backups/r4-request-envelope-v1-20260912-215509/`.

Coordinator changed the next package after Goalclosure and BEFORE successor
creation in response to the user request for visible progress. The isolated
Result-Batch micro-successor is superseded; NONE was created. Exactly one next
read-only task: Duskroots R4 – sichtbarer Welt-Vertical-Slice. Plan the coherent
Seed/Config/Envelope -> bounded synchronous generation -> validated results ->
existing ChunkManager admission/lifecycle -> WorldRoot -> visible deterministic
terrain -> player starts on a loaded area. Necessary data contracts are internal
parts of this one slice, not further one-contract session endpoints. First
read-only Decision Point BEFORE Goal/files/tests: exact runtime/fail-closed
admission/budgets/threading/render bridge/spawn-readiness/tests/performance/rollback.
Freeze18; no inventory/houses/NPCs/mobs/assets/save/multiplayer/Shell-menu/WORLD-008
incidental fix or R3 overtesting. External archival AFTER completed FINAL and
fresh release remain prerequisites. This writer performs no runtime integration.
[Complete contract and retained attempts](../archive/rebaseline/R4-chunk-generation-request-envelope-v1.md).

## 2026-09-12 — Request Envelope v1 focused checkpoint

Exact5/7/4 Envelope/generator/request schema; immutable copies, canonical uint64
seed, complete unchanged Ledger, started-only lexical rows and request SHA256.
Public generator identity reconstruction only; no new generation execution.
Accepted private LOCAL Ledger-step validation, no history/authenticity/wire claim.
Independent oracle46 chains/258 complete snapshots/638 requests+2synthetic epochs.
Import1 Exit0/3.464s. Focused1 Exit0/0.542s was FAIL due to source Variant-inference
compile error;93/0 partial count is not PASS. Original source/log retained.
Coordinator authorized exact one-line Dictionary annotation and only Focused2:
5,922 checks/0 failures,Exit0/7.541s. No golden change or unauthorized retry.
True preflight/pre-import/pre-focus/pre-focus2 manifests retained outside game.
Fresh preservation25,998 source entries,17 frozen contracts,69 old source hashes;
only old runner+1 suite and4 new source/test/UIDs.37 acceptance rows and Shell
preserved. WORLD-008 remains open; no R3 graphics/animation/runtime/save impact.
Aggregate NOT_RUN pending separately successful terminal pre-Aggregate audit.
Goal active through terminal checkpoint; no FINAL or Goalcompletion claimed here.
[Contract and retained attempts](../archive/rebaseline/R4-chunk-generation-request-envelope-v1.md).

## 2026-09-12 — Immutable Request Ledger v1 completed

Ledger-v1 pure data implementation and bounded local reconstruction PASS.
Focused1 6,840/0 in5.155s; exactly Aggregate1 Exit0:130,498 Godot/27Python PASS,
29.296s Python/420.829s entire run;90s/Suite unchanged.29 complete independent
chains/241 steps plus2 synthetic epoch fixtures. No Godot failure/retry.
All16 old contracts and old algorithms/goldens/UIDs unchanged; only runner+1
and4 new source/test/UIDs.37 acceptance rows/Shell/animation preserved.
Oracle1 coverage FAIL plus authorized one-fixture Oracle2 PASS, and preparatory
runner-hash audit FAIL plus honest during-aggregate checkpoint are retained;
no pre-aggregate manifest claimed. No runtime/authority/persistence integration.
WORLD-008 and R3 deferral remain open. Next only coordinator-selected request
Envelope-v1 after this terminal Goal checkpoint and external single-writer gates.
[Complete contract, attempts and evidence](../archive/rebaseline/R4-chunk-request-ledger-v1.md).

## 2026-09-12 — Immutable Request Ledger v1 focused checkpoint

Pure typed12-field bootstrap/advance with stable kept tickets, epochs1..2147483647,
current declarative events and one nonrecursive previous checkpoint. Full public
reconstruction of both Streaming sources and current partitions; accepted LOCAL
provenance boundary, no authenticity/history replay/wire/save/authority claim.
Active subset requests, max_live_chunks bound; started-only jobs_per_frame.
29 independent full Integer/SHA256 chains,241 steps plus2 synthetic epoch fixtures.
Import1 session91510 Exit0/3.241s; Focused1 session49464 Exit0:
6,840 checks/0 failures in5.155s. Exactly Aggregate1 session35685 now pending;
unchanged90s/Suite. No Godot failure or retry. Oracle1 Exit1 (missing resolved_evicted
coverage) retained; coordinator allowed only Teleport resident(0,0)->(1,0) and
Oracle2. Oracle2 PASS:8 prior-active -> resident/resolved/evict cases, all counters
positive. Original oracle/goldens/error and exact correction retained externally.
All16 earlier R4 contracts/sources/UIDs/goldens frozen; only old source change is
runner+1 suite and4 new source/test/UIDs. WORLD-008 remains open and untouched.
37 acceptance rows/R3 deferral/animation/Shell/production/save boundaries unchanged.
Checkpoint: `/Users/christiandreger/Desktop/Duskroot_Backups/r4-request-ledger-v1-20260912-213306/`.
No aggregate result, FINAL or Goalcompletion is claimed in this focused entry.
[Contract](../archive/rebaseline/R4-chunk-request-ledger-v1.md).

## 2026-09-12 — Request Transition Plan v1 completed bounded checkpoint

Implemented pure non-chainable10-field comparison over one validated Batch and
one current StreamingPlan. Equal world/config identity AND full typstrict config;
resolved/keep/cancel lexical, new/deferred by current-center numeric Batch priority.
Only new requests consume jobs_per_frame; no global in-flight-capacity claim.
Both complete sources retained, fully reconstructed through public APIs;
invalid sources/partitions/provenance fail closed and deep isolation is tested.
299 independent complete Integer/SHA256 fixtures:294 valid/5 incompatible.
Coverage includes104 keep+new-over-budget cases,76 resolved-but-evicted cases,
38 resolved-outside-required retained cases,5 cases with all3 old partitions,
all jobs1..8 and domain extremes. No worker/queue/token/real cancellation effect.
Import1 session8307 Exit0/3.686s; Focused1 session72978 Exit0:
**9,402 checks/0 failures in9.980s**. Exactly ONE necessary Aggregate1 session72408
Exit0: **123,658 Godot/27 Python PASS**, 29.230s Python/415.539s whole run.
Import and Asset Lab smoke PASS; unchanged90s/Suite. No failed own run or retry.

All15 earlier R4 contracts/algorithms/sources/UIDs/goldens unchanged. Only existing
source change is runner+1 suite;4 new source/test/UID files, zero deletions or
production consumers/dependencies.25,985/25,986 old source entries unchanged;
25,990 current entries/66 R4 hashes. Shell decisions/eight phase suffixes and
legitimate user work preserved. WORLD-008 stays open; old Batch/Streaming/
MacroRegion failed-attempt histories remain frozen and are not reinterpreted.
37 acceptance rows unchanged; R3/R4 partial, HEIGHT-01/LIGHT-01 FAIL;
fullGEN-01/03,TERRAIN-02,ART-03 NOT_RUN; checker4/receiver24 deferred. No R3 graphics,
animation/Shell runtime/content/generation/production/save access. Art Planned0/500,
MooslingM4; all Shell runtime after acceptedR4/M2, multiplayerM7/hardware-exportM8.
External checkpoint: `/Users/christiandreger/Desktop/Duskroot_Backups/r4-request-transition-plan-v1-20260912-211444/`.
Next only coordinator-selected immutable Chunk-Request-Ledger v1 in ONE read-only
waiting successor after this Goal complete; external archival AFTER completed
FINAL and fresh sole-writer release required before its work. No ledger code here.
[Exact contract/evidence](../archive/rebaseline/R4-chunk-request-transition-plan-v1.md).


## 2026-09-12 — Request Transition Plan focused checkpoint

Pure non-chainable10-field comparison over a fully validated Batch and current
StreamingPlan; same world/config identity AND full typstrict config equality.
Old selected partitions resolved/keep/cancel lexical; new/deferred follow current
center numeric priority, new-only jobs_per_frame budget. Full unchanged snapshots,
public source reconstruction, deep isolation; no ongoing ledger or runtime effect.
299 complete independent Integer/SHA256 fixtures:294 valid/5 incompatible.
Import1 session8307 Exit0/3.686s; Focused1 session72978 Exit0:
9,402 checks/0 failures in9.980s. No retry or failed attempt. Exactly one necessary
Aggregate1 session72408 running with unchanged90s/Suite; no result claimed yet.
All15 old contracts and old sources/UIDs/goldens unchanged; only runner+1 suite
and4 new source/test/UID files. WORLD-008 remains open and unmodified.37 acceptance
rows and R3/animation/Shell/production/save boundaries unchanged.
[Exact contract/evidence](../archive/rebaseline/R4-chunk-request-transition-plan-v1.md).


## 2026-09-12 — Request Batch Plan v1 completed bounded checkpoint

Implemented pure typed6-field request partition over one fully validated
StreamingPlan, full12-field source snapshot and public source reconstruction.
Priority ascending Chebyshev/Manhattan/numeric x/y; selected bounded by existing
jobs_per_frame, deferred complete. No scheduling, admission or production edge.
319 independent complete fixtures:316 valid Integer/SHA256 source/batch goldens
and3 negative Config integer-cell inputs. Import1 session85857 Exit0/3.245s;
Focused3 session96648 Exit0: **11,977 checks/0 failures in2.435s**.
Exactly ONE necessary Aggregate1 session49741 Exit0: **114,256 Godot/27 Python
PASS**, 29.241s Python, 405.546s whole run. Import/Asset Lab smoke PASS;
unchanged90s per-suite limit. No additional runtime run after this checkpoint.

Retained failures: Focused1 session96489 Exit1:11,977 checks/5 failures/2.419s.
Three new integer-cell fixtures were wrongly classified valid; two typed-array
fault injections failed before mutation, emitting engine errors and two FAILs.
Authorized Diagnostic2 Exit0/0.193s proves Config rejects INT1/2/4 but accepts
FLOAT1.0/2.0/4.0. Exactly authorized correction changed only those3 new expected
results to rejection and2 test injections to whole untyped[1] arrays; all316
valid complete goldens unchanged. New production source unchanged since Import1.
WORLD-008 is an open separate Config-contract finding with correction Planned;
no old Config/contract/identity/golden or previous acceptance was changed.

All14 earlier R4 contracts/algorithms/sources/UIDs/goldens frozen. Only old-source
change: runner+1 suite;4 new source/test/UID files; no deletion/dependency/production
consumer.25,981/25,982 old source entries unchanged;25,986 current entries and
62 R4 hashes. Shell decisions/eight phase suffixes and legitimate user work
preserved. R3/R4 partial;37 acceptance rows unchanged. Checker4/receiver24 deferred,
HEIGHT-01/LIGHT-01 FAIL; fullGEN-01/03,TERRAIN-02,ART-03 NOT_RUN. No R3 graphics,
animation, Shell runtime, terrain/content, generation or user-save access.
External checkpoint: `/Users/christiandreger/Desktop/Duskroot_Backups/r4-request-batch-plan-v1-20260912-205720/`.
Next only coordinator-selected pure Chunk-Request-Transitionplan v1 in one
read-only successor after Goal closure and completed FINAL, terminal operations,
external archival AFTER FINAL and fresh sole-writer release. No transition code here.
[Exact contract/evidence](../archive/rebaseline/R4-chunk-request-batch-plan-v1.md).



## 2026-09-12 — Request Batch Plan focused checkpoint

Six-field typed pure Batch over exactly one validated StreamingPlan, full source
provenance and public reconstruction; numeric Chebyshev/Manhattan/x/y ordering
and exact bounded selected/deferred partition. No scheduling or runtime hookup.
319 complete independent fixtures:316 valid full source/batch Integer/SHA256
goldens,3 negative integer-cell Config regressions. Import1 session85857 Exit0
3.245s; Focused1 session96489 Exit1,11,977 checks/5 failures in2.419s retained.
Authorized Diagnostic2 Exit0/0.193s confirms existing integer-cell rejection.
Only3 new expectations reclassified negative and2 test injections replaced with
whole untyped lists;316 valid goldens and new production source unchanged.
Authorized Focused3 session96648 Exit0:11,977 checks/0 failures in2.435s.
One necessary aggregate pending, unchanged90s/Suite. WORLD-008 is recorded for
separate future correction, not fixed. All14 old contracts frozen; all37
acceptance rows and R3/animation/Shell/production/save boundaries unchanged.
[Exact contract/evidence](../archive/rebaseline/R4-chunk-request-batch-plan-v1.md).


## 2026-09-12 — Request Batch Plan first focused attempt FAIL

Import1 session85857 Exit0/3.245s. Focused1 session96489 Exit1 in2.419s:
11,977 checks/5 failures. The first316 complete source/batch goldens showed no
mismatch. Three additional integer-cell_metres1/2/4 fixtures failed at source
creation/validity; exact existing Config behavior needs bounded diagnosis.
Two malformed-element injections into typed Array[String] were rejected by
Godot before changing the snapshot, leaving the tested batch valid; these test
injections caused engine errors and two assertions. No Batch source defect is
established. Initial oracle/goldens/test/source and full failed log retained in
external request-batch checkpoint. Coordinator contacted for exactly one bounded
diagnostic and conditional new-fixture-only correction plus one focused retry.
No retry or aggregate has run. All fourteen earlier R4 contracts/sources/goldens
remain frozen. Source/validation not yet accepted; runtime integration absent.
[Contract](../archive/rebaseline/R4-chunk-request-batch-plan-v1.md).

## 2026-09-12 — Chunk-Streaming Target Plan v1 completed bounded checkpoint

Implemented pure typed deterministic target sets from validated config/world/
center/residents, exact12-field provenance, Chebyshev clipping/hysteresis and
strict resident plus retain-union-required capacity. Full reconstruction validates
all derived lists and hashes; caller/output/factory snapshots are isolated.
473 complete independent Integer/SHA256 goldens (449 valid/24 rejected).
Import1 session96727 Exit0/3.273s; Focused3 session32877 Exit0:
**29,478 checks/0 failures in1.213s**. Exactly one necessary Aggregate1
session70048 Exit0: **102,279 Godot/27 Python PASS**, 29.422s Python,
403.154s entire run, import and Asset Lab smoke PASS. Unchanged90s
per-suite limit. No further runtime run after this checkpoint.

Failures retained: Focused1 session98008 Exit1/29,478 checks/2,023 failures,
1.248s; coordinator-authorized Diagnostic2 session89444 same failures/Exit1,
1.237s. Proven new oracle error normalized Float1.0/2.0/4.0 contrary to existing
Config identity JSON; only337 new config_identity/plan_key pairs corrected.
One negative fixture incorrectly rejected numeric ASCII world "1"; now positive.
Initial complete goldens/test/source, both FAIL logs and exact correction audit
retained. New implementation source unchanged since Import1; no prior golden edit.

All13 previous R4 contracts/sources/UIDs/goldens frozen. Only one old-source edit:
runner+1 suite, plus4 new source/test/UIDs; no deletion or production caller.
Shell decisions/phase sections and legitimate animation/skills preserved.
R3/R4 remain Partially Implemented;37 acceptance rows unchanged; four checker
pixels/24 Compatibility receiver errors deferred. No R3 graphics, Shell runtime,
animation, assets/content, production streaming/generation or user-save access.
External checkpoint: `/Users/christiandreger/Desktop/Duskroot_Backups/r4-streaming-plan-v1-20260912-203735/`.
Next only coordinator-selected pure Chunk-Request-Batchplan v1 in ONE waiting
successor after completed FINAL/Goal, terminal operations, external archival
AFTER FINAL and fresh sole-writer release. No batch implementation here.
[Exact contract/evidence](../archive/rebaseline/R4-chunk-streaming-plan-v1.md).

## 2026-09-12 — Chunk-Streaming Target Plan v1 focused checkpoint

Pure typed bounded operational plan implemented; exact12-field schema and
world-key/capacity/edge decisions accepted before edits. Required/request and
resident retain/evict use clipped Chebyshev active/unload radii and hysteresis.
Both resident and final-target capacity fail closed. No lifecycle/production
attachment, generation, terrain, save, R3 graphics, animation or Shell runtime.
Import1 PASS3.273s. Focused1 FAIL29,478/2,023 in1.248s; authorized Diagnostic2
same FAIL in1.237s identified new oracle float JSON and numeric-world fixture
errors. Only new oracle/fixture corrected; production source unchanged.
Focused3 PASS29,478/0 in1.213s,473 full independent goldens. Both failed attempts
and original goldens retained. Necessary single aggregate and final audits pending.
All13 earlier R4 contracts/goldens frozen; R3/R4 remain Partially Implemented,
all37 acceptance rows unchanged. Shell runtime remains after acceptedR4/M2.
[Exact contract/evidence](../archive/rebaseline/R4-chunk-streaming-plan-v1.md).

## 2026-09-12 — RegionDescriptor-v1 completed bounded checkpoint

Implemented pure typed64-cell RegionDescriptor with full fresh MacroRegion-v1
parent, nominal containment and valid-domain intersection. Schema and I/P encoding
were coordinator-approved before source changes; bounded Goal set. No contents,
production attachment, private parent API, new dependency or old algorithm edit.
Import1 session68475 Exit0/3.451s; Focused1 session39657 Exit0:
**15,067 checks/0 failures in6.472s**.654 complete independent Integer/SHA256
goldens;299 frozen MacroRegion oracle outputs independently reconstructed exactly.
All4 chunks/5 cell sizes, 4x4 nominal tiling across negative/full macros, X/Y
seams, extremes/clipping, parent/seed/config/world/version, reverse reconstruction,
dictionary order, domain/global-RNG and caller/result/private mutation isolation.
Hostile/unsupported input and forged parent/region coordinates fail closed.
Exactly one necessary Aggregate1 session85755 Exit0: **72,801 Godot/27
Python PASS**, 29.255s Python/401.993s entire run. Import and
Asset Lab smoke PASS. Unchanged90s per-suite limit; no retry or failed own
runtime attempt. Import1, Focused1 and Aggregate1 are terminal.
Twelve prior R4 contracts and old sources preserved; runner+1 suite and4 new
source/test/UID files only. Shell decisions/phase gates and legitimate animation
baseline retained. R3/R4 remain Partially Implemented, all37 acceptance rows
unchanged; four checker pixels/24 receiver errors deferred. No R3 graphics,
Shell runtime, animation, user-save access, assets or production world work.
External checkpoint: `/Users/christiandreger/Desktop/Duskroot_Backups/r4-region-v1-20260912-202055/`.

Next only coordinator-selected bounded Chunk-Streaming Target Plan v1, pure
data required/request/retain/evict sets under active/unload Chebyshev radii.
No implementation here; successor waits for FINAL/Goal/terminal/external archival
and fresh release. Full exact next scope is in the Region contract and handoff.

[Contract and exact evidence](../archive/rebaseline/R4-region-v1-decision.md).

## 2026-09-12 — MacroRegion-v1 bounded checkpoint

Implemented `MacroRegionDescriptor`: pure typed mapping of a validated ground
WorldAddress/ChunkCoord to the existing256-cell macro lattice, nominal and clipped
half-open integer bounds. Coordinator accepted the decision before source edits.
Keys bind full generator/config provenance under independent `macro-region`;
they are NOT persistent spatial WorldDescriptor/Save identities. No contents,
sampling, contours, production consumer or new dependency.

Import1 Exit0; Focused3 **8,871 checks/0 failures in1.193s**. Exactly one
Aggregate1 (session50500) **Exit0:57,734 Godot/27 Python PASS** (29.313s Python,
395.13s whole run), import and Asset Lab smoke included.
299 full independent integer/SHA256 oracle fixtures; all4 chunk sizes/5 cell
sizes, negatives/seams/extremes/clipping, every chosen chunk's5,440 cells,
config/seed/world/version, order/reconstruction and domain/mutation isolation.

Failures retained: Focused1 rejected invalid fixture289 then hit harness null
access; owned process safely terminated, exit-15/36.77s. Coordinator-authorized
Diagnostic2 Exit1/8,862 checks/2 failures/1.11s identified TYPE_INT cell_metres=1
rejected by existing Config. Only this new fixture changed to valid Float1.0;
normal Focused3 passed. Initial oracle/goldens and both logs retained. A later
static preservation script initially compared unsorted JSON keys; corrected
sorting confirms only fixture289 changed, without source/oracle changes.

All eleven previous R4 documents/algorithms/sources/UIDs/goldens preserved.
One runner suite registration, four new source/test/UID files, no deletion.
No R3 graphics, Shell runtime, animation or user-save access. R3/R4 remain
Partially Implemented; all37 acceptance rows unchanged; world art Planned0/500,
MooslingM4, Shell after acceptedR4/M2, multiplayerM7, hardware/exportM8.
Next only coordinator-selected64-cell RegionDescriptor-v1 in a fresh gated
read-only successor; no contour statistics or region contents. Final preservation
and links are recorded in the external checkpoint and current contract.
[Exact contract, attempts and next gate](../archive/rebaseline/R4-macroregion-v1-decision.md).

## 2026-09-12 — bounded R4 two-start count checkpoint

Implemented isolated `r4-two-start-counts-v1`: one complete canonical
TwoStart query is reconstructed exactly once and fully compared with frozen
Incidence._exact before counting. Each supplied hoplayer has two lexical
start-bound integer single counts and one tie count. Each existing row counts
once; zero-hop1/1/0 and empty suffix0/0/0. Entire source query and existing
keys preserved, query-bound summary identity. Max16 existing cells, no new
traversal/graph/region or production. All TEN earlier contracts/sources/UIDs/
goldens byte-identical; source algorithms and all earlier assertions unchanged.

Import1 session16674 Exit0. Focused1 session19126 **21,842/21,842 PASS**, Exit0,
real46.52s/user45.90s/sys0.43s, measured before regression under unchanged90s.
Aggregate1 session57630 **Exit0:48,863 Godot /27 Python PASS** (29.302s Python,
394.61s whole run); import and Asset Lab smoke PASS. Exactly one necessary
aggregate, no retry or failed own test. Earlier TwoStart aggregate1 timeout and
coordinator-authorized aggregate2 remain preserved historical evidence.
Frozen hierarchy117/contours228/connectivity364/incidence371/components608/
composition1124/four-patch1130/adjacency1495/hop-distance6165/two-start9270 unchanged.

Independent Python Counter over frozen complete integer/Fraction/SHA256 plus
Floyd-Warshall query outputs produces620 COMPLETE summary outputs; no engine
result is used as its own oracle.13positions/both decompositions, all62 valid
unordered pairs per decomposition at0/1/2/3/15,144 tied rows and12 maxlimit queries
omitting unreachable supplied segments. Full source/output/projection hashes,
explicit bins, integer counts/sums/zero-hop/empty suffixes agree. Negative,
N/S and E/W seams, far and all signed domain boundaries, equality/coincident/
empty inputs; all16 integer limits, start swap through upstream query, deep
Dictionary order, fresh reconstruction and RNG/factory/caller/result isolation.
All24 cell orders on each of4leaves in both partitions are coupled into48
reconstructions, not an exhaustive Cartesian product. Hostile outer/nested/query/
start/limit/layer/identity/type, dangling/duplicate/forged/mixed observations,
and genuinely unreachable modified observations reject. No natural single-
segment or strict-saddle fixture claimed; previous classifiers remain frozen.

Preservation:25,965/25,966 prior source entries unchanged; tools/check.py only
adds one suite. Four new source/test/UID files, zero deletions. All25,970 source
entries unchanged across aggregate. All TEN old R4 contract documents and
algorithms/UIDs/goldens preserved,46 final R4 source/UID/runner hashes.
Shell decisions and existing phase sections unchanged; animation/skills,
quality_v5/body-rift/HQ-v3/input/physics/camera and protected saves preserved.
Source/caller review: only focused test calls Counts; one TwoStart.query plus
full exact comparison before bounded counting; no production edge. No old
source deletion or new dependency. WorldAddress/Surface/TileDescriptor/
SurfaceConnector semantics remain unchanged; contour counts grant no travel.

External checkpoint:
`/Users/christiandreger/Desktop/Duskroot_Backups/r4-two-start-counts-20260912-194101/`:
228 verified before copies; source-before/pre-aggregate-source/source-after-tests/
source-current, predecessor/final hashes, acceptance rows, counts-oracle.py/json,
goldens.gd.txt, import1/focused1/aggregate1 logs/results, caller-audit/source-review,
runner/documentation diffs, changed-docs, final verifier/report and successor prompt.
Recovery is individual-file only, never whole-checkout restore or user-save access.

Context: actual bootstrap/AI/rebaseline/matrix/status/issues/latest FINAL/Shell,
world-generation/building/testing and all frozen source contracts/callers read.
Initial combined outputs exceeded budgets; relevant contracts subsequently read
in portions; large goldens inspected as structured data. Data/ absent. No
subagents: narrow module, independent full numerical oracle and separate reasoning
review. Unrelated art/animation authoring/MCP domains not loaded.

R0–R2 Implemented; R3/R4 and M0/M1 Partially Implemented. All37 acceptance rows
unchanged: full GEN-01/03,TERRAIN-02,ART-03 NOT_RUN; HEIGHT-01/LIGHT-01 FAIL.
Four checker pixels/24 receiver failures deferred without probe/repeat/repair.
World art Planned0/500, MooslingM4. ALL Shell runtime including Settings Planned
after accepted R4/M2; multiplayerM7, hardware/exportM8. No assets/entities/
resources/inventory/animation, production generation/worker/streaming/load/save/
rebase, unsampled bilinear fields/slopes/water, collision/navigation, organic
visuals, human, live peer, hardware/export or full GEN/TERRAIN/R4 acceptance.

All own import/focused/aggregate operations terminal; no background job,
subagent or monitor. Final static verification and Goal closure precede exactly
one read-only waiting successor and external archival AFTER completed FINAL.
Coordinator explicitly ends contour-statistics microslices after Counts;
next is the bounded semantic MacroRegion-v1 contract, never an invented size
or identity and never a new graph/region-expansion/production package.
[Contract and next package](../archive/rebaseline/R4-contour-two-start-counts-v1.md).

## 2026-09-12 — bounded R4 two-start checkpoint

Implemented isolated `r4-two-start-v1`: exactly two distinct regular starts,
one fully reconstructed/validated adjacency envelope, max16 supplied cells and
strict integer limit0..15. One Adjacency.index call plus frozen full _exact
comparison precedes traversal. Both minimum distances and ALL equal nearest
starts are retained, lexical; full source/context and both decompositions
preserved. No selected path, orientation, geometry, closure or production.

Focused1 and final Focused3 **9,270/9,270 PASS**, Exit0. Independent Python integer/Fraction/SHA256
source goldens plus all-pairs Floyd-Warshall generate620 COMPLETE outputs at
13 positions/both decompositions, all62 valid unordered pairs per decomposition
at0/1/2/3/15. Explicit layers/full-output/source/projection hashes agree.
144 tied rows and12 max-limit queries omitting unreachable supplied segments.
N/S and E/W seams, negative multiple groups, equality/coincident/empty, far
addresses and all four signed domain crossings; every leaf permutation in both
partitions, pair/source rebuilding, deep Dictionary order, four chunk sizes/
domain corners, all integer limits0..15, RNG/query and factory/caller/result/
start-array isolation. Hostile forged/dangling/duplicate/mixed inputs fail
closed even at0 or in unreachable observations. Start swap preserves independent full output. Final exact-byte Focused3 took
71.33s (user70.62/sys0.51), below unchanged90s. Focused2 took71.40s.
No natural single-segment or strict saddle fixture claimed; a conditional single-segment assertion is not exercised by the far fixture. Frozen exhaustive classifiers remain unchanged.

Coordinator-authorized aggregate2 **Exit0: 27,021 Godot /27 Python PASS**
(29.403s Python); import and Asset Lab smoke PASS. Frozen hierarchy117,
contours228, connectivity364, incidence371, components608, composition1124,
four-patch1130, adjacency1495 and hop-distance6165 unchanged. Import1 session20396,
focused1 session34398, focused2 session23755, focused3 1500, failed aggregate1 session83105
and aggregate2 80188 terminal. No background job,
subagent or monitor. Aggregate1 Exit1 timed out on the new suite at the unchanged90s runner limit;
no PASS for that attempt. The runner does not persist timeout partial stdout;
the timeout diagnostic and full passing focused1 log remain. Final focused2
removes redundant second queries: swapped inputs directly match independent
complete goldens. All620 goldens/coverage and runner90s preserved; all assertions retained, including the unexecuted single-segment scaffold. No algorithm repair or golden/threshold change.
Coordinator explicitly authorized exactly one justified aggregate retry. Bootstrap combined reads exceeded output budgets; relevant contracts
were reread in portions, large golden literal excluded from later source reads.
Data/ absent. Attempts retained; no failed output or prior log overwritten.

Preservation:25,961/25,962 prior source entries unchanged; only tools/check.py
adds one suite. Four new source/test/UID files, zero deletions. All25,966 source
entries unchanged across final aggregate. All NINE earlier R4 contract documents,
sources/UIDs/goldens byte-identical; authorized animation/skills and Shell baseline
preserved. Only focused tests call TwoStart. Actual WorldAddress/Surface/
TileDescriptor/SurfaceConnector callers remain existing data/diagnostic paths;
no second world model or travel/readiness claim. No old source deletion.

External checkpoint:
`/Users/christiandreger/Desktop/Duskroot_Backups/r4-two-start-20260912-191356/`:
223 verified before copies, source-before/pre-aggregate/source-after-tests/
source-current and predecessor/final hashes, acceptance rows, complete oracle
JSON/script, goldens.gd.txt, import/all three focused/both aggregate logs, attempts, source-review/
caller-audit, runner/documentation diffs, changed-docs and final verifier/report.
Recovery is individual-file only; no whole-checkout restore or protected saves.
No subagents: bounded single-module work with independent full numerical oracle
and separate reasoning review. Unrelated domains, animation skills and MCPs
were not loaded; actual bootstrap/Shell/world-building/generation/testing and
source contracts/callers supplied the relevant context.

R0–R2 Implemented; R3/R4 and M0/M1 Partially Implemented. All37 acceptance rows
unchanged: full GEN-01/03,TERRAIN-02,ART-03 NOT_RUN; HEIGHT-01/LIGHT-01 FAIL.
Four checker pixels/24 receiver failures deferred without probe/repeat/repair.
World art Planned0/500, Moosling M4. ALL Shell runtime including Settings stays
Planned after accepted R4/M2; multiplayer M7, hardware/export M8.
No assets/entities/resources/inventory/animation, production worker/streaming/
load/save/rebase, unsampled bilinear fields/slopes/water, collision/navigation,
organic visuals, human, live peer, target-hardware or full GEN/TERRAIN/R4 acceptance.
[Contract and next package](../archive/rebaseline/R4-contour-two-start-v1.md).

## 2026-09-12 — bounded R4 hop-distance checkpoint

Implemented isolated `r4-hop-distance-v1`: one fully validated adjacency
source, max16 supplied cells, an existing regular start and strict integer
limit0..15. Exactly one Adjacency.index reconstruction plus complete frozen
_exact comparison precedes breadth-first traversal. Full source and all context
remain unchanged. Minimum-distance layers are lexical with exact zero-hop and
empty suffix behavior; identity binds index/start/limit. No selected path,
orientation, geometry, closure, global coverage or production attachment.

Focused-1 **6,165/6,165 PASS**, Exit0. Independent Python integer/Fraction/SHA256
source goldens plus all-pairs Floyd-Warshall produce350 COMPLETE query outputs
at13 positions/both decompositions, all35 existing starts at limits0/1/2/3/15.
Full source/output/projection hashes and explicit layers agree. N/S and E/W
seams, negative multiple groups, equally distant neighbors, unreachable supplied
groups, real equality, far addresses and all four signed domain crossings;
empty/coincident and empty corners reject invented starts. Every leaf-cell
permutation in both decompositions, pair/source reconstruction, Dictionary order,
four chunk sizes/domain corners, all integer limits0..15, RNG/query and factory/
caller/result isolation; hostile forged/dangling/duplicate/mixed inputs rejected,
including forged unreachable observations at limit0. No natural strict saddle
fixture claimed; existing exhaustive classifiers/goldens remain unchanged.

Exactly one required aggregate-1 **Exit0:17,751 Godot /27 Python PASS**
(29.396s Python); import and Asset Lab smoke PASS. Frozen hierarchy117,
contours228, connectivity364, incidence371, components608, composition1124,
four-patch1130, adjacency1495 all unchanged. Import1 session91554, focused1
session71354 and aggregate1 session99638 are terminal. No background job,
subagent or monitor. No Godot test failure/retry or algorithm/golden repair.
Pre-run static review corrected only the new copied suite label before tests;
a read-only helper lookup used a missing filename then found verify-final.py
via rg. Both details retained in attempts.txt; no old runner rule was weakened.

Preservation:25,957/25,958 existing entries unchanged; only tools/check.py adds
one suite. Four new source/test/UID files, zero deletions. All25,962 final source
entries stayed unchanged across aggregate. All EIGHT prior contract documents,
sources/UIDs and goldens byte-identical; authorized animation/skills and Shell
planning preserved. Only focused tests call HopDistance; one Adjacency.index
validation adds no sample/halo/production consumer. WorldAddress, Surface,
TileDescriptor and SurfaceConnector callers remain existing semantic/data or
diagnostic paths; no second world model, travel or readiness claim.

External checkpoint:
`/Users/christiandreger/Desktop/Duskroot_Backups/r4-hop-distance-20260912-185558/`:
216 verified before copies; source-before/pre-aggregate/source-after-tests
manifests; complete independent oracle JSON/script, import/focused/aggregate logs,
attempts, source-review/caller-audit, runner/documentation diffs and final verifier.
Recovery is individual-file only; no whole-checkout restore or protected saves.
No subagents: bounded module with independent full numerical oracle and separate
reasoning review; unrelated domains, animation authoring and MCPs not loaded.

R0–R2 Implemented; R3/R4 and M0/M1 Partially Implemented. All37 acceptance rows
unchanged: full GEN-01/03,TERRAIN-02,ART-03 NOT_RUN; HEIGHT-01/LIGHT-01 FAIL.
Four checker pixels/24 receiver failures deferred with no graphics/threshold run.
World art Planned0/500; Moosling M4. All Shell runtime including Settings remains
Planned after accepted R4/M2; M7 multiplayer, M8 hardware/export. No assets,
entities/resources/inventory, animation, production worker/load/save/rebase,
unsampled bilinear interior/slopes/water, collision/navigation, organic visual,
human, runtime soak, real peer, target-hardware or export acceptance.
[Contract and next package](../archive/rebaseline/R4-contour-hop-distance-v1.md).

## 2026-09-12 — bounded R4 adjacency checkpoint

Implemented isolated `r4-adjacency-v1` over exactly ONE fully validated
four-patch-v1 envelope, max 16 supplied cells. Full source retained; exact original
segment/endpoint/owner and leaf/square membership references, direct symmetric
shared-endpoint adjacency, observed degrees. Canonical index agrees across both
pair decompositions; full sources remain distinct. All seven prior contracts,
sources and independent goldens frozen. No global closure/termination or geometry.

Focused-1 **1,495/1,495 PASS**, Exit0. Independent Python integer/Fraction/SHA256
oracle produces 26 COMPLETE outputs for 13 positions / both decompositions.
Pairwise segment endpoint intersections independently check engine point-index
lookup. Five-segment/four-link case rejects transitive clique; multiple groups at
negative region seam, both seam axes, actual equality context, coincident/empty,
far coordinates and all four signed domain crossings. Every leaf-cell permutation
in both decompositions, source/pair reconstruction order, deep Dictionary order,
four chunk sizes/domain corners, RNG/query and caller/factory/result isolation;
forged/dangling/duplicate/mixed/hostile nested observations rejected.
No natural strict saddle fixture claimed; frozen exhaustive classifiers retained.

Exactly one required aggregate-1 **Exit0: 11,586 Godot / 27 Python PASS**;
import/Asset Lab smoke PASS. Prior hierarchy117, contours228, connectivity364,
incidence371, components608, composition1124, four-patch1130 unchanged; adjacency1495.
No graphical/checker/backend, production worker/load/save/rebase, runtime soak,
visual/human, multiplayer, target-hardware or export acceptance.

Retained helper failures: oracle attempt1 Exit1 used a prefix split that matched
a nested source string, causing SyntaxError before evaluation. New external
adapter corrected to newline-anchored split; initial helper retained. Runner
registration helper attempt1 Exit1 StopIteration used an incomplete line match;
no runner mutation occurred until corrected. No Godot test failure or retry,
source-algorithm repair, old golden or threshold change. Import-1 Exit0.

Preservation: 25,953/25,954 existing entries unchanged; only tools/check.py gains
one suite. Four new source/test/UID files; zero deleted. All seven prior contract
documents/source/goldens and authorized animation/skills/Shell baseline preserved.
Only focused tests consume Adjacency; exactly one FourPatch.compose validates
at most16 supplied cells. No new samples/halo, alternate world model, production
consumer or SurfaceConnector travel. Independent review in source-review.txt;
caller-audit.txt retains source references. No subagents: narrow module and
independent full numerical oracle with separate focused reasoning review.

External checkpoint:
`/Users/christiandreger/Desktop/Duskroot_Backups/r4-adjacency-20260912-184003/`;
211 verified before copies, manifests, oracle/complete JSON, import/focused/
aggregate logs, retained helper attempts, caller/review and final hashes.
Per-file recovery only; no whole-checkout restore or protected user-save access.
R0–R2 Implemented; R3/R4 and M0/M1 Partially Implemented. All37 acceptance rows
unchanged: full GEN-01/03,TERRAIN-02,ART-03 NOT_RUN; HEIGHT-01/LIGHT-01 FAIL.
Four checker pixels/24 receiver failures stay deferred, world art Planned0/500,
Moosling M4. All Shell runtime including Settings stays Planned after accepted
R4/M2; M7 multiplayer, M8 hardware/export. No entities/resources/inventory/assets,
animation or production attachment; data proves no unsampled bilinear interiors,
slopes/water, collision/navigation, organic visuals or full R4 acceptance.
[Contract and next package](../archive/rebaseline/R4-contour-adjacency-v1.md).

## 2026-09-12 — bounded R4 four-patch composition checkpoint

Implemented isolated `r4-four-patch-v1`: exactly two validated composition-v1
pairs containing four full 2x2 leaves in one 4x4 square, max 16 supplied cells.
Both complete pairs and nested sources remain unchanged. Separate point context
and leaf-member equivalence are independent of the two legal pair decompositions;
keys bind exact square coverage, never global curves. Six prior contracts,
implementations and goldens remain frozen.

Focused-2 **1,130/1,130 PASS**, Exit0. Independent Python integer/Fraction/SHA256
and pairwise member union-find produced 26 complete envelopes for 13 positions,
both decompositions. Actual inter-pair N/S and E/W joins, two distinct groups
at a negative region seam, real unresolved equality, coincident/empty records,
far coordinates and actual crossings at all four signed domain boundaries.
All leaf-cell permutations in both partitions, pair/source order, Dictionary
insertion, fresh reconstruction, four chunk sizes, corner extremes, random/query
and caller/factory/result isolation, hostile nested envelopes and invalid tilings.
No natural strict saddle fixture claimed; frozen exhaustive upstream tests remain.

Retained attempt: focused-1 had a GDScript parse error from an inferred Variant
in the new test (local p); explicit Dictionary annotation fixed the test only.
The engine returned Exit0 despite parse failure: log inspection rejected that run.
No assertions executed there, no PASS. Import-1 Exit0; focused-2 completed normally.
No algorithm/terrain/threshold/prior-golden change or unrecorded test retry.

Required aggregate-1 **Exit0, 10,091 Godot /27 Python PASS**, import/Asset Lab
smoke PASS. Frozen hierarchy117, contours228, connectivity364, incidence371,
components608, composition1124; new four-patch1130. No graphical/checker/backend
run, production worker/load/save/rebase, visual/human, multiplayer, hardware/export
or fresh runtime-soak acceptance. Aggregate details/logs retained externally.

Preservation:25,949/25,950 existing entries unchanged; only tools/check.py gains
one suite. Four new source/test/UID files, zero deleted. All six prior contracts
and source/goldens byte-identical, authorized animation/skills and Shell planning
preserved. No production consumer: focused test -> FourPatch -> Composition
exactly twice; context reads only supplied 16 levels/address validity. No enlarged
Incidence.assemble, new samples/halo, SurfaceConnector travel or second world model.
No dead-code deletion or protected user-save access. No subagents: bounded module,
independent full numerical oracle and separate focused reasoning review.

External checkpoint:
`/Users/christiandreger/Desktop/Duskroot_Backups/r4-four-patch-20260912-182432/`;
206 verified before copies, source manifests, full oracle outputs, import/focused/
aggregate logs, caller/source review and final hashes. Per-file recovery only.
R0–R2 Implemented; R3/R4 and M0/M1 Partially Implemented. All 37 acceptance rows
unchanged; full GEN-01/03,TERRAIN-02,ART-03 NOT_RUN, HEIGHT-01/LIGHT-01 FAIL.
Four checker pixels / 24 receiver errors stay deferred; world art Planned 0/500,
Moosling M4. Shell runtime including Settings remains Planned after accepted R4/M2;
M7 multiplayer, M8 hardware/export. No entities/resources/inventory/assets,
animation or production attachment; no unsampled-field/geometry/closure proof.
[Contract and next package](../archive/rebaseline/R4-contour-four-patch-v1.md).

## 2026-09-12 — bounded R4 two-patch composition checkpoint

Implemented isolated `r4-composition-v1`: exactly two side-adjacent full 2x2
component patches, at most eight supplied cells. Strict full-envelope validation,
original sources/ownership unchanged, separate interface context and pair-scoped
member equivalence. No new samples/halo, global closure/termination or geometry.
All five predecessor contracts, implementations and independent goldens frozen.

Focused-1 **1,124/1,124 PASS**, Exit0. Fourteen complete independent Python
integer/Fraction/SHA256 goldens use member union-find, independently of engine
stack traversal. Actual N/S and E/W joins; two distinct joined groups at negative
region seam; real unresolved interface equality; coincident/empty observations;
far coordinates and actual crossings at all four signed domain edges. All source
cell permutations, reversed pair order/dictionary insertion, four chunk sizes,
reconstruction, random/query/factory/caller/result isolation and hostile inputs.
No natural strict saddle composition fixture claimed; upstream exhaustive
classification tests remain unchanged. No saddle/equality resolution.

Exactly one required aggregate-1 **Exit0, 8,961 Godot /27 Python PASS**
(29.263 s Python); import and Asset Lab smoke PASS. Frozen hierarchy117,
contours228, connectivity364, incidence371, components608; composition1124.
No graphical/checker/backend/threshold run, production worker/streaming/rebase/
loading/save, multiplayer, hardware/export, visual or human acceptance.

Retained oracle attempts: initial candidate labels did not prove emptiness or
boundary crossing. Bounded searches found an actual empty pair and south crossing;
the first explicit all-boundaries assertion failed for the north candidate.
Retained search1 script, then searched at most 256 north positions to find an
actual crossing. No terrain/source/threshold/prior golden changes. Import-1,
focused-1 and aggregate-1 all completed successfully without a Godot test retry.

Preservation: 25,945/25,946 existing entries unchanged; sole existing source edit
is one tools/check.py suite registration. Four new source/test/UID files, zero
deletions. The baseline additionally covers 24 existing animation-pipeline docs.
All five prior contract documents and source/goldens byte-identical; authorized
animation/skills and completed Application-Shell planning preserved. No protected
user-save access. Only the focused test consumes Composition; bounded Components
validation and supplied-context helper reuse add no production caller.

External checkpoint: `/Users/christiandreger/Desktop/Duskroot_Backups/r4-two-patch-20260912-180921/`;
205 verified before copies, source manifests, oracle/search attempts and complete
JSON outputs, import/focused/aggregate logs, caller review/diffs and final hashes.
Individual-file recovery only, never whole-checkout restore. No subagents: one
bounded module with an independent numerical/reference algorithm sufficed.

R0–R2 Implemented; R3/R4 and M0/M1 Partially Implemented. All 37 acceptance rows
unchanged; full GEN-01/03,TERRAIN-02,ART-03 NOT_RUN, HEIGHT-01/LIGHT-01 FAIL.
Four checker pixels and 24 receiver failures remain deferred. World art Planned
0/500, Moosling M4, CQ-02–08/CQ-06 and Shell risks unchanged. All Shell runtime
including Settings remains Planned after accepted R4/M2; M7 multiplayer, M8 export.
[Contract and exact next package](../archive/rebaseline/R4-contour-composition-v1.md).

## 2026-09-12 — bounded R4 component membership checkpoint

Implemented isolated `r4-components-v1`: membership over one fully validated
incidence-v1 patch, maximum four cells. Full source/owners/unresolved observations
remain unchanged. Context point references and IDs are patch-scoped; no global
closure/termination, geometry or production attachment.

Focused-2 **608/608 PASS**. Fourteen independent complete Python integer/Fraction/
SHA256 goldens, including two nonempty disconnected components at (-1022,-257),
N/S and E/W seams, real unresolved neighbor, empty/coincident/equal-corner cases,
far coordinates and all four signed outer-domain crossings. Four partition sizes,
all cell permutations, fresh reconstruction, dictionary insertion order,
random-domain/query order, factory/input/result isolation and hostile inputs pass.
No natural strict saddle fixture is claimed; unchanged upstream exhaustive
classification tests remain its bounded evidence.

Required aggregate-1 **exit 0; 7,837 Godot / 27 Python PASS** (29.311 s Python),
import/Asset Lab smoke PASS. Frozen hierarchy 117, contours 228, connectivity 364,
incidence 371; components 608, all zero failures. No graphical/checker/backend
run, production worker/load/save/rebase, visual/human, hardware/export or real
multiplayer acceptance.

Retained attempts: first Python oracle used list coordinates where the frozen
oracle requires hashable tuples; fixed only the new adapter. First bounded
multiple-component search found none; targeted region-seam search found the
actual fixture, without source/threshold changes. Focused-1 failed compilation
(component_key needed explicit String type); safely stopped, Exit130. Added
that type annotation only; focused-2 and aggregate-1 then passed. No golden or
existing runner weakened. Initial import exited 0; the focused compile failure
is not concealed by that import result.

Preservation: 25,917/25,918 existing source/art/tool/skill entries unchanged;
only tools/check.py gains one suite. Four new source/UID files; no deletion.
All four predecessor contract documents and source/goldens unchanged. Authorized
animation and Application-Shell documentation preserved. Caller audit: only
focused tests consume Components; it alone adds a bounded Incidence.assemble
consumer. No production/SurfaceConnector/WorldChunkState attachment.
Checkpoint/evidence: `/Users/christiandreger/Desktop/Duskroot_Backups/r4-components-20260912-175113/`;
134 verified initial copies, source manifests, independent oracle, attempts,
caller audit and final hashes. Individual-file recovery only; no user saves.

R0–R2 Implemented; R3/R4 and M0/M1 Partially Implemented. All 37 acceptance rows
unchanged. Full GEN-01/03,TERRAIN-02,ART-03 NOT_RUN; HEIGHT-01/LIGHT-01 FAIL.
Four checker pixels/24 receiver failures stay deferred. World art Planned 0/500,
Moosling M4, CQ-02–08/CQ-06 and Shell risks unchanged; Shell runtime post-R4/M2.
No subagents; one bounded source module fit a single implementation/review pass.
[Contract, evidence and next package](../archive/rebaseline/R4-contour-components-v1.md).

## 2026-09-12 — Application-shell canonical planning integration

Documentation specification `Implemented`; runtime extension `Planned`.
Task 01a09623-c753-7242-b1b0-531a56f36b59 received a documentation-only
sole-writer grant from coordinator 01a07c34-a7cd-7590-9804-3303b459da0d after
R4 writer 01a0960f-bf82-78e2-894f-87faa6f57a17 completed and was externally
archived. Existing R4 successor 01a0963f-2f72-7450-9632-c60311920cc7 waits
read-only; no successor is created here.

M0 specification and post-R4/M2 dependency table integrated in existing
[UI/input decisions](../domains/ui-and-input/decisions.md#2026-09-12--application-shell-contract).
All runtime, even Settings core, waits for accepted R4; no new R/M phase.
Settings -> real adapters -> existing-menu UI -> bootstrap -> catalogue ->
world loading; M7 multiplayer, M8 hardware/export. Menu design and protected
saves unchanged. R4 incidence/component work and 37 v2 outcomes unchanged.

Fresh static source comparison retains startup/input partial state, minimal
schema-3 implementation and missing Settings/audio/display/world-load services.
UI-008/UI-009 track missing services and visible load/transition/input gaps;
DOC-APP-001 records corrected historical documentation plus open engine-version
qualification. Existing CQ-03/06/07 and deferred R3 visual risks are not fixed.

Only existing Markdown documents changed. No source, assets, skills, imports,
user-data operations, Godot, runtime tests or background processes. Static
validation is recorded in the [validation log](../archive/progress/validation-log.md); new runtime
matrix outcomes remain NOT_RUN. No subagents were used.

## 2026-09-12 — bounded R4 incidence assembly checkpoint

Finalization clarification: aggregate-4 and the immediate 25,917-entry unchanged
hash check are time-bound technical evidence. A later independent animation
user turn changed three animation SKILL.md files and added moosling_refine.py;
this writer paused finalization without another test or edit until coordinator
release after completed FINAL at 1789226930. Final current baseline: **25,918
entries**, separately preserved in resumed-3-source-before.json. All **18 tested
R4 source/UID/runner hashes remain identical** to aggregate-4. The exact four
foreign path deltas are in final-foreign-delta.json; no R4-relevant source change,
so no further aggregate was run. Foreign art/skill work is not R4 output or
approval. Final current preservation is separate from the earlier timed run.

Implemented separate `r4-incidence-v1` for existing connectivity envelopes in
singleton, adjacent-pair or full 2x2 patches only. Strict bounded validation,
shared corner/edge/endpoint observations, distinct cell-owned segments and
explicit patch/domain/unresolved-neighbor context. No closure/termination,
saddle/equality resolution, competing world model or production attachment.
All three frozen source contracts and independent goldens remain unchanged.

Final focused evidence: **371/371 PASS** and nine independent complete Python
integer/Fraction/SHA256 envelope goldens. Nonempty N/S and E/W seams (1/3, 7/10),
real unresolved equality neighbor, exact equal corner/coincident observations,
far and four signed outer-domain crossings, all four partition sizes, all
permutations/fresh reverse reconstruction, random/mutation isolation and strict
invalid/duplicate/foreign/inconsistent records are covered. Saddle classification
retains the unchanged upstream suite; no naturally occurring strict saddle
assembly fixture is claimed. No global curve, bilinear-interior or geometry proof.

Final `python3 tools/check.py` **exit 0, 7,229 Godot / 27 Python PASS**
(28.725 s Python), import/Asset Lab smoke PASS. Frozen hierarchy 117/117,
contours 228/228 and connectivity 364/364 PASS; new incidence 371/371 PASS.
No R3 graphical/checker/backend/threshold run. No multiplayer/hardware/export,
visual/human, production loading/streaming/rebase/persistence acceptance.

Attempts retained: focused-1 371 checks/1 FAIL (typed Array rejected the intended
negative mutation; test corrected to a wrong integer), focused-2 371/371 PASS;
aggregate.log and aggregate-3.log controlled Exit143 due detected concurrent
user-authorized Slime work; aggregate-2 Exit1 because the new suite's completion
print did not match the runner format, despite 371 PASS. Only that print line was
corrected; no runner weakening. aggregate-4 is the completed final evidence.

Writer stopped all mutations twice, left all foreign operations/files untouched,
and resumed only on explicit coordinator release after each real Slime FINAL.
The final post-Slime/Moosling/skill baseline has **25,917 unchanged entries**.
Separate foreign changes are not R4 work or art approval. The only R4 source
changes are a new module/test and UIDs plus one tools/check.py registration.
No other existing R4/world/player/input/HUD/physics source changed; no user saves
accessed. All three previous canonical contract documents are byte-identical.

External checkpoint/evidence:
`/Users/christiandreger/Desktop/Duskroot_Backups/r4-incidence-20260912-164259/`.
Initial 118 verified copies and 24,237 hashes; resumed baselines/copies, all
attempts, independent oracle, caller audit and final preservation/hashes retained.
R0–R2 Implemented; R3/R4 and M0/M1 Partially Implemented. All 37 acceptance rows
unchanged; full GEN-01/03,TERRAIN-02,ART-03 NOT_RUN, HEIGHT-01/LIGHT-01 FAIL.
Four checker pixels/24 receiver failures stay deferred. World art Planned 0/500,
Moosling M4 and CQ-02–08/CQ-06 provenance risks remain unchanged.
No subagents: bounded module and existing contracts fit one review pass.
[Contract, boundaries and exact next package](../archive/rebaseline/R4-contour-incidence-v1.md).

## 2026-09-12 — bounded R4 regular-cell connectivity checkpoint

Implemented `r4-connectivity-v1`: strict regular-cell edge intersections form
undirected, cell-owned segments using existing source point/address keys.
All equality cases and alternating saddles explicitly emit no segments and
remain unresolved. Both prior v1 sources/independent goldens stay unchanged.
No SurfaceConnector, WorldChunkState, renderer, physics or production attachment.

Focused first 357/357 PASS; final 364/364 PASS after explicit vertical seam and
real endpoint/coincident rejection cases. No failed attempt. Independent Python
identity/full-envelope oracle, all 16 binary masks, all 65 equality-containing
ternary patterns, 17-level bound, positive/negative/far/extreme seams/corners at
four chunk sizes, reverse/fresh reconstruction, random/mutation isolation and
invalid inputs pass. Two pure-data threads equal serial output; this is not a
production worker, streaming, load/save or rebase test.

Required `python3 tools/check.py`: exit 0, **6,858 Godot / 27 Python PASS**
(29.161 s Python), import and Asset Lab smoke PASS. Frozen hierarchy 117/117 and
contour source 228/228 PASS. No graphics/checker/backend/threshold experiment.
24,217/24,218 prior source/art/tool hashes unchanged; only tools/check.py gains
one suite. Four new source/UID files. No source deletion, asset/player/HUD/input/
physics change or user-save access. Ten predecessor hashes verified before edits;
14 final hashes and source/caller audit retained externally with 115 before
copies and both focused attempts in
`/Users/christiandreger/Desktop/Duskroot_Backups/r4-connectivity-20260912-162631/`.

R0–R2 Implemented; R3/R4 and M0/M1 Partially Implemented. All 37 acceptance rows
unchanged; full GEN-01/03, TERRAIN-02 and ART-03 NOT_RUN; HEIGHT-01/LIGHT-01 FAIL.
Saddle/equality resolution, cross-cell curve assembly, geometry/collision,
production lifecycle/persistence, organic/visual/human, multiplayer/hardware/
export gates remain open. Four checker pixels and 24 receiver errors stay
user-deferred; world art Planned 0/500, Moosling M4 and CQ-02–08/CQ-06 unchanged.
No subagents: one bounded pure-data module did not justify delegation.
[Versioned contract, ownership, entry/exit and evidence](../archive/rebaseline/R4-contour-connectivity-v1.md).

## 2026-09-12 — bounded R4 terrain edge / contour checkpoint

Implemented `r4-contours-v1`: existing integer samples -> canonical shared
edge/corner ownership -> 250-mm contour masks and reduced rational sample
intersections -> existing addressed TileDescriptor data in an isolated envelope.
No WorldChunkState attachment, surface/connector changes or production caller.
Frozen r4-hierarchy-v1 source, identity/chunk and height goldens are unchanged.

Focused first 223/223 PASS; final 228/228 PASS after independent full-envelope
hash, real seam-crossing, endpoint and coincident-interval checks were added.
Required python3 tools/check.py exit 0: **6,494 Godot / 27 Python PASS**
(28.779 s Python), import and Asset Lab smoke PASS. No failed attempts.
All contour masks, negative levels, exact equality, unresolved saddles,
8/16/32/64-cell positive/negative/far/outermost borders, four-cell corner
ownership, fresh-instance/reverse order, random/mutation isolation, invalid
inputs and two data-test threads versus serial are covered. This is not a
production worker/load/save/rebase test. No graphics/checker run occurred.

Preservation: 24,213 of 24,214 existing source/art/tool files unchanged;
only tools/check.py gains one suite. New module/test + their two engine UIDs.
No source deletion, user-save access, asset mutation, input/physics/HUD change
or subagent. External before copies, old logs, Python oracle, attempts and
preservation are in `/Users/christiandreger/Desktop/Duskroot_Backups/r4-contours-20260912-161119/`.

R0–R2 Implemented; R3/R4 Partially Implemented. All 37 acceptance rows unchanged;
full GEN-01/03/TERRAIN-02 and ART-03 NOT_RUN, HEIGHT-01/LIGHT-01 FAIL.
Saddle/equality connectivity, connected contours, collision/organic visuals,
production lifecycle/persistence, hardware, multiplayer/export/human gates
remain open. Four checker flips and 24 receiver failures stay user-deferred.
World art Planned 0/500, Moosling M4, CQ-02–08/CQ-06 provenance risks unchanged.
[Versioned contract, entry/exit and evidence](../archive/rebaseline/R4-terrain-contours-v1.md).

## 2026-09-12 — first R4 hierarchical data checkpoint

Implemented isolated macro/region integer height generation into existing
WorldChunkState/Surface/TileDescriptor; no production caller. R4 becomes
Partially Implemented, R3 remains partial. Focused 117/117 PASS; required
python3 tools/check.py exit 0, **6,266 Godot / 27 Python PASS** (28.673 s Python),
import and Asset Lab smoke PASS. Initial canonical-oracle sorting failure
retained and corrected independently; no terrain threshold or code workaround.

Two test threads match serial output; frozen identity/chunk and six Python
height goldens, negative/distant coordinates, 8/16/32/64-cell borders/order,
invalid inputs and mutation/random isolation pass. This is data evidence only;
full GEN-01/03, TERRAIN-02, streaming/save/rebase/renderer remain NOT_RUN.
No checker graphics, world content, assets or user saves were touched.
24,208 of 24,210 pre-existing source/art/tool entries unchanged; intentional
existing edits only world_chunk_state.gd and tools/check.py; four new source/UID
files. No deletions, production generator consumer or subagent. All 37
acceptance IDs/outcomes unchanged. World art 0/500 and Moosling M4 unchanged.
[Contract, attempts and preservation](../archive/rebaseline/R4-hierarchical-data-v1.md).

## 2026-09-12 — checker evidence retained; user defers visual risks for R4 data work

Opt-in test-only cause instrumentation retained the original 18-offset failure.
Final Forward+ graphics-pgm4dtfp and Compatibility graphics-eg8t2cjt: 532 checks /
original 3 failures each; 155 hashes each, all new calibration/pose/restoration
checks pass. Independent full-image/float-bit replay locates exactly four checker
boundary flips. GPU precision-stage attribution remains Unknown; no repair.
Initial parse and Compatibility byte-transport failures retained. Final aggregate
exit 0: 6,149 Godot / 27 Python PASS, import/Asset Lab smoke. No production changes.

Explicit user priority change ends further pixel/backend/threshold experiments.
R3 remains Partially Implemented; four checker pixels and 24 separate receiver
errors remain unaccepted release risks. Independent content-free R4 pure-data
hierarchical generation is now authorized; R4 remains Planned until implemented.
The writer rotates before that domain change. No world art (0/500), entities,
inventory, renderer activation, R3 acceptance or full ART-03 PASS.
[Evidence](../archive/rebaseline/R3-checker-cause-isolation.md) and
[binding exception / R4 entry-exit](../archive/rebaseline/R3-render-deferral-R4-data-entry.md).


## 2026-09-12 — combined moving-raster/subtle-curve diagnostic

One shared test fixture reuses existing assets and curve/projection modules.
Focused Forward+ and Compatibility: 136 checks / 3 raster failures each; full
Forward+ spike: 558 / same 3, no additional errors. 25/25/131 capture/report
hashes verified. Marker error <=0.186384px, fixed negative controls, unchanged
near-field collision and exact restoration pass. Four checker pixels exceed
the unchanged equality threshold; root cause Unknown. Initial alias parse
failure is retained. Final aggregate exit 0: 6,149 Godot / 27 Python PASS, import/Asset Lab smoke.
R0–R2 Implemented, R3 Partially Implemented, R4/art Planned; no production
mutation, full ART-03 closure or asset count increase.
[Source contract, attempts and next slice](../archive/rebaseline/R3-combined-curve-raster.md).

## 2026-09-12 — Compatibility qualification and rotation boundary

Full subtle-profile spike: 422 checks / 24 FAIL, exit 1, exactly the historical
receiver failure labels; no additional errors. 107 capture hashes verified.
Both backend runs retain 724 traversal samples/zero floor misses. All 4,118
source/art/tool hashes unchanged. R3 remains partial; no R4, art production or
full ART-03 closure. Three verification slices completed; rotate before new work.
[Evidence and next bounded package](../archive/rebaseline/R3-successor-qualification-2026-09-12.md).

## 2026-09-12 — Forward+ subtle-profile full spike

422 checks, zero failures, exit 0; 107 capture hashes verified. Native curve
capture inspected, no production art/human acceptance. R3 remains partial;
Compatibility and full ART-03 remain open.
[Exact evidence](../archive/rebaseline/R3-successor-qualification-2026-09-12.md).

## 2026-09-12 — successor final combined gap closed

Sole writer entry verified against final predecessor handoff, idle state and coordinator release. Five source hashes matched; final check exit 0, 27 Python / 6,149 Godot PASS. No source edits or deletions; test-only call sites confirmed.
[Evidence](../archive/rebaseline/R3-successor-qualification-2026-09-12.md).

## 2026-09-12 — CQ-01 recovery and session-rotation stop

Implemented journal-bound local asset publication/retry, OS writer exclusion,
verified hidden frame staging and explicit registry commit/receipt. Added 18
synthetic publication tests and registered them in both check runners. No live
art/vendor/save mutation. Other audit findings remain open; no R4 implementation.
User-requested rotation stops this task after
[the canonical handoff](../archive/rebaseline/session-handoff-2026-09-12.md); successor
must be sole writer and first run the final combined regression on the recorded
hashes. No further implementation is running in this outgoing task.

## 2026-09-12 — subtle curve, source audit and current-doc cleanup

User direction reduced curvature before R4: opt-in subtle profile .0006/8/64/1.5,
view-covering 128 m diagnostic plane, stricter subpixel/edge controls and a
focused graphics runner. No production camera/world/player/art activation.
[Curve contract](../archive/rebaseline/R3-curve-presentation.md).

One explicitly requested GPT-5.6 Sol agent independently audited first-party
code read-only; no child agents or audit-driven source deletions. Eight
[findings](../audits/2026-09-12-code-quality.md) remain remediation Planned.
Main rechecked relevant source and replaced five mixed current-state pages;
their previous bodies are archived, links rebased and unique evidence retained.
Root/HUD/risk/milestone navigation no longer claims removed inventory, shared
sleep or actor placements as current. Paper/master/Goal now bind subtle local
curvature without a finite-world radius. No character-production skill applied.

Context: root guidance, current/phase/domain docs, actual app/WorldRoot/HUD,
curve/test and audited asset/save paths. No asset generation, user-save access,
multiplayer/hardware/export execution or R4 implementation in this pass.

## 2026-09-11 — bounded local curve diagnostic

Added `CurvePresentationSystem`, the subdivided test terrain vertex shader,
rigid sprite/depth/reference foot offsets, GPU marker/interior/restoration
probes and 107 math/negative checks. Only the explicit render spike consumes
the feature. All profiles/drops are validated before presentation changes;
physical roots and stable addresses remain unchanged. The preserved player
is instantiated for near-field collision evidence, never edited.
[Contract/evidence](../archive/rebaseline/R3-curve-presentation.md).

Context: AGENTS, paper/master/Goal curve rules, R3/art/world/testing contracts,
local presentation/spike/shader and test sources. No generation, persistence,
network or production camera implementation was loaded for modification.
Snapshot and isolated restore: 4,544 files PASS before edits. Focused usage
audit found only diagnostic/unit consumers; no dead source was deleted.
No animation/art-generation skill triggered and no subagents used.
A Compatibility traversal outlier is preserved, not silently called a shadow
failure; bounded input/focus telemetry was added without changing movement.

## 2026-09-11 — local raster projection candidate

Added `WorldPixelProjection`, strict configuration/pose/precision tests and a
GPU probe for aligned diagonal image comparisons plus actual unchanged-player
input/follow. The test compares a snapped native-grid candidate with an
intentionally unsnapped fractional control. Added its 209-check unit suite to
the aggregate. No production camera, shader, input binding, art or save edits.
The candidate remains opt-in/test-only; smooth zoom, effects and rebase-phase
integration are not inferred. [Scope](../archive/rebaseline/R3-render-backend-decision.md).

Context: AGENTS, phase/matrix/art/camera/testing contracts, spike/renderer and
player input source. Focused call-site audit finds only test consumers of the
new projection class/probe. No character-production skill triggered; no
subagents used. Existing runtime files were verified unchanged against the
prior shadow checkpoint rather than rewritten for the candidate.

## 2026-09-11 — isolated caster/roof measurement helper

Added GPU-only `game/tests/render_spike_shadow_probe.gd` and invoked it from
the existing render-spike test/report. It measures shadow edges against geometry,
moves the same nodes beyond the viewport edge, and checks roof visibility,
collision and retained shadows with disabled-shadow negative controls. No
production composition or shader changed. Initial failed attempts identified
test camera range and completed-render-frame setup; thresholds are unchanged.
[Exact evidence](../archive/rebaseline/R3-render-backend-decision.md).

Scope: AGENTS, relevant phase/matrix/art/testing guidance, spike/shader/test
sources and Godot 4.5.2 directional-shadow source. Call-site audit confirms the
helper is referenced only by the explicit test; no gameplay/scene consumer.
No character skill or asset-generation workflow triggered. No subagents used.

## 2026-09-11 — backend preservation qualification, no migration

Ran full existing graphical suites serially under explicit Mobile and Forward+
overrides. Both complete without manual interruption: 606 checks and 136
fresh files each; archived hashes verified and selected images inspected.
No production setting/source/art/save edits. [Backend record](../archive/rebaseline/R3-render-backend-decision.md)
retains the configured Compatibility failure and separates automated
preservation from remaining visual/performance qualification. Context was
limited to AGENTS/root/state, canonical asset/phase contracts, affected domain
docs, the graphics runner/tests and named evidence; no unrelated exploration
or subagents.

## 2026-09-11 — phase-bound world-asset programme, documentation only

Consolidated already-added Paper/Master/Goal and domain requirements with the
[production contract](../asset-pipeline/world-asset-production.md): 500 unique
accepted IDs, first-100 explicit human gate before Skill-Creator, GPT Image 2.0
provenance, static-sprite shader motion and immutable staging/promotion.
Clarified model availability `Unknown`, per-category quotas as revisable
planning allocations, unexecuted evidence `NOT_RUN`, and R4's content-free
boundary. No assets generated, skill created, registry/import moved or runtime
configuration changed. No subagents used; focused documentation consolidation.

## 2026-09-11 — R3 addressed mutation substrate

Added WorldMutationIntent and bounded WorldInteractionState, separate from
rendering/save/ENet. The explicit spike resolves camera hits and trusted
floor/sight context before validating an atomic diagnostic boolean change.
Committed state drives sprite tint without pixel/collider changes. New pure
and actual physics/GPU regressions pass; normal world/input remain unchanged.
[Evidence and future boundaries](../archive/rebaseline/R3-interaction-contract.md).
No subagents used; this slice did not touch character production or user saves.

## 2026-09-11 — R3 shadow receiver diagnosis and actual traversal

The isolated sprite/reference fixture now matches material colour/diffuse
settings and tests ramp ascent/descent plus bridge over/under walking. Fixed
GPU probes reproduce the Compatibility shadow receiver failure; explicit
Forward+ and Mobile overrides pass the 118-check diagnostic. Added runtime
backend metadata, aggregate registration and automatic per-suite count totals;
snapshot inputs now retain the diagnostic bake tool/package. No production
backend or character files changed. [Evidence/decision boundary](../archive/rebaseline/R3-render-backend-decision.md).
No subagents used; existing runtime/art and targeted engine shader sources only.

## 2026-09-11 — mandatory 2D environment clarification

Canonical specifications and domain/state navigation now require high-quality
2D pixel-art world objects in isometric 2.5D, Blender reference only, and the
explicitly user-confirmed real-3D energy-tool/magic exception. Diagnostic
renderer flags cannot select a 3D production environment. Fixed only the
isolated A/B test's camera/light controls; production camera/player unchanged.
[R3 handoff](../archive/rebaseline/R3-world-substrate.md) records test-only paths,
technical evidence and unresolved lighting artifacts. No subagents used.

## 2026-09-11 — R3 typed substrate checkpoint and post-R4 UI contract

R3 `Partially Implemented`: strict config/seed/int64 address conversion,
surface/connector/tile/chunk data and bounded token lifecycle now exist;
WorldRoot still renders the empty fallback. Focused 186 assertions PASS;
full aggregate 9 Python / 5,599 Godot plus import/Asset Lab smoke PASS. Clean
real graphics: 31 PASS, four fresh captures. R2 external snapshot/restore
4,453 files PASS; R0 preservation comparison 3,958 files unchanged. Renderer
spike, generator, rebasing, streaming, world persistence and M7/M8 remain open.
[R3 handoff](../archive/rebaseline/R3-world-substrate.md) records paths and limits.

Additive seed-world-selection request is `Planned`, documentation only after
consolidating already-updated canonical specs/domains. WorldDescriptor owns
identity; immutable seed, new isolated catalogue, protected saves, pinned MIT
PixelPlanets review before use, deterministic gameplay-independent preview,
existing UI/root and no new autoload/scene switch. No host/join/discovery before
M7. Runtime begins only after accepted R4. [Canonical contract](../domains/ui-and-input/world-selection-contract.md).
Fresh docs check: 78 files / 173 local links, no broken targets; 37 unique
acceptance IDs. This is not feature runtime or release acceptance.

## 2026-09-11 — R2 gate and Moosling prerequisite checkpoint

R2 `Implemented`: complete inventory/farming/UI/input/data/save/transport
excision, minimal strict schema 3 and protected old-save path. Final aggregate
PASS: 9 Python / 5,413 Godot assertions, import and Asset Lab smoke. Graphics
PASS: clean 31, HUD 82 at 960×600 and 1440×900, motion 272 with 77 fresh files.
Manual window closes caused earlier motion FAILs; user confirmed, complete
rerun passed. New harness requires completion/freshness and preserves attempts.
Dead-code/preservation, exact logs/captures, deferred hardware/export/M7 gates:
[R2 handoff](../archive/rebaseline/R2-no-inventory.md). No user save or sprite changed.

Moosling: exact source task's two conversation turns/attachment read; external
snapshot verifies 2,835 export hashes and all 128 historical reviewed frames.
Fresh Idle/Walk technical QA PASS, each 1,449 PASS / 128 visual REVIEW; five
new audit safety tests PASS. Current visual/runtime gates NOT_RUN. No active
integration: M4 friendly_animal/player_companion, with source/raster/provenance
and entity/spawn/save/network obligations in the
[contract](../domains/characters/moosling-integration-contract.md).
R3/R4 and product completion remain `Planned`/unfinished.

## 2026-09-11 — Moosling phase-gated integration request

The active implementation task was instructed to inspect the dedicated Moosling
animation session, verify candidate files/hashes/QA/playback, and integrate the
asset only when the world phase supports a real roaming mob. No static fixture
placement is permitted in the clean world. Entity, spawn, biome, navigation,
collision, streaming, persistence and multiplayer contracts remain required;
combat behavior is excluded unless the mob is classified and implemented under
M6.

## 2026-09-11 — R1 clean shell gate

R1 `Implemented`: neutral WorldRoot/Asset Lab, seven obsolete composition/data/
UID files removed with R0 recovery, no live fixtures/plots/stations or hidden
world actions. Fixed initial HUD 0×0 output without changing art. Full aggregate
PASS: 9 Python, 5,483 Godot assertions, import/Asset Lab smoke. Graphics PASS:
31 clean-world, 272 motion, 82 HUD each at 960×600/1440×900; day/night inspected.
Active player/quality_v5/shader/art hashes unchanged; isolated wall/review tests
replace obsolete house/fixture assertions. R2-R4 remain `Planned`, no user saves
touched. Scope, failed intermediate tests, retained consumers and R2 entry:
[R1 handoff](../archive/rebaseline/R1-clean-shell.md).

## 2026-09-11 — R0 preservation gate

R0 `Implemented`; R1-R4 remain `Planned`. Added explicit-input snapshot and
six safety tests. External capture and isolated restore verify all 4,445 files.
Fresh aggregate: 9 Python/5,438 Godot checks and import/Asset Lab smoke PASS;
graphical motion 272 PASS, HUD 84 PASS each at 960×600/1440×900. Historical
register FAIL: 581 absent files and one scene hash mismatch, carried without
changing art or approval hashes. No gameplay or user-save changes. Full scope,
dependency audit, artifacts and R1 entry: [R0 handoff](../archive/rebaseline/R0-baseline.md).

## 2026-09-11 — final v2 specification consolidation

Read all three supplied files and compared their normative requirements with
the existing canonical documentation and observed project-state baseline.
Resolved renderer, dungeon, inventory and Perlin/world-model contradictions in
favor of a reversible evidence gate, recurring dungeon runs, complete legacy
inventory removal and hierarchical semantic generation. No source, scene,
asset, save or runtime file was modified. Implementation remains pending the
R0-R4 sequence and mapped M2-M8 gates.

## 2026-09-10 — latest animation tasks incorporated

Read the relevant recent tasks from their first request through their available
end: `01a0876a-355c-79e2-8349-fc1f8cf5dfba` (bodyparts/quality_v5),
`01a0866f-afb8-75c3-b3be-44bb60331c87` (capture and reference-only
`jump_south`) and the now-completed
`01a08c98-dec0-7303-a98b-48809cf07610` (animation skills/tooling). Four
project-local skills, source-backed session/reference records, guarded
production/QA/export helpers and a portable review viewer now exist. These
files were produced by the separate animation-tooling task; this documentation
rebaseline did not overwrite its concurrently edited paths.

The proven workflow and its limits were linked into the technical paper,
master prompt, AI contract, character/testing domains, project state, issues
and execution Goal. Selected paths work, but `ANIM-TOOL-001` prevents bounded
tool validation from being misreported as complete art or Godot acceptance.

## 2026-09-10 — clean-world and inventory-removal specification

Inspected the latest relevant animation tasks and verified their results against
the active quality_v5 registry/source/runtime records, `player.gd`,
`main.tscn` and current validation evidence. Authored breathing and quality_v5
motion are integrated; the separate `jump_south` rig clip remains reference-
only. Residual art/runtime limits are recorded in the character domain.

Mapped current populated-world and inventory coupling through `app.gd`,
`valley.gd`, fixture placement, session UI, world/farming rules, transport,
save schema, data and tests. Added the mandatory R0-R4 transition plan, clean
world/Perlin chunk contracts, non-destructive save rule, phase handoff gate and
repeated dead-code audit. Documentation only; no gameplay source or user save
was modified.

## 2026-09-10 — reviewed local Default motion and attack foundation

Completed local E/W heel-mask reconstruction without whole-foot scaling;
rebuilt standing exports and reviewed all directions, frames and playback.
Activated quality_v5 only after dated external backup. Rebuilt both jumps from parts with rigid torso textures;
reconstructed full E/W far limbs and corrected sole ownership. Matched-phase
width/shading and exact torso invariance are recorded in the v5 source report. Existing registry,
player state machine, SpriteFrames, glow and occlusion remain the runtime path.
Added weighted durations, authored idle, flight/grounded-landing control,
gait-phase continuity and GUI-aware alternating single-hand attack lifecycle.
Source parts and frame layers are retained with `.gdignore`. See
[contract and restoration](../domains/characters/animation-integration.md).
Validation results are recorded separately in the validation log.

## 2026-09-08 – documentation and specification synchronization

Inspected the active player, asset registry, character shader, HUD, world/save
state and their real test suites before updating status. The directional
idle/walk/run/jump/sit/sleep state machine, body-rift glow shader and HQ-v3 HUD
presentation are implemented. The HUD resource values are static placeholders;
the local save schema contains no health, rift-energy or stamina fields.

Added a dedicated player-state documentation domain and canonical
`PlayerVitalsState` contract. Stamina now has explicit authority, bounds,
running/action consumption, delayed recovery, sleep/rest restoration,
persistence and negative-test requirements. This is a binding planned contract,
not a claim of runtime implementation. No source code or asset changed.

## 2026-09-08 – eight-view character correction

The first live v1 candidate was retained and marked rejected after user review:
its rear head read as two lobes and the requested feminine/slender body did not
change the silhouette. The request had used only the south sprite in v3
reference mode, which rotates an existing design rather than reliably applying
a multi-view body edit.

Added the v2 eight-view reference/provenance set, binding feminine/neutral/
masculine body presets, explicit rear-head anatomy and the correct PixelLab
state/style operations. Fixed ZIP direction discovery so animation directions
are read from parent folders. Updated the Asset Lab generator and visual review
gate; no additional live job or promotion occurred.

## 2026-09-08 – controlled generated-asset system

Replaced direct manifest authoring as the future asset path with a versioned
registry and strict one-way generation flow. The former manifest and all old
files remain unchanged as `legacy`; player, fixture and item consumers now use
the compatibility-capable registry loader.

Implemented the first character slice: binding Rifthollow style prompt,
standard-v3 default, explicit Pro mode, asynchronous jobs, safe ZIP
normalization, exact idle/walk/run/action metadata checks, staging, manual
promotion/activation and a real-renderer Asset Lab. No live PixelLab request or
promotion occurred. Other categories remain schema-ready but unsupported until
they receive their own contracts.

Added an Asset Lab `Generate` tab so a developer can enter character
instructions and an API key directly. The mandatory style remains tool-owned;
the key is masked, held only for local child-process creation, cleared
immediately and never placed in command arguments. Both tabs were rendered and
inspected at 1280×800 and 960×600.

## 2026-09-07

Historical record: the authored-start-village sequence below was superseded on
2026-09-10 by the mandatory empty-world R0-R4 transition. Settlement content is
now deferred until the clean chunk substrate and later M5 work.

The project direction was rebaselined from a valley-focused farming RPG to a
rift-being RPG with equal farming, exploration and world-building pillars.
EarthBound is recorded as a tonal reference only. The new direction specifies
an authored start village, deterministic seed/chunk outer world, one-time
per-world rift dungeons, personal rift-energy progression, shared co-op world
state and a local curve-shader presentation effect.

The energy-tool contract was refined: tools are generated during implementation
as real 3D procedural mesh/material runtime objects. Shaders provide the flat,
graphic and visually 2D-like appearance. Each tool requires a design record,
runtime evidence and behavior tests. Ordinary characters, crops and items remain
2D.

No gameplay implementation was changed in this documentation pass.
