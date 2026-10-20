# Alpha plan — Dungeons and bosses

Decisions on dungeons and bosses for the Alpha from the concept workshop of
2026-10-17 (the user, in question rounds with options, checked by Codex
`gpt-6.1-sol` before they were written down). They build on the caves of
A4.8 ([world.md](world.md), rows "Caves: rift entrances" and following), the
elementals ([creatures.md §8.1a](creatures.md),
[cave-creatures-brief.md](../domains/entities/cave-creatures-brief.md)), the
Ancients' canon ([ancients.md §4-5](../domains/narrative-and-cultures/ancients.md))
and the story frame ([story.md](story.md)). Order, status and open questions:
the [roadmap](../alpha-plan.md). Every decision here was given by the user;
values marked as start values are proposals, open details are asked.

## 1. Decisions (user, 2026-10-17)

| Topic | Decision |
|---|---|
| Dungeons in the Alpha | **The elementals' chambers instead of dungeons**: the guardian chambers deep in the caves are the Alpha's dungeon-like places (a way through a cave, finds, a guardian). Real dungeons (one-time runs, the Ancients' resonance remnants) come after the alpha release |
| Elementals in the Alpha | **Only earth and flame** (both built). Nature, water, frost and the three celestial elementals follow after the alpha release |
| Chambers of the other elements | **A chamber without its guardian**: the chamber is there (its form, cover pillars and finds at the deepest point of medium and hard rifts, as decided), but its guardian is missing until after the alpha release; an empty socket or a dead, cold heap hints at it |
| After a victory | **It calms and comes back**: an elemental never dies; it calms into its resting heap like the Ancients and can be challenged again after some game days (start value). This **replaces** "it does not come back: its heap stays for good" of 2026-10-10 (cave-creatures-brief.md, row Chamber); the cave itself stays unique |
| First victory | **Once per element and player** in a world: the big reward (the Dämmerkodex entry and extra XP). **Every victory keeps its Wirbelkern** (the drop rule of 2026-10-10); later victories give less matter and ore |
| Co-op | **More health per player**: health and guard grow with every player in the chamber (start value +60 % per further player), **fixed when the elemental assembles**: whoever comes or goes later changes nothing, and fallen players still count. The fight runs while anyone is in the chamber and resets when all have left |
| Who takes part | **As in every fight** ([combat.md](combat.md) §1.5): a hit in the last 30 s and standing within 30 m (start values); a companion's hits count for its owner. Every participant gets the first-victory reward once |
| Saving during a fight | **It resets**: a running fight is not saved; after loading, the elemental rests as a heap with full health. Only the chamber's calm and its return time are saved |
| Wirbelkern | **The ingredient for level 5** of its element's own spells: it replaces the spell shard there (Erdstoß with an earth core, Glutatem with a flame core). For the elements without an elemental in the Alpha (nature, water, frost) **the spell shard stays** the way to level 5 |
| The sealed grove | **A teaser only**: a rare place deep in the oldest forest, **once per world** (start value at least 800 m from the start): ancient roots, a seal with Sylvaroth's sign, a silent presence. It does not open in the Alpha and no Ancient appears; reaching it closes the quiet arc of [story.md](story.md), fills the codex page and leaves the bond sealed. Story hints lead there and villagers know of it. It stays inside "no manifestation, no dungeons" ([plan/ancients.md §14.3](ancients.md)) |

## 2. Binding for the build

- **A host fight.** The elemental's whole fight runs on the host and
  independently of its presentation: the chamber's occupants, the scaling,
  the hit times, the reset, the participants and the rewards, and late
  joiners receive its state. Today `ElementalActor` needs its presentation
  library, checks one player and credits that player alone
  (`game/scripts/entities/elementals/elemental_actor.gd`); the boss package
  changes that (CLAUDE.md code standard 4; creature-architecture.md §4).
- **Persistence.** The chamber's calm and its return time are saved by a
  stable cave and chamber id with the game time, never by a global float
  position (CLAUDE.md, world data); the first victory per element is a
  personal finding. The save's schema change is asked when it is built and
  never migrated silently.
- **The sealed grove** is a landmark the generator places
  integer-deterministically with a new world version; existing worlds keep
  their topology.
- **The Wirbelkern** stays an ingredient in the matter memory (no item).

## 3. Open (asked in their package)

The return time, the reduced loot of later victories, the scaling's values,
the empty chambers' look, the grove's look and its approach (art gate). After
the alpha release: the other six elementals, the Ancients' fights (phases and
calming), dungeons as one-time runs and the resonance remnants.
