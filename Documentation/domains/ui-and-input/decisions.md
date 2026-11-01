# Decisions

## 2026-10-25 — Menu entries "Runenstein" (user decision after mockups)

Status: `Implemented` on `feature/menu-buttons`. The user found the floating
entries and their gem arrow cheap-looking and chose, from three mockups (rift
plate, rune stone, rift glint), direction B. Idle entries are slate text with
an engraved edge below. The focused entry is lit from within: pale rift-white
letters in two stepped rift bands (1 and 2 canvas units, no soft glow). One
rune stone per menu floats before it. On a focus change the stone glides in
whole texels to the new entry (0.12 s); on a new screen it stands there at
once. It then breathes on the world beat and lifts one texel in the bright
half. Pixel pieces stand on the HUD grid (2 canvas units per texel, 4 px at
1080p). The title row keeps its diamonds and lines on that grid in the slate
and rift colours, with room for the stone between two entries. The codex's
ink buttons stay as they are. Code: `MenuEntry`, `MenuMarker`, `MenuRow`,
`MenuStyle` in `game/scripts/presentation/menu/`. This replaces the focus look
of 2026-09-24 below (gold, blue glow, HUD gem).

## 2026-09-24 — Menu redesign direction (user decision after mockups)

Status: `Partially Implemented` while the pass is in progress. From three
mockups on the real space backdrop the user chose variant A: menu components
float without panels; the focused/hovered entry turns the HUD gold accent with
a soft blue glow and the HUD gem arrow before it; other entries are plain
Rubik text. Layout: title with logo on top and centred entries; world list
with a large floating planet left and entries with mini planets right; key
hints at the bottom. Menus are switchable German/English (Settings), which
introduces a small localization table; this supersedes "the German source is
not a localization switch" for menus. In-game menus keep a dark scrim over the
world for readability.

Implemented 2026-09-24 (`game/scripts/presentation/menu/`: MenuStyle,
MenuEntry, MenuOption, MenuLayout, DuskrootLocale; `game/data/localization/
ui.json`, 212 keys EN/DE): title, world list with floating planet and mini
planets, new world, element choice, loading screen with the HUD bar, delete
and error dialogs, settings (tabs General/Controls/Graphics/Audio, options as
"‹ value ›" switchers, sliders with the HUD gem, key slots), pause menu and
credits. Setting `general/language` = System/English/Deutsch (System follows
the OS when German or English; test runners pin English). Common key names
and all menu-visible save/world messages are translated (user decisions).
Pointer hover takes focus, so mouse, keyboard and controller share one state.

## 2026-09-24 — Local worlds, bootstrap and settings runtime (user decisions)

Status: runtime `Implemented` for settings core/adapters/interim UI, bootstrap
without launch-time world, local catalogue, seed input, planet preview and the
readiness-barrier load; visual menu pass `Planned` (see redesign amendment).
User decisions of this session, which amend the older contracts where they
differ:

- **Old saves retired.** The single save slot (`rebaseline-v6.json`) and the
  read-only imports of schemas 3-5 and `hearth.json` are removed from code;
  schemas other than 6 are incompatible and byte-preserved. The user deletes
  the old files themselves (agents never delete user data). This supersedes
  the "protected legacy save / never delete hearth.json or rebaseline-v3.json"
  clauses of the world-selection and application-shell contracts.
- **Catalogue:** `user://duskroot/worlds/<world_id>/world.json` + `save.json`
  (`WorldCatalogue`, `WorldDescriptor`). New worlds are named "World N" by
  default (editable); seeds accept digits (strict 0..2^64-1, no coercion) or
  any words (SHA-256 -> 63-bit number, shown to the player); empty = random,
  chosen once. The element belongs to each world's PlayerEntity. A new world
  is saved at once. Deleting is **final** after an explicit confirmation.
- **Flow:** Title -> Worlds (globe preview, Play/Delete/New) -> New world
  (name, seed) -> Element -> Loading (measured start-area chunks, Cancel) ->
  Play. Pause menu: Save & exit to title. A catalogue world never falls back to
  the bootstrap floor: failure shows the reason with Retry/Back.
- **Preview:** vendored PixelPlanets (Deep-Fold, MIT, commit 8ec6ee30). Shown
  are only earth-like worlds (user refinement 2026-09-24): Rivers and
  LandMasses, in natural colours (green/forest/steppe with seed-weighted sand
  and earth, blue-turquoise water, white clouds); the seed varies type,
  mixture, land share, rivers, cloud cover, light and rotation through the
  planet's own RNG. Visual only. Only these two types stay vendored.
- **Menu look (for the redesign pass):** title and world-selection components
  float "headless" in the space backdrop (no panel backgrounds); the planets
  float there too. Focus/hover styling is decided with mockups in that pass.
- **Backdrop:** calm pixel-art space with drifting, twinkling stars and rare
  shooting stars behind title, world list and loading screen.
- **Settings:** controller defaults (stick/d-pad, A jump, X interact, Y sit,
  RB run, Start menu; not remappable yet), Escape and left mouse fixed, two
  slots per action (zoom: = / - and wheel; numpad dropped), audio Master only,
  graphics mode/size/monitor/VSync/FPS cap with 15 s confirmation.

## 2026-09-24 — Menu redesign amendment (user decision)

Status: `Planned`. The user rejects the current menu visuals (start, Escape/
pause, settings, element choice, credits, confirmation dialogs) and orders a
complete rebuild with new, own components. Kept: the logo and the Rubik/
Pixelify font roles. Style: derived from the accepted HUD (same pixel frame and
colour language). Order: the App-Shell logic slices first (settings core,
bootstrap, world selection, loading), then the complete menu pass; menu UI
built before that is interim. This amends the application-shell contract's
"preserve the main-menu visual concept/Theme, no new title design" clause;
all other clauses stay binding. Confirmed settings scope: controller defaults
(stick/d-pad move, A jump, X interact, Y sit, RB run, Start menu; not yet
remappable), Escape and left mouse fixed, audio Master volume/mute only (no
sounds exist yet), graphics mode/size/monitor/VSync/FPS cap with 15 s
display confirmation. Unresolved questions are asked, not decided by agents.

- Post-R4 character setup persists the new PlayerEntity and one of five base
  elements (palette v2, 2026-09-26). Accent-colour choices are restricted to the selected element's
  palette; UI cannot assign Sun, Moon or Star directly.
- HUD projects authoritative health, energy, stamina, level and element. It
  never derives gameplay element from shader colour.

- R2 removes the modal, its input/action callbacks and source icon adapters,
  not merely its visibility. Preserve pause/Animation Lab input gates and HUD/
  flashlight behavior. I is unbound; removed resource state cannot return via UI.

- R1 initialization queues HUD layout when its viewport becomes available,
  not only on later resize. Regression must inspect startup dimensions before
  changing HUD corner; layer visibility alone is insufficient visual evidence.

- HQ-v3: 212x100 native HUD, 64px portrait, 124x12 bars and 16px icons.
  Use DuskrootUiScale for all UI paths and the independent fade controller.
  Geometric hover with IGNORE preserves actual gameplay mouse delivery;
  PASS was rejected because it does not guarantee unhandled-input delivery.
  Reviewed generated slices supersede the low-resolution original slices.

- No mandatory house-visit objective UI.
- The three HUD resource slots are health, rift energy and stamina. UI renders
  authoritative `PlayerVitalsState`; it never computes or mutates resources.
- Keep purposeful HUD, energy, interaction and session feedback. Remove the
  current inventory/satchel UI; future resource UI requires a new contract.
- Player UI and developer diagnostics remain separate.
- Input uses named actions to preserve later controller support.
- World selection is post-R4 and uses the existing root/menu, logo, UI scale,
  typography and focus contracts. A preview globe is visual-only; it cannot
  select a planet type, mutate world data or claim network availability. Do not
  invent click sounds without a canonical UI-audio contract.
## 2026-09-08 — Two-role Rubik and Pixelify Sans typography

Decision: all screen UI uses bundled Rubik Regular 400 / Bold 700 under SIL
OFL 1.1 through DuskrootTypography and the global Theme. Pixelify Sans Regular
400 / Bold 700 is reserved for dialogue/lore and explicit `Label3D` world
labels. Original Pixel Game personal-use licensing was unsuitable. Pixelify
uses no antialiasing; Rubik uses grayscale antialiasing; both use Full Hinting,
no system fallback and no subpixel positioning. The canonical
[typography contract](typography.md) binds future docs/prompts.

Visual review found fractional root stretch removed small glyph strokes.
Screen UI now cancels stretch, snaps to physical pixels and renders after the
world filter. Inventory uses a window-bounded scroll area; animation tools do
likewise. HUD text requires a 176x84 native viewport; bars/portrait retain their
existing sizes. No new raster art was needed. Historical art remains retained.

## 2026-09-12 — Application shell contract

Status: specification integration `Implemented`; runtime extension `Planned`.
Owner: UI/input and existing application composition; persistence owns storage,
art-and-presentation owns display/audio presentation, world-generation owns
chunk readiness, testing-and-performance owns acceptance. No additional domain,
roadmap, R-phase or global manager is introduced.

Source: user-supplied start/loading/settings requirements (a pasted text,
not kept in the repository);
SHA-256 `6ba19f83cce8a49d872cc85358113157f256e7609be2b0dd99bdef55ab695c97`.
Examples are design input, never implementation evidence. Coordinator
`01a07c34-a7cd-7590-9804-3303b459da0d` authorized documentation only.

### Phase and preservation boundaries

M0 owns this specification; all runtime slices below belong to the
**post-R4/M2 application-shell follow-up**, with accepted R4 and an explicit
single-writer handoff as entry conditions. Even the isolated Settings core
cannot start early without a future explicit user decision changing the
canonical gate. The R3 visual-deferral exception authorizes independent R4
world data only. Shell work neither expands nor substitutes for R4 acceptance.
Local selection and real world loading remain post-R4; multiplayer starts M7;
target-hardware/export qualification belongs to M8. R3 visual risks stay open.

Preserve the existing root, main-menu visual concept, logo, Theme, UiScale,
Rubik/Pixelify roles, quality_v5, HUD, camera and physics. Only necessary
settings/loading/error integration may extend the existing menu. No new title
design, standard replacement theme, fake setting, invented UI click sound or
unapproved scene switch/autoload. Developer labs are separate input contexts.

### Ownership and application flow

Keep `main.tscn -> app.gd` as composition root. Extend its orchestration through
small typed collaborators when justified; do not create a parallel
WorldManager/GameManager. The central Settings state is independent of
`DuskrootWorld`, SaveSchema and WorldGenerationConfig. UI edits a draft and
requests application; adapters own side effects. A newly registered scene or
subsystem reads the current applied snapshot and subscribes only to relevant
changes. These collaborators do not yet exist.

The planned observable application states are Startup -> SettingsInitialization
-> ServiceInitialization -> MenuReady -> SaveSelection -> WorldLoadRequest ->
WorldPreparation -> GameplayReady, with explicit failure, cancellation and
return paths. These are runtime-state concepts, not new project status values.
Specify a single transition owner and idempotent entry/exit/cleanup before code.
Keep gameplay input locked until the current request's readiness barrier passes.
Define local menu simulation policy explicitly; current menu only locks controls
and does not stop the session clock. M7 client UI must never pause server peers.

Minimal bootstrap reads/validates/applies settings before dependent services,
audio playback, input use and menu release. Preserve the menu's existing
appearance while separating required background presentation from gameplay
initialization; do not prepare a procedural world at launch. Startup settings
must be applied at the earliest supported lifecycle point; measure first-frame
window behavior rather than claiming flicker-free display before evidence.

### Settings and subsystem contract

- One schema describes ID/category/type/default, bounds or allowed values,
  platform/capability support, apply/restart behavior and validation as needed.
  Keep Default, Saved, Draft and Applied snapshots distinct. Defaults changes
  only Draft; Apply validates and applies deliberately; Cancel restores the
  pre-edit applied state and draft. After successful confirmation/commit,
  Saved and Applied agree. A pending restart value must remain distinguishable
  from the value actually active.
- Proposed separate storage: `user://duskroot/settings.cfg`, with version,
  bounded parsing, field-level validation and recoverable atomic commit.
  Evaluate ConfigFile during implementation; a whole-file syntax failure cannot
  be treated as successful per-field parsing. Preserve unreadable/unknown-version
  files, report recovery, and avoid automatic destructive rewrites. A bad field
  falls back safely while valid fields survive. Reject nonfinite/out-of-range
  values and malformed bindings. Settings migrations require explicit version
  rules; this work never migrates or deletes world saves.
- Apply failures and persistence failures are explicit results. Define rollback
  order for partial subsystem application; never report Saved when commit failed.
  Live previews are reversible. Signals are scoped, and consumers created later
  receive Applied, not defaults.
- Input reuses InputMap and physical movement keys with layout-correct labels.
  Cover keyboard, mouse, controller buttons/axes/triggers, deadzones and primary/
  secondary slots where meaningful. Capture ignores its opening event and repeats;
  validates events; supports cancel and context-aware replace/swap/abort conflicts.
  Reset action/category/all modifies Draft. Gameplay, Menu, Dialogue, future
  Inventory and Debug contexts are explicit; naming Inventory does not restore
  the removed bag. Preserve single-click alternating attacks and extend the
  current mouse-only dispatch only with real action/aim tests. Held inputs,
  focus loss and device removal cannot leak through a modal or leave stuck input.
- Graphics exposes only working capabilities: supported display/window modes,
  monitor/size, VSync and render FPS cap. Use verified runtime APIs rather than
  assuming a ProjectSettings assignment takes effect. FPS caps never alter
  physics ticks or simulation speed. Renderer/effect/decoration presets require
  real consumers; changed individual values mark a preset Custom. No generator,
  collision or world-state option masquerades as graphics. Restart requirements
  and unsupported platform options are honest.
- Display changes retain previous confirmed state and require a visible timed
  confirmation, proposed 15 seconds, that works during pause/focus loss. Persist
  only confirmed settings. Timeout/cancel/device loss restores a valid previous
  display or safe supported fallback. A crash during pending changes must restart
  with confirmed values, not the unconfirmed mode.
- Audio first specifies real routing, then Master/Music/Ambience/SFX/UI buses
  where backed by consumers. Preserve any subsequently existing routing. Use
  appropriate linear-amplitude/dB conversion and explicit true mute at zero.
  Settings apply before first playback. Enumerate supported output devices,
  recover removed/invalid devices to Default, and preview/restore consistently.
  Background audio and vibration remain optional and must not become inert UI.
- Settings UI uses existing Control/Container/Theme/focus infrastructure, with
  Controls, Graphics and Audio categories, Apply/Cancel/Defaults, dirty state,
  preview restore, restart notice and visible errors. Category translations follow
  the product's language policy; the German source is not a localization switch.
  Unsupported or unimplemented options are not presented as functional.

### Ordered implementation slices

All rows are `Planned`. Step labels are local ordering within M0/M2, not new
milestones. Every runtime row depends on accepted R4 and sole-writer permission.

| Step / owner | Goal and dependencies | Files / systems and implementation | Validation / exit | Documentation |
|---|---|---|---|---|
| Specification / M0 | Consolidate source and observed gaps; no runtime entry | This contract, architecture, milestones, issue mapping | Static links/status/coverage; all runtime checks NOT_RUN | Master/paper/AI gate and domain/state/log links |
| Settings core / M2 | After specification and runtime entry gates; establish truth | New scoped Settings model/store beside existing gameplay/persistence layers; version/default/draft/applied and commit/error semantics | Invalid/old/future input, field fallback, failed write/rename, restart round trip; no world-save access | Persistence format/decisions and UI state |
| Real adapters / M2 | After core; each consumer/capability contract exists | InputMap/player dispatch, display presentation, audio routing; transactional apply/rollback and late registration | Real remap, display confirmation/crash recovery, mute/device changes; no physics/RNG effect | UI input, presentation capabilities and known limits |
| Settings UI / M2 | After each exposed adapter passes; existing menu design fixed | app.gd UI composition/UiScale/Theme; draft/apply/cancel/reset and focus | Keyboard/mouse/controller, modal isolation, visible errors, scaling and preview restore | UI current-state/milestones/issues |
| Bootstrap / M2 | After core/adapters/UI and explicit transition/pause policy | app.gd and DuskrootSession; minimal startup, settings-first ordering, resource/status ownership | First/normal/corrupt-config launch; no world generation before selection, menu interactive, no startup audio spike | Architecture/startup evidence and performance |
| Local selection / M2 post-R4 | After bootstrap and versioned Descriptor/catalogue contract | Existing [world-selection contract](world-selection-contract.md), isolated catalogue and menu adapters | Immutable identity/seed/version, path safety, catalogue failure and protected saves unchanged | UI/persistence/world-generation, WORLD-007/UI-007/SAVE-005 |
| World load / M2 post-R4 | After selection and accepted chunk/persistence/readiness contracts | DuskrootSession orchestration with existing WorldRoot/ChunkManager; bounded load pipeline below | Failed/cancelled/stale requests cannot activate; required start area ready before input | World/persistence/readiness and test evidence |
| Qualification / M8; network extension / M7 | Per-slice tests are immediate; final hardware/export and co-op require their owning milestones | Existing test runners plus explicit graphical/device/soak scenarios; later authority/reconnect | Applicable real platform/peer/export gates, no inferred acceptance | Validation, issues, progress and milestone state |

### World preparation and safety

Selected immutable WorldDescriptor -> validate metadata and generator/save
versions -> load seed/state and private player WorldAddress -> determine bounded
start area -> load/generate required base chunks -> apply persistent changes ->
prepare collision, interactions, required entities/systems, camera and valid
spawn -> publish GameplayReady and enable controls. Navigation is required
where the selected slice actually needs it; never claim nonexistent systems.
No entire-world eager loading, reset-to-new-world on failure or silent terrain
reroll for missing persisted mutations. Unknown versions fail safely.

Reuse ChunkManager's lifecycle/token boundary, but its present data-only
collision-ready marker is not actual production collision/readiness evidence.
Each application load needs a unique request identity/epoch through all jobs,
callbacks and final publication. Session.request_id is not that protocol.
Cancel or replacement invalidates earlier work; late results cannot change
active scenes, saves or progress. Cleanup owns only request-created resources;
retry and repeated menu/world cycles remain bounded.

Use suitable asynchronous resource loading only where justified. Poll status
over frames; obtain the resource only after successful completion. No blocking
early threaded-get or busy-wait. Pure file/data preparation may run in workers;
active SceneTree, UI and final gameplay attachment belong to the main thread.
Define worker ownership and immutable handoff; don't duplicate the generator.
Progress is completed measured work or descriptive status; no timed fake
percentages. Do not copy the source's sample weights without measurements.

All failure paths show a useful error in the visible menu/loading UI and offer
a safe return/retry; no swallowed error or private/full payload log. Use small
structured category diagnostics if needed, not a new logging framework.
The catalogue/load extension never reads old saves as catalogue entries or
writes, migrates or deletes protected hearth/rebaseline files. The existing
explicit schema-3 session save remains its own legacy-compatible path.
World deletion is separately governed by the existing explicit catalogue
confirmation/recoverability contract, not implicitly authorized by loading.

### Definition of Done and evidence

Each slice requires implementation, focused positive/negative behavior checks,
appropriate whole-project regression, necessary actual graphical/device tests,
scoped call-site/dead-code review and updated owning-domain, issue, milestone,
development and validation records. Do not delete uncertain consumers.
No new source, asset, import or runtime result follows from this specification.

[Application-shell acceptance matrix](../../archive/Tests-README.md#application-shell-acceptance)
owns cases and performance measurement. Preserve all 37 v2 acceptance IDs and
their results; shell unit checks do not close GEN-05, SAVE-04, ART-03 or PERF-*.
Static, automated, visual, human, hardware and multiplayer evidence remain
separate. Missing evidence is NOT_RUN, not PASS. Relevant open risks remain
tracked until their actual path is exercised.
