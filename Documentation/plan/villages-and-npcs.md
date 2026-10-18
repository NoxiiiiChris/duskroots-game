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
