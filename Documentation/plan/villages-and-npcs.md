# Alpha plan — Villages and NPCs

The villagers and villages of phase A7.5, decided by the user in the
concept workshop of 2026-10-18 (question rounds on sketches and mockups,
each draft checked by Codex `gpt-6.1-sol` before it was written down). It
builds on the story frame ([story.md](story.md): many Rifthollows of five
kinds, loose story quests in the Dämmerkodex's Chronik) and on trade and
economy ([resources.md §5.2](resources.md)). Order, status and open
questions: the [roadmap](../alpha-plan.md). Every decision here was given by
the user; values marked as start values are tuned in their package, open
details are asked, not decided.

## 1. Villagers (user, 2026-10-18)

### 1.1 Roles and daily life

| Topic | Decision |
|---|---|
| Roles | **Core roles plus a selection**: every village has an **elder** (lore, tales, story quests) and a **trader** (barter); besides them **one or two specialists** offer part of the four services of [resources.md §5.2](resources.md) (companion care, teaching spell levels, showing places, teaching special pieces), so that every service exists somewhere across the villages. Chosen over all roles in every village and a random role per villager |
| Daily life | **A routine by the world clock** (`world.state.day` and `minute`; a game day lasts 20 real minutes, the night about 19:00 to 06:00, `game/scripts/gameplay/time_system.gd`): by day at their work spot (stall, workbench, fire), wandering in between, in the evening at the fire, at night asleep indoors; they greet passers-by. Chosen over fixed spots and a full needs AI |
| Night | The **trader keeps the stall open late into the night** at a lantern (the closing hour is a start value); the specialists sleep, so **services exist only by day** |
| Open conversations | **A conversation runs to its end**: the villager stays until the player closes the panel and goes to bed or closes the stall afterwards. A bed's jump to 06:00 ([base-and-housing.md §7.2](base-and-housing.md), row "Bed use") and a day change do not cut it off; the panel then shows the new day's offers (§1.4) |
| Never hurt | **Villagers are never attackable and never hurt**: blows, spells, creatures and the world have no effect on them, no damage, push, status or hurt reaction, no hostility. This also keeps "reputation only grows, mistakes cost nothing" ([resources.md §5.2](resources.md)) |

### 1.2 Looks

| Topic | Decision |
|---|---|
| Body per kind | **One Rifthollow rig and the same Blender Actions for every villager, with an own body shape per kind** (forest, stone, water, ash, frost; for instance stocky stone, slim frost Rifthollows); each kind's body is rendered in full through the Blender pixel pipeline, which costs more sprite memory. Chosen over one body with kind overlay layers and over own models and rigs per kind |
| The player's body | **Stays the base Rifthollow body** with the kind's features as an overlay layer: [story.md §1.1](story.md) is unchanged. The player, the one who woke, looks a little different from the villagers of their kind, and the player's clips (141 in runtime v6) are rendered once, not per kind |
| Variety within a kind | **Role pieces and colour variants**: role pieces (the elder's hood, the trader's bag, an apron) are overlay layers per clip and direction with the avatar costume technique ([avatars.md §17.4](avatars.md)); a few colour variants per kind come through a palette ramp like the Slime's (`dr_creature_palette_ramp.gdshader`: grey value bands of the frame mapped onto a ramp). Chosen over role pieces alone and several bodies per kind |

### 1.3 Dialogue

| Topic | Decision |
|---|---|
| Form | **Speech bubbles and a conversation panel** (mockup A): short barks in bubbles in passing (a greeting, a remark), seen by every player near; speaking to a villager (through the interact prompt, as with every usable thing) opens a panel at the bottom in the HUD style with a portrait, name and role, the text and the choices. The portrait is the villager's own front frame enlarged in whole pixels, so no portrait art is made. Chosen over bubbles only and a Dämmerkodex page |
| Depth | **A menu and topics**: Trade, Services, "Tell me about it", Goodbye; under "Tell me about it" one to three topics (a place, a rumour, a story); new topics come with reputation and quests; there are no wrong answers. Chosen over branching dialogues and barks only |
| Tone | **Quiet, warm, a little strange**, in short sentences, each kind with its own colouring: stone terse and slow, water flowing, ash brisk, frost reserved, forest talkative. Texts in German and English |
| Names | **A curated list per kind** (about 40 names, start value; stone with hard sounds, water with soft ones). A villager's name is fixed from the world seed and the villager's id and is the same in German and English; in big worlds a name can repeat. Chosen over a syllable generator and titles only |
| Voice | **A murmur per kind**, no spoken language: a short murmur plays while the text appears, with an own pitch per villager (as in Animal Crossing). Chosen over silence and spoken lines |
| News | A villager with something new **waves or looks at a passing player and says a short line** ("Got a moment?"). There is no news or quest symbol over the head ([story.md](story.md): story quests without markers); the interact prompt stays as for every usable thing |

### 1.4 The trade panel

| Topic | Decision |
|---|---|
| Offer list | **A list of offers** (mockup A, chosen over a balance to load and a wish board): goods (knowledge, regional matter, food) have a fixed price in one or two of the matters the village wishes for that day; **services keep their costs of [resources.md §5.2](resources.md)** (a spell level: much matter and rift essence). One click is one atomic trade. The panel shows the daily amount left, the reputation an offer needs and the player's own matter; the specialists' services stand in the same list |
| Day change | An open panel shows the new day's offers; a click trades against the host's current offer, and an offer that changed meanwhile is refused with a short note |

### 1.5 Co-op

| Topic | Decision |
|---|---|
| Conversations | **Each player has their own**: a villager talks with several players at once, each sees only their own panel (personal quests, reputation and daily amounts, [resources.md §5.2](resources.md)); the villager turns to whoever spoke last. Chosen over one player at a time and a shared conversation |

### 1.6 After the alpha release: moving into player houses (frame)

| Topic | Decision |
|---|---|
| Moving in | **After the alpha release**: newly woken Rifthollows wander and move into a fitting house on a player's plot (a room check as in Terraria: an enclosed room with a door, a bed and light), live there with the routine, and some bring a service. Until then villagers live only in villages, and a plot's residents are its owner's creatures ([taming.md §1.3](taming.md)) |

### 1.7 Binding for the build

- **Host rules without presentation.** Routines, service hours, a
  conversation's topics, news, trades and services are host rules on
  serialisable state; scenes, sprites and running clips decide nothing
  (CLAUDE.md, code standard 4; [coop-and-servers.md](coop-and-servers.md)).
  Where a villager is and what it does derives from its village, its role's
  schedule and the world clock; a joining player receives the shared village
  state and only their own personal progress.
- **Identities and places.** A villager's stable id derives from its
  village's stable id and an index; homes and work spots are addressed
  relative to the village (its id and a slot), never as global float
  transforms, and a villager's walk is never saved. What has to persist
  (for instance a resident a village project brings, §2) is saved with the
  world; the schema change is asked when it is built.
- **Outside the hit route.** Villagers carry no health and none of the parts
  "takes damage", "can be pushed" or "reacts to a hit"
  ([creature-architecture.md §5](creature-architecture.md)), so every blow,
  including the fists that are never immune ([combat.md](combat.md)), passes
  them by.
- **Art.** Every body shape meets the binding rules on its own
  ([art-and-creatures.md](../../.claude/rules/art-and-creatures.md)): eight
  directions, the locomotion quality rule with its own motion data
  (`feet_m`, `travel_m`), world contact through `ActorContact` and
  `Footfalls`, turns in steps (also when a villager turns to a speaker); the
  role overlays get holdout masks fitted to each body; the animations ship as
  packed sprite sheets after the Slime 6s schema. Every body, overlay and
  colour variant is reviewed and approved before integration.
- **Sounds.** The five murmurs and the panels' sounds go to the sound backlog
  when the package starts.

### 1.8 Open (asked in their package)

Each kind's body shape and colour variants (on mockups), the villager clips
needed beyond the player's Actions (wave, talk, work at a stall), the name
lists, the dialogue texts and topics in German and English, the trader's
closing hour, the panels' final pixel look in the HUD style, the murmurs.

## 2. Villages (user, 2026-10-18)

### 2.1 Size, frequency and place

| Topic | Decision |
|---|---|
| Size | **Different sizes, generated as in Minecraft** (the user's own answer): **3 to 12 houses**, the size drawn per village from the seed, the houses along generated paths. Every village has the elder and the trader (§1.1); bigger villages have two specialists instead of one, more stalls and more residents without a role. Chosen over 3 to 25 houses and a size range per kind |
| Frequency | **About every 1 to 1.5 km**: at most one village per world cell of about 1.2 km (start value), on suitable ground, so not every biome region has one; at the player's run (3.9 m/s) a kilometre takes a little over four minutes. Chosen over every 3 to 5 km and every 400 to 600 m |
| Start village | **A forest village near the start**, on green land, in sight of the opening rift or found soon ([story.md §1.3](story.md): waking in wet grass); the generator makes sure there is green land near the start. Chosen over a village of the host player's kind |
| Where the kinds live | **After the game's biome-to-force map** (`BIOME_FORCE` in `game/scripts/world/props/world_remnants.gd`): forest villages on grass, grove, forest and swamp; stone villages in the stone mountains; water villages on the beach, the banks of open water (frozen banks stay snow); ash villages in ash fields and desert; frost villages in snow. The magic biome is not generated yet and gets none for now |

### 2.2 Protection and the night

| Topic | Decision |
|---|---|
| Protection | **Like a plot, but threatened at night**: a village core `village:<id>` ([base-and-housing.md §7.1](base-and-housing.md)) with the plot rules: no player breaks or builds inside the village, and other wild creatures keep away as from a plot. Villagers are never hurt (§1.1). Chosen over full plot protection without a threat and an open village as in Minecraft |
| Rift creatures | **Only villages with a restless rift nearby** (the distance is a start value) are visited: its rift creatures are drawn by the village's life ([story.md](story.md): hungry for form). As the one exception to the plot rule they may enter the **unlit** parts of the village ground; the light of the fire and the lanterns stays closed to them (lamp light keeps rift creatures away, 4 m, [combat.md](combat.md) §1.1). They hurt no villager and damage no house; when they come close the villagers go inside and the night stall closes. Chosen over rare restless nights for every village and a few every night |
| Defending | **They lurk at the edges**: defeating one gives the usual little rift essence ([resources.md §5.2](resources.md)) and raises the reputation at the village it was drawn to; undefended they fall apart at dawn and nothing is lost. Chosen over rift creatures that close the whole village |

### 2.3 Village projects

| Topic | Decision |
|---|---|
| Projects | **Village projects in A7.5 with a short list** (more kinds after the alpha release), chosen over no building in villages and a building lot for players: players give matter to a project: **lanterns** (they light the edges, so rift creatures stay out), a **palisade**, a **bridge**, a **well**, and **new houses** from the kind's blueprint set up to the size cap of 12, on lots the village's layout planned from the seed. **A new house brings a new resident**, and **a workshop can bring a specialist with a further service**; this extends the one or two specialists of a generated village (§1.1) |
| Shared | A project is **shared world state**: every player can give to it, the finished project stands for everyone, and **reputation rises per player** by what they gave |

### 2.4 Looks

| Topic | Decision |
|---|---|
| Style per kind | **The house kit plus culture pieces**. The house kit ([base-and-housing.md §7.3](base-and-housing.md), on the build rework's branch until it is merged) and its blueprints also generate the village houses. Each kind uses the kit's wall and roof tiers in a mix and colours of its own (the sketch: forest half-timbered with moss roofs, stone with slate against the cliffs, water on stilts with reed roofs, ash of basalt with ember cracks and shed roofs, frost with snow roofs) and adds **three to five culture pieces** (for instance a root arch, stilts and a boardwalk, a rock portal, an ember lantern, an ice window). The craftsman's service teaches exactly these culture pieces ([resources.md §5.2](resources.md)) |
| House forms | **A blueprint set per kind**, built from the kit: about six to eight blueprints (a small and a large dwelling, the elder's house, the stall, the workshop, storage, and one culture building of kit and culture pieces such as a stilt hall). The generator picks and places them along the paths by size and roles, as Minecraft assembles its villages; each blueprint is reviewed once. This answers the A4.85 open point "the A7.5 footprint generator". Chosen over generated footprints and a mix of both |
| Special variants (after the alpha release; frame) | **Pieces of their own per kind besides the kit** (the user's own answer): **rare special villages** (start value: about every fifth village of a kind) **and single special buildings** in normal villages, each from a piece family of its own: igloos in frost villages, tree houses in the swamp (forest kind), cave dwellings in the stone mountains; for water and ash a mix of a raft and stilt village out on a lake, houses behind and beside a waterfall, a village in an extinct crater (volcano craters belong to the ash biome, [world.md](world.md)) and dwellings carved into basalt columns. They come **after the alpha release**; A7.5 builds the kit villages in all five styles |

### 2.5 Names and worlds

| Topic | Decision |
|---|---|
| Region names | **Villages name their region**, which answers the A8.5 open point "who names the regions and how": every village has a name from its kind's name list (§1.3); the biome region holding a village carries its name, and where two villages share a large region each part carries the nearer village's name; a region without a village shows its biome's name. The name appears on entering (A8.5, U6 in [visual-finish.md](visual-finish.md)) and on the map once the player has found the village or heard of it (the service "showing places"). Chosen over generated names for every region and names given by players |
| Existing worlds | **A new world version, as before**: villages come with a new world generator version; earlier worlds are listed as unsupported and left untouched, as with the rifts and caves on 2026-10-09 (`WorldDescriptor` accepts only the current version; CLAUDE.md, saves). Chosen over loading the previous version without villages |

### 2.6 Binding for the build

- **Generation.** Villages are an authoritative generation decision and, like
  every one, integer-deterministic
  ([coop-and-servers.md §10.2](coop-and-servers.md)): the cell, the spot, the
  kind (the surface biome at the village's centre after `BIOME_FORCE`), the
  size, the paths, the blueprints, the lots for projects, the roles and the
  villagers derive from the world seed and the village's stable id. Placement
  keeps clear of landmarks, protected ruins, rift sites, cave entrances and
  the sealed grove ([dungeons-and-bosses.md](dungeons-and-bosses.md)); a cell
  without a free spot has no village; the start village is placed first.
  Nothing is rerolled during streaming, revisit, reconnect or save/load
  (CLAUDE.md, world data).
- **Protected area.** A village core protects the village's whole planned
  layout (houses, paths and the lots for projects) plus a margin (start
  value) from the start; player plots keep the 4 m separation from it
  ([base-and-housing.md §7.1](base-and-housing.md)).
- **Houses.** Village houses are records of the kit's structure layer
  (integer placements with stable ids, base-and-housing.md §7.3) owned by the
  village core; rooms, doors and the cutaway work in them as in player
  houses, so villagers sleep indoors.
- **Projects.** A contribution is an intent through the host's authority and
  atomic: the host takes contributions in the order they arrive and accepts
  at most what a project still lacks; the rest stays with the player, and
  reputation follows the accepted amount. A finished project builds on its
  planned lot or spot; its records and the new residents are the village's
  saved world state (the schema change is asked when it is built).
- **Night.** The rift creatures' attraction, their way to a village and the
  light that keeps them out are host rules; the reputation for a defence goes
  to every participant under the fight rules ([combat.md](combat.md) §1.5).
- **Performance.** Villages, villagers and the night's rift creatures enter
  through the shared body entry and keep what
  [performance.md §8](performance.md) asks of other sessions' work; a large
  village with its residents is read once in the final performance test.

### 2.7 Open (asked in their package)

The start values (the cell size, the distance to a restless rift, the
protected margin, the special villages' share), the villages' name lists,
each kind's mix of tiers and colours, its culture pieces and its blueprint
set (on mockups and captures), the projects' costs, and after the alpha
release the special variants' piece families.

## 3. Houses and building styles (user, 2026-10-18)

The boundary (user): the global build rework (A4.8 part 8) and the house kit
(A4.85) keep everything about blocks, the band, the kit pieces, drawing
houses, roofs, tiers, costs and the six library blueprints, including
A4.85's open points ([rift-tool.md §4.3](rift-tool.md) and
[base-and-housing.md §7.3](base-and-housing.md), on the build rework's
branch until it is merged). This section holds only what lies beyond them.
Home, comfort and the bed stay as decided in
[base-and-housing.md §7.1 and §7.2](base-and-housing.md); moving into player
houses after the alpha release is §1.6.

| Topic | Decision |
|---|---|
| Styles from the villages | **Culture pieces and village blueprints**: the craftsman teaches the culture pieces of their kind (§2.4, [resources.md §5.2](resources.md)) and, at higher reputation, blueprints from their kind's set (for instance the elder's house), built from matter like the six library blueprints. A player can so build a house in the frost style on their own plot; what a player has learned is personal. Chosen over culture pieces alone and every style from the start |
| Special forms (after the alpha release) | **Learned in a special village**: the piece family of a special variant (§2.4) can be learned in a special village of that kind at high reputation. Chosen over keeping the forms to the villages |
| The residents' homes | **Taught by the companion care**: the companion-care specialist teaches the homes of [taming.md §1.3](taming.md) (nest, burrow, pond, ember hollow, snow den), **all of them in every village**; until a home is learned, a creature without one waits in the rift tool (at most three waiting places). **The forest village near the start always has the companion-care specialist**, an exception to the drawn selection of §1.1. Chosen over homes known with the first catch and all homes from the start |
| Before the villages | Between A7 (creatures and residents) and A7.5 (villages) **every home is known from the start**; from A7.5 the companion care teaches them. Worlds of that time cannot be loaded after A7.5's new world version (§2.5), so nothing is converted |

Binding for the build: learned culture pieces and blueprints are per-player
knowledge like recipes and shapes ([resources.md §5.1](resources.md),
persistence), validated and taught through the host's authority as an atomic
service (§5.2). The kit's catalogue holds each kind's culture pieces and
blueprint set under stable kind ids, with the records the build rework
specifies.

Open (asked in their package): the costs of teaching (matter and the
reputation each piece or blueprint needs) and which blueprints each kind's
craftsman teaches.
