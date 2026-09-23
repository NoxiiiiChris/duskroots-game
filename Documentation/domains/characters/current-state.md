# Current state

Creature update: Slime-v2 and Moosling-v3 are user-accepted visual production
baselines. Slime has isolated presentation/motion only; Moosling has accepted
Idle/Walk only. Neither is an active world Entity. Moosling visible K.O. is
`Blocked` by `ANIM-MOOS-001`; this does not block its M4 Idle/Walk integration.

Status: `Partially Implemented`

Binding target distinction (2026-09-21): future visible directional output is
limited to `N/S/E/W`; diagonal movement remains normalized and presentation
uses the stable dominant-axis/last-facing rule. The eight-direction packages
below are verified current-state or historical evidence, not the future output
requirement. Active `quality_v5` remains unchanged until a later authorized
migration proves zero remaining diagonal references and creates a verified
external backup.

Migrationspunkt 7 (2026-09-22) migriert die projektlokalen Charakter-,
Varianten-, QA- und Integrations-Skill-Verträge auf vollständige genehmigte
Referenzen und vier kardinale Ausgaben. Der gehashte achtkardinale
Foundation-Builder bleibt Legacy-Evidenz; kein neuer Kandidat, Adapter,
Godot-Import oder Runtime-Facing ist dadurch implementiert.

The separate south-facing `Body` rig in `game/scenes/main.tscn` has an
`Implemented` editor animation named `jump_south` (2026-09-09): 0.6 seconds,
no loop, 21 transform tracks and four keyed poses. Editor playback and saved
resource checks passed, including return to the rig's default transforms.
This is an authored rig animation; integration into the gameplay animation
state machine was not part of this change.

The existing project has one controllable, registry-backed player with complete
eight-direction eight-frame idle, walk, run, jump, sprint_jump, sleep and
left/right punch clips, plus retained one-frame sit poses. Its code-driven
state machine handles grounded jump/recovery, sit toggling, sleep entry/exit,
movement gates, reset/load cleanup and directional playback. These animation
states are `Implemented` and pass the real runtime contract.

The 2D character body-rift shader is `Implemented`: a material-free base sprite
is paired with a frame-synchronized shader overlay, night gate, pulse and local
rift light. This must not be confused with the `Planned` sprite-driven
energy-tool presentation system or with authority-owned Rift-energy gameplay.

The active artwork is the explicitly authorized local `quality_v5` revision of
`duskroot_default` with registry status `approved`. Its reviewed sources, runtime
paths, backup and attack hooks are defined in [animation integration](animation-integration.md). The retained pre-migration generated
first-slice contract supports eight-direction idle, walk, run
and action candidates, direct generation instructions in the Asset Lab,
technical validation and real Godot review. Its key field is masked and
in-memory only. One v1 candidate was generated live and rejected after review;
the corrected v2 generator now binds all eight default views, a body preset and
rear-head anatomy. No PixelLab candidate has been promoted or activated; the local revision is
a separate, source-preserving integration. PixelLab is retained pre-migration
implementation evidence, not target provider authority. Character
customization, final species silhouettes, player-vitals state and product-M1
rift-energy gameplay remain `Planned`.

Moosling's external candidate has fresh technical PASS: 2,835 export hashes
and 128 historical visual-review frame hashes match; both idle/walk QA pass.
Fresh visual/playback and live scale/stride integration remain NOT_RUN.
Role is `friendly_animal` / `player_companion`, not a hostile enemy. Runtime
integration is `Planned`, earliest M4, excluded from the clean bootstrap.
Exact source session, manifest hashes, provenance gaps and future entity/spawn/
save/network gates: [Moosling contract](moosling-integration-contract.md).

Latest-task extraction, verified against repository artifacts:

- the initial standalone breathing package contains eight directions, eight
  frames each, 300 ms per frame and a 2.4-second loop; it was browser-reviewed
  before later quality_v5 integration;
- quality_v5 now uses those 64 breathing frames as runtime `idle`, preserves
  sleep, and adds reviewed eight-direction walk/run/jump/sprint-jump and
  separate left/right punch sequences;
- the separate editor `jump_south` clip remains saved and validated as a
  reference, but it is not wired into gameplay playback;
- runtime integration and aggregate/graphical checks pass, but the E/W fully
  hidden far limbs are reconstructed rather than original source art, current
  visual review is agent review rather than final human art acceptance, sit is
  still one frame, tool/gather uses idle fallback, and combat has no hitboxes,
  damage, stamina cost or network authority.

The project-local animation toolchain is `Implemented`: four Codex skills are
discoverable from repository root, `game/` and `game/scripts/`; their Skill-
Creator validation is 4/4, the shared checker has 10/10 focused unit tests.
The historical 55-link/723-hash PASS is superseded by R0: 581 missing reference
files and one main-scene hash mismatch. Safe production/export/backup/restore
is proven with isolated candidates. Its production coverage is intentionally
partial: East Walk and North Jump are bounded smoke paths; East/South Idle was
reconstructed byte-identically, while other directions/clips and full live
Godot acceptance were not newly exercised. See `docs/animation-pipeline/` and
`ANIM-TOOL-001`.
