# Current state

The existing `punch` action (left mouse) now starts one alternating strike via
`_unhandled_input`. GUI-consumed clicks, held buttons and rejected busy clicks
do not start another attack. See [input and hooks](../characters/animation-integration.md).

Status: `Partially Implemented` overall; HUD presentation framework:
`Implemented`.

Level/element HUD binding and post-world-selection character setup are
`Planned`. Existing accent controls are presentation-only; they do not yet
write authoritative PlayerEntity element or a world-scoped player profile.

R1 removes populated-world composition and disables legacy station actions.
The HUD now queues its first layout after entering the tree: previously an
unresized launch could leave a visible layer with 0×0 output. New HUD and
clean-world tests check initial dimensions without a corner change or resize.
HUD art/shaders, typography and integer-scaling rules are unchanged.

Local HUD and menu exist; R2 removes the inventory modal. The floating HUD uses reviewed generated
HQ-v3 tiles, a fixed 64x64-native upper-body portrait and three
124x12-native fluid bars. Actual alpha clipping, pixel-quantized waves/bubbles,
integer output scaling and Rubik screen typography replace the large background
panel. The three visual resource slots are canonically health, rift energy and
stamina. Their values and the player name remain placeholders;
time/XYZ/facing are live.
See [quality-v3.md](quality-v3.md) for sizes, generation provenance, fade and
input contracts. The composite is 424x200 physical pixels at the two target
resolutions; after 2.5 seconds idle it fades to a readable 80%, with a 0.2-second hover return to 100%.
Menus and tools use 560px minimum widths and 18px minimum screen text. The
inventory modal, scrim, focus/layout code, action, item-icon callbacks and
bag-only HUD/flashlight/menu branches are removed in R2; the HUD and title/menu remain.
The health/rift-energy/stamina state binding and energy/tool domain system
remain `Planned`. The F6 development animation
lab still exposes glow, colour and day/night controls.

Seed-based local-world catalogue UI and deterministic preview cards are
`Planned` after R4. A future multiplayer tab must render an explicit planned or
empty state until M7; it must not imply an available host, join or discovery
path.
Binding game typography: **Rubik** (SIL OFL), Regular 400 / Bold 700 for all screen UI; **Pixelify Sans** (SIL OFL), Regular 400 / Bold 700 for lore, dialogue and Label3D world text.
All game text and future instructions must follow the two-role
[typography contract](../../../Documentation/domains/ui-and-input/typography.md).

## Application-shell inventory — 2026-09-12

Specification integration: `Implemented`; new runtime work: `Planned`, only
after accepted R4. Source inspection, not fresh runtime validation:
- Startup `Partially Implemented`: app._ready synchronously constructs the
  neutral world/player/camera/effects/session before show_menu. No central
  application-state or asynchronous load coordinator exists.
- Existing local title/menu and input lock are `Implemented` foundations with
  earlier documented validation; Input as the target remapping/context system
  is `Partially Implemented`. InputMap installs physical keyboard and mouse
  actions. Punch dispatch accepts only InputEventMouseButton.
- Central Settings, configuration persistence, display/audio adapters and real
  world loading are `Planned`; no corresponding production services or autoload
  registration were found. Development tuning controls are not user Settings.
- Continue Duskroot calls start_session even when a save exists; a distinct
  Load-last-session button calls load_session. No load-request cancellation
  protocol exists. save_status has no presentation reader in game/scripts.
- Menu locks player controls but session time continues; pause policy needs an
  explicit decision before changing it. All new runtime acceptance is NOT_RUN.

[Canonical contract and ordered slices](decisions.md#2026-09-12--application-shell-contract).
Findings: UI-008/UI-009; rebinding stays UI-002, catalogue UI-007/WORLD-007.
