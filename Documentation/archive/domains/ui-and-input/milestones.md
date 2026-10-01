# Milestones

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../../../alpha-plan.md), [AGENTS.md](../../../../AGENTS.md) and
> [CLAUDE.md](../../../../CLAUDE.md) win; index: [archive/README.md](../../README.md).

R2 `Implemented` (2026-09-11): complete source/data/modal/payload
excision and minimal schema 3 exist; full phase gate and evidence tracked in
[R2 handoff](../../rebaseline/R2-no-inventory.md). Product milestones remain open.

R1 `Implemented` (2026-09-11): clean bootstrap/removal, full regression and
graphical gate pass; acceptance tracked in
[R1 handoff](../../rebaseline/R1-clean-shell.md). R2 gate is recorded above; product milestones remain open.

HQ-v3 (`Implemented`): larger reviewed generated tiles, central UI sizing and passive hover
fade are integrated. This completes the scoped readability pass at 960x600
and 1440x900; full accessibility and target-device acceptance remain open.

2026-09-08: Rubik is the binding screen font; Pixelify Sans remains explicit
for lore/world fonts, with native UI scaling, shader fluid/pulse and restrained metal/icon
highlights. Typography contract and automated provenance gates are integrated.

- M1 (`Partially Implemented`): visual health, rift-energy and stamina slots
  exist; bind them to authoritative `PlayerVitalsState` and add action feedback.
- R2 (`Implemented`): removed the bag/satchel modal, inventory input and all
  inventory-only HUD hiding/layout branches without regressing the core HUD.
- M2: minimal clean-world HUD and moon/stars state.
- Post-R4: add keyboard- and pointer-accessible local-world catalogue UI using
  immutable seed descriptors, validated custom seeds and explicit deletion
  confirmation. Reuse existing root/menu and pixel-scale contracts.
- M3: farming/building feedback without objective journal.
- M8: accessibility, focus, scaling, error and release-state review.

2026-09-08: floating tileset HUD presentation `Implemented` and locally verified;
portrait height exceeds the complete three-bar stack. This does not complete
domain vitals/energy feedback or M8 accessibility/localization acceptance.
Binding game typography: **Rubik** (SIL OFL), Regular 400 / Bold 700 for all screen UI; **Pixelify Sans** (SIL OFL), Regular 400 / Bold 700 for lore, dialogue and Label3D world text.
All game text and future instructions must follow the two-role
[typography contract](../../../domains/ui-and-input/typography.md).

## Application-shell follow-up

- M0: specification integration `Implemented`; M0 overall remains partial.
- Post-R4/M2: Settings core/store -> real input/display/audio adapters ->
  existing-menu Settings UI -> bootstrap/application state -> local catalogue ->
  world load/readiness. All runtime slices `Planned`; no early Settings core.
- M7: actual multiplayer authority and reconnect; no earlier host/join.
- M8: device, macOS/Retina, accessibility, performance and export qualification.

[Dependencies, files, validation and DoD](../../../domains/ui-and-input/decisions.md#2026-09-12--application-shell-contract).
