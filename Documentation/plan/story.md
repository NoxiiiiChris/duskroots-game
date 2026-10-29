# Alpha plan — Story frame

The story frame for the Alpha, decided by the user in the concept workshop
of 2026-10-17 (question rounds with options, checked by Codex `gpt-6.1-sol`
before it was written down). It builds on the canon in
[domains/narrative-and-cultures/](../domains/narrative-and-cultures/README.md):
the Rifthollow's origin saga ([rifthollow-origin.md](../domains/narrative-and-cultures/rifthollow-origin.md))
and the Ancients ([ancients.md](../domains/narrative-and-cultures/ancients.md);
[plan/ancients.md §14](ancients.md)). It fills points the canon left "open
for later" (how many Rifthollows exist, cultures); the deliberately open
truths (tier 3, what being "answered" means) stay open. Order, status and
open questions: the [roadmap](../alpha-plan.md). Every decision here was
given by the user; open details are asked, not decided.

## 1. Decisions (user, 2026-10-17)

### 1.1 The people of Duskroot

| Topic | Decision |
|---|---|
| Who lives in the villages | **Different kinds of Rifthollows** (the user's own answer), and **there are many** Rifthollows. The saga stays true: each wakes alone, without name or memory, and may find villages later |
| What makes a kind | **The breath of its origin**: every Rifthollow carries the force of the rift that breathed it out. Five kinds for the five terrestrial forces: forest Rifthollows with moss and roots, stone, water, ash and frost Rifthollows, each with its region and its village style. **The player is one of them: their element is their kind** |
| Celestial Rifthollows | Rifthollows of the sun's, moon's or star's breath exist **only as legends**, fitting the celestial forces' extreme rarity |
| The player's look | **Small features per kind** (moss patches, ember cracks, rime) as an overlay layer per clip and direction, with the technique of the avatar costumes ([avatars.md §17.4](avatars.md)); they come **with the villages (A7.5)**, until then only the crack colour shows the kind. With a second element ([progression.md §6.3](progression.md)) the kind's features stay and **the cracks follow the active element** |

### 1.2 The arc and the threat

| Topic | Decision |
|---|---|
| Arc | **A quiet arc with loose story quests** to learn more (the user's own answer): waking, first traces, the Moosling and signs of Sylvaroth, and at the end of the Alpha's content a first sealed place of an Ancient whose bond stays sealed (its exact form is decided with the topic "Dungeons & Bosse") |
| Story quests | **From villagers and from finds**: a villager's request or tale about a place, or a trace that leads to the next. They stand as notes in the Dämmerkodex chapter "Chronik", **without markers and without obligation**, with hints in words; rewards are lore, shapes, recipes and rift essence, and one quest awakens the rift wings: a villager's tale and traces lead to a silent rift on a peak near the start, placed in every world (user 2026-10-29, [flight.md](flight.md) §4.4). There are no items, so nobody asks for objects, at most for matter. This keeps the narrative rule "no mandatory quest journal, no route from house to house" ([decisions.md](../domains/narrative-and-cultures/decisions.md)) |
| Traces stay | What a story quest needs (carvings, places, marks) is **never used up** and stays readable for every player; one-time finds (rift remnants, matter caches) are never required by a quest. Finishing and the reward count **once per player** |
| The quiet threat | **Rifts out of rhythm**: the rifts' breathing falls out of step. Some fall **silent**: the land round them grows pale and quiet, and no Rifthollow wakes there any more. Others breathe **restlessly** at night and leave rift creatures behind. Nobody knows why; the truth stays tier 3 |
| The threat in the Alpha | **Rare silent places**: pale land, no sound, no creatures; plus the restless rifts at night. Villagers worry and tell of it. **Nothing spreads**: the world stays as it was generated |
| Healing silent rifts | **After the alpha release**, with the resonance system ([plan/ancients.md §14.4](ancients.md)) |
| The rifts | **The story's breathing rifts are the cave entrances** ([world.md](world.md), row "Caves: rift entrances"), and the caves stay open: a restless rift lets rift creatures out at night; a silent rift stays passable, only its glow goes out and the land round it turns pale and quiet; the cave inside stays as it is |
| Rift creatures | **Unfinished breaths**: when a rift breathes out restlessly and nothing whole takes shape, a rift creature remains: half-formed from rift energy, not evil but restless and hungry for form. At dawn they fall apart into rift essence that sinks back into the rift (only defeating one leaves essence to gain, [resources.md §5.2](resources.md)). They **cannot be caught** (they hold no form). The mirror image of the Rifthollows' own origin. They are the rift creatures of the night ([combat.md](combat.md) §1.1) |

### 1.3 The beginning

| Topic | Decision |
|---|---|
| Opening | **Waking as in the saga**: alone in wet grass at a breathing rift at dusk, without a block of text; the first steps (the tool, the first matter) happen there, and a village lies in sight or is found soon. The tutorial itself comes last (A9) |
| Joining a running world | A player who joins later wakes alone at **the breathing rift nearest to a player already in the world** (without one, near the start); the world's clock runs on and nobody else notices; the scene is the same |

## 2. Binding for the build

- The five kinds use the existing element ids (nature, earth, water, flame,
  frost); a player's kind is their first element, and a second element
  adds an imprint, not a kind.
- Breathing, restless and silent rifts are states of the cave rifts that the
  generator places; like every authoritative generation decision they are
  integer-deterministic ([coop-and-servers.md §10.2](coop-and-servers.md)).
  They never spread and add no persistent world state. New story features
  come with a new world version: existing worlds keep their topology and are
  never rerolled (CLAUDE.md, world data).
- Restless rifts spawn rift creatures at night through the host's spawning.
  Rift creatures are a creature family of their own (look, clips, behaviour
  in their package); what they leave is set with the economy topic.
- Quest notes and their progress are personal findings in the Chronik,
  validated on the host; the save's schema change is asked when it is built.
- The player's kind features are a new art layer: reviewed, with the user's
  approval before any integration (CLAUDE.md, art gates).

## 3. Open (asked in their package)

The villagers and the villages with their styles are decided in
[villages-and-npcs.md](villages-and-npcs.md), the sealed place (the sealed
grove) in [dungeons-and-bosses.md](dungeons-and-bosses.md). Open:
the frequency of silent and restless rifts, the rift creatures' looks and
kinds, the Chronik's texts (German and English), the opening scene's details
with the tutorial (A9). Deliberately open: the cause of the rifts' unrest,
what being "answered" means, every tier-3 truth.
