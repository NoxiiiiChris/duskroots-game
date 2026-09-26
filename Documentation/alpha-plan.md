# Duskroots Alpha plan — first Steam Playtest

Status: `In progress` (plan accepted by the user 2026-09-24). A1 done (2026-09-25); A2 done and revised after the user's test (2026-09-26, merged into `main` at `59c92ef2`); **A3 implemented on branch `claude/keen-mclean-95618b`, awaiting the user's review** (matter memory + discovery; decisions in §5.1, 2026-09-26; ADR [adr-resource-ownership.md](domains/persistence/adr-resource-ownership.md)).
This plan **replaces the "Binding post-R4 execution order"** in
[rebaseline-clean-world-plan.md](rebaseline-clean-world-plan.md) (user
decision 2026-09-24). The M0–M8 milestone system stays as a status vocabulary;
the phases below map onto it (see §12). The Sprite-Fusion migration items
12–20 are **shelved** ("not gameplay-relevant for now"); they neither block nor
steer this plan. The player character is being reworked by the user: agents do
not change player sprites/animations under this plan.

All decisions below were given by the user in the 2026-09-24 planning session
(nine question rounds). Where a detail is still open it is listed in §13 and
must be asked, not decided.

## 1. Alpha frame

| Topic | Decision |
|---|---|
| Release form | **Steam Playtest** (free, sign-up, controlled access) |
| Platforms | **Windows and macOS** (macOS needs signing + notarization) |
| Co-op | **In the Alpha** (2–4 players). Join via **Steam invites**; a standalone **dedicated server with IP/port** (Minecraft/Terraria style) comes later, so the simulation must run headless from the start |
| Farming | **Not in the Alpha** (later on the player's plot) |
| Timeline | **No date — quality first** |
| Tutorial | Last, once everything else fits |
| Alpha content | Build/dig, base + housing, level + tree + element, creatures (catching + Slime combat test) |

## 2. Core loop

Explore the seed world → break matter down with the rift tool (costs energy)
→ materials enter the tool's matter memory as amounts → discover new
materials, combinations and shapes (XP) → draw/build terrain, blocks and
structures (costs material) → found a base (rift core, plot, housing) → catch
creatures Ranger-style as companions/helpers → grow in level, energy tree and
element abilities → play it together with friends.

## 3. Changeable world (architecture)

Decisions: edit resolution **0.5 m columns × 0.25 m height steps**; heightfield
now, **caves/tunnels later** (separate layer); **everything is buildable**:
terrain shaping, material blocks, structures, special objects, drawn freely
with the tool in different sizes/forms; water: **simple flooding** (a dug
column at or below an adjacent water surface fills once; no ongoing flow);
edit look **selectable per brush** (soft/organic vs hard/crisp).

Proposed technical solution (to be proven in phase A1):

- **Fine terrain field.** Each chunk (16 m) owns 32×32 columns of 0.5 m with
  an integer height in 0.25 m units, a surface material id, an edge style
  (soft/hard) and a water level. For untouched terrain it is **derived
  deterministically** from the existing generator (cells, levels, lakes,
  ramps) by sampling the contour-smoothed level field; the generator and seed
  stay the single source of the natural world.
- **Edit deltas.** Player changes are sparse per-chunk deltas (column →
  height/material/style/water, plus structure placements and prop removals),
  each with a revision. They persist in `worlds/<id>/edits/` (versioned,
  atomic, one file per chunk or region) and are applied on top of the derived
  field when a chunk loads. Untouched chunks cost nothing.
- **Meshing.** A new fine mesher builds tops, walls and water from the fine
  field: "soft" columns keep the organic contour look, "hard" columns stay
  crisp. **Visual parity** with today's contour terrain for untouched land is
  an acceptance gate. Edge readability (outline/lip/foot shade) is preserved.
- **Rebuild.** An edit marks its chunk plus the neighbours its smoothing
  reaches as dirty; worker threads rebuild; the old mesh and collision stay
  until the new ones swap in atomically (no holes, no flicker). Props,
  navigation and occupancy update with it.
- **Structures layer.** Blocks/pieces/special objects are placements with
  footprint, height, collision and connectors (world-building contract);
  their look follows the binding 2D sprite decision.
- **Authority.** Every change is an intent (actor, tool mode, brush, target,
  revision) validated by one world authority: range, material amount, energy,
  claims/protection, occupancy (no burying players/creatures), bounds, rate.
  The authority is plain data/logic without scene dependencies so it runs in
  the client host now and in the dedicated server later. Duplicate or stale
  intents change nothing (co-op acceptance).

### 3.1 A1 decisions (user, 2026-09-24, after the A1 spike)

Spike (code removed after A1 landed; the approach lives in `TerrainContourMesher`):
captures `artifacts/a1-spike/` (`sheet_relief.png`, `sheet_edits.png`).

| Topic | Decision |
|---|---|
| §13.10 natural terrain | **Refined too (option B)**: the generator itself produces 0.25 m steps (terrain v5, 8 steps per 2 m band, gentler plateau). Old v4 worlds are deleted by the user; no v4 compatibility. The natural look is accepted against the B spike plus a new review round (not "looks like today") |
| Seeds | Every seed must produce an individual world; today every spawn sits at noise origin (simplex = 0 at (0,0) for every seed). v5 offsets the noise domain per seed |
| Cliffs/ramps | Unchanged in metres: 0.25/0.5 m walkable, 0.75/1.0 m jumpable, from 1.5 m a railed cliff; narrow intermediate steps inside a 1.5 m drop stay a cliff; ramps bridge up to 1.5 m |
| Brush looks | **soft** (organic terrace edge with outline, rounding as in the spike, a single column stays a round dot) and **hard** (crisp 0.5 m columns with outline, biome wall texture). No slope look |
| Edit rules | Same climb thresholds as nature (digging into a deep pit means building out). Edits under a prop are **blocked**. Limits **absolute −8 m / +32 m** |
| Flooding | Only generator lakes are water sources (ponds/puddles are decals; digging removes the decal there). Connecting a dry pit to a lake fills the **whole connected region** at or below the water level (capped) |
| Persistence | Edits live in memory and are written **atomically with every save** (manual, day change) plus a new **autosave every 5 minutes and on leaving/quitting**; "load last save" also rolls back terrain. Format: **binary region files** (8×8 chunks) under `worlds/<id>/edits/`, versioned |
| Performance | **Stable 60 fps**: no frame over 16.7 ms from streaming or edits; meshing, collision and props spread over workers/frames; an edit is visible after ≤150 ms. The current chunk-load stutter is fixed in A1 |
| v5 relief (2026-09-25) | Accepted as measured: nearly all relief is fine walkable 0.25–0.5 m steps; natural ≥1.5 m cliffs are rare and ramps are no longer generated. Cliff/ledge rules are tested on edited terrain |
| Decoration props | Non-solid cover plants on edited columns are hidden (not blocking); trees, rocks and bushes block edits |
| A1 input | **Dev brush** (dev mode only): B toggles, LMB raises / RMB lowers 0.25 m under the cursor (hold to paint), `[`/`]` size 1–8 columns, H soft/hard. Replaced by the rift tool in A2 |

## 4. The rift tool

- **One tool with modes** (proposal: Shape/build, Dissolve/dig, Fight,
  Element, Bind/catch); the energy tree unlocks new modes, forms and sizes.
- **Look: real 3D geometry + shader** (user reconfirmed 2026-09-24; this
  resolves the contradiction between `rift-energy/decisions.md` and the
  sprite-only milestone text in favour of the 3D exception for tools/magic;
  the world stays 2D pixel art). Each tool form needs its record in
  `domains/rift-energy/tool-designs/` first (existing design duty).
- **Drawing.** Lines, areas and bodies are drawn in the world with brushes of
  different sizes and shapes; soft/hard per brush.
- **Brush/shape/material selection UI:** radial menu vs hotbar — **mockups
  first** (open, §13).
- **Element changes the tool noticeably**: each element gets its own
  abilities and bounded persistent terrain reactions (the element matrix's
  allowlist). Proposed examples to confirm: Frost freezes water into walkable
  ice, Nature grows roots/bridges, Flame clears vegetation/hardens materials,
  Light illuminates/reveals, Storm moves/lifts, Shadow … (§13).

### 4.1 A2 decisions (user, 2026-09-25)

| Topic | Decision |
|---|---|
| Modes (§13.4) | All five exist as a framework (Shape, Dissolve, Fight, Element, Bind); **Shape, Dissolve and Fight work in A2**, Element (A6) and Bind (A7) dock in later |
| Names | DE **Formen / Auflösen** (EN Shape / Dissolve); Kampf / Fight |
| Tool look | **Floating focus**: a small glowing crystal/core hovers beside the player's hand and draws an energy beam to the target; no change to the character sprite |
| Fight | **Replaces the punch** (the punch animation is dead): an energy slash with effects in a **2D pixel-art look** — built as real geometry with a pixel-quantised shader (keeps the rift-energy "3D + shader" rule) |
| Drawing | **Line** (hold and drag: paint along the path), **Area** (drag a rectangle/ellipse, applied on release), **Body** (area plus height: mouse wheel / shoulder buttons pick 0.25 m steps before release) |
| Controller | Right stick moves a reticle within tool reach around the player; without input it rests in front |
| Costs in A2 | Shaping is free until the matter memory (A3) hooks into the cost check; Dissolve and Fight cost rift energy: a full pool ≈ 150 dissolved column steps or ≈ 40 hits, full regeneration in ≈ 60 s; empty = the tool stops |
| Focus form | **Crystal** (octahedron with three orbiting chips), **a little larger** than the spike (`artifacts/a2-mockups/focus_sheet.png`) |
| Energy colour | Base teal; **follows the player's element** (core and edges) |
| Fight slash look | Reference: `Documentation/domains/rift-energy/tool-designs/references/slash_reference_2026-09-25.jpg` (pixel-art crescent slashes: crimson, ice-blue, jagged lightning, fire with flame spikes). **Every element gets its own small slash variant** matching its attribute |
| UI (§13.1) | **Hybrid (mockup C)**: compact mode strip always visible at the bottom (1–5 / LB RB); brush options (form, size, soft/hard) in a small radial at the cursor while RMB / RT is held. Mockups: `artifacts/a2-mockups/` |
| Revision (user, 2026-09-25/26) | Supersedes Drawing/brush above. **Lasso on the 0.5 m column grid**: hold the use button and draw; a closed loop fills its inside. The result is always **flat**: target level = ground height where the stroke started **+ N steps** (N 1–16, `[` `]` / wheel while drawing / d-pad up-down). **Shape only fills up, Dissolve only cuts down**; built once on release (holding never stacks layers). **Radial = templates**: Free, Stairs (Treppe), Ramp (Rampe), Level (Planieren, both directions), Wall (Mauer), Pillar (Säule); selectable materials (A3) and buildings (A4) later. The crystal hangs **exactly at the mouse cursor** (on the camera ray). Slash: **5 hard frames** (constant interpolation), reach **2.4 m**, **80 slashes** per pool. **Sprint and sprint jump are free**; the stamina bar stays for later actions. Soft/hard stays on H. Columns under a solid prop are **skipped** instead of refusing the whole stroke (2026-09-26) |
| Build latency (user, 2026-09-26) | Must feel **instant, also for large areas**: per-cell rebuilds run in parallel on the worker pool, fully covered cells are emitted as exact flat surfaces without sampling, neighbourhood/edit windows are cached per mesher. Measured in the app: 70–95 ms from release to visible terrain, also for a 7 × 7 m fill |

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
| Implementation notes (2026-09-26) | Element ingredients are namespaced `element:<id>` and read from `Entity.BASE_ELEMENTS` (the element set changes in the Ancients work: earth/water ingredients exist but have no recipe yet — user decides). Lake water is scooped at 2–4 units per column and stroke. Remnant rarity: ≈ 1 per 48 chunks (≈ 110 m × 110 m), tunable. Glass is drawn opaque (no transparency sorting) |

## 6. Progression

- Level 1–100 and XP stay (Entity contract). **XP sources: discovery, combat,
  exploring** — not building.
- **Energy tree = verb branches + element core** (mix): branches such as
  Shape, Dissolve, Resonance/Discover, Defend/Fight, Body/Movement,
  Bind/Catch; an element core in the middle amplifies all branches. Sun,
  Moon, Star stay late evolutions (existing recipe contract).
- Personal in co-op (existing decision).

## 7. Base and housing

- **Rift core** placed by the player claims a **plot**: build protection,
  respawn point, mobs stay away. **Housing** on the plot now; the **farm**
  later.
- Co-op: **personal** level/tree/matter memory/material; **shared** world and
  shared base.
- Energy networks/"electricity": later.

## 8. Creatures

- Catching like **Pokémon Ranger, plus element**: draw loops around a creature
  with the tool; it attacks the energy line and touching breaks it; enough
  loops bind it; the player's element changes difficulty/effects.
- Caught creatures: **companion** (one active), **field abilities** (help
  building/exploring), **base residents** (later production), **collection**
  (bestiary, discovery XP).
- Slime is the **combat test** for the tool's fight mode (no priority on
  broad mob content). Moosling is the natural first catchable companion.

## 9. Audio

- Style: **calm, magical** music (soft ambient/folk, lots of space, dreamy at
  night) plus UI, ambience and effect sounds.
- Sources: **CC0 libraries** (license proof per file) and **code-synthesised
  sounds**; no AI music service for now.
- **Codex (CLI) as second implementer** (e.g. synthesis tools or the audio
  system), Claude reviews; bus layout Master/Music/Ambience/SFX/UI behind the
  existing audio settings.

## 10. Co-op and servers

Host-authoritative now (listen server via Steam invites, GodotSteam/Steam
networking), dedicated headless server with IP/port later. Edits, deltas and
catches replicate by revision; join-in-progress receives chunk deltas on
demand. Existing ENet transport tests are the starting point.

## 11. Phases (order)

Each phase ends with a startable build, focused tests, captures and updated
docs; ask the user where §13 lists open points before building them.

| Phase | Scope | Main exit criteria |
|---|---|---|
| **A1 Terrain foundation** | Fine field (0.5/0.25), deterministic derivation, edit deltas, fine mesher (soft/hard), dirty rebuild with atomic swap, simple flooding, delta persistence, headless-capable edit authority with intents/revisions | Untouched land looks like today; edits persist, survive reload, never tear seams; stale/duplicate intents rejected; performance budget per edit |
| **A2 Rift tool core** | 3D-shader tool with mode skeleton, dissolve/build on terrain, drawing brushes (line/area/body, sizes, soft/hard), brush UI after mockups | Drawing feels good with mouse and controller; costs validated; tool-design records |
| **A3 Matter memory + discovery** | Material registry, amounts in the tool, HUD meters, combination, shape discovery, world finds, resource ADR | No inventory revival; discovery persists per player |
| **A4 Structures + base** | Structure layer (blocks, pieces, special objects), rift core, plot, protection, respawn, housing | Protection holds in co-op; save/load exact |
| **A5 Co-op** | Host authority over the network, Steam invites, replication of edits/memory/base, join-in-progress, reconnect | 2–4 players, adversarial/stale/duplicate tests |
| **A6 Progression** | XP sources, energy tree, element abilities + terrain reactions | Personal, persistent, balanced first pass |
| **A7 Creatures** | Ranger-style catching (+element), companion, field abilities, collection, Slime combat test | Catch works with mouse/controller; Slime tests fight mode |
| **A8 Audio** (parallel from A2) | Music, ambience, UI, effects; license register | Settings buses drive real audio |
| **A9 Playtest release** | Windows/macOS exports, signing/notarization, Steamworks/Playtest app, store assets, AI disclosure, licenses (tile-pack commercial licence check!), crash logs, tutorial | Valve review passed; smoke tests on exported builds |

## 12. Mapping to M0–M8

A1/A4 → M2/M3 (world basis, world building); A2/A6 → M1/M6 (rift tool,
energy tree, magic); A3 → M3 (resource ownership); A5 → M7 (co-op); A7 →
M4/M6 (entities, Slime); A8/A9 → M8. R3/R4 visual debts (e.g. `render_spike`
27 failures, `ART-009`) are tracked but do not block the Alpha unless they
affect the phases above.

## 13. Open questions (ask the user; do not decide)

1. ~~Brush/shape/material UI~~ — answered 2026-09-25: hybrid, see §4.1.
2. The concrete element abilities and terrain reactions per element (A6).
3. ~~First material list and first combination/shape set (A3)~~ — answered 2026-09-26, see §5.1.
4. ~~Tool modes list and names~~ — answered 2026-09-25, see §4.1.
5. Plot size, number of bases per player/group, protection rules in co-op (A4).
6. Which creature species are catchable in the Alpha; field abilities per
   species (A7).
7. Audio shortlist: first music moods/tracks and CC0 sources to review (A8).
8. Minimum target hardware for Windows/macOS (A9).
9. Licence of the Desktop tile pack used in the world (A9 blocker if not
   commercial).
10. ~~Whether the fine terrain should also refine the natural generator
    output~~ — answered 2026-09-24: yes (option B), see §3.1.
