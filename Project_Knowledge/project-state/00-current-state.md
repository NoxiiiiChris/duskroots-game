# Current state — 2026-10-03

The binding plan is the roadmap
[alpha-plan.md](../../Documentation/alpha-plan.md), restructured with the user
on 2026-09-30: it is generated from `Documentation/roadmap/roadmap.json` by
`tools/roadmap/build_roadmap.py`; the decisions and specifications behind it
live in `Documentation/plan/` (section numbers of the former single-file plan
kept); the former plan and the retired Codex-era plans, specifications,
prompts and logs are archived in
[Documentation/archive/](../../Documentation/archive/README.md). The user's
page with notes is `~/Desktop/Duskroot-Roadmap.html`.

Release path (user 2026-09-30): the closed Playtest A9 (private builds,
target Spring 2027), then the only performance test, then the alpha release
(Steam Playtest app, date open).

- Done: A1 to A4.5; A4.7 terrain v6 merged on 2026-09-30 (`c68c8cdc`) and
  closed by the user the same day
  ([alpha-a47-terrain.md](../../Documentation/progress/alpha-a47-terrain.md)).
  Also in `main`: the fragment mobs with lava on the stream system
  (`8ae9bd6d`, [fragment-mobs.md](../../Documentation/progress/fragment-mobs.md)),
  their A8 sounds, the audio system, the Dämmerkodex review build, the
  terrain job-queue fix (evicted chunks drop their waiting jobs, `aea234f1`),
  the shared Blender master-builder modules (`ac8787c1`) and the Rifthollow
  animation package: 31 clips (turn, transitions, strike combo, idle
  variants, gestures, sits) with `PlayerClips`, `PlayerSeat`, `PlayerStrike`
  and 32 sound events, approved by the user and merged on 2026-09-30
  (`6fc8e782`, [docs/pipeline/README.md](../../docs/pipeline/README.md#rifthollow-clips-2026-09-30-integrated)).
- Also in `main` (branch `feature/rifthollow-movement`, tested and approved
  by the user and merged on 2026-10-01): nine Rifthollow movement clips (wade,
  wade idle, trudge at 85 % speed, stagger with pixel stars, knockback, a
  back-fall death that dissolves into rift pixels, respawn, breaststroke swim
  and treading water with the underwater body tinted), `WorldGait`,
  `PlayerFate`, `PlayerBodyFx`, `PlayerAirPoses` and five sound events
  ([docs/pipeline/README.md](../../docs/pipeline/README.md#rifthollow-movement-clips-2026-10-01-integrated)).
  Deep water stays closed. Scheduled by the user on 2026-10-01 (roadmap,
  creatures track): cliff drops with fall damage in A4.8, the movement
  package (swimming, ledge pull-up, glide) after the A4.8 merge and before
  A5, the respawn screen in A5, the pull-up and glide unlocks in A6.
- Sylvaroth on the Ancient test stage (promo/dev only, never in normal play):
  layered runtime export, `AncientActor` script API for the TikTok captures,
  `--stage=ancient` grass-biome stage, 17 sound events; merged into `main` on
  2026-10-01 (`dd155438`)
  ([docs/pipeline/README.md](../../docs/pipeline/README.md#sylvaroth-in-the-game-test-stage-and-script-api-branch-featuresylvaroth-integration-2026-09-3010-01)).
- In progress: the world-contact work (branch `feature/actor-world-contact`,
  2026-10-01, merged into main 2026-10-02).
  - Work package 1, Sylvaroth locomotion and the shared actor ground contact
    (committed, `5c11aed1`): the world's 100 ms beat, start and stop
    transitions, three gaits (walk, slow, march), runtime export v2, per-foot
    contact (`ActorFeet`, `Footfalls`, `CameraTremor`); the user approved the
    gaits on 2026-10-01 and wants this quality for every actor
    ([docs/pipeline/README.md](../../docs/pipeline/README.md#sylvaroth-in-the-game-test-stage-and-script-api-branch-featuresylvaroth-integration-2026-09-3010-01),
    [creatures.md §8.2](../../Documentation/plan/creatures.md)).
  - Work package 2, the shared world contact of every mob (committed,
    `949b9180`; `main` with the Rifthollow movement batch is merged into the
    branch, `31414518`: mobs now use `WorldGait` like the player, so they also
    trudge through snow and swamp at 0.85, `Footfalls` carries the gait
    presentation for everyone, `FootstepDust` reports the player's strides
    through it with main's values, and a step that is part of a cliff is a
    wall: no hop against it): the new `ActorContact` keeps each mob body on
    the ground under it (also under rift edits), hops steps where the way is
    free and falls drops (a body killed in the air comes down), eases small
    steps at 1.5 m/s, slows it where the player wades or trudges, keeps it out
    of lava (the Slime now burns in it, a flame slime at half and not immune)
    and gives terrain edits its real body radius; every creature stride and
    landing carries the surface step sound with dust, snow or a splash
    (footfall weights: Kiesel-Molch 0.8, Eisschnepfe 0.3, Glutkäfer 0.4); the
    companion Moosling jumps to the player only beyond 30 m; the Ancient uses
    the same contact (no hops) and is stopped by cliffs, solid props, pieces
    and deep-water lids (`blocked(at)` before `arrived`).
    Checked: prop stage "creatures" pixel-identical to the baseline, a scratch
    run with the real game
    ([docs/pipeline/README.md](../../docs/pipeline/README.md#world-contact-of-every-mob-actorcontact-user-2026-10-01)).
  - Work package 3, abilities act on the world (built on top of work package
    2; built, reviewed and committed on branch `feature/actor-world-contact`
    2026-10-02, merged into main 2026-10-02; user decisions 2026-10-01 and
    2026-10-02): the new `WorldImpacts` resolves every ability as a blow:
    damage and knockback for the player and the creatures in reach (hit
    creatures fly back; the player is thrown back only by a push of 5 m/s or
    more, a lighter blow only nudges a step with the hurt gesture), the cover
    swept or scarred, props rocking and tree crowns shedding leaves, splash in
    water and sparks in lava; only heavy blows dent the terrain, permanently
    like rift edits, and the world actor touches no column of any rift-core
    plot, the player's own included (`submit` refuses the actor "world", host
    code edits through `submit_as_world`); small mobs leave only marks that
    regenerate. Mobs do not strike each other on purpose but nobody blocks for
    good (`BlowHold`: a creature holds its blow while another stands in it,
    waits 0.6 s, then circles to a free side); a creature hit by anyone but
    the player flinches and goes on with what it was doing, only the player's
    blow turns it on the player. The fragment mobs' attacks, the Slime's lunge
    and the player's rift slash (`RiftToolFight`) are blows; Sylvaroth's slam,
    swipes, root spikes, thorn volley, roar, charge, emerge and submerge
    (`AncientBlows`) are blows on the test stage only (test values; he plays
    hit_react or stagger when hit standing and has no health);
    `AncientStage.steady(app)` gives steady captures (tremor off, the player
    out of the blows). Checked (2026-10-02): a stage check with 64 assertions
    passes (forged world intent refused, plot columns untouched, a light blow
    nudges 0.20 m and a hard one throws 1.30 m, mobs wait, circle and bite,
    flinch and resume), the prop stages "creatures", "world", "furniture" and
    "ancients" (day and night) pixel-identical to before, the blows capture
    runs for all eight clips with blows. Known limits: see
    [03-open-work.md](03-open-work.md)
    ([docs/pipeline/README.md](../../docs/pipeline/README.md#abilities-act-on-the-world-worldimpacts-user-2026-10-01)).
  - Binding since 2026-10-01 (AGENTS.md, Locomotion quality rule): the
    quality of Sylvaroth's locomotion holds for everything that walks and is
    built or rebuilt through the Blender pipeline. The rework of the
    Rifthollow and the six existing mobs runs figure by figure, each in its
    own session (user 2026-10-02): the shared foundation (step planner, gait
    walker, motion-data export) and the Moosling (runtime v4, four gaits) are
    done and approved 2026-10-02 (`76d1353b`, branch
    `claude/charming-yalow-d31da3`); the Rifthollow (runtime v2; v3 since 2026-10-04 with 6-pose variants of the
    walk, the run and the trudge as an open choice for the user's pick) is done and
    approved by the user 2026-10-03 (branch `claude/practical-vaughan-4f0ada`,
    merged into main 2026-10-04): walk, run, wade and trudge are
    planned gaits (65 planned clips, 104 poses), the figure steps with each
    pose (`PlayerStride` advances the poses by the body's way; paces, physics
    and input unchanged), turns of 90 degrees or more are a hop, 24
    gait-change clips, every foot has its own step sound, print, dust and
    splash (`ActorFeet`); the Fadenfuchs (runtime v2) is done and approved by
    the user 2026-10-04 (branch `claude/great-mclaren-a7a115`, not yet merged
    into main): `GaitWalker` with `ActorContact` and per-paw `ActorFeet`,
    walk 0.3 m/s (8 poses), a new trot of 1.0 m/s (4 poses; wander legs of
    3 m or more) and the gallop of the flight at 2.6 m/s (6 poses), 40
    planned clips (173 poses, all 100 ms: starts, stops, curves, gait
    changes, 45 degree step turns, a hop turn in a hurry), one pivot for
    every direction, its own step sound every 0.3 m, the juvenile at 70 % of
    the pace, a wave in the tail (also in the nine keyed clips, re-rendered
    and approved again); runtime `fadenfuchs/v2` and `v2_juvenile` (v1
    removed from the repo); Kiesel-Molch, Glutkäfer, Eisschnepfe and Slime do
    not meet the rule yet, in this order, each in a fresh session
    ([docs/pipeline/README.md](../../docs/pipeline/README.md) "Planned
    locomotion", "Rifthollow (runtime v2", "Fadenfuchs (runtime v2").
- Gaiathyr, the second Ancient: phase 1 (Blender master, clips, FX layer,
  pixel look, review page) was built on branch `claude/amazing-neumann-ff3c25`
  (2026-10-02), approved by the user (2026-10-03: the clips, the look, the start
  and stop lengths, the chest core) and merged into main. Phase 2 (built 2026-10-04 on branch
  `claude/peaceful-shaw-dea9e4`, merged into main 2026-10-04) puts him on the test
  stage (`--stage=ancient --ancient=gaiathyr`): runtime export v1 (127 MB, palette
  strips), `AncientActor` with per-limb ground contact (weights fists 10, feet 7),
  blows with test values, 24 sounds `sfx_cr_gaia_*`. The
  source model is a colossus on fists and feet and stays two-armed as
  delivered (user 2026-10-02; the briefing's four-armed rig does not apply).
  Own rig with all four limbs on IK (a free arm is authored as joint angles
  through the new `creature_limbs.py`), 39 clips (882 poses) at the world's
  100 ms beat with gaits planned by `creature_gait.py` (four-beat slow stride,
  walk and march, a gallop for the charge, starts, stops, turns of 45 and 90
  degrees), the FX layer (basalt columns, crystal shards, boulder, rock shell
  slabs, modelled angular dust clouds in the ground's colours; no polygon
  limit for effects since 2026-10-02) and the C+ look; 6 m to the crystal tip,
  sprite density 0.030. Shared code lifted out of Sylvaroth's modules:
  `clip_motion.py`, `creature_limbs.py`; Sylvaroth and the Moosling are
  unchanged (checked, see [06-validation-status.md](06-validation-status.md)).
  Next: phase 3 in its own session (state table,
  canon row, handover of Nerevyth)
  ([docs/pipeline/README.md](../../docs/pipeline/README.md#gaiathyr-ancient-2-phase-1-approved-2026-10-03),
  [plan §14.7](../../Documentation/plan/ancients.md)).
- In progress: A4.8 depth, water and caves (the former A4.6 is its part 4),
  branch `claude/jovial-lamarr-218ce6`.
- In main since 2026-10-02: world props batch 1 (ruins and nature fillers,
  including the magic variants): self-modelled Blender props, ruin sites and
  scattered groups, plants on the cover layer, the hum of the glowing ruin
  parts; props with status `review` in the registry
  ([world-props-batch1.md](../../Documentation/progress/world-props-batch1.md)).
- In main since 2026-10-04: plants for the bare biomes (stone, snow,
  desert, ash; four kinds each, 17 models, one glowing detail per biome,
  each plant under its biome's cap); look approved on mockups, density
  doubled by the user on in-game captures; status `review` in the registry
  ([bare-biome-plants.md](../../Documentation/progress/bare-biome-plants.md)).
- Next: A4.9, the rest of the magic and ash biomes (mockups first).
- Performance: no checks during development; findings for the final test in
  [performance.md](../../Documentation/progress/performance.md).
- Tests: the old suites were deleted on 2026-09-29 by the user's decision;
  `tools/check.py` runs the Godot import, the file audits, the roadmap check
  and `game/tests/test_terrain_v6.gd` (41 checks); each phase adds the tests
  that guard it.

Older state (2026-09-23 and before): [history/2026-09-23/00-current-state.md](history/2026-09-23/00-current-state.md).
