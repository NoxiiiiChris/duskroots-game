# Alpha A4 — Structures + base (2026-09-27)

Branch `claude/elegant-davinci-15e1f0`; decisions in
[alpha-plan §7.1](../alpha-plan.md#71-a4-decisions-user-2026-09-27). Kept
in its own file because `issues/open-issues.md` and
`progress/validation-log.md` carry uncommitted work in the main checkout;
fold it in when that work is committed. Not accepted yet: the user owns the
visual review and the merge.

## What exists

- **Structure layer** (`world/structure_layer.gd`): pieces (core, door,
  window, fence, chest, echo) and plates (floor/roof slabs, groups for
  stepped roofs) on the 0.5 m column grid; own region files
  `s.<rx>.<ry>.dkst` (atomic flush like terrain edits, emptied chunks keep
  their revision). Physics layer `STRUCTURES` (32).
- **Structure authority** (`world/structure_authority.gd`): headless
  intents (place / plates / remove / door / chest / upgrade / trust) with
  schema, duplicate, rate, range and stale checks; costs and refunds; simple
  support (3 m overhang); door/window lintels; plots of 16/24/32 m with
  level, material, essence and the A6 tree node; protection (owner + trust,
  4 m gap between plots); matter echo (10 %, anyone may take it, decays
  after a game day); respawn at the own core. Terrain hooks: locked columns
  and the roof ceiling.
- **Presentation** (`world/structure_presenter.gd`): per-chunk box meshes
  in the tile-pack look, double-sided; plot pylons with stepped hover and
  the plot line in Shape/Dissolve; doors and chest lids swing in five hard
  frames with a settle and threshold dust; home cutaway (terrain shaders
  hide the camera-side walls above 1 m, roof plates are hidden, doors and
  windows in cut walls shortened; the cut surfaces are real geometry —
  crowns in the material's top look with outline and lip, vertical faces
  where a far wall meets a cut one — so no dark holes or see-through faces).
- **Base gameplay** (`gameplay/base_controller.gd`, `world/housing_rooms.gd`):
  E at door/core/chest, room recognition (walls, roof, door) → home
  (HP 2/s, double rift refill, no rain, "Home" note), respawn and echo.
- **Rift tool**: Bauten ring on the radial (core, door, window, fence,
  chest, plate, gable/hip roof lids drawn by hand), R / LB rotates, cancel
  a stroke with Esc / RMB / B, cost preview; empty materials leave the ring.
- **Panels** (rift artefacts, `presentation/artefact_panel.gd`): core stele,
  chest casket (lid, grid, front strip), fusion altar (crucibles, inlaid
  channels, result socket, tray, recipe equations); glow outline on every
  cut-out piece and icon (thicker on hover/selection).
- **Rendering rules**: sprite depth rule for player and mobs
  (`art/shaders/character/dr_sprite_depth.gdshaderinc`) — nothing behind a
  figure cuts into it; the player's see-through silhouette only where
  something really stands in front (inverted depth test). Hard stepped sun
  shadows; the blob shadow stays on the ground during jumps.
- **Tool fixes**: soft/hard mix without leftovers or neighbour changes;
  never wedged in narrow holes.

## Verification (2026-09-27)

Suites run one by one with a 240 s watchdog; all green. `test_slime_combat`
was removed from the project (user decision 2026-09-28: outdated tests are
dropped instead of updated). Adjusted contracts: `test_foundation` / `test_art_ui` (player
sprite now carries the depth-rule shader, silhouette is a depth pass, not a
collider ray), `test_matter_memory` (A4 recipes, 6-bit layer packing, wall
shader). New: `test_structures` (73 checks incl. housing). Review captures:
`game/tests/capture_a4_review.gd` → `artifacts/a4-review/`.

## Open

- Visual review of the A4 captures and panels by the user.
- Villages (non-player cores) are only prepared in the data model.
- Co-op replication of structures is A5.
