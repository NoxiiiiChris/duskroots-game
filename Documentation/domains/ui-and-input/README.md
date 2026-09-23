# UI and input

Current character input/animation contract: [reviewed motion and attacks](../characters/animation-integration.md).

## Purpose

Own input abstraction, HUD, interaction feedback, settings,
accessibility and removal of legacy objective UI.

## Boundaries

UI requests domain actions; it does not mutate resources, energy or world state
directly. Developer diagnostics remain separate from player UI.

## Current paths

`input_bindings.gd`, `app.gd`, `duskroot_session.gd` and the current HUD/menu
presentation. The bag/satchel UI was `Deprecated` and removed in R2.

The [seed-based local-world selection contract](world-selection-contract.md) is `Planned` after R4. It reuses
the title logo, UI scale, typography and existing panel/button contracts; it
does not add a scene switch or new global manager without a later architecture
decision.

The current HQ-v3 HUD, generation, sizing and hover/input contracts are in
[quality-v3.md](quality-v3.md). [minimal-hud.md](minimal-hud.md) retains the
earlier v2 hierarchy and original-atlas slicing guide as historical context.
Binding game typography: **Rubik** (SIL OFL), Regular 400 / Bold 700 for all screen UI; **Pixelify Sans** (SIL OFL), Regular 400 / Bold 700 for lore, dialogue and Label3D world text.
All game text and future instructions must follow the two-role
[typography contract](../../../Documentation/domains/ui-and-input/typography.md).

Application startup, user settings and local load orchestration are specified
in the existing [decisions](decisions.md#2026-09-12--application-shell-contract).
M0 specification is documented; every runtime slice, including the Settings
core, waits for accepted R4 and belongs to the post-R4/M2 follow-up.
