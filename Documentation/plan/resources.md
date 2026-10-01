# Alpha plan — Resources: matter memory

Decisions and specifications of §5 of the former single-file alpha
plan (split on 2026-09-30; section numbers kept, so references such as
"alpha-plan §5.x" still resolve here). Order, status and open questions:
the [roadmap](../alpha-plan.md). Every decision here was given by the user;
open details are asked, not decided.

## 5. Resources: matter memory (no inventory)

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
