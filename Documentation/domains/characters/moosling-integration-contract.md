# Moosling — M4 integration contract and candidate checkpoint

Status: `Planned` for runtime integration. Date: 2026-09-11.
Owner: characters; dependencies: world-generation, persistence, multiplayer,
art-and-presentation and testing-and-performance. Tracking: `MOB-001`.

## Identity and phase boundary

The exact animation task is `01a08cb9-77ff-79b0-b43b-3b33a21db9d9`, title
“Erstelle Moosling Idle und Walk”. Both conversation turns, including the
later skill-quality update, and the original attachment were read. The task
tool API includes capped historical command outputs; those are not a claim of
fresh execution. No other similarly named task is the animation authority.

Binding role: character/asset ID `moosling`, type `friendly_animal`, gameplay
role `player_companion`. Harmless, curious, calm; no hostile combat or damage.
The historical task authorized animation/export only. The current Goal adds
future integration, not permission to redraw pixels or change this role.
Earliest active integration is M4 after accepted world/surface/connector,
biome, navigation, persistence and streaming contracts. Never R0–R3 or R4's
content-free terrain bootstrap. M6 is not a license to turn Moosling hostile.

## Candidate and evidence

Original export (unchanged):
`/Users/christiandreger/Desktop/Moosling_Animations/2026-09-10_21-33-26_pixelart_v01`.
Isolated audit:
`/Users/christiandreger/Desktop/Duskroot_Backups/moosling_M4_prerequisites_2026-09-11_01a09102_attempt2`.
The first attempt preserves its partial snapshot: report-directory creation
failed after copying; no source changed. The corrected attempt is complete.

- Manifest SHA-256: `cead978aca4e27732ad5a1573c48256890f4b3d5dc3e4817de85861e477d4ef5`.
- Checksum-list SHA-256: `7f371b118ef6c7713da782d867eb2960402b1caaa87f869e6fc7c4be1c094318`.
- Fresh checksum verification: all 2,835 listed export files PASS, plus the
  checksum-list itself snapshotted. All 128 historical visual-review frame
  hashes and 16 review-board hashes match. No frame was regenerated.
- Fresh existing QA helper: Idle and Walk each 1,449 PASS / 128 REVIEW,
  technical status PASS, 1,119 bound inputs each. REVIEW remains a visual
  classification, not technical failure or an invented approval.
- 16 clips / 128 RGBA frames: idle and walk, all eight directions; 112×112,
  pivot [56,102], alpha 0/255, 96 colors; sheets 896×112.
  Idle 300 ms × 8 = 2.4 s with two distinct raster poses; walk 120 ms × 8 =
  0.96 s with eight poses. Direction mapping to hyphenated runtime names must
  be explicit; no mirroring or new clips.
- These eight directions describe the accepted preserved candidate, not the
  future game-wide output target. Later integration must map presentation to
  the binding four cardinal directions (`N/S/E/W`) while keeping normalized
  diagonal movement; it must not regenerate or delete this package during
  migration item 6.
- Historical source evidence includes ten copied originals, parts/masks,
  per-frame layers, poses, composition and a character-specific reproduction
  script. Last user assembly reference wins; its source hash is
  `fb891001a9a8f5d38682070f389556125d043cc64758cdafdc9c3b1b72b8a030`.
- The user has now accepted Moosling-v3 as the visual production baseline.
  This supersedes the earlier pending general art-approval requirement for this
  exact package; it does not claim Godot import or runtime integration.
- Fresh candidate hash, import, external backup and runtime playback evidence
  remain required. Do not regenerate, redraw or restart general artistic QA.
  In-game scale/stride and runtime integration are `NOT_RUN`.

## Planned entity and simulation contract

These are design obligations, not existing classes or current save fields.

| Concern | Binding target |
|---|---|
| Identity | Stable entity ID derived from world seed, generator version, independent `moosling.spawn` domain, home ChunkCoord/Surface ID and bounded spawn ordinal; never node instance ID or local float position. |
| Spawn | Deterministic finite candidates in M4 biome data; biome eligibility and rarity are versioned data, tuned and tested in M4. Only collision/navigation-ready reachable dry surfaces; no random retry based on frame/load order. |
| Movement | Non-combat idle/roam/wait/follow/catch-up over accepted surfaces/connectors. No teleport through walls, water, cliffs or unloaded cells. Bound route work, slope/radius and speed; calibrate physical scale and 0.96-second stride visibly beside the player. |
| Ownership | Home spawn identity survives cross-chunk movement. World/entity registry reserves IDs atomically before instantiation; one live entity per ID. A companion association is separate persistent ownership, not a respawned copy. |
| Streaming | Unload removes presentation only after persisting changed logical state. Cancellation/late load tokens cannot spawn stale entities. A missing-ready neighbor causes safe waiting, not falling or forced despawn/reseed. |
| Save/load | Persist changed WorldAddress, behavior/revision, home identity and companion association; restore only on ready valid Surface. Revisit/load/order/rebase preserve identity. Tombstones, if later needed, are explicit; never infer deletion from unloaded presentation. |
| Network | Host owns spawn reservation, navigation and state revisions; clients request bounded verbs and render snapshots. Bind sender, epoch and revisions; reject stale/duplicate/spoofed commands. Reconnect cannot create a second instance. M7 verifies 2–4 real peers. |
| Combat | No damage, attacks, combat hitbox, stamina cost or hostile target acquisition. Collision for traversal is not a damage volume. |

Behaviour is friendly, curious and cautious: observe, occasional approach,
distance after hectic movement and flee after damage. Nature is common; rare
Moon/Star variants use subtle aura only. There are no body-colour or size
variants. All variants may be tamed through time, calm proximity, positive
interaction and suitable food. Multiple owned instances may persist, with one
active companion. Its combinable talent branches are exploration, farm help
and healing. Initial abilities use Idle/Walk plus shader/VFX and never attack.

## Entry, acceptance and recovery

Before activation: verify the accepted package hashes, explicit source/registry/
import contract, dated outside-game backup and real Godot playback. Verify
isolated restore before changing active paths. Reuse existing loader/SpriteFrames
infrastructure; do not clone the player's state machine. `ANIM-MOOS-001` is
`Blocked`: no dedicated reviewed K.O. clip exists, so only visible K.O.
presentation is disabled. Idle/Walk integration and taming remain unblocked.

M4 checks: deterministic seed/spawn and changed load order, negative addresses,
surface-safe navigation, unloaded-boundary waiting, cancellation, cross-chunk
ownership, unload/reload and save/load with no duplicate spawn. Capture all
directions, idle↔walk, waiting/follow/catch-up and stride next to Rifthollow.
M7 adds sender/authority/reconnect/duplicate negatives; M8 target-hardware and
export. All those runtime gates are currently NOT_RUN, status `Planned`.

No production registry, sprite, AI, spawn or save field was added by this audit.
