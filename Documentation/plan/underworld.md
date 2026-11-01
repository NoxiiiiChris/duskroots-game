# Alpha plan — The underworld (A4.82)

The caves behind the rifts become one continuous, layered underworld worth
exploring (phase A4.82, after the A4.8 phase end and before A4.85; user
2026-10-25). The user's complaint: the caves read as small rooms, and building in
them brings little; wanted is an underground like Terraria, Starbound or
Minecraft, procedurally generated, with real reasons to go down. The idea of the
digitised fruit-fly brain as the network's structure came from an earlier chat;
two research passes (section 2) preceded five question rounds with the user
(section 3). Every decision was given by the user; what is open is asked in its
package (section 6).

## 1. Starting point (main, 2026-10-26)

- A cave is its own `GeneratedWorld` space behind one rift (`TerrainRifts`: one
  rift per 320 m region, tier 0-2, element per climate), entered through the
  rift passage (`WorldSpaces`, `RiftPassage`, Riss-Sog), saved in
  `<world>/caves/<rift id>/`.
- `CaveLayout` builds a **chain** of 3-5 halls per storey (radius 5-8 m) with
  dead-end side chambers and landings on a 24 m slot grid: 1, 2 or 4 storeys by
  tier, at most 48 m deep, **no loops**, a single rock biome (`stone`, ash round
  lava). `CavePlan` makes the layout (whose `create` plans its `CaveWaters`),
  `CaveFinds`, `CaveChamber` and `CaveSpawns` eagerly on a worker.
- The boss rooms (in `main` since 2026-10-26, 780ea1afe) added cave layout
  version 2 and `CaveVersion`, `BossRoom`, `BossRoomKit`, calm and return, first
  victories (save schema 10).
- Content today: four ores by depth, element crystals, glowing fungi and plants,
  splinters, placeholder signs, light islands, the cave creatures (Kiesel-Molch,
  Erzknacker, Hohlspinne, Glimmfalter, cave slimes), the warden chamber, lakes,
  brooks and lava pools, `CaveMemory` (the discovery grey), tunnels (Graben),
  building (no home core; gable and hip roofs refused, flat plates allowed).

## 2. Research (2026-10-25)

**The fruit-fly connectome.**

- FlyWire (FAFB whole brain: 139,255 neurons, about 5×10⁷ synapses, 78 neuropils)
  is published under **CC BY-NC 4.0** by its own principles page (the Zenodo
  record says CC BY: contradictory); it is **not usable** in a commercial game.
- The Janelia **hemibrain** and the **male CNS** (v1.0 of 2026-06-08: SWC
  skeletons, 96 neuropil compartments) are **CC BY 4.0** (usable with a credits
  line).
- Published statistics and synthetic graphs built to match them carry no licence.
- Properties that read as cave features:
  - rich-club hubs (about 30 % of the connectome) → hub halls with many exits;
  - a small world (almost everything reachable over short paths) → loops and
    shortcuts instead of long dead ends;
  - one large high-degree neuron in most neuropils → one dominant chamber per
    region;
  - the central complex (ellipsoid-body ring, layered fan-shaped body, the
    protocerebral bridge's 18 glomeruli) → ring hall, fan hall, alcove bridge;
  - optic-lobe columnar repeats → column halls;
  - dendritic arbors → branching side tunnels.
- Real graphs are dense (median degree 11-13) and would need heavy pruning.
- Synthetic growth with the same look:
  - TREES (minimum wiring cost plus a balancing factor times path length);
  - Physarum networks (efficiency against fault tolerance and cost);
  - space colonisation.
- No game or paper was found that builds levels from a connectome (no proof that
  none exists).

**Undergrounds in other games.**

- Deep Rock Galactic strings hand-made room templates "like pearls on a string"
  with procedural tunnels and sets fog, light and hazards per biome.
- Minecraft 1.18 has noise caves (cheese, spaghetti, noodle), aquifers, and cave
  biomes the surface hints at.
- Terraria generates in ordered passes: depth layers, themed cave biomes,
  structures, chests and ores by layer.
- Starbound stacks underground layers above a core, and its cave types get
  stranger with depth.
- Spelunky lays a room grid with a guaranteed path.
- Unexplored uses cyclic generation: loops, lock and key, one-way valves.
- Dwarf Fortress has stacked cavern layers.
- What players criticise: empty caves, caves too large or too connected, getting
  lost, darkness without a counter.
- What holds them: landmarks hinted ahead, light as a resource, one signature
  threat per depth, shortcuts back up, a map that reveals itself.

Sources (selection):

- [FlyWire principles](https://edit.flywire.ai/principles.html)
- [Dorkenwald et al. 2024](https://pmc.ncbi.nlm.nih.gov/articles/PMC11446842)
- [Janelia hemibrain](https://www.janelia.org/project-team/flyem/hemibrain)
- [Male CNS release](https://male-cns.janelia.org/release/)
- [Cuntz et al. 2010 (TREES)](https://pubmed.ncbi.nlm.nih.gov/20700495/)
- [Tero et al. 2010 (Physarum)](https://pubmed.ncbi.nlm.nih.gov/20093467/)
- [Cave generation in Deep Rock Galactic](https://devtrackers.gg/deep-rock-galactic/p/8cd5ca9c-below-decks-at-ghost-ship-cave-generation-in-deep-rock-galactic)
- [Terraria world generation](https://terraria.wiki.gg/wiki/World_generation)
- [Starbound layers](https://starbounder.org/Layer)
- [Dungeon generation in Unexplored](https://www.boristhebrave.com/2021/04/10/dungeon-generation-in-unexplored/)
- [Minecraft 1.18 cave feedback](https://feedback.minecraft.net/hc/en-us/articles/4415128577293)

## 3. Decisions (user, 2026-10-25, AskUserQuestion)

| Topic | Decision |
|---|---|
| Model | **One continuous underworld** below the whole world; every rift leads in at its own spot; one walks from rift to rift below |
| Depth | **Three stacked layers** (upper depth, middle depth, abyss), each a continuous space of its own with its own ores, biomes and threats |
| Rift target | **By tier**: an easy rift leads into layer 1, a medium one into layer 2, a hard one into the abyss |
| Between layers | **Descent tunnels** (walkable, ending in a dark mouth, a short transition, the same way up) **and shafts** (a jump with fall damage; up only with built ropes or ladders) |
| Connectome | **A synthetic look-alike**: hub halls, small-world loops and shortcuts, dendrite-like side tunnels; no real brain data ships |
| Lore | **Hints only**: pulsing veins in hub halls, fossil nerve-like roots, energy running along passages; no spoken story |
| Rewards | **All four**: depth-only ores and crystals (A6 builds on them), structures and chests hinted ahead, cave biomes, hub halls as outposts |
| Biomes | **Layer 1 mirrors the surface biome above** (forest → roots, desert → sandstone, snow → ice, ash → ember, ...); **layers 2 and 3 follow element regions** |
| Structures | **All four**: abandoned camps (tents, crates, workbenches, chests, notes), ancient ruins (halls, pillars, gates, lore tablets, locked doors with keys), Ancient shrines (hinted only, as the Ancients are teased only), brain landmarks (ring hall, column hall, fan hall, alcove bridge; synthetic) |
| Hazards | **Darkness and light** (creatures spawn only in the dark; built light makes a place safe for good) and **one environment hazard per biome** (spores, heat near lava, cold, slippery ice, gas pockets). No cave-ins or floods, no stealth zone |
| Light | **As today plus biome light**: near black, the figure's glow about 7 m; glowing flora and crystals guide; built light stays |
| Creatures | **Nests** (spawn until destroyed, the area calms afterwards), **ambushes** (ceiling hangers, burrowers, lurkers in niches), **light reaction** (some flee light, some are drawn to it); no per-region warden rule |
| Kinds | The existing cave creatures now; **more kinds keep coming throughout development, after the alpha** → residents are a data table a new kind joins by a row |
| Building | **Outposts**: a built anchor is a re-entry point with **travel between all own anchors and the home core**; cave farming, place-bound workshops and safe zones (light and walls keep creatures out). Farming and workshops are **prepared now and finished in A6** |
| Resources | **Ores are one-time; flora and crystals grow back** |
| Navigation | **A map that reveals itself**: the discovery data are recorded now, **the map view comes with A5.5** |
| Saves | **A new world version**: old worlds are listed and left untouched, no mixed operation |
| Timing | **A phase of its own after A4.8** (boss rooms done, A4.8 closed), before A4.85; the boss rooms and wardens move into the underworld as templates |

## 4. Design

**Pattern: graph first, then carve.**

- Seeded per-region graphs with the connectome's properties are carved with the
  existing disc carver, checked by flood fill per region and planned lazily on
  worker threads.
- Rejected, noise-first caves (3D noise or cellular automata, as in Minecraft):
  they cannot place hubs, loops, landmarks and rift arrivals deterministically,
  give no cheap reachability guarantee across regions, and run into the "empty,
  too connected" complaint.
- Cellular automata at most for wall roughness inside a region.
- Rejected, WFC: contradictions and cost.

1. **Layer spaces.**
   - Three spaces, `under/1` to `under/3`, each a `GeneratedWorld` whose generator
     hook reads a lazy `UnderField` instead of one `CaveLayout`.
   - Coordinates align with the overworld: a rift at x, z arrives at x, z in its
     layer.
   - The height frame per layer reuses `CaveLayout`'s constants, so
     `TerrainEdits.MIN_HEIGHT`/`MAX_HEIGHT` stay; a layer has terraced floors
     inside it.
2. **Region plans.**
   - Regions of 320 m: the rift region, `TerrainRifts.REGION_CELLS`.
   - `UnderRegionPlan` per layer and region is a pure function of the seed, the
     layer and the region. It is built on a worker (the `CavePlan.Job` pattern)
     and kept in an LRU cache.
   - Its inputs:
     - the region's rifts whose tier maps to this layer (an arrival hall at each
       rift);
     - descent and shaft sites, seeded per region and pair of layers (the upper
       layer carries the mouth, the lower one the landing);
     - **border portals**: 1-3 per region edge, whose position, level and width
       come from a hash of the edge, so both neighbours carve the same seam.
3. **Connectome-like topology (`UnderTopology`).**
   - Nodes:
     - the anchors: arrivals, descents and portals;
     - 1-3 large **hub halls** (the rich club);
     - halls;
     - landmark slots.
   - Hubs join each other by main passages. (Passages, descents and side
     passages here are natural cave carved into a layer's floors, not the dug
     hollow layer of the tool Graben.)
   - A TREES-style tree hangs the halls off the hubs: it weighs wiring cost plus a
     balancing factor times path length.
   - **Small-world shortcuts** close loops between nearby branches, against a
     target loop count per region. One-way drops act as valves.
   - **Space-colonisation side arbors** grow dead ends into the rock, where finds
     and chests wait.
   - The user picks density, hub size and loop share on headless map sheets (U1).
4. **Carving and checks.**
   - The disc carver, the passages and `connected()` move out of `CaveLayout` into
     a shared `CaveCarver`.
   - Per region, every arrival reaches at least one portal and every descent and
     shaft site.
   - The walking rules stay: `WALK_STEPS`, and walls from 1.5 m.
5. **Biomes as data.**
   - `game/data/underworld/biomes.json`:
     - layer 1 by the surface climate above;
     - layers 2 and 3 by a seeded element region, where a rift's element wins in
       its region and the elements at home in the climate above
       (`TerrainRifts.CLIMATE_ELEMENTS`, `ASH_ELEMENTS`, the `ANY_SHARE` of
       any element) are the candidates, as for the rifts.
   - A biome names:
     - its ground and wall look and its deco set;
     - its flora and light colour;
     - its hazard, residents and ores.
6. **Content per region** (generalised from today's per-cave classes):
   - Finds (`CaveFinds`): the four ores mapped to layers, plus new layer-only ores.
   - Waters (`CaveWaters`): region-local; a brook never crosses a region edge.
   - Structures as a kit plus templates (the `BossRoomKit` pattern):
     - camps;
     - ruins, with lock and key inside one region;
     - shrines;
     - brain landmarks.
   - Chests with placeholder loot until A6.
   - The boss rooms as landmarks in element regions of layers 2 and 3 (`BossRoom`,
     `BossRoomKit`).
   - What this replaces (the values are asked in U4 and U5; that they change is
     decided):
     - Rules keyed to a cave's tier or rift become layer-based. Affected:
       - the chamber "in the deepest hall of medium and hard caves"
         (`dungeons-and-bosses.md`, `world.md` §3.2, `boss-rooms.md`);
       - first-victory XP by tier (medium 400, hard 800);
       - the warden ore by tier;
       - ore and cave-slime levels by tier (`cave-creatures-brief.md`).
     - Since a medium rift leads into layer 2 and a hard one into the abyss, layer
       2 reads as medium and layer 3 as hard, unless the user decides otherwise.
     - The warden's stable key (`warden@<rift id>` today, the key of calm and
       return) becomes a key from the layer, the region and the landmark slot. It
       never comes from an instance id or a float position, and saves keep it
       (`dungeons-and-bosses.md` stable-key rule).
     - The boss hall, anteroom, neck and seal geometry (`CaveLayout` version 2,
       `_plan_boss`) moves into the region plan as a landmark slot carved by
       `CaveCarver`, before the per-rift chain is removed.
   - Hub halls with the lore hints, where whatever glows emits real light.
7. **Creatures and danger.**
   - A resident table (traits in `kinds.json` or `underworld/residents.json`):
     kind, layers, biomes, nest, ambush kind and light reaction.
   - A darkness spawn rule. Built light (`GeneratedWorld.near_built_light`), light
     islands and closed rooms are safe; caps apply per region.
   - Nests are destructible spawners (`DuskrootWorld.mark_defeated`).
   - The arrival shelter stays.
   - Biome hazards are status effects.
8. **Saves and discovery.**
   - The world version counts up: old worlds are listed and left untouched.
   - Folders `under/<layer>/` hold the existing region edit files (`RegionCommit`,
     hollows, structures).
   - `CaveMemory` becomes tiled per region instead of one raster.
   - The per-rift chain (`CaveLayout`, `CaveVersion`, `caves/<id>/`, their tests
     and captures) carries no rift any more after U2, but 23 scripts in `main`
     (2026-10-29) still read `CaveLayout` as type or data source.
     - U2 ports the space-level readers to the layer source:
       - `WorldSpaces`, `GeneratedWorld`, `TerracedWorldGenerator`;
       - `TerrainRifts`, `RiftGates`;
       - `DepthCutaway`, `WorldGround`, `CaveMemory`.
     - U4 ports the content readers:
       - `CaveFinds`, `CaveWaters` with its plan and route, `CaveChamber`;
       - `BossRoom`, `BossRoomKit`, `BossRoomLook`, `CaveBossChannel`;
       - `CavePlan`, `CaveSpawns`.
     - U5 ports the residents: `CaveResidents`, `ElementalWay`.
     - Every commit in between stays runnable: unported readers keep compiling
       against the old chain.
     - The chain is removed only after its last reader is ported, at the end of
       U5, after a graph usage check (`graphify affected "CaveLayout"` empty
       apart from the chain itself).
9. **Travel.**
   - `WorldSpaces` learns overworld ↔ layer ↔ layer.
   - Rifts keep the rift passage (pull and throw) and the Riss-Sog.
   - A descent mouth gets a short transition.
   - A shaft drop swaps the space and lands with `FallDamage`.

## 5. Packages (one session each, one phase branch, a commit per package)

| # | Package | Content | User gate |
|---|---|---|---|
| U0 | Phase start | The user's notes (`build_roadmap.py --notes`), board and claims, phase branch from `main`, check that `BossRoom`/`BossRoomKit` stay usable without the per-rift layout | — |
| U1 | Spike | Headless `UnderTopology` and carver prototype, map sheets of a 3×3-region area per layer in three densities, seam and reachability checks | Density, hub size and loops picked on the sheets |
| U2 | Core | Layer spaces, `UnderField`, region plans and cache, portals, rift tier → layer, descents and shafts, travel, saves, world version, tiled discovery; the space-level readers of `CaveLayout` ported (§4.8), the chain itself stays | Captures of an arrival, a hub, a descent |
| U3 | Biomes, deco, lore | Biome table, ground and wall looks (art gate), flora with real light, pulsing veins, nerve roots; props through the Blender pipeline | Concept sheets, then captures |
| U4 | Content | Finds per layer, structures (kit and templates), chests, waters per region, boss rooms placed; the content readers of `CaveLayout` ported | Ore names and values, structure concepts |
| U5 | Creatures and hazards | Resident table, darkness spawning, nests, ambushes, light reaction, biome hazards; the residents ported, then the per-rift chain removed after a graph usage check | Behaviour per kind, hazard values |
| U6 | Outposts | Anchor piece, re-entry, travel network, safe zones, ropes and ladders for shafts, prepared farm and workshop spots | Anchor look, travel rules |
| U7 | Phase end | Docs (roadmap.json and its build, plan docs, STATE.md), the `duskroot-audio` check, merge on the user's word, `--desktop` | Merge |

Order: U0 → U1 → U2 → U3, U4 and U5 (separate file areas, may run side by side;
the chain's removal waits for both U4 and U5) → U6 → U7.

## 6. Open (asked in the packages)

- The network's density, hub size and loop share (U1, on sheets).
- Names and values of the new layer-only ores and crystals (U4).
- The looks of camps, ruins, shrines and brain landmarks (U3/U4, concepts first).
- Which existing kind nests, ambushes or reacts to light, and how (U5).
- Hazard values per biome (U5).
- The anchor's look, cost and travel rules; ropes and ladders as build pieces (U6).

## 7. Constraints

- The phase starts after the A4.8 phase end (build rework package 6, the audio
  and final check); its first session claims the cave files on the board.
- A layer region is never rerolled once planned: plans are pure functions of the
  seed, the layer, the region and a versioned generator, and templates are
  versioned data.
- Multiplayer-ready: plans are pure and serialisable. Players standing in
  different layers are an A5 matter (noted, not built here).
- The Ancients stay teased only (`ancients.md` §14.3: no manifestation, no
  resonance values, no dungeons): ruins, shrines and lore tablets carry only
  hints and the approved teaser lines.
- `performance.md` §8 binds (WorldJobs, the warm-up); the light budget per chunk
  of `visual-finish.md` §16.11 holds for hub halls and biome flora. Performance
  is measured once, before the alpha release.
- Art fails closed (`.claude/rules/art-and-creatures.md`); creatures follow the
  locomotion and world contact rules.

## 8. Verification

- Headless tests per package:
  - determinism: a worker's plan equals the main thread's;
  - seams: two neighbouring regions carve the same portal cells;
  - reachability: arrival → portal or descent in every region of a sample of
    seeds;
  - rift tier → layer;
  - save and load of edits per layer;
  - old worlds listed and untouched;
  - the spawn rule: no spawn in built light;
  - the resident table is complete.
- Review: headless map sheets (U1), and capture tools for arrivals, hubs, descents
  and biomes (game captures only where allowed).
- Before each commit, a Codex verdict and a reviewer pass. Only the changed
  modules' tests run; the full suite runs on the user's instruction.
