# Deprecated historical record — archived 2026-09-12

This is the superseded contents of [02-implemented-capabilities.md](../2026-09-23/02-implemented-capabilities.md).
Do not use historical “current/latest” claims as present runtime evidence.
Relative Markdown links have been rebased; the original text and old results
are retained for traceability. See [archive policy](README.md).

---

# Implemented capabilities

Classification note (2026-09-11): the technical behavior described below for
the populated valley, farming, inventory/shared storage, schema-2 save fields
and main-world fixture actors is `Deprecated` historical evidence; R1/R2
removed its active source/data/UI. It is not a target
capability. The quality_v5 player, body-rift shader, HQ-v3 HUD, camera and core
presentation remain active preservation targets.

## R3 local addressed interaction substrate

Strict WorldMutationIntent and bounded WorldInteractionState are implemented
for the isolated diagnostic: real camera/floor/sight picks, exact address and
level/range/tool/revision checks, atomic boolean state and actor-scoped replay.
The normal world/input, save and ENet paths do not consume it. This is not
production building/farming or persistent resource ownership. Current evidence:
121 state checks, 88 headless spike checks and 139 Mobile graphics checks PASS.

## Controlled generated-asset foundation

The versioned registry/style system, PixelLab dry-run/live adapter, safe ZIP
import, strict first-slice character validator, manual promotion commands,
shared Godot loader/actor and standalone Asset Lab are implemented. The old
manifest's 95 records are retained; the default player now has approved local
quality_v5 status and the other migrated records retain legacy status; 68 resolve complete runtime
files and 27 missing/reserved records remain explicitly incompatible. The
player and isolated review actors resolve through the new loader. R2 removes
gameplay item-icon/alias adapters; source/registry art remains for provenance.

The Asset Lab's `Generate` tab accepts direct instructions, a binding body
preset, the complete default eight-view reference or a from-scratch strategy,
and mode/size/seed controls. It saves dry-run records and can start a confirmed live CLI process. Its
API-key field is blank by default, masked, in-memory only and never forwarded as
a process argument.

One v1 live integration candidate returned all 200 expected PNGs and was
rejected for a split rear-head silhouette and insufficient feminine body-shape
change. The corrected importer and v2 multi-view/body/anatomy contract are
implemented and covered offline. This is not an approved new asset: the active
ID remains `duskroot_default`, now using the explicitly authorized local
`quality_v5` revision (`approved`); the rejected PixelLab body candidate is
unchanged and separate from this revision.

Further PixelLab body generation remains paused. The local authoring workflow
now supplies reviewed breathing and separate left/right strikes in all eight
directions. Reference identity, anatomy and rear occlusion remain mandatory
review gates. See [the active integration contract](../../../../Documentation/domains/characters/animation-integration.md).

Four project-local animation skills plus shared production, QA, review,
discovery and transfer helpers are implemented and discoverable. Their current
evidence is 4/4 Skill-Creator validation, 10/10 focused QA tests, 55 valid links
and 723 unchanged reference hashes. The tools fail closed on malformed input,
unsafe paths, stale approvals and writes into the Godot project. This is a
validated tool boundary, not blanket approval of every clip: selected adapter
coverage and remaining visual/live limits are tracked as `ANIM-TOOL-001`.

## Animation input and diagnostics

`JUMP_COOLDOWN` is `0.15`. Left click projects the cursor ray onto collision
geometry or the horizontal player plane, converts the resulting world vector
with the inverse `PI/4` isometric mapping and requests a directional Punch.
Each accepted click starts only `punch_left_<direction>` or
`punch_right_<direction>`, alternating after successful start. Jump/landing,
sit, sleep, disabled controls and the lab block attacks. Busy clicks are
rejected, GUI-consumed clicks never reach the handler, holding does not repeat,
and completion unlocks the existing state machine with lifecycle signals.
Authored eight-frame idle replaces transform-only breathing. F6 offers all
active states with exact weighted duration, frame count, loop and provenance.

## Blender and surface package

The official Blender Lab MCP is registered as a local stdio server and connects
to the Blender 5.1 bridge on `127.0.0.1:9876`. Structured inspection,
screenshots/renders and a reversible temporary-object lifecycle passed. Handle,
wheel, axle and Grindstone rotations were corrected in reusable generator
causes, then affected sources/GLBs were rebuilt. Ten deterministic 64x64 coarse
surface families (albedo, normal and ORM) and matching Compatibility materials
cover Wood, Plank, Plaster, Stone, Shingle, Thatch, Metal, Cloth, Foliage and
Ground. Runtime shaders now live in domain folders and follow
`dr_<domain>_<name>`.

Inventory overflow hardening: a bounded scrolling list supports all nine current
item types without moving Close/status offscreen. Keyboard focus follows rows
and survives successful transfers. Fine crop variants use their existing base
harvest icons. Full and empty inventory cases are tested through the real UI.

Run the source project; enter the valley; walk/run with screen-relative keys;
collide with houses and riverbanks; cross the bridge; read four proximity-gated
signs without objective tracking; open/resume the local menu; restart the walk;
view credits and quit. Orthographic camera smoothly follows with fixed isometry.
The current player is an `AnimatedSprite3D` billboard backed by the active
`game/assets/runtime/characters/duskroot_default/quality_v5/` image sequences
through the existing registry. Eight-frame clips cover idle/walk/run/jump/
sprint_jump/sleep/punch_left/punch_right in every direction. Eight one-frame
sit poses are retained. Occlusion and glow use the same frame clock.
The material-free base billboard stays 1:1 with the supplied source frame;
its night-only glow overlay copies the same anchor, scale and billboard plane.
Walking playback is proportional to real walk/run velocity; authored idle
frames supply breathing without a second scale transform, and only at night the player's neutral
white sprite details and a soft wider silhouette outline glow via shader. Use-tool and
gather use matching idle fallbacks until dedicated action art is supplied. The supplied female and teen character sheets, plus cow,
sheep, chicken, merchant, brown horse, T-Rex and fire-dragon sheets, are
instantiated as animated presentation actors in the valley for sprite and
animation testing only; they are not final NPC/animal content integration.

The project is branded Duskroot. The title screen uses the supplied logo; the
full viewport applies the dominant dark presentation filter; and the local
clock drives cold night ambience, warm NPC/animal light anchors, the player's
night-only white sprite glow, and an automatic mouse-directed compact cone
flashlight. The flashlight is a presentation layer hidden by the title screen,
menu and inventory.

The local Duskroot loop supports data-defined plots, tilling, planting, watering,
harvesting, crop growth, weather/day transitions, tool selection, inventory,
shared-storage transfer, rest, validated local intents, versioned atomic saves,
backup recovery and schema migration. Crop visuals use 2D atlas sprites over 3D
soil; buildings and environmental blockout remain 3D. Seed and produce icons
use the registry-backed legacy 56-icon `game/art/2d/items/items_atlas.svg`, with aliases for
the current crop IDs.

Saves now use only the `duskroot` envelope. The standalone migration tool
creates a new file after validating the legacy checksum and does not mutate the
serialized world data or overwrite the input by default. The 3D pipeline uses
the DR namespace for sources, exports and Blender tool scripts; the namespace
pass does not intentionally change geometry or materials.

Animation status: **Implemented for the reviewed local quality_v5 revision**.
The named Space/C/R/F6/LMB paths, all directional clips, jump flight/grounded
landing control, gait-phase continuity and alternating single strikes are
covered by the runtime contract and actual graphical execution. Tool/gather still use
directional one-shot idle fallbacks because dedicated farming-action art is not
present. The older rejected pilot evidence remains under
`artifacts/duskroot-character-animations/pilot/` as history only.

NPC/animal domain behavior, plant/water-specific player clips, optional future
user-managed sprite revisions, online multiplayer and
final commercial UI QA are not yet implemented. The current HQ-v3 HUD is a separate
transparent native-pixel viewport with four corner anchors and integer 2x
output above the world filter. Sliced tileset components float without a
background panel. A 64x64-native fixed upper-body portrait sits beside three
124x12-native fluid bars. Their canonical visual meanings are health, rift
energy and stamina. The framework is `Implemented`; the values and player name
remain placeholders because `PlayerVitalsState` is `Planned`. Time/XYZ/facing
are live and use Rubik screen UI text. Pixelify Sans remains reserved for lore/world text. Menu and inventory hide the HUD and stop its
offscreen render. Final localization, accessibility and commercial visual QA
remain open. Implementation: UI domain `quality-v3.md`.

- Satchel Shift-click stores or withdraws up to one authored stack. Ordinary
  clicks still move one item. Existing capacity, distance, revision and cooldown
  validation applies atomically; no direct inventory mutation is done by UI.

- Shared sleep domain readiness for connected farmers; all must vote at the
  farmhouse after 18:00. Leaving, disconnecting, dawn and runtime reset clear
  readiness. Offline inventories remain intact. ENet binding remains planned.
