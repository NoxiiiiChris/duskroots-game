# Art and UI direction

## Status

This document records the production direction agreed on 2026-09-05 and the
first implementation pass completed on 2026-09-06. It distinguishes the current
M2 runtime from the remaining release presentation work.

Rebaseline override (2026-09-10): populated valley art, houses/props and all
main-world non-player fixture placements are `Deprecated` and removed in R1.
The quality_v5 player, body-rift glow, HQ-v3 HUD, camera, post-process,
flashlight and typography remain active. Historical inventory presentation
notes below do not authorize retaining the bag UI after R2.

Binding presentation override (2026-09-20): visible characters, creatures,
buildings, trees, props, terrain and effects use 2D sprites, tiles, sheets,
decals or masks by default in a spatial 2.5D scene. Node3D placement, logical
height/depth, collision, navigation, lighting, cameras and invisible proxies
remain valid infrastructure. Blender/mesh/bake material below is retained
diagnostic/reference or historical evidence, not an active production
alternative. Sprite Fusion is the central target production workflow where
applicable; later migration items own provider/runtime implementation.

Binding direction override (2026-09-21): future direction-dependent sprites
use only North, South, East and West. Diagonal movement remains normalized and
selects a cardinal visible state through the documented dominant-axis/last-
facing rule. Existing eight-direction quality_v5 and retained PixelLab evidence
remain unchanged current/historical inputs, not future acceptance requirements.

## Retained controlled asset-system status — 2026-09-08

The generated-art source of truth is now
`game/assets/registry/assets.json` plus the binding
`duskroots_rifthollow_v2` style profile. It binds all eight default Rifthollow
views, explicit body presets and a smooth single-dome rear-head rule. In the
retained pre-migration implementation, PixelLab output may enter only through
staging, technical validation and the standalone Godot Asset Lab; manual
promotion is required before runtime placement. The first supported candidate
contract is eight-direction `idle`, `walk`, `run` and `action` using individual
PNG frames. These statements describe retained implementation evidence only;
the target Sprite-Fusion contract is four-cardinal.

The active `duskroot_default` player now uses approved local quality_v5 motion; the old
manifest is retained for migration, not future generation. The first generated
v1 candidate was rejected for a split/two-lobed rear head and an insufficiently
slender feminine silhouette; no new Rifthollow player is approved. The 2026-09-07 blocked
character-animation record below remains historical evidence for the previous
direct-to-manifest workflow and must not be used as the current production
procedure. See `asset-pipeline/README.md` and the retained, superseded
generation masterprompt only as pre-migration evidence.

## Character-animation pass status — 2026-09-07

**Implemented:** the local named input/runtime boundary for Space (`jump`), C
(`sit`), R (the existing rest/sleep domain hook) and F6
(`animation_showcase`). Missing clips fail closed, and the F6 showcase is
non-persistent, uses the manifest-loaded `SpriteFrames`, reports unavailable
clips and has a return path to the farm.

**Partial:** the active Duskroot variant contains eight one-frame idle poses
and eight nine-frame walk clips. Run currently aliases those existing walk
frames; it is not a dedicated eight-frame run clip. Tool/gather actions keep
their idle fallback.

**Blocked:** no new Duskroot idle/run/jump/sit/sleep runtime frames were
created, and `duskroot_asset_manifest.json` was not extended. The image-generation
diagnostic failed the identity, canvas and hard-alpha contract; the narrow
integer-pixel rig cannot author credible sit/sleep anatomy from the upright
source. Rejected pilot studies remain under
`artifacts/duskroot-character-animations/pilot/` only. The existing walk
contract remains 8 directions × 9 frames.

The static follow-up evidence is in
`artifacts/duskroot-character-animations/BLOCKED.md`,
`RIG_FEASIBILITY.md` and `pilot/PILOT_REVIEW.md`. The current
`artifacts/sprite-contract-qa-agent.log` records the expected failures for
missing new clips; it is not a visual acceptance result.

## Historical 2026-09-06 implementation checkpoint

Duskroot's then-active M2 presentation was built around light and isolation: a cold
indigo/violet environment, warm amber living silhouettes and a deliberately
visible screen treatment. The supplied reference files and their status are
listed in [`game/art/references/README.md`](../game/art/references/README.md).

- Buildings, terrain, paths, water, foliage and collision geometry were
  generated as 3D Godot nodes and materials at that checkpoint. This is
  historical/runtime evidence, not the current visible target.
- The playable character now uses the Duskroot sequence at
  `game/art/2d/characters/player/duskroot/variants/default/`. It has eight
  directional idle poses and nine walk frames per direction at 256×256 pixels;
  the supplied farmer atlas remains a presentation fixture, not the selected
  player. The catalog builds validated `SpriteFrames` from either an atlas or
  per-frame image sequence.
- North walk is a byte-for-byte copy of `references/.../Walk/north/`; the other
  seven directions are pixel-preserving PNG extractions of the supplied
  `references/.../new generated/` GIFs. Runtime walking starts at 1.45× source
  cadence and remains proportional to real player walk/run velocity. The larger
  player presentation scale is 4.2 logical world units. While stationary, a
  subtle breathing transform animates the matching directional idle pose.
- Historical pre-R1 crop visuals in `game/scripts/presentation/farming_presenter.gd` used the 2D
  `game/art/crop_sheet.svg` atlas over 3D soil. Seed, harvest and other item
  representations use the canonical 56-icon `game/art/2d/items/items_atlas.svg`
  atlas through manifest aliases. The three supplied animal sheets, merchant
  NPC sheet and three creature sheets are also instantiated as animated
  presentation actors for sprite/animation testing only. Their current
  placement was removed in R1 along with the presenter; future domain-driven NPC/animal entities will decide
  their spawn, behavior, schedule, interaction and multiplayer integration.
- The floating HUD uses transparent space, brass frames and shader-driven
  red/teal/rift-blue bars. Local menu and inventory retain warm walnut/brass
  panels, atlas-backed item icons, compact ownership rows, a modal scrim and
  focusable parchment-toned controls. The inventory remains intentionally
  small in scope rather than exposing every future category and statistic.
- The world viewport receives a dominant dark HD-2D-inspired presentation
  pass: native-pixel edge sharpening, fine animated film grain, warm/cool
  colour grading, stronger ambience reduction and a subtle vignette. It includes
  world-space labels; screen UI is drawn afterwards for readable Rubik while world labels retain Pixelify Sans.
  NPC and animal presentation actors carry small
  warm local lights and restrained additive halos. The player instead retains a
  material-free 1:1 source sprite beneath an exact-transform, night-gated
  shader overlay: only neutral white sprite details emit, with a soft wider
  white silhouette outline; it has no radial player halo or world-light circle.
  No scanlines, hard pixelation or heavy chromatic effects are used.
- The orthographic camera has a presentation-only smooth zoom from `18.0` to
  `30.0`, with `26.0` as the default. Zoom is controlled by the mouse wheel or
  `+`/`-`, is blocked while modal UI is active and is not part of saved state.
- Darkness is derived from the local presentation clock. The world environment
  reduces ambient and sun energy into a cold night palette; the player, NPC and
  animal fixtures keep warm local light anchors. During the evening/night phase
  the automatic mouse-directed flashlight uses one compact, bounded shader cone
  with smooth intensity interpolation. It is hidden on the title screen, menu
  and inventory and has no gameplay, save or network effect.
- The six files in `concept-art/` are pitch references only. They are not
  imported production assets, animation atlases or final UI screens.
- Source provenance is documented in
  [`game/art/references/README.md`](../game/art/references/README.md). Runtime
  frame copies live beneath `game/art/2d/`; source files themselves stay
  untouched and are not loaded directly.

The later expansion ideas—normal maps, volumetric fog, Fog-of-War, weather
events, panic effects and threats—are deliberately tracked as `Planned` or
`Ideas` in [`Project_Knowledge/ideas/duskroot-light-isolation/README.md`](../Project_Knowledge/ideas/duskroot-light-isolation/README.md).

Evidence: the local import/test suite used by `python3 tools/check.py` was run
individually on 2026-09-06 with 427 checks, zero failures, including 36
foundation, 73 art/UI, 195 sprite-contract and 13 inventory-layout checks plus
save migration and the existing domain suites.
Graphical captures were rendered and inspected at 1280×800 and 960×600,
including the darker ambience, local figure lights, automatic flashlight and
Duskroot title logo.
These checks verify integration and readability signals, not final art
direction, all-device accessibility or production multiplayer quality.

## Production asset contract

### Sprite stability checkpoint — 2026-09-06

The manifest anchor/baseline now places player and fixture feet at their node
origin in billboard space. All current character, animal, NPC and creature
clips are checked against imported atlas bounds and authored FPS/loop settings;
absent optional sheets are skipped. The canonical item atlas supplies inventory
icons, with explicit aliases for the current crop IDs.
Historical `sprite_showcase.gd` plus `sprite_fixtures.json` isolated demonstration placement
and cycling from the reusable `sprite_actor.gd` presentation adapter. The
R1 transition removes those placement files; retained sheets serve Asset Lab
and provenance, not main-world content. The
expanded manifest and canonical item atlas are now the active sources;
`overview_*.svg` remains reference-only. Wall-blocked movement settles into idle;
confirmed new actions select/restart the applicable existing clip. Occlusion
mirrors the main sprite's frame events without independent playback.

Latest evidence before the Duskroot sequence replacement was 329 local checks,
zero failures; the current sequence-aware aggregate is 427 checks, zero
failures. Actual inventory and world
captures inspected at 1280×800 and 960×600. Focused satchel-close text now uses
the dark text colour. Small-window typography is still small and remains an
accessibility/scaling refinement, not final accessibility acceptance.

### Active Duskroot player sequence — 2026-09-06

`duskroot_default` is the active player entry, replacing the prior
`farmer_male` selection without changing persistence or future network IDs. It
uses eight copied directional idle PNGs, nine North frames copied byte-for-byte
from `Walk/north/`, and seven nine-frame GIF-derived PNG sequences. The
manifest declares all source-safe sequence paths, 5 FPS authored cadence and a
1.45 playback multiplier that scales with real walk/run velocity.

The runtime adds a very small stationary breathing transform instead of
modifying the supplied idle pixels. It renders the player at 4.2 logical world
units so the compact source silhouette reads at the current camera distance.
Actions and gathering deliberately fall back to the matching single-frame idle
until supplied action art is available. A future variant follows the same
`characters/player/duskroot/variants/<variant>/` directory shape and manifest
entry; a packed atlas remains an optional optimization, not a requirement.

Evidence: all eight idle copies and the nine North walk frames match their
sources by SHA-256; targeted 195 sprite-contract and 73 art/UI checks pass, and
the graphical Apple M4 Compatibility-renderer capture was inspected after the
larger scale and exact-overlay change.

### 2D assets

The following must be authored as 2D sprites or sprite atlases:

- Player characters and all NPCs.
- Animals and their readable state changes.
- Crops, growth stages and harvestable objects.
- World pickups, item representations and inventory icons.
- Tools as shown in a character's hands, emotes and interaction feedback.

Each living entity receives its own importable sprite sheet or atlas. The asset
metadata must define stable frame dimensions, transparent bounds, feet/pivot
position, scale, sorting layer, frame rate, directional variants and animation
names. Art replacement must not change item IDs, save schemas or network
contracts.

### Visible world assets and spatial infrastructure

Buildings, roofs, bridges, fences, furniture, workstations, terrain, paths,
water, rocks, trees, foliage, landmarks and effects use 2D sprites, tiles,
decals or masks by default. Lighting, shadows, atmospheric systems, collision,
navigation, logical elevation and invisible shadow proxies may remain spatial.
Visible representation and collision are separate: a sprite may use a Node3D
placement or 3D collision volume without becoming a visible 3D production
asset.

## Animation minimum

- Player: idle, walk, run, directional turn/idle, use-tool, plant, water,
  harvest and one cooperative emote.
- NPC: idle, walk, directional turn/idle, talk and gesture.
- Animal: idle, walk, eat/care and production or mood state.
- Crop/pickup: growth-state sprites plus restrained collection feedback.

Animation state selection must use actual movement intent, velocity, facing,
action state and authority-confirmed gameplay events. Movement must settle into
idle cleanly, avoid foot sliding and preserve correct spatial 2.5D sorting.

## UI quality bar

The inventory now constrains its item list to a focus-following scroll area,
keeping status and close controls outside the scrolling content. Transfers
restore the selected action when it remains available; otherwise focus returns
to Close. Full nine-item and empty inventories have regression coverage. Fine
crop variants reuse their corresponding existing harvest icon instead of the
seed fallback. A full-inventory render was inspected at 960×600. Filtering,
sorting, quick-stack transfer and broader accessibility remain open.

The UI should read as a finished commercial direction, not a debug/demo shell:

- Use a consistent type scale, spacing system, icon language, color semantics,
  focus treatment and panel hierarchy.
- Keep the HUD compact and let the world remain the primary visual focus.
- Use custom 2D resource representations only after M3 defines ownership and
  interaction; do not preserve or rename the deprecated inventory UI.
- Prefer progressive disclosure over showing every statistic at once.
- Provide intentional hover, focus, disabled, loading, empty, error,
  confirmation, success and offline states.
- Keep debug FPS/network diagnostics behind an explicit developer overlay.
- Support scalable text, keyboard navigation and a future controller focus model.

Any future resource UI must make personal/shared ownership and available
actions immediately readable without reviving bag/slot/shared-storage concepts.

## Acceptance criteria for the art/UI pass

- The player, crops, ordinary items and all other visible world content render
  from 2D production assets over spatial 2.5D data. Retain the feature-flagged
  M2 3D comparison and Blender bakes as diagnostic/reference evidence only.
  NPC and animal behavior remains a later milestone.
- Idle, walk, run and at least one relevant action animation are visible in the
  actual game for the player, with no artificial bobbing used as a substitute.
- Sprite pivots, direction changes, height-aware occlusion and sorting remain
  stable across surfaces, bridges, structures and foliage.
- The deprecated inventory is absent; any later resource UI follows its new
  domain contract.
- Release UI contains no raw debug labels, default placeholder controls or
  prototype-only copy.
- Visual checks are performed at 1280×800 and a smaller supported window, with
  screenshots retained as review evidence.
- The Duskroot logo is visible on the title screen, the dark filter covers the
  full viewport, and night captures show readable warm actor anchors plus a
  bounded flashlight without blocking UI input.
Binding game typography: **Rubik** (SIL OFL), Regular 400 / Bold 700 for all screen UI; **Pixelify Sans** (SIL OFL), Regular 400 / Bold 700 for lore, dialogue and Label3D world text.
All game text and future instructions must follow the two-role
[typography contract](../Documentation/domains/ui-and-input/typography.md).
