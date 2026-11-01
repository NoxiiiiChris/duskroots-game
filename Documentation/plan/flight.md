# Alpha plan — Flight with the rift wings

The rift wings (`GlideWings`, look "wings", built for the glide on
2026-10-27 and kept for a later flight by the user's pick that day) become a
flight of their own: a short powered flight in the open world, and with them
a fast travel by rift jump between known places. Concept settled with the
user on 2026-10-29 in three question rounds (session `rift-wings-flight`);
every decision here was given by the user, open details are asked, not
decided. The first dev test of the flight is built on branch
`claude/rift-wings-flight-287827`.

## 1. Decisions (user, 2026-10-29)

| Topic | Decision |
|---|---|
| Purpose | **A short powered flight plus a fast travel**: wing beats gain height, cross gorges and lakes and reach high places, rift energy limits how long; long journeys are a rift jump over the map. Chosen over the flight as a mere lift with the glide for the distance, a free travel flight over the world, and the short flight alone. Long flights carrying the player stay the flying mounts' (after the alpha release, [after-alpha.md](after-alpha.md)) |
| Unlock | **A story reward**: a loose story quest (a villager's tale, traces; [story.md](story.md) §1.2) leads to a high place where the wings awaken; counts once per player. The fast travel comes with the wings. Chosen over a node of the energy tree's movement branch (A6, where the pull-up and the glide stay), a late unlock with the mounts, an Ancient's gift (Astravae: the Ancients stay teased until after the alpha release) and a boss room's reward |
| Take-off and climbing | **Double jump and beats, no new key**: in the air a fresh press of the jump key opens the wings; every further press is a wing beat that lifts the body; holding the key keeps the wings spread and the body sinks slowly. From the ground: a jump, then the second press. **Amended after the play tests (user 2026-10-29)**: first the press had to be held for 0.25 s (a quick double tap was too touchy); that was too slow, so **the second press opens the wings at once, but only once the jump no longer rises** (past its apex; a press while it rises opens nothing). Chosen over a shorter hold (0.12 s) and over 0.2 s in the air |
| Letting go | ~~**Wings fold, the body dives**: with the key let go the body falls freely; the next press beats the wings open again.~~ **Amended after the second play test (user 2026-10-29)**: letting go of the jump key keeps the wings spread (folding after 0.3 s caught the rhythm between two beats); **a dive key of its own (Ctrl, rebindable, action `fly_dive`; the pad's button is open) held folds the wings and the body dives, let go they open by themselves at no cost**; no beat while it is held. Chosen over folding after 0.8 s or 0.5 s let go and over the sit or sprint key. ~~Hitting the ground unbraked hurts like any fall~~; landing with spread wings is soft. **Amended after the play test (user 2026-10-29)**: **the wings always catch a fall the flight ends in**: a folded dive opens them by itself once the ground is within their braking reach, and a flight ended in the air (an empty pool, a blow) is caught near the ground with the flare; a soft landing, no fall damage, no cost. Chosen over a catch only while energy is left and over no damage without a catch |
| Cost | **Rift energy per beat plus a light drain while flying** (start values 8 per beat and 3 a second of a pool of 100). Empty: the wings tear and the body falls |
| Height | **At most 12 m over the ground right under the body**; above it the wings still beat but lift no more. Ground deeper than the ray's reach counts as over the limit |
| Speed | **About 6 m/s over the ground** (1.5 times the run speed of 3.9 m/s). Chosen over the run speed and the walk speed |
| What ends or blocks it | Besides an empty pool and a landing: **a blow that staggers tears the wings**, **touching water ends the flight**, and **under ground** (caves, the underworld) **the wings do not open** (a note; the glide keeps working there). Roofs and structures stop the body only by their collision. Chosen over flying on through hits and over flight everywhere |
| Rift tool | **Rests while flying** (a note, as while climbing): the flight is movement, not a place to fight or build from 12 m where mobs cannot reach. Chosen over spells only and over everything as in a jump |
| Reading the height | **The camera aims between the figure and the ground under it, and a marker lies on that ground** (a shadow or a rift ring). Chosen over zooming out with the height and over the camera following the figure alone. **Amended after the second play test (user 2026-10-29)**: it aims **a third** of the way down (not half) and follows **twice as fast** in flight. Chosen over faster alone and over a look-ahead |
| Look and sound of the dev test | **What exists**: the wings' pose sets (`glide_wings`, `glide_wings_in`) and their effects; a beat plays the beat poses faster; the glide sounds for now. Own beat, take-off and landing clips and wing sounds come once the user likes the feel |
| Fast travel | **A rift jump over the map**: the player picks a destination on the map (A5.5); the wings lift the figure into the sky, the rift loading ring shows the load, the figure lands from above at the destination. Technically a jump, never a flight over the streamed world. Chosen over a real long flight and over gate-to-gate portals without the wings |
| Destinations | **Discovered rune gates and the player's own core**. This gives the ruins' rune gates (recorded as the later rift sites, without a function so far, [world.md](world.md) "World props batch 1") their function. Chosen over every explored spot and over the player's pins |
| Fast travel cost | **The whole rift energy** (the pool must be full), **only outdoors** (not out of caves or the underworld) and **with no enemy near**. Chosen over a cooldown and over a matter price |
| Co-op | **Every player travels alone**: the host checks the destination and the conditions and moves only that player; the others see the take-off and the arrival. The flight itself follows the co-op rule for movement ([coop-and-servers.md](coop-and-servers.md): the client moves at once, the server checks speed, height and energy) |
| Roadmap | **The flight's mechanics before A5** as movement package III (like the pull-up and the glide, so the co-op core knows every movement mode), **the fast travel with or after A5.5**, **the unlock with the story quests** |

## 2. Rules that follow from the decisions

- **Glide and flight stay apart.** The thread umbrella stays the glide's look
  (user 2026-10-27): holding the jump key from a fall of 1.5 m or more
  without a fresh press opens the glide as before; a fresh press in the air
  opens the wings when the flight is unlocked. A glide let go and pressed
  again in the air therefore opens the wings, not the umbrella.
- **No fall from a flight hurts** (amended 2026-10-29 after the play test):
  spread wings keep the fall's top (`PlayerFall.hold_top`, as the glide
  does), a dive is caught near the ground, and so is a flight ended in the
  air (`PlayerFlight.catching`).
- **No ledge grab in flight**: a press while the wings are open is a beat,
  never the pull-up's jump toward an edge.
- **Astravae's avatar passive stays** (low gravity, high jumps, gliding,
  [avatars.md](avatars.md)); the wings do not replace it.
- **The unlock is the owner's state** in `MovementUnlocks` beside the pull-up
  tiers and the glide (serialisable, never saved by the body); the flight's
  running state is transient movement state, sent with the body's motion and
  never saved, as the glide's.
- **Story rewards** (story.md §1.2: lore, shapes, recipes, rift essence)
  gain the wings as the one movement unlock given by a quest.

## 3. Start values (tuned on the dev test)

Named constants of `PlayerFlight`; the user tunes them on the capture.

| Value | Start | Note |
|---|---|---|
| Beat lift | 5.0 m/s upward | a beat sets at least this climb |
| Wing drag | 8.0 m/s² | spread wings brake a climb toward the sink, about 1.5 m gained a beat |
| Sink with spread wings | 1.0 m/s | as the glide |
| Beat interval | 0.25 s at least | presses faster than this are dropped |
| Ground speed | 6.0 m/s | reached within 0.5 s |
| Turn | 180 degrees a second | the glide turns 90 |
| Cost | 8 a beat, 3 a second | of a pool of 100 |
| Height limit | 12 m over the ground under the body | ray reach 40 m |
| Camera aim | a third of the way from figure to ground (play tests 2026-10-29; first half) | follows at 9/s in flight (the ground's 4.5/s) |
| Dive key | Ctrl held (`fly_dive`) | let go, the wings open at no cost |
| Catch margin | 0.5 m over the braking reach | the brake is the sink's (40 m/s²) |

## 4. Dev test (this package)

- **Scope**: the flight alone (the fast travel needs the map of A5.5, rune
  gates with a function and the story quest; it comes in its own package).
- **Switch**: locked unless the test switch `--rift-wings` is on the command
  line (after `--`); `--movement-unlocks` keeps opening the pull-up and the
  glide only.
- **Build**: `PlayerFlight` as a part of the player body like `PlayerGlide`
  (reads the intent, place, velocity, status and unlocks; writes the body's
  speed, facing and the fall's top while it flies); the wings' look through
  `PlayerAirPoses` and `GlideLightning` (look "wings"); the camera's aim and
  the ground marker in presentation; the rift tool's refusal beside the
  climbing one.
- **Tests**: the mechanics on the ledge stage (opening by a fresh press,
  beats, the height limit, speed, cost and an empty pool, folding and the
  fall's top, staggers, water, under ground, the glide unchanged).
- **Review**: a windowed capture for the user (`capture_flight.gd`).

### 4.1 As built (2026-10-29, branch `claude/rift-wings-flight-287827`)

- `PlayerFlight` (`game/scripts/gameplay/player_flight.gd`): `press()` is
  asked before the jump by the body's `receive_intent`; `update`, `steer`
  and `vertical` run in the body's step beside the glide's. Opening the
  wings ends the jump's arc, closes a glide of the same tick, and ends a
  strike or a spell held from the ground (the tool drops its hold as after
  a stagger). The opening press is no beat; a beat at the height limit
  lifts nothing and costs nothing.
- **Folded wings stay folded until a paid beat** (Codex 2026-10-29): the key
  held after a press refused for too little energy does not spread them; the
  dive and its fall go on.
- **Under ground** (`PlayerFlight.below_ground`): a cave's space
  (`WorldSpaces.in_cave`) **or a tunnel dug into the overworld**
  (`WorldGround.roofed`, Codex 2026-10-29); a structure's roof is not ground.
  The underworld (A4.82) joins here when it is built.
- The rift tool's refusal `TOOL_FLYING` ("Nicht beim Fliegen") sits in
  `RiftTool._body_refused` beside the climbing one, so a stroke begun on the
  ground and let go in the air is dropped like one let go while climbing.
- The look: `PlayerAirPoses.flight()` shows the wings' opening and loop as
  the glide shows them (the loop twice as fast for 0.4 s after a beat), the
  jump clip's falling pose while folded; `GlideLightning` follows the flight
  while it flies (its glide sounds play for the wings until wing sounds
  exist). The camera's aim is `App.CAMERA_FLIGHT_GROUND_SHARE`; the contact
  shadow reaches down `PlayerFlight.GROUND_REACH` in flight and stays on its
  middle fade step (`PlayerFigure.FLIGHT_SHADOW_FADE`).
- `MovementUnlocks.flight` (a third field in its data; no saved record had
  the old two). The dive is `PlayerIntent.dive_held` (action `fly_dive`,
  Ctrl, in the settings' rebindable keys).
- Tests: `test_player_flight.gd` (suite row `player-flight-tests`).

### 4.2 Review of the dev test (user 2026-10-29)

Capture `~/Downloads/Inspo/movement/flight_devtest_r1/` (noon and night at
the player's zoom; the night run lost the window's focus near its end, a
capture fault). Answers:

| Topic | Decision |
|---|---|
| Ground marker | **The contact shadow, full and strong in flight**: it no longer shrinks or fades while the body flies (at about 3 m and up the shrunk, faint shadow was hardly seen). Chosen over a rift ring on the ground and over both |
| Tunnels | **A tunnel dug into the overworld counts as under ground**: the wings stay shut under its roof, as in caves and the underworld |
| Start values | **Kept until the user has played the dev test** (`-- --rift-wings`) |
| Order | **First the flight's own poses and wing sounds, then the marker**; the branch stays unmerged |

### 4.3 Own poses, wing sounds and the marker (user 2026-10-29)

| Topic | Decision and state |
|---|---|
| Clips | **Four own clips in eight directions**, added to Rifthollow runtime v8 (no new version; every approved frame pixel-identical): `fly_beat` (4 poses at 100 ms: wings raised, the downstroke, the bottom with the lift, back into the spread), `fly_hold` (4 at 200 ms, more upright than the glide), `fly_dive` (2: folding in, the held dive), `fly_land` (3: the flare from 1 m held until the feet touch, the touch-down, drawn in). The opening stays `glide_wings_in`. **Style neutral** (deutlich and stark hid the raised arms behind the big head on the test sheet `~/Downloads/Inspo/movement/flight_poses_r1/`) |
| In the game | `PlayerAirPoses.flight()`: folded the dive by the time folded, a paid beat plays the beat from its start, then the opening, the flare once the ground under the sinking body is nearer than the clip's `flare_height_m`, else the hold's loop; `flight_land()` plays the touch-down after the ground ended the flight (`PlayerFlight.landing`), cut short by movement after its first pose. GlideLightning reads the frame the figure shows, so the wings hang on the new poses' hands |
| Sounds | **Own wing sounds** (rift electric and air): `sfx_ply_wings_open` 4, `_loop` 1 (15 s), `_close` 4, `_beat` 6, `_fold` 4, `_land` 4, all approved; the lightning plays open, loop and the tear when the flight opened it (silent closing when the wings fold or land: the poses sound those) |
| Marker | **The contact shadow full and strong in flight** (it follows as on the ground, never shrinking or fading), down to the flight's ray reach |

### 4.4 The open points settled before the merge (user 2026-10-29)

| Topic | Decision |
|---|---|
| The pad's dive | **LT** held (also the tool's second button; in flight the resting tool leaves it to the dive, `RiftToolInput`). Chosen over B, R3 and Y |
| Map or menu in flight | **The wings stay spread**: while the map or a panel that leaves the world running is open (controls off), the body sinks on and the energy drains; no dive meanwhile. A pause that stops the world (the single player's pause menu) holds the flight as it holds everything. Chosen over ending the flight with the free catch and over travelling out of a flight |
| Where the wings awaken | **A silent rift on a peak**: its energy passes into the wings. **Every world places one, guaranteed, on a high peak within reach of the start** (about 300 to 600 m); it stays passable, only its glow is out. Chosen over a rune gate on the highest plateau, star traces of an Ancient, the nearest high silent rift and several peak rifts |
| The quest's way | **A villager's tale and traces**: a villager tells of lights on the peak, traces (carvings, rift sparks) lead on; no markers, as the other loose story quests (story.md §1.2). Chosen over traces alone and the tale alone |
| Other players | **With A5**: the flight's state (wings, poses, sounds) reaches the other players and the server's movement plausibility knows its speed, height limit and energy. Chosen over the look only with the fast travel |
| Fast travel: choosing | **Clicking a target on the map** (M; an activated rune gate or the own core), then confirming. Chosen over a list at a rune gate and over both |
| Fast travel: discovered | **A rune gate counts once activated at it with E** (it lights up and stays a target on the map), per player. Chosen over seen within the 40 m radius and over walked through |
| Fast travel: arrival | **On the paved plaza in front of the gate** (beside the core for the core), from above on the wings. Chosen over stepping out of the gate and over a free spot round it |
| Fast travel: what others see | **The wings and a rift light column** (rift turquoise, with a real light): take-off, the column, the arrival's column, the landing from above. Chosen over the wings alone and over a rift opening |
| Fast travel: from where | **From the ground only** (outdoors, a full pool, no enemy near, §1) |
| Fast travel in the roadmap | **The last package of A5.5** (the map is its choice); open by the test switch until the story quest of A7.5 unlocks the wings. Chosen over a phase of its own and over A7.5 |

## 5. Later packages

- **A5**: the flight's state for the other players and the server's
  movement plausibility (speed, height limit, energy, the dive, the catch).
- **A4.82**: `PlayerFlight.below_ground` counts the underworld.
- **A5.5, last package**: the fast travel (§4.4).
- **A7.5**: the story quest to the silent peak rift, its guaranteed place
  in the world generation, the unlock of the wings and the fast travel
  (`MovementUnlocks.flight`, saved with the player then).
- **Player sheets**: the player's packed 6s sheets (the whole runtime, not
  the flight alone).
- **Streaming**: whether chunks keep up at 6 m/s is read on the dev test;
  numbers are measured once before the alpha release
  ([performance-directive.md](performance-directive.md)).

## 6. Open

Nothing of the concept; the details of each later package (the light
column's look, the quest's texts, the peak rift's look) are asked at its
start.
