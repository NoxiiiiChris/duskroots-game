# Alpha plan — Resources: matter memory

Decisions and specifications of §5 of the former single-file alpha
plan (split on 2026-09-30; section numbers kept, so references such as
"alpha-plan §5.x" still resolve here). Order, status and open questions:
the [roadmap](../alpha-plan.md). Every decision here was given by the user;
open details are asked, not decided.

## 5. Resources: matter memory (no inventory)

**Superseded for carrying by [inventory.md](inventory.md) (A4.81, user
2026-10-31):** slots, stacks and made parts replace the uncapped amounts below.
Knowledge, discovery, recipes, sources and rates still hold.

- **No items, no slots, no carried objects** (not even keys/story items).
- **Matter memory:** breaking a material for the first time teaches it to the
  tool; afterwards its **amounts are stored in the tool** without a cap
  (e.g. stone 240, wood 80), shown like the HUD bars.
- **Building costs material only.** Rift energy is spent on dissolving,
  combat, element abilities, movement, taming/catching creatures and later
  "electricity" (machines, light, stations — not in the Alpha).
- **Discovery instead of recipe lists** (all four ways): first dissolve of a
  material; **combination** (drawing materials/elements into each other, e.g.
  stone + flame → glass, stored once found); **shape discovery** (new building
  shapes found by drawing/finding); **finds in the world** (rare rift
  remnants/ruins).
- A new resource-ownership ADR (required by M3 docs) records this model; the
  removed legacy inventory stays removed.

### 5.1 A3 decisions (user, 2026-09-26)

| Topic | Decision |
|---|---|
| §13.3 first materials | **Core five**: earth, stone, sand, snow, wood. **Water** is a sixth, ingredient-only amount (scooped from lakes with Dissolve; the lake stays unchanged; not buildable). Fusion adds glass, clay, ice, brick |
| Sources | Terrain by biome (grass/grove/forest/swamp/magic → earth, stone → stone, desert/beach → sand, snow → snow); from **1 m below the natural ground** every biome yields stone; **props are dissolvable**: tree → 12 wood, bush → 3 wood, rock → 4–16 stone by size; ground-cover plants yield nothing |
| Rates | **1:1**: dissolving one column step (0.5 m × 0.25 m) yields 1 unit, building one costs 1 unit. Energy costs of A2 stay (Dissolve/Level cuts); building costs **material only** |
| Built look | Built columns **show their material** (per column, **layers**: e.g. 4 steps earth under 2 steps stone; dissolving returns exactly what was built). **Mockup first** before the look is implemented |
| Fusion | **Own panel** (key **F**, controller **Back**), not a mode. Two ingredient slots from known materials plus element ingredients (flame, frost, …). Element ingredients cost rift energy (≈ 2 dissolve steps per result), **every player can use every element** (element binding may follow in A6). Ratio **2 → 1** (2 sand + flame → 1 glass; 1 earth + 1 water → 1 clay; 2 snow + frost → 1 ice; 1 stone + 1 wood → 1 brick). **Free trying**: a matching pair is discovered (+XP) and listed afterwards; a wrong pair costs nothing ("nothing happens"). **Hold** use to convert continuously (≈ 5 results/s) until released or out of ingredients/energy |
| First recipes | Sand + Flame → Glass, Earth + Water → Clay, Snow + Frost → Ice, Stone + Wood → Brick |
| Shape discovery | Free and Level are open from the start; **Wall, Pillar, Stairs, Ramp are discovered** by drawing them freehand or from a rift splinter. Rules: Wall = open free line ≥ 6 cells, 1 cell wide, ≥ 4 steps high; Pillar = ≤ 2 × 2 cells with ≥ 8 steps; Stairs = 3+ adjacent builds each +1..2 steps higher in one direction; Ramp = the same with single steps over ≥ 4 builds |
| Props | Dissolve removes a prop by **click** on it or when a **lasso** covers it; the removal persists (never regrows), costs energy like ≈ 4 steps, and the terrain under it is edited in the same stroke |
| Not enough material | The **preview warns** (need/have) and the release builds **as much as possible** in stroke order |
| World finds | **Rift remnants, very very rare**, look: **3D mixed with 2D pixel art** (geometry with a pixel-quantised shader). Kinds: shape splinter (teaches an unknown shape), recipe splinter (teaches an unknown recipe), matter cache (10–30 units of one material, refined ones included; teaches it when unknown). Dissolved like props, gone for good once taken |
| HUD | **Compact list**: small pixel icon + number per known material, the selected building material highlighted, gains/losses flash (+12) |
| Material choice | **Outer ring of the radial** (templates stay the inner ring) |
| XP | New material 25, new shape 40, new recipe 60, a world find +20 on top |
| Persistence | Per player: amounts, known materials, recipes and shapes in the player's save record; column layers and removed props/remnants in the terrain edit regions (shared world) |
| Look (mockup) | **Variant C hybrid** chosen from `artifacts/a3-mockups/material_looks.png`: pack textures for stone/sand/snow (earth = recoloured sand top + grass-bank wall), 16 px patterns for wood/clay/brick/glass/ice, walls split per layer |
| After the user's test (2026-09-26) | Dissolving **4× cheaper** (a full pool ≈ 600 column steps; fusion keeps ≈ 75 element results per pool). Element recipes added: **sand + earth → stone, clay + earth → brick, earth + water → clay, snow + water → ice** (2 → 1). Glass **slightly translucent** (80 %). **Ghost body preview** of the whole stroke at its target height (translucent material colour, walls to the ground, gold top outline). **No flicker**: wall hits belong to their column, drawing projects onto the start level's plane. **Pixel particle engine** (`PixelParticles`: pooled MultiMesh, texel-snapped quads, presets chunks/dust/place/sparkle/footstep/splash) with dissolve, place, prop and remnant bursts and **footstep puffs** coloured by the ground |
| Implementation notes (2026-09-26) | Element ingredients are namespaced `element:<id>` and read from `Entity.BASE_ELEMENTS` (palette v2: nature, earth, water, flame, frost). Lake water is scooped at 2–4 units per column and stroke. Remnant rarity: ≈ 1 per 48 chunks (≈ 110 m × 110 m), confirmed by the user 2026-09-26. Glass tops use the translucent look variant (80 % opacity, `MaterialLooks.OPACITY`) |

### 5.2 Trade and economy (user 2026-10-17/18, concept workshop)

Decided in the concept workshop's question rounds and checked by Codex
(`gpt-6.1-sol`) before they were written down. They keep §5: no items, no
slots, no carried objects. The traders are the villagers of
[story.md](story.md) (Rifthollows of five kinds); the villagers and the trading
panel (an offer list) are decided in
[villages-and-npcs.md](villages-and-npcs.md) §1. Values are start values.

| Topic | Decision |
|---|---|
| Currency | **None: barter in matter.** Each village seeks some matters and offers its region's specialities (an ash village basalt and ember stone, a frost village ice); rare goods (knowledge, rift essence) are also had for matter |
| Offers | **Knowledge** (recipes, shapes, special furniture, hints to places), rare regional matter, food (Futter, [taming.md](taming.md)) **and services** |
| Services | All four in the Alpha. **Companion care**: an exhausted or stored companion recovers at once and juveniles grow faster, for matter or food. It also teaches the residents' homes ([villages-and-npcs.md §3](villages-and-npcs.md)). **Teaching a spell level** instead of its rare ingredient, for much matter and rift essence: levels 3 and 4 of every spell and level 5 of the spells without an elemental; level 5 of Erdstoß and Glutatem stays with the Wirbelkern ([dungeons-and-bosses.md](dungeons-and-bosses.md)). **Showing places**: a place (rift, ruin, trace, village) entered on the map or its way told, without revealing area and **never a story quest's goal** (quests keep their hints in words, [story.md](story.md)). **Crafting special pieces**: a craftsman **teaches** a piece or furniture of the village's culture that otherwise comes only from a splinter; it is then built from matter like any piece; at higher reputation the craftsman also teaches blueprints of the village's kind ([villages-and-npcs.md §3](villages-and-npcs.md)) |
| Rates | **Fixed wishes that change**: each village has a few wishes and offers that change daily; the rate follows a rarity tier per matter; no market reacts to what players sell or buy |
| Daily amounts | Every rare offer has a **daily amount per player**; what a player took stays taken over saving and reconnecting, and partners take nothing from each other |
| Reputation | **Per village**: trade, quests and help raise it, and higher reputation opens better knowledge, services and stories; mistakes cost nothing, it only grows |
| Personal | Knowledge bought and reputation are **per player**, like level, matter and recipes |
| Between players | **Shared chests** on trusted plots (as today) and **direct giving** of matter while two players stand together (a small panel with the chest's controls) |
| Sinks | **No new ones**: building, fusion, core stages, spells, homes and trade use matter; refunds (dissolving returns 100 %) and the echo's decay stay as they are; no upkeep, no decay of stored matter |
| Rift creatures | Defeating one gives **a little rift essence** (credited to every participant under the fight rules, [combat.md](combat.md) §1.5); when one falls apart at dawn nothing is left to gain, so waiting at a rift does not pay |

Binding for the build: a trade, a gift and every service are intents through
the host's authorities and **atomic**: the payment and every effect
(matter, knowledge, spell progress, reputation, a companion's recovery or
growth) happen together or not at all, also when a connection drops in the
middle. A village's wishes and offers of a day derive on the host from the
world seed, the village's stable id and the game day; what a player took
that day and their reputation per village are saved per player (the save's
schema change is asked when it is built). Giving needs both players near
each other; nobody can take.
