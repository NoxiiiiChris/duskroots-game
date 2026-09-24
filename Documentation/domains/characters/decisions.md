# Decisions

- Moosling is permanently the friendly M4 reference Entity and future
  companion, never a hostile M6 alternative. Its v3 package is the user-
  accepted visual production baseline: do not regenerate or restart general
  art review; hash/import/backup/runtime checks remain required.
  [Contract](moosling-integration-contract.md).
- Slime-v2 is the accepted visual production baseline for the first hostile M6
  Entity. Preserve its clips; keep AI/damage authority outside `SlimeMotion`.

- One species with individually distinct characters.
- Living entities remain 2D authored sprites in the binding
  [sprite-driven spatial 2.5D presentation](../../architecture.md#binding-sprite-driven-presentation-architecture--2026-09-20).
  Node3D placement or other invisible spatial infrastructure does not make the
  visible environment a true-3D asset pipeline.
- The species is the Rifthollow; the internal identifier is `rifthollow`. This
  terminology is fixed across active specifications.
- The active character state machine owns quality_v5 directional idle, walk,
  run, jump, sprint-jump, sit, sleep and left/right punch transitions.
  Player-resource and damage rules belong to their domains.
- The player's accent/rift colour is a projection of persistent element state,
  not a free cosmetic or shader-owned gameplay value.
- Preserve quality_v5 throughout the clean-world/inventory rebaseline. Do not
  repair sprite pixels as part of that work.
- Character art must not imitate EarthBound or another protected franchise.
- New character versions use individual PNG sequences plus the canonical asset
  registry. The old manifest remains a compatibility source only.
- `ACCEPTED` (2026-09-21): every future directional player, character,
  creature and mob presentation uses only North, South, East and West.
  Diagonal movement stays normalized and selects a cardinal visible state by
  the global facing rule (held keys: last pressed wins; analog/mobs: dominant axis, amended 2026-09-23). No diagonal clip or variant is a
  future acceptance requirement.
- The first Sprite-Fusion Rifthollow set must provide the required clips in the
  four cardinal directions from the complete normal Idle/South source and its
  approved identity references. Separated body parts and the retained PixelLab
  eight-view character are not the canonical Sprite-Fusion input.
- The active `duskroot_default`/`quality_v5` eight-direction files remain
  unchanged until a separately authorized, tested migration. Old diagonal
  files require zero-reference proof and verified external backup before any
  removal.
- Automated validation cannot approve art; promotion and activation are manual
  and distinct.
- Character animation authoring, QA, variants and integration use the four
  project-local `.agents/skills/duskroot-*` workflows and their single shared
  `docs/animation-pipeline/` contract. Technical PASS, visual REVIEW, live
  Godot evidence and human approval remain separate gates.
