# Known issues

- `ENTITY-002` — `Planned`: level/element HUD projection and element-constrained
  character setup are absent; current accent controls remain presentation-only.

| ID | Status | Issue |
|---|---|---|
| UI-006 | Implemented | R1 fixes zero-sized HUD output on startup without resize; initial dimensions and exactly-one-layout assertions plus real captures cover the fix. |
| UI-001 | Implemented | Legacy objective-journal and mandatory house-visit presentation removed; no objective UI remains. |
| UI-002 | Planned | Final accessibility, rebinding and responsive layout are open. |
| UI-003 | Implemented | Low-resolution HUD slices and small controls replaced by HQ-v3 artwork, central sizing and 18px screen text; 960x600/1440x900 visual checks cover the revised paths. |
| UI-004 | Partially Implemented | Health, rift-energy and stamina slots are visually implemented, but values are placeholders and the third runtime node retains a legacy mana-oriented internal name. |
| UI-005 | Implemented | R2 modal/input/layout/icon/state removal and full source/tree/input/HUD/aggregate gates PASS. |
| UI-007 | Planned | No local-world catalogue, seed validation flow or deterministic globe-preview UI exists; multiplayer presentation must remain non-connectable before M7. |

2026-09-08: the HUD now has native integer scaling and validated 960x600 /
1440x900 corner layouts. Rubik and Pixelify Sans cover German glyphs and HUD punctuation;
full localization layout and target-device QA remain open.
The old large-panel, oversized-bars and fractional-stretch defects are fixed;
render checks guard transparent gaps and the actual fluid clipping boundary.
Binding game typography: **Rubik** (SIL OFL), Regular 400 / Bold 700 for all screen UI; **Pixelify Sans** (SIL OFL), Regular 400 / Bold 700 for lore, dialogue and Label3D world text.
All game text and future instructions must follow the two-role
[typography contract](../../../Documentation/domains/ui-and-input/typography.md).

## Application-shell findings

- UI-008 — `Planned`: central Settings/application-state and real audio/display
  adapters absent; runtime entry requires accepted R4.
- UI-009 — `Planned`: save_status has no visible reader, Continue starts rather
  than loads, no load-cancellation protocol, and menu simulation policy differs
  from the old pause description. Source findings, reproduction tests NOT_RUN.
- UI-002 remains `Planned`: mouse-only punch dispatch must be covered by real
  keyboard/controller remapping and context-isolation tests.

[Detailed issues](../../issues/open-issues.md#application-shell-findings--2026-09-12)
and [contract](decisions.md#2026-09-12--application-shell-contract).
