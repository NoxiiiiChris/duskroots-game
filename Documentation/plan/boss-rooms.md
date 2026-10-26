# Alpha plan — Boss rooms of the cave wardens

The large decorated rooms of the cave wardens (A4.8, the package after the
global build rework; user order 2026-10-18). Research, options and the
first decisions: [boss-rooms-research.md](../domains/entities/boss-rooms-research.md);
the boss rules of the concept workshop:
[dungeons-and-bosses.md](dungeons-and-bosses.md). This file holds the
decisions of 2026-10-24, the design and the packages. Every decision was
given by the user; *start value* marks a proposal the user took as a value
to tune; what is open is asked in its package.

## 1. Decisions (user, 2026-10-24, AskUserQuestion)

| Topic | Decision |
|---|---|
| Scope | **Everything of dungeons-and-bosses.md §1 that concerns the elementals' fight**: the boss rooms plus calming and return, the first victory, co-op scaling, the participants, saving that resets a running fight and the host fight independent of its presentation |
| Not in this package | **The Wirbelkern as the level-5 ingredient** comes with the spells chain (spell levels live on `feature/spells-v1`, not in main); here it stays a drop and an ingredient. **The sealed grove** is an overworld package of its own (a world version step) |
| Return | A calmed warden is back after **3 game days** (60 real minutes; a game day is 20 minutes, `TimeSystem.DAY_REAL_SECONDS`) |
| Later victories | The Wirbelkern always, **half** the matter and ore of the first victory |
| First victory | Once per element and player: the Dämmerkodex entry (A7) and extra XP **by the cave's tier: medium 400, hard 800** |
| Chambers without a warden | The six elements without a built warden get **the same hall with the shared kit and an empty socket**: a cold grey rune circle (plain, no pentagram) with a dead grey heap of stones, a pale crystal as the only light (concept X1) |
| Elementals | Paused by the user (2026-10-16); this package **may change their code for the room** (seal wake, room bounds, residency) and for the scope above; **no new attacks, clips or art** |
| Concepts | Painted by Codex in the game's look, three options per warden (`~/Downloads/Inspo/boss_rooms/`); the pick gets an in-engine blockout for size and layout |
| Geröllwächter (earth) | **E2 Menhir ring**: rough standing stones are the cover pillars (one fallen and broken), a huge broken stone head against the far wall, amber crystal clusters in the walls as the light islands, stalactite stubs and scree at the rim; the seal a curtain of amber-lit stone chains between two menhirs |
| Flammenwächter (flame) | **F2 Basalt over lava**: wide dark basalt platforms, a lava channel along the walls while the middle stays a wide dry floor, basalt columns as the cover, obsidian shards and cooled crusts at the rim, lava vents and the channel as the light islands; the ember bed on a raised basalt dais with its rune circle; the seal a curtain of heat shimmer between two obsidian posts |
| Shelter | **The hall is a shelter**: hunting creatures break off at the seal and wild ones never wander in (as the arrival hall); players pass the seal both ways at any time, also during a fight |
| Art | **In parallel**: a session of its own builds the kit's props through the Blender pixel pipeline in this package's worktree and shows renders for the art gate, while the code packages run with placeholders |
| Broken decoration | **Back on the next visit**: gone for the visit only, no save data; cover pillars never break |
| Old saves | A warden slain under the old rule (its key in the chamber chunk's removed set) **counts as calmed from the first load** with this version and returns 3 game days later; the old entry stays untouched, nothing is rewritten silently |
| First victory save | **A new per-player block `findings`** in the world save, the start of the Dämmerkodex findings (A7 builds on it); a save without it holds no victory yet, nothing is rewritten |
| Room cut (2026-10-25, blockout) | **Variant A**: inside the hall and on its far walls up to 4.5 m, the walls on the camera side stay at the cave's 1.5 m wherever they would hide the hall's floor (the whole room high hid the floor and the figure; the plain cut cropped the menhirs) |
| Lava channel (2026-10-25) | **2 m wide along the far two thirds** of the flame hall's rim, the seal side dry |
| Cover height (2026-10-25) | **About 2.0 m** (variants 1.85–2.15 m), so a figure behind a pillar is hardly hidden |
| Variety (2026-10-25) | **"Mehr Varianz anstatt alles gleich aussehend"**, approved on two caves per element: every piece picked among variants of its own shape and size (never scaled at random), an uneven cover ring, the hero piece wandering round the far side, the decoration kept and scattered in each cave's own number and places |
| Calm look (2026-10-25) | **A cold heap, the rest stays**: while the warden is calm its heap lies dark and cold (earth: the amber out; flame: the ember bed out), the seal is dark and open, the hall's light islands stay lit |
| Shrine (2026-10-25) | **Ready or calm**: it glows while the warden is there to be challenged and is dark while it is calm |
| Target (2026-10-25) | **The nearest player in the hall**, kept until another stands clearly nearer (no back and forth) |
| Calm bound (2026-10-25) | **256 calms at once stay the bound**: a calm sits in the world's list of defeated spawns (256 entries); a creature's cooldown never gives a calm up, a list full of calms gives up the one that returns soonest (it would take more than four wardens a minute) |
| Schema 10 (2026-10-25) | **Released**: every player record carries its `findings` block; a schema 9 save gains an empty block on load (the file changes with the next save only); the golden save of `test_save_identity.gd` re-recorded |
| Old victories (2026-10-25) | **Not a first victory**: a warden slain under the old rule counts as calmed only; the findings start empty, the first victory with this version counts |
| Late joiner (2026-10-25, BR5) | **The warden and its encounter now**: its whole state (state, phase, health, the fight clock, the running attack, its hands, the encounter) reaches a late joiner; its effects in flight and thrown splinters come with A5, where their replication is designed for every creature together |
| Lava channel (2026-10-25, BR6) | **Layout version 2 changed in place** (unreleased, version 1 caves stay byte for byte); the channel is real lava of the cave's water model and **ends in no basin** |
| What breaks (2026-10-25, BR6) | **The small decoration and the light crystals and vents** (their light goes out for the visit); cover pillars, the hero piece, the centre, the seal and the shrine never |
| What breaks it (2026-10-25, BR6) | **Every blow that reaches it**, decided on the host; the look follows |

Kept from 2026-10-18 (research, row "Decisions"): 22–26 m through a boss
footprint for **never-entered caves**, a layout version saved with a cave,
a procedural hall plus a kit per warden, the anteroom with a shrine and a
seal that never traps, the wake when the seal is crossed, a higher cut in
the room, protected cover pillars, a few light islands, the chamber's
water planned with the room. From 2026-10-17 (dungeons-and-bosses.md):
start values +60 % health per further player, taking part = a hit in the
last 30 s and standing within 30 m.

## 2. Design

### 2.1 The cave layout, version 2

- `CaveLayout.VERSION` 2. A cave is built at the version saved with it:
  `caves/<rift id>/cave.json` (`{"layout": n}`); **a folder without the file
  is version 1**, no folder (never entered and saved) the newest, an unknown
  version refuses the cave (fails closed, nothing written). The file is
  written before the cave's region commit and its memory, so no saved edit
  ever lies on a cave whose version is missing. `WorldCatalogue` knows the
  file (deleting a world must not stop at it).
- **Version 1 stays byte-identical** (layout, waters, finds, chamber,
  spawns): a golden test hashes the plans of a fixed set of rifts before
  and after.
- Version 2 for tiers 1 and 2 (tier 0 builds as version 1): its own random
  domain; on the last storey, after its halls, a **block of 2 × 2 free slots
  beside the last hall** is reserved before the side chambers; the **boss
  hall** stands at the block's middle (radius 11.5–12.5 m, wobble 4 %, 3–5
  lobes: 22–26 m across), its floor the cave's deepest. Between it and the
  last hall an **anteroom** (radius 3.0–3.4 m, the hall's level) joined by
  a straight neck 3.2 m wide; the **seal** lies across the neck on the
  hall's rim. Nothing else reaches the hall: no side chamber, no passage;
  a layout whose hall can be walked into past the seal is rolled again.
- New room kinds `BOSS` and `ANTE`. One query names the warden's chamber
  for both versions (`CaveLayout.chamber_room`: version 1 the deepest hall,
  version 2 the boss hall), so `CaveChamber`, `CaveSpawns` and
  `CaveWaterPlan` stop computing it each on their own.
- In version 2 no find, spawn site or water of the cave's own rolls lies in
  the hall or the anteroom; the room plan brings its own.

### 2.2 The room plan (pure data)

- `BossRoom` (version 2 chambers): from the seed, the layout and a
  **template per warden** in `game/data/boss_rooms/` (JSON): placements in
  the hall's own frame (angle from the seal, share of the radius, turn),
  scaled to the hall, with the existing clearances (walls, wet cells, each
  other) and a clear fighting floor. The shared kit (seal, shrine, rune
  circle, cover pillars, light islands, rubble) plus the warden's own hero
  props; the empty socket for the six other elements.
- Placed per chunk through `WorldPropField`'s jobs as today's pillars are:
  cover pillars protected (no edit under them, never dissolved), small
  decoration breakable. **Placeholders** until each prop passes its art
  gate (Blender pixel pipeline, `.claude/rules/art-and-creatures.md`).

### 2.3 The seal and the shelter

The seal is the hall's rim on the neck. Crossing it inward wakes the
warden; the fight runs while any player is inside and resets when all have
left. The seal shows its state (resting: dim; fight: lit; calm: dark) and
never blocks a player. The hall keeps every other creature out (the
shelter rule of the arrival hall, `CaveSpawns.in_arrival` and the minds'
break-off).

### 2.4 The room cut

While the player is in the hall, the anteroom or the neck between them
(`CaveLayout.in_boss_area`), the cave cut rises inside the room to 4.5 m over
the hall's floor so that statues, menhirs, columns and the far walls show
whole; the walls on the camera side stay cut at 1.5 m wherever the view ray
past them meets the hall's floor (variant A, picked 2026-10-25). Shaders
read it from the globals `cave_room` and `cave_room_rim` beside `cave_cut`
(`cave_room_shows` in `cutaway.gdshaderinc`); `DepthCutaway.room_shows` is
its twin for the tool's aim, and the structures' cut follows it.

### 2.5 The warden in its room

- Room bounds instead of a radius: it wakes when a player crosses the
  seal, keeps inside the hall (its body radius off the rim), lets go when
  the hall is empty. It is never freed while a player fights in a resident
  part of its room.
- **Encounter state on the host** (`WardenEncounter`, serialisable): the
  hall's occupants, the health scale fixed when it assembles (+60 % per
  further player; the guard grows with it once the combat package brings
  guards), each player's last hit, the calm and its return time. Several
  players are targets (the nearest occupant); a companion's hit counts for
  its owner.
- **Calming instead of death**: at zero health it calms into its heap for
  3 game days, saved by its chamber key (`warden@<rift id>`) with the game
  minute of its return in the world's list of defeated spawns, as a cave
  creature's (`DuskrootWorld.mark_defeated`: no new save data, never a float
  position); a running fight is never saved (after a load it rests whole). A
  key of the old rule in the removed set reads as calmed from the first load
  (a marker key beside it records that it was read).
- **Rewards**: every participant gets the one deterministic drop (later
  victories half matter and ore, the Wirbelkern always) and, once per
  element, the first victory (XP 400 / 800 by tier, recorded in the
  player's `findings` block for the Dämmerkodex).
- **Host fight without its picture**: the fight runs from the library's
  data without its frames (a headless host), the look follows it; a late
  joiner receives the running fight's state.

### 2.6 Water, light, decoration

- Flame: a lava channel along the far walls as lava traces of the version 2
  cave's waters (`CaveBossChannel`: 2 m along the far two thirds of the rim,
  no end basin, the seal side dry; the water model's lava, so it burns,
  glows and brings the ash climate). Earth: no water.
- A few light islands per room (earth: amber crystal clusters; flame: the
  vents beside the channel, which has no light of its own) plus the
  warden's glow: a room's own lights stay within `BossRoomKit.MAX_LIGHTS`
  (5, group `boss_room_light`), under the engine's 8 omni lights per
  object; they join the per-chunk light budget (visual-finish.md §16.11)
  when it lands.
- Small decoration, light crystals and vents (`BossRoomKit.BREAKS`) break
  for the visit where a blow's own area reaches them (`WorldImpacts.reaches`,
  on the host), back on the next visit; cover pillars, the hero piece, the
  centre, the seal and the shrine never. The wobble of a touched piece
  comes with the art.

## 3. Packages

Each package: its tests and a parse check, a Codex verdict before its
commit, pushed. Captures only where the user looks at something.

| # | Package | Done when |
|---|---|---|
| BR1 | Layout version 2 and the cave's layout version | Golden test: version 1 unchanged; every tier 1–2 version 2 cave of a sample has its boss hall 22–26 m, the anteroom and the seal, walks, and is entered only past the seal; `cave.json` written before the commit, read back, unknown versions refused, world deletion passes |
| BR2 | The room plan with placeholders, the blockout | Templates for earth, flame and the empty socket placed in real caves; the blockout captured for the user (size, layout, the cut variants) |
| BR3 | The room cut | The picked variant in the shaders, `DepthCutaway`, the tool's aim and the structures' cut, with tests |
| BR4 | The warden in its room | Seal wake, room bounds, shelter, encounter state, calm and return, scaling, participants, rewards, first victory, reset on load, with trace tests |
| BR5 | The host fight without its picture | The fight runs headless from data; a late joiner's state round-trips |
| BR6 | Water, light, breakables | The flame lava channel, the light islands within the limit, breakable decoration |
| BR7 | Art: the shared kit (parallel session) | Seal, shrine, rune circle, cover pillar base, braziers or lamps, rubble, the empty socket, each through its art gate |
| BR8 | Art: earth and flame (parallel session) | Menhirs, stone head, amber clusters; basalt columns, obsidian posts, shards, vents, each through its art gate; placeholders swapped once both sides are in |
| BR9 | Docs and the audio check | world.md, creatures.md, the roadmap, STATE.md; the room's sounds asked against `Documentation/audio/sfx-backlog.md` |

State 2026-10-26 (branch `claude/musing-villani-aaf4d7`, unmerged): BR1
a01b720b5, BR2a 6c47b2f77, BR2b with the room cut of BR3 d5aacfb63, BR4a
6cddc44c0, BR4b a76aa5062, BR4c 9991e974a, BR5a 673566033, BR5b 3e6aefa63,
BR6 a2876dbeb; BR7 and BR8 on `claude/boss-room-art-3a4afb` (acb8ccbe3 the
prop set `bossroom` in look C+, approved; 90411b22c its sprites replace the
placeholders, with BR6 merged in; the art in
`tools/blender_pixel/props/bossroom_props.py`); BR9 the docs and the audio
check.

## 4. Open (asked in their package)

The cut variant, the lava channel's width and course and the room's light
count (on the blockout, BR2); what the room shows while its warden is calm
and what the shrine shows (BR4); each prop's look and size (BR7, BR8); the
room's sounds (BR9, asked 2026-10-26, see below).

Came with the art (BR7, BR8, user pick): the light pieces rock when a body
touches them, the heavy stone stays rigid (the props' touch path); the seal
is two post sprites with a glowing rune band between them, lit in the fight
only. The channel has no light of its own:
the vents beside it are its light (BossRoomKit.MAX_LIGHTS keeps a room
within the lights an object takes until the per-chunk light budget lands).
It gathers no volume, so it stays one cell (2 m) wide and its zone is its
own cells; the room's pieces keep off every liquid but stand in the ash
ring beside it (CaveWaters.liquid), and the hall's dry-floor rules leave
the channel and its ash ring out.

Sounds (user 2026-10-26, audio check; rows in `sfx-master-plan.md`, the
open list in `sfx-backlog.md`): the channel already sounds as lava
(`LiquidSounds`), a calming warden plays its death sound and a first
victory the XP chime. A stone piece's break reuses `sfx_act_rock_break`;
crystals, obsidian and vents or crusts get breaks of their own; the seal
flares when the fight begins and fades when it goes dark; the shrine hums
while its warden is ready, the vents hiss and the crystals ring as spot
loops. Generated in the one pass with the cave creatures' and the
elementals' sounds; until then the room is silent.
