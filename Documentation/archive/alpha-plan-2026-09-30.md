# Duskroots Alpha plan — first Steam Playtest

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../alpha-plan.md), [AGENTS.md](../../AGENTS.md) and
> [CLAUDE.md](../../CLAUDE.md) win; index: [archive/README.md](README.md).

Status: `In progress` (plan accepted by the user 2026-09-24). **State 2026-09-30: A4.5 merged; A4.7 terrain v6 merged (`c68c8cdc`) and closed; fragment mobs merged (`8ae9bd6d`, §8); performance checks deferred to a final test between the closed Playtest of A9 and the alpha release (§11); next: A4.8 Depth and water.** Earlier: **A4 merged 2026-09-28; A4.5 built on `feature/a4.5-ledges-floors-furnishing` (2026-09-29, incl. the A4.5 QOL items of §15; awaiting the user's review and merge approval, log [alpha-a45.md](../progress/alpha-a45.md)); test suites deleted 2026-09-29 (a new test and a clean `tools/check.py` at the end of the next phase); order A4.5 → A5 core → A5.5 map → A4.6 caves → A6 → A7 (§11); QOL package decided 2026-09-28 (§15); Dämmerkodex (A7 book) built for review on `feature/dusk-codex` 2026-09-29 (§15.2); avatars decided 2026-09-29, built after the Playtest (§17); merged into `main` 2026-09-29.** A1 done (2026-09-25); A2 done and revised after the user's test (2026-09-26, merged into `main` at `59c92ef2`); **A3 implemented on branch `claude/keen-mclean-95618b`, awaiting the user's review** (matter memory + discovery; decisions in §5.1, 2026-09-26; ADR [adr-resource-ownership.md](../domains/persistence/adr-resource-ownership.md)).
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
| Release form | **Steam Playtest** (free, sign-up, controlled access): a **closed Playtest in a private setting** (A9); the **alpha release** follows it (user 2026-09-30, §11) |
| Platforms | **Windows and macOS** (macOS needs signing + notarization) |
| Co-op | **In the Alpha** (2–4 players). Join via **Steam invites**; a standalone **dedicated server with IP/port** (Minecraft/Terraria style) comes later, so the simulation must run headless from the start |
| Farming | **Not in the Alpha** (later on the player's plot) |
| Timeline | **Target: Spring 2027** for the closed Steam Playtest (A9; user 2026-09-30), communicated publicly as "Spring 2027" / "Frühjahr 2027" (TikTok end cards, profile) (user 2026-09-30); the alpha release follows, date open; quality still comes first |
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
| Performance | **Checks deferred (user 2026-09-30):** no performance checks during development (frame rate, edit latency, world start); the final performance test runs between the closed Playtest of A9 and the alpha release (§11). A1 decision, the targets of that test: stable 60 fps, no frame over 16.7 ms from streaming or edits; meshing, collision and props spread over workers/frames; an edit is visible after ≤150 ms. The current chunk-load stutter is fixed in A1 |
| v5 relief (2026-09-25) | Accepted as measured: nearly all relief is fine walkable 0.25–0.5 m steps; natural ≥1.5 m cliffs are rare and ramps are no longer generated. Cliff/ledge rules are tested on edited terrain |
| Decoration props | Non-solid cover plants on edited columns are hidden (not blocking); trees, rocks and bushes block edits |
| A1 input | **Dev brush** (dev mode only): B toggles, LMB raises / RMB lowers 0.25 m under the cursor (hold to paint), `[`/`]` size 1–8 columns, H soft/hard. Replaced by the rift tool in A2 |

### 3.2 Terrain v6 decisions (user, 2026-09-29) — phase A4.7

Starting point: v5 relief is almost only 0.25–0.5 m steps (80k samples, max
edge 1.25 m); natural rock forms are separate outcrops of natural plates
(A4.5, §7.2). The user wants more relief, real cliffs and a more varied
ground. Progress log: [progress/alpha-a47-terrain.md](../progress/alpha-a47-terrain.md);
user references in `artifacts/a47-references/`.

| Topic | Decision |
|---|---|
| Timing | **Own phase A4.7 before A5** (after the A4.5 merge), so the A5 co-op core replicates the final generator (seed + deltas) and no world migration is needed |
| Old worlds | Terrain **v6**; v5 worlds are deleted, **no compatibility** (as v4 → v5). **Version 7 (user 2026-09-30, `98b7122d`)**: worlds from before the massif, pass and basin changes are unsupported as well; `CONTRACT` stays, so a seed keeps its landscape (row "Generator version 7 and phase end") |
| Relief | **Per biome**: grass, grove and forest stay gently rolling with occasional 1.5–3 m cliff edges; stone and snow become mountainous (plateaus, 4–8 m cliffs, gorges); swamp and desert stay flat (dunes, hollows). Supersedes the "rare cliffs, no ramps" line of §3.1 for v6 |
| Cliff look (references) | Like `ref_cliff_forest` / `ref_cliff_plateau`: a clean grass top with a light, softly scalloped rock lip, below it rounded rock bands and pillars in few tones, a dark foot shade and a cast shadow on the ground. **Clean texture transitions, nothing visibly stacked** (no repeated slabs or cube seams). Research proven techniques first where the approach is unclear. Superseded for the rock itself by the second round below |
| Climbing | **Natural ways up**: every cliff zone has a way up somewhere (rock steps, switchback path or ramp); the rift tool can always build one too. Jump height (1 m) and movement stay unchanged |
| Ledges/overhangs | **On cliffs + outcrops**: ledges, overhanging edges and arches grow on real cliff edges (look-B plates attached to the wall); the free-standing A4.5 outcrops stay but become rarer; floating islands stay (magic) |
| Bare ground | Earth/rock without grass (what lies under the grass), **never at props**, with natural edges, structure and highlights: **at edges and cliffs** (erosion), **patches in open ground**, **paths/trodden trails** and **per biome** (forest: earth with leaves and roots; grass: earth; stone: rock and scree; snow: rock showing through the snow). The grass edge blends into the ground cover |
| Water | **Streams/rivers** drawn by the generator from the mountains to the lakes (fixed water level, flow shader; no real flow, the A1 flooding rule stays until the planned phase "Water behaviour when editing", below, changes what edits do to streams) and **waterfalls** where a stream crosses a real cliff, with a pool below. Look after `ref_waterfall_bridge` / `ref_waterfall_stonecircle`, adapted to Duskroot: stepped cascades over rock ledges, bright teal water with light foam bands, glints, lily pads/stones in the pool |
| Landmarks | **Rock needles and mesas** (mesa with a path up, large arches), **rift sites** (larger rift remnants with finds/splinters, builds on the A3 remnants; the Ancients stay teased only, §14), **ancient giant trees** (C+ prop, larger than the rest), **stone circles/ruins** (look after `ref_ruins` and the round plaza in `ref_waterfall_stonecircle`: broken grey stone walls, arched window openings, lone pillars, scattered blocks, stepped paving) |
| Start time (from the A4.5 measurement) | The v6 mesher work also fixes the world start: `TerrainContourMesher` costs ~340 ms per chunk and does not scale across worker threads (3 low-priority workers — Godot's `low_priority_thread_ratio` — and 8 high-priority workers give the same ~7–8 chunks/s), so it needs a real speed-up (profile first, visual before/after comparison) |
| Approach | **Spike + mockups**: a generator v6 spike in the game with captures of three seeds (relief, cliffs, ways up, ledges) plus Blender mockups for the looks (tall cliff walls, bare ground, waterfall, ruins); approval before the build |
| Spike relief (user, 2026-09-29, after the first spike maps) | **Keep the amounts**: mountains on 10–20 % of the land, up to ~23 m, 6 m cliff tiers; occasional 2.5 m lowland cliffs; ramp zones where cliffs fade out are the ways up. Stone and snow are mountain biomes (no flat snow fields). v5 worlds show as unsupported (world generator version 2) and stay untouched |
| Cliff walls (user, 2026-09-29, after the research) | **Real relief walls**: natural cliff walls get geometry instead of the flat texture that repeats every 2 m (the "stacked" look); collision stays the flat wall. Researched alternatives were a shader-only wall and shader plus Blender edge strips. The first prototype (rounded pillars and lobes, a light lip) read as a plank fence and was replaced |
| Rock walls (user, 2026-09-29, second round after three new references, `art/references/inspo/terrain_cliffs/`) | **Natural columnar rock**: columns of stacked chunky blocks with lit caps (ledges) at staggered heights, bevels, ridges, dark crevices, an uneven rim and a flared foot; smooth noise shapes the large forms and Gaussian jitter the sizes ("must look natural", Perlin/Gaussian noise where it helps). Direction approved; **rock from 0.5 m** (shallower on low edges, 0.25 m steps keep the grass edge); **warm grey** rock under grass and forest; cover as built (patches on about half the ledges, a grass or snow fringe over the rim); the top texture continues over the rim without a line |
| Wall light (user, 2026-09-29) | **Stylised**: few tones, tinted by day and night like the ground; the sun keeps casting real shadows on the ground. Second round: **tones follow the real sun direction** (sides turned away from the sun stay dark): with the sun in the west, south faces read lit, fronts mid, east faces dark |
| Mountain ground (user, 2026-09-29) | **Natural rock** instead of the pack's cobble texture: weathered slabs, cracks, scree, some moss, rock showing through snow; made with the bare-ground mockups. **Done 2026-09-29 (`08b4bad1`)**: calm rock mass, soft broken cracks, moss and loose stones (`tools/tile_pack/bare_art.py`), user: "yes, continue". The moss no longer sits in the tile: since 2026-09-30 the tile is moss-free and the moss is painted as stepped mounds by the world moss field (row "Stone moss") |
| Bare ground result (user, 2026-09-29, after mockups; done `08b4bad1`) | **Edge band only at real edges** (drops >= 0.5 m, an eroded band of ~0.55 m with gaps), **noise patches left as is** (per-biome share: grass/grove 12 %, forest 25 %, stone 15 %, snow 20 %, desert 15 %, swamp 20 %, magic 10 %), **tiles refined** (periodic Perlin fBm with domain warp, exact area shares, fine relief lit from the upper left). Bare tiles per biome: earth, forest floor, scree, snowrock, hardpan, mud (`terrain_top.gdshader` second atlas, `TerrainBare.bare_at` mirrors the patch test so scattered props keep off bare patches). Swamp shores stay swamp (mud banks). **Trails deferred** (user 2026-09-29) to A5.5/A7, where settlements, landmarks and the map table give them destinations |
| Streams approach (user, 2026-09-29) | **Regional traces**: per region the generator derives a deterministic stream trace from high ground down to the nearest lake, level by level over the terraces, with a waterfall where it crosses an edge of 0.5 m or more; seed-stable, no global flow simulation, streamable and multiplayer-safe. Chosen over a global runoff simulation and over waterfalls only. **Done 2026-09-29 (`76ad027d`)**, final state in the two rows below |
| Streams build (user, 2026-09-29; done `76ad027d`) | **Started as** a fixed-width ribbon with a bed (~1–1.5 m wide, trace cells cut one 0.25 m step) and **replaced after the user's review** ("natural width adapted to the channels"): **water fills the cut bed from bank to bank**, so its width follows the channel the terrain gives. The generator cuts stream cells one step; the first build cut them below lake level at mouths, so the water lay flush with the lake, and used one gravel bed (scree tile) in the top shader everywhere: both were replaced on 2026-09-30 (row "Water at lake level and beds": water at lake level is the lake's and the stream falls into it, beds per biome); falls/cascades are sheets at steps between beds or into a lake, with foam below; frozen streams are ice; natural rock flattens at falls. **Edits (first build)**: water hides in stream cells whose edit column changed; the A1 flooding rule stays; the planned phase "Water behaviour when editing" (below) replaces this rule. **Frequency medium**: 80 % of the 64 m regions get a spring (none in deserts); traces of at most 64 cells merge into wider streams and end at lakes, in hollows (dug basins, see Connected water) or at the length limit (the first build had end ponds; they were removed with the basins); flat terraces are crossed with a straight-on bias |
| Unified water look (user, 2026-09-29, "lakes as the model") | Streams, clear ponds (all ponds outside the swamp; streams end in dug basins, see Connected water) and puddles use the **lake palette** (foam, rim, shallow/mid tones, glint dashes; clear ponds over a sandy bed like the lakes'); swamp ponds stay murky as the biome variant. 2026-09-30: after the user's water review the lakes took over the streams' glints and night shimmer, and the beds under the water differ per biome (row "Water at lake level and beds") |
| Ground cover on water (user, 2026-09-29, "grass stays out") | **No ground cover on puddles and streams.** Puddles/ponds are already free in `main` (`6d45b64f`); the ground-cover session implements streams on its branch (`GroundCover.cover_of`: no cover where `cell.has("stream")`). The A4.7 branch carried a one-line equivalent in `ground_cover.gd`; done when `main` was merged into the branch (2026-09-30, `5ac3ebde`): `main`'s `GroundCover.cover_of` with `STREAM_KEY` is the one in use. The cover also keeps off the tops' bare ground and the ground a tuft would hide in front of a pond or puddle (`GroundCoverClear`, row "Water at lake level and beds") |
| Dug walls (user, 2026-09-29, after stage mockups) | **"Soil" look**: walls the player digs show the biome's material near the surface (earth under grass, forest and swamp, sand in desert and beach, snow in snow; the grass-bank/pack side textures) down to 1 m below the natural surface, and flat natural rock below that, matching the dig yields (biome material to 1 m, stone below). Chosen over "strata" (pack earth + stone side textures, dark stacked slabs in deep mountain cuts) and "rock" (flat rock only). Accompanying rule: natural rock relief never reaches into edited columns, it flattens to flat rock at changed columns and is full from 1.0 m away |
| Order of the open A4.7 points (user, 2026-09-29) | 1 digging (done) → mesher split + speed-up (done, moved forward) → rock/bare ground (mockups first; done 2026-09-29, `08b4bad1`) → streams/waterfalls (done 2026-09-29, `76ad027d`) → ledges/landmarks (done 2026-09-29, `d6b4b362`) → connected water (done 2026-09-29, `eeb117e9`) → phase end package: generator version 7, stream traces never climb, terrain test, lean `check.py` (done 2026-09-30, `98b7122d`) → stone moss (done 2026-09-30, `9bb5c66b`) → water review and rework (done 2026-09-30, `de0b88f9`, `12c50c40`) → phase-end performance check (2026-09-30: 60 fps missed; performance is deferred to the final test before the alpha release, §11) → **merged into `main` 2026-09-30 (`c68c8cdc`)**; docs updated 2026-09-30. Next: the follow-ups of the last three rows below |
| Ledges and landmarks (user, 2026-09-29; done `d6b4b362`) | **Ledges/overhangs medium**: about every third to fourth tall cliff wall (from ~2.5 m) gets a ledge or overhang, plus rare free-standing rock noses. **Landmarks now**: rock needles and mesas (with a way up; pure terrain) and **stone circles/ruins** (after `ref_ruins` / the round plaza in `ref_waterfall_stonecircle`); rift sites and giant trees later. **Density**: about one landmark per 128 m. **Built** (`d6b4b362`, details in the Mountains row): ledges, overhangs and noses on tall rock walls, rock needles (spire, cluster, tower) and mesas with a walkable tongue; the user approved the look. **Stone circles/ruins are not built**: they become Blender props, mockups first for the user's approval; rift sites and giant trees stay later |
| Mountains and ways up (user, 2026-09-29; done `d6b4b362`) | User request: big mountains more frequent and with more height variation, usually climbable (a mountain without a way up is fine now and then, not the rule). **Decisions**: ways up = passes + stairs; mountain frequency about every 600–800 m; natural peaks about 8–40 m, edit limit raised to 48 m. **Built**: mountain mask wavelength 750 m; a 900 m "massif" noise gives each massif its own height (6–40 m relief; measured peaks per 128 m block 3–44 m); `TerrainEdits.MAX_HEIGHT` 192 steps (48 m), `TerrainPresenter.LEVEL_BIAS` 48; terrace bands follow the smoothed relief (no band-deep pits), mountain tiers stand on the lowland bands. **Passes**: corridors along the zero lines of a ~100 m noise keep a gentler slope with 0.5 m rock steps inside mountains. **Rock stairs**: 0.5 m steps climb to each wall every few dozen metres (grade 0.35); hollows always get stairs. Reachability survey (cliff spots with a way up within 30 m walk): seed 1 ~35 % → 41 %, seed 2 ~36 % → 55 %, seed 3 ~30 % → 67 %; within 100 m 68–86 %. **Wall features** seeded per world; complaint "ledge tops look glued on" fixed: caps show the terrace's own ground texture (cliff kind LEDGE). **Landmarks** in `TerrainLandmarks` (`terrain_landmarks.gd`): about one per 128 m region, dry ground only, clear of the spawn, capped below the edit limit. Removed: the `NaturalPlates` generator and the generator ramp cells (stored natural plates still load); ponds/puddles moved to `TerrainPools` |
| Connected water (user, 2026-09-29; done `eeb117e9`) | User request: "the waters must finally be connected properly" (bugs: a puddle inside a lake on seed 1, angular overflowing water parts). **Decisions**: stream ends = dig basins; waterfall = curtain + spray + plunge pool; night = foam shimmers faintly. **Built**: streams end in dug basins where a trace ends in a hollow, and every fall of 4 steps (1 m) or more gets a plunge pool at its foot; stream and basin are one water surface (`TerrainStreams._basins`). The separate end ponds are removed. Banks: dry cells level with a neighbouring bed rise one step; water reaching into a neighbour cell is joined at bed level (`TerrainContourStream._joined`). Waterfall curtain shader with streak lanes, bright lip and foam foot; `WaterfallSpray` emits pixel droplets at falls of 0.6 m or more; foam, glints and spray shimmer faintly at night (shader global `night_factor`). No wall features beside streams. Stream mouths at lakes (water at lake level is now the lake's, the stream falls into it), the beds under the water and the width of falls were reworked after the user's review on 2026-09-30 (row "Water at lake level and beds"). Open, not decided: basins also form in desert and snow (ice in snow); stream water does not slow the player as the old ponds did; stacked falls that exceed 1 m only together get no plunge pool |
| Mesher speed-up (user, 2026-09-29, after the release measurement) | **Good enough**: the mesher is split by responsibility and its flat-triangle path is allocation-free; release build 155 ms per chunk and 1.5 s for 25 chunks in parallel, edits visible in 50–80 ms. Continue with the rock/bare ground mockups; re-measure when streams and landmarks add cost, and build a C++ (GDExtension) core only if it then gets tight |
| Generator version 7 and phase end (user 2026-09-30; done `98b7122d`) | **Version**: `TerracedWorldGenerator.VERSION` 7 and `WorldDescriptor.GENERATOR_VERSION` 3; worlds from before the massif, pass and basin changes are unsupported (listed as such and left untouched, as the v5 worlds). `CONTRACT` stays `r6-terrain-v6` and seeds the noise, so a seed keeps its landscape. **Streams never climb**: a trace no longer steps one level up out of a hollow (it ends there in a basin), and a basin leaves other traces above its floor at their own bed, so no stream runs uphill. **Test and check**: the headless test `game/tests/test_terrain_v6.gd` (seeds 1–3: determinism, edit limit, open spawn, streams downhill with plunge pools and end basins, no dry cell level with a neighbouring bed; since `de0b88f9` also mouths kept and streams reaching lakes; 41 checks) and `tools/check.py` rebuilt lean (import, file audits, that test; the old suites were deleted 2026-09-29) |
| Stone moss (user 2026-09-30, "Passt so"; done `9bb5c66b`) | **Moss on stone tops and cliff rims as low, stepped, organic mounds.** User brief: texture and organic height, **no pimply grain**. The ground-cover session's **world moss field is taken unchanged** (`terrain_moss.gdshaderinc`, `TerrainMoss`, `TerrainTexel`; contract in [progress/alpha-a45.md](../progress/alpha-a45.md)), so the terrain's moss and the cover's moss cushions agree. The rock tile (`tools/tile_pack/bare_art.py` `rock()`) is **moss-free**; its cracks have their own tone `5f5d69` (the joint for the moss and the cover's gravel); the stone overlay lost its repeating moss blobs. `terrain_stone_moss.gdshaderinc` paints the moss on tops and cliff rims alike: a warped height field cut into **3 calm steps** with a lit upper-left rim and a shade below, five tones (`2f4522`, `4d6b2c`, `6b8a3a`, `8aa84a`, `a6c35e`) |
| Water at lake level and beds (user 2026-09-30, after the water review; done `de0b88f9`, `12c50c40`) | User review: angular overlap and a foam line at stream mouths, gravel in sand, sand in the stone biome, falls narrower than their stream, overgrown puddles, grass on bare earth, and the lake shader liked less than the streams'. **Rework**: (1) **All water at lake level is the lake's** (`Field.holds_lake`: lake cells and stream beds at or below lake level become lake cells and keep their own biome); the lake fills such channels up to their banks' feet (`TerrainContourWater._channel`) and the stream, one step higher, falls into it as a cascade. Stream and lake water never meet flush: no angular overlap, no dry strip, no foam line across a mouth; a stream's last cell in a lake counts as its mouth. Streams at lake level keep their old wading speed. (2) **Beds under the water per biome and climate** (`TerrainBare.STREAM_BEDS` / `LAKE_BEDS`): under streams sand in desert and beach, mud in swamp, scree elsewhere; under lakes sand, but scree in stone and snow and mud in swamp; borders between bed materials are organic (noise-bent), not cell edges. (3) **Falls as wide as the water pouring over the edge** (`TerrainContourStream.pours`, shared with the flat rock beside falls); where no water lies below, the sheet lands on the ground. (4) **Lakes in the streams' style**: shared glints (`terrain_water_glint.gdshaderinc`) and the night shimmer; lake and ice deep tones smoothed (no 2 m diamonds; `terrain_shore.gdshaderinc`, the shore field moved to `TerrainShore`). (5) **Ground cover keeps off** the tops' bare ground (patches and the eroded edge band) and off the ground a tuft would hide in front of a pond or puddle, also across chunk seams (`GroundCoverClear`); the binding tussock rule (a prop's stand and rim always grow, also next to water) holds for the pool-front clearing (`12c50c40`). Cost of the clearing about +1–2 ms per 8 m cover quadrant. Verified with the terrain test (41/41) and captures; the user approved ("Sieht gut aus"). Supersedes the mouth and bed wording of the Streams build row |
| Water behaviour when editing (user 2026-09-30, interview; planned: part 1 of phase A4.8 Depth and water, after the A4.7 merge) | **Digging diverts streams**: the old bed below dries. **Dug pits fill** from a stream or a fall up to the rim, then the water flows on. **Channels dug from a lake** carry water downhill as a stream. **No damming**: filling a stream bed makes the water take the next way around (no pond). **Model**: a deterministic settled state per edit (server-authoritative) plus a short 1–2 s visual fill animation; sources are unlimited and lakes stay full; a diverted or new stream reaches as far as the generator's streams (to a lake, a hollow with a basin, or about 128 m); the result is always recomputed from the current terrain, so it is reversible. **Replaces** the first build's rule "edited stream cells hide their water" (Streams build row) |
| Depth variation A4.8 (user 2026-09-30, interview; planned: part 2 of phase A4.8 Depth and water, after the A4.7 merge, spike + captures first) | **Forms**: gorges and passages (mountains, desert canyons, sunken lanes in forest and grass, half-flooded channels in the swamp), craters and sinkholes (stone, desert, forest; volcano craters are reserved for the ash biome), mountain lakes on higher terraces (mixed: with and without an outflow), and **real stepped lake beds** visible through the water. **Depth up to 16 m**: ground below lake level fills with water and the lower dig limit is lowered from −8 m to −16 m (§3.1). Deeper gorges get wider (about 0.7 m per metre of depth) plus a **camera cutaway** of the near wall. **Frequency medium**: about one form per 150–250 m. **Landscape only for now** |
| Magic and ash biomes (user 2026-09-30; one package after the A4.7 merge) | The **magic biome** and the **ash/volcano biome** (the volcano after the merge, decided earlier the same day) come as one package after the A4.7 merge, **mockups first**. Volcano craters are reserved for this biome (row "Depth variation A4.8") |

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
  allowlist). Elements follow palette v2 (§14): nature, earth, water, flame,
  frost (sun, moon, star as extremely rare evolutions). Proposed examples to
  confirm: Frost freezes water into walkable ice, Nature grows roots/bridges,
  Flame clears vegetation/hardens materials, Earth raises/compacts ground,
  Water moves/scoops water and softens ground (§13).

### 4.1 A2 decisions (user, 2026-09-25)

| Topic | Decision |
|---|---|
| Modes (§13.4) | All five exist as a framework (Shape, Dissolve, Fight, Element, Bind); **Shape, Dissolve and Fight work in A2**, Element (A6) and Bind (A7) dock in later |
| Names | DE **Formen / Auflösen** (EN Shape / Dissolve); Kampf / Fight |
| Tool look | **Floating focus**: a small glowing crystal/core hovers beside the player's hand and draws an energy beam to the target; no change to the character sprite |
| Fight | **Replaces the punch** (the punch animation is dead): an energy slash with effects in a **2D pixel-art look** — built as real geometry with a pixel-quantised shader (keeps the rift-energy "3D + shader" rule) 2026-09-30: the body strikes with a two-hit combo (strike_right/strike_left); the slash and hit leave the hand in the contact frame. |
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
| After the user's test (2026-09-26) | Dissolving **4× cheaper** (a full pool ≈ 600 column steps; fusion keeps ≈ 75 element results per pool). Element recipes added: **sand + earth → stone, clay + earth → brick, earth + water → clay, snow + water → ice** (2 → 1). Glass **slightly translucent** (80 %). **Ghost body preview** of the whole stroke at its target height (translucent material colour, walls to the ground, gold top outline). **No flicker**: wall hits belong to their column, drawing projects onto the start level's plane. **Pixel particle engine** (`PixelParticles`: pooled MultiMesh, texel-snapped quads, presets chunks/dust/place/sparkle/footstep/splash) with dissolve, place, prop and remnant bursts and **footstep puffs** coloured by the ground |
| Implementation notes (2026-09-26) | Element ingredients are namespaced `element:<id>` and read from `Entity.BASE_ELEMENTS` (palette v2: nature, earth, water, flame, frost). Lake water is scooped at 2–4 units per column and stroke. Remnant rarity: ≈ 1 per 48 chunks (≈ 110 m × 110 m), confirmed by the user 2026-09-26. Glass tops use the translucent look variant (80 % opacity, `MaterialLooks.OPACITY`) |

## 6. Progression

- Level 1–100 and XP stay (Entity contract). **XP sources: discovery, combat,
  exploring** — not building.
- **Energy tree = verb branches + element core** (mix): branches such as
  Shape, Dissolve, Resonance/Discover, Defend/Fight, Body/Movement,
  Bind/Catch; an element core in the middle amplifies all branches. Sun,
  Moon, Star stay late evolutions (existing recipe contract), extremely rare
  and bound to lore (§14).
- Personal in co-op (existing decision).
- **Avatars** (temporary resonance forms bound to the Ancients, user briefing
  2026-09-29) multiply the energy tree instead of competing with it; one
  resonance node per force unlocks a form: §17.

## 7. Base and housing

- **Rift core** placed by the player claims a **plot**: build protection,
  respawn point, mobs stay away. **Housing** on the plot now; the **farm**
  later.
- Co-op: **personal** level/tree/matter memory/material; **shared** world and
  shared base.
- Energy networks/"electricity": later.

### 7.1 A4 decisions (user, 2026-09-27)

Eight question rounds plus mockups `artifacts/a4-mockups/` (`a4_core_variants.png`,
`a4_house_pieces.png`, `a4_roofs.png`, `a4_plot_echo.png`). Answers §13.5.

| Topic | Decision |
|---|---|
| Structure layer | **Hybrid**: blocks stay material columns in the terrain (A3 layers, more materials); **pieces** (door, window, floor/roof plate, fence) and **special objects** (rift core, chest) are their own placements on the 0.5 m grid in a structure layer |
| Rift core | **Built from material**, **one per player**; claims the plot, respawn point, keeps mobs away; can be dissolved (claim ends, material back, builds stay). **Villages with a core as their centre are planned**: A4 only **prepares** the data model (cores whose owner is not a player, e.g. `village:<id>`, same protection rules); no villages in the world yet |
| Core look | **A Crystal obelisk**: octagonal slate plinth, floating teal crystal with three chips (matches the tool focus); every stage adds a plinth ring |
| Plot size | **Grows in stages**: 16 × 16 m → 24 × 24 m → 32 × 32 m, centred on the core. A plot is a 2D column area over **all heights** (it runs over different terrain levels, the boundary follows the ground) |
| Stage rule | **All three needed**: stage 2 = level 5 + 40 stone + 20 brick + 10 rift essence; stage 3 = level 15 + 80 cobblestone + 30 glass + 25 rift essence + an energy-tree node (the node condition is void until A6). Start values for balancing |
| Rare magic material | New material **Rift essence** (Rift-Essenz; ingredient only, not buildable). Sources: dissolving natural ground in the **magic biome** (rare, ≈ 1 per 20 steps), every **rift remnant** (+3–5), **defeated Slimes** (+1) |
| Costs | Rift core 30 stone + 10 glass + 5 essence · door 8 planks · window 3 glass + 2 planks · chest 10 planks + 2 essence · fence 1 wood per column · plate 1 material per column (any buildable material, chosen like shaping). **Dissolving a piece returns 100 %** |
| New block materials | **All library blocks** become building materials (fusion, 2 → 1 as in A3, free trying, discovery XP): wood + wood → planks · planks + nature → birch planks · planks + flame → dark planks · stone + stone → cobblestone · cobblestone + earth(el.) → stone brick · sand + stone → sandstone · earth + nature → crystal grass · stone + glass → crystal stone · stone + flame → ember stone · ember stone + water → obsidian. `block_clay_brick` becomes the icon of the existing brick |
| First pieces | **Door, floor/roof plate, window, fence, chest** |
| Door | **2 columns (1 m) wide** (user, 2026-09-28; was 1 column, through which no body fit), 2 m high, set into a wall gap; E opens/closes; **everyone may open doors** |
| Mobs and structures (user, 2026-09-28) | **Every mob** (Slime, Moosling, Fadenfuchs) collides with solid pieces (door, window, fence, chest, core); a **closed door blocks, an open door lets them through** (mobs never open doors; the Slime at 0.92 m does not fit a 1 m door). Mobs **stand on plates and floors like the player** (rises below cliff height are stepped/hopped, plates with ≥ 1 m clearance are walked under, taller plate edges block). The tamed companion that is stuck, or whose player is on another level, **rejoins beside the player** after 1.2 s (same rule as cliffs) |
| Plates / roofs | Drawn **with the lasso like shaping** as a "lid" on top. Roof shape is a **template in the Bauten ring**: flat (A), gable in pixel steps (B, ridge along the longer side, R rotates), hip in steps (D). **Simple support**: a plate must touch a wall/column top, the terrain or a supported plate and may overhang at most 3 m; checked only when placed (no collapse) |
| Inside view | **Roof hidden + cutaway**: while the player is inside, the roof disappears and camera-facing walls are hidden above 1 m |
| Placement UI | **Radial ring "Bauten"** in Shape mode: the chosen piece is a ghost at the cursor, **R** / pad **LB** rotates, LMB places; plates/roofs are drawn with the lasso; Dissolve removes a piece |
| Protection (co-op) | **Shared + trust**: the owner and trusted players may shape, dissolve, place/remove pieces and use chests; in the Steam-invite co-op everyone is trusted by default (the dedicated server needs it explicitly); doors are open to all. **No mobs** spawn on a plot, hostile mobs avoid it, no combat damage to builds. **No overlap**: plots (also after an upgrade) keep ≥ 4 m between boundaries |
| Plot boundary | **A**: corner posts (pylons) always; the glowing line (following the terrain) only in Shape/Dissolve mode and as preview while placing a core. The pylons **hover** a little, **stepped frame by frame** (no interpolation, pixel-art motion; user 2026-09-27) — the same stepped rule applies to the core crystal and the echo |
| Chest | **Material store**: holds material *amounts* from the matter memory (no items, no slots); shared by the base's trusted players. Panel (E; layout changed by the user 2026-09-27): the casket cut into **lid on top, a grid in the box** (what the chest holds, 6 × 3, scrolls) and the **box front** with a recessed **strip of the player's matter** (3 + 3 between the corner fittings and the clasp, scrolls; carved grooves in the wood); click in the strip stores, in the grid takes, / A moves 1, Shift-click / X moves 10, holding moves continuously; HUD style |
| Core panel | E at the core: plot size and stage, next stage's costs/conditions (upgrade), room count, **trust list** (default all trusted, each can be switched off), "dissolve core" |
| Respawn | **At the core + matter echo**: respawn at the own core (else a core the player is trusted on, else the world spawn), full HP, half rift energy; **10 % of every material** stays as an **echo** at the place of death (floating material cubes + ring), recovered by dissolving it, **anyone** may take it, decays after 1 game day |
| Housing | **Room recognition**: a closed room on a plot (walls ≥ 2 m, roof plates over it, a door) is a home: inside **HP regen 2/s**, **rift energy refills twice as fast**, **no rain**; entering shows "Zuhause" briefly; the core panel counts the rooms. Start values for balancing |
| UI look (user, 2026-09-27) | The A4 UIs and the fusion panel look **unique**: every panel is a **rift artefact** (core = slate stele with crystal and stage rings, chest = an opening rune casket with a grid inside, fusion = an altar with two crucibles whose channels flow into a crystal socket); bronze/sapphire HUD language kept. Core and chest panels **unfold at the object** (screen position of the object, short transition out of it). **Subtle motion**: open/close transitions (≈ 150–200 ms, pixel-snapped), a few idle motes tinted by the player's element, reactions (hover glint, pixel bursts on fuse/store/upgrade, numbers count up), slow crystal pulsing. **Little text** — icons and numbers first. Assets generated by the user with **GPT Image 2.5** from `~/Desktop/Duskroot_GPT_UI_Assets/A4/` ("no AI slop": strict art grid, fixed palette); code placeholders of the same shapes until they are reviewed |
| Sprite depth (user, 2026-09-27) | Players and mobs must **never** sink into walls, blocks or objects (sprite quads cutting into 3D geometry). Only when a character really stands **behind** an object is the hidden part shown **half-transparent** through it |
| Tool fixes (user, 2026-09-27) | Part of A4: the **soft/hard glitch** (leftover bits when building/dissolving in the other style, neighbours changing shape, flicker/holes at the soft–hard boundary); **cancel** a started stroke with **Esc, RMB or pad B** (nothing built, short "cancelled" note); **never wedge** in narrow holes (jump works with edge contact, the player slides free); a real deep pit (> 1 m) is still built out |
| Shadows (user, 2026-09-27) | The 2D shadow brief (Sprite2D blob, Y-sort, LightOccluder2D, Light2D) is carried over **in 3D terms**: every actor keeps its hard ground **blob** at the feet; airborne it stays on the ground below and shrinks and fades in hard steps (gone beyond 6 m); sun/moon shadows are **hard, stepped** (filter quality "Hard", no blur, bias tuned so nothing bleeds at wall bases, shadow range fitted to the iso view); walls, structures and trees cast their shadows through the 3D sun |
| Doors (user, 2026-09-27) | Doors (and chest lids) swing in **five hard frames**, then settle: opening overshoots a little and swings back, closing knocks against the frame ("clack"); a few dust motes kick up at the threshold; no interpolation |
| UI edges (user, 2026-09-27) | Cut-out artefact edges (stele, casket, altar, …) get the **same subtle teal glow outline as the icons**, which closes frayed or cut edges; motes stay bare. Small numbers never below a legible size (an 8 must not read as a 0); arrows are drawn pixel triangles, not font glyphs |
| Fusion altar (user, 2026-09-27) | The altar's channels are **its own inlaid channels**, lit only faintly (a breath when both crucibles are filled, slightly brighter while fusing, one small spark stepping along each channel) — no overlaid channel art, no bursts per fusion step (only on a discovery); idle motes few and small |

### 7.2 A4.5 decisions (user, 2026-09-28)

Interim phase between A4 and A5: free-standing ledges/cliffs, multi-storey
bases, furnishing. Branch `feature/a4.5-ledges-floors-furnishing`. Eight
question rounds plus a co-op round and mockups (2026-09-28); scope and exit
criteria in §11.

| Topic | Decision |
|---|---|
| Overhang basis | **Plate overhangs**: the terrain stays a single-height heightfield; overhangs, ledges and arches are **structure-layer plates with a terrain look** (soft/hard, material layers, dissolvable into matter), placed by the player and by the generator. Digging under a normal cliff does not create an overhang |
| Natural forms | The generator makes **ledges on cliffs**, **overhanging cliffs**, **rock arches** and **floating rock islands** (the islands only in the magic biome, rare) |
| Caves | Wanted: **real, deep cave systems**, with horizontal digging/building and a perspective transition if needed. **Not in A4.5**: a phase of their own (**A4.6**), placed **after the A5 co-op core** (user, co-op round) so the cave layer is network-aware from the start, with its own cave layer (a 3D volume under the surface, entrances as holes in the heightfield, §3), with its own questions and mockups |
| Support | **6 m overhang** (was 3 m), still checked only when placing, no collapse |
| Higher levels (user) | Building **and** dissolving on higher levels (roofs, upper floors, ledges) must work **without problems** |
| Level targeting | **Auto + lock**: the surface under the cursor (ray against terrain and plates) is the target; strokes start there and pieces also stand on plates. **Q / pad R3** toggles a **lock** on the current level so strokes continue over gaps and edges; the preview shows the locked level as a gold-outlined plane and ending a stroke keeps the lock |
| Shaping on plates | Shape, Dissolve and all templates (wall, pillar, stairs, ramp, level) work on plates **exactly as on terrain**: building on a plate stacks plate columns in the material look, dissolving removes them 0.25 m step by step |
| Reaching upper floors | **Stairs piece** in the Bauten ring (straight, 0.5 m steps, walkable without a new player animation, R rotates, length from the height) and a **ladder** (needs a climb clip, see below) |
| Ladder clip | A **climb clip** for Rifthollow (up/down, stepped key poses) is built **in A4.5** through the Blender pipeline with the user's pose approval; the ladder fails closed until the clip is approved |
| Rooms per floor | Every floor is recognised on its own (walls, a ceiling above it). An upper floor is a **home when it connects** by stairs, ladder or opening **to a room with a door**; the core panel counts every floor as a room |
| Cellar | **In A4.5**: a pit dug under the house, the ground-floor plate over it, stairs/ladder down; a room like any other, the cutaway shows it while the player is down there |
| Height | **No floor limit**, only the world limit (+32 m); cutaway and room recognition always work on the player's floor |
| Functional furniture | **Bed** (sleep until morning, in co-op everyone must sleep; afterwards "rested": full HP and energy) and **light** (lamps/lanterns: real light at night, indoors and in the cellar). No fusion station, no seats in A4.5 |
| Sleep clip | **Rebuilt in A4.5** by Claude through the Blender pipeline (with the climb clip, stepped key poses, user pose approval); the bed fails closed until it is approved |
| Decoration | **Comfort**: each room has a comfort value from varied decoration (table, shelf, rug, plants, pictures, light) that strengthens the home bonus in a few steps (e.g. more HP regen); shown as an icon in the core panel, not a number list |
| Furnishing ring | A **ring of its own, separate from the others** (no overloaded radial): reachable **only on the player's own plot** (first proposed: only inside a home room; widened by the user so lights can stand outside too), held on **G / pad L3** (release picks, like the radial; d-pad left was proposed first but is already `tool_mode_prev`); invisible elsewhere. Lights therefore stand only on a plot, their mob-repelling radius may reach past its boundary. Ghost at the cursor, R / LB rotates, Dissolve removes it with a 100 % refund |
| Unlocking | **Basic furniture open** (bed, lamp, table, chair, … cost material only); **special pieces** (e.g. crystal lamp, rift shelf) come from **shape splinters** in the world with discovery XP |
| Light colour | Basic lamps and lanterns **warm** (candle/ember light); only the **crystal lamp** takes its builder's **element colour** |
| Light effect | Light raises comfort **and keeps hostile mobs away** in a small radius, also outside a plot (like torches) |
| Respawn | **Bed before core**: a player respawns at the bed they last slept in; without it, at the core (A4 order after that); the echo stays as in A4 |
| Mockups (2026-09-28) | `artifacts/a45-mockups/` (Blender, same pixel pipeline as A4): `a45_overhang_looks.png`, `a45_natural_forms.png`, `a45_floors_cutaway.png`, `a45_furniture_looks.png` |
| Overhang look | **B stepped rock nose**: the underside steps back towards the wall in 0.25 m steps, the outline is softly rounded (soft brush); built "hard" it stays square. The iso camera barely sees undersides, so the look lives in the front edge, the side profile and the hard sun shadow. The natural forms (ledge, overhanging cliff, arch, floating island) use the same look |
| Floor cutaway | **3A: only the player's floor open**: its camera-side walls are hidden above floor + 1 m, everything above it disappears, floors below stay closed; the far walls end at the ceiling of the player's floor |
| Cellar cutaway | **Terrain half-transparent**: the camera-side terrain in front of a cellar is not cut but drawn half-transparent where it hides the cellar (like the sprite depth rule), because a 1 m cut margin hides almost the whole floor of a 2.5 m deep cellar from the iso camera |
| Furniture look | **C+ prop look** (binding C+ rule for all props): finer parts (legs, pillows, books, frames), inner lines, hand-drawn detail; built through the Blender pipeline (`world_props.py`), four rotations |
| Co-op timing (user, co-op round) | **Co-op core now**, directly after A4.5 and before A6/A7: host authority over the network, Steam invites, replication of terrain, structures, matter, players and day/night, join-in-progress. Reconnect polish, the dedicated server and the full adversarial suite move to A9. Reason: retrofitting gets dearer with every system, most of all for creatures (mob AI, catching, companions); A6/A7 are then built network-aware from the start |
| Phase order (user, co-op round) | **A4.5 → A5 co-op core → A4.6 caves → A6 → A7** (A8 audio stays parallel; A9 last), see §11 |

Build-session decisions (user, 2026-09-28, asked while building):

| Topic | Decision |
|---|---|
| Stroke over a gap | Unlocked, a stroke from a plate over a gap is filled from the surface below like terrain; with the Q lock it becomes a floating plate on the locked level |
| Dissolving plates | A click takes plate **steps** like terrain (rift energy like terrain); **Shift / pad LB held** takes the plate's whole group (free, 100 % back, as in A4) |
| Natural forms | Natural terrain has almost no cliffs ≥ 1.5 m (80k samples, max 1.25 m), so the forms are **rock outcrops of natural plates of their own** (wall + ledge, wall + overhanging edge, arch, magic islands); the terrain stays unchanged. Frequency "occasionally": about one form per 60 × 60 m, stone and snow biomes twice as often, islands rare (magic) |
| Stairs look | **B open wooden stairs** (plank treads on two dark stepped stringers, open underneath); the height is **automatic** (to the next walkable surface ahead, else the tool's height), the ghost shows it; **2 planks per step** |
| Ladder look | **L2 rope ladder** (two ropes, plank rungs, hook over the edge); **1 wood + 1 fibre per 0.5 m** |
| Fibre | New material **fibre** (Fasern): plant/grass props give 2 fibres when dissolved, bushes 1 fibre besides their wood |
| Climb and sleep clips | Climb: 4 directions (facing the ladder), a loop of stepped poses (down = reversed, holding = one pose) and a top exit; lie down, sleep loop (2 breathing poses), get up; **no blanket** in any of them; style **neutral**; approved after five pose rounds (exit 4, lie down 5, get up 5 poses; integrated `aafef0d9`) |
| Ladder use (1A) | E (pad X) at the top or bottom hooks on; W/S or the stick climbs at 1 m/s; at the top the climb exit carries the body over the edge, at the bottom the player steps off; jump or E lets go; idle on the ladder holds a pose |
| Bed use (2A) | E at the bed: from 20:00 and at night the player lies down, the screen fades in hard steps, the time jumps to 06:00, the player gets up "rested" (full HP and energy); by day E only sets the respawn point (short note); co-op: the morning comes only when every player lies in a bed; E or moving gets up |
| Bed look | **B**: dark wood, teal blanket, white sheet and pillow, round stepped headboard with posts and caps, bronze band, a small glowing rift crystal (user reference `artifacts/a45-mockups/reference_bed_user_2026-09-28.jpg`, mockup `a45_bed_looks.png`) |
| Furniture look | Logic now with placeholder blocks; the **C+ props come after the queue-4 props branch is merged** |
| Comfort | 4 steps by the **variety** of decoration kinds in the room (table, chair, shelf, rug, plant, picture, light): 0–1 bare, 2–3 simple, 4–5 cosy, 6+ snug; home bonus HP regen 2 / 2.5 / 3 / 4 per s, rift energy refill 2× / 2.25× / 2.5× / 3× |
| Furniture costs (start values) | Bed 12 planks + 4 fibre, table 6 planks, chair 3 planks, shelf 6 planks, rug 6 fibre, plant 1 clay + 2 fibre, picture 2 planks + 1 fibre, lamp 2 planks + 1 glass, lantern 2 wood + 2 glass, crystal lamp 2 crystal stone + 1 essence, rift shelf 6 dark planks + 2 essence; 100 % back |
| Lights | Hostile mobs keep **4 m** from every lamp/lantern; the **8 lights nearest the player** are real lights, the others glow only in their sprite |
| Shape splinters (3A + 3B) | Rift remnants carry a splinter while a special piece is still unknown, **and** rare splinter finds of their own lie in the world; dissolving one teaches the piece (+ discovery XP, note) |

Follow-up decisions after the A4.5 build (user, 2026-09-29; merge into `main`
approved the same day):

| Topic | Decision |
|---|---|
| Furniture C+ build | **First batch + approval**: bed (look B), table, chair and lamp in the C+ prop look through `world_props.py`, four rotations each, shown as stills at native size for approval; after that the rest (shelf, rug, plant, picture, lantern, crystal lamp, rift shelf) in one go |
| World start time | **Measure first**: the cost of the ground-cover builds during loading (they share the 12 ms loading budget in `GeneratedWorld._run_jobs`). If the suspicion holds, cover builds start only after `READY` (grass grows in within the first seconds, nearest chunks first). `START_DEADLINE_USEC` stays 10 s. **Result (measured 2026-09-29, user: keep the deferral, find the cause):** cover was ~0.4 s of a 3.4 s start; deferred to `READY` (nearest first, `337395d1`), the start stays 3.2–4.0 s headless and windowed. The real cost is the contour mesher on the workers (~340 ms per chunk, 25 chunks to settle) and the first ~5 windowed frames (~1.5 s, shader/first loads); more workers do not help (8 high-priority workers: same throughput, per chunk ~1.1 s), so the mesher is optimised in A4.7 (§3.2) |
| Cutaway corner column | **Cut with the near wall**: the corner column where a far wall meets a cut camera-side wall belongs to the camera-side wall and is cut at floor + 1 m (with a cut cap); the far wall ends one column before it, so no lone full-height column remains (`structure_cutaway.gd`) |
| Furniture batch 1 (built) | Bed, table, chair, lamp in C+ through `tools/blender_pixel/props/furniture_props.py` (four rotations, runtime `game/assets/runtime/structures/furniture/`, `FurnitureSprites`); approved as stills, then in the game. The **bed stands on its four posts** (frame, headboard and footboard 0.2 m above the floor, mattress top 0.35 m for the sleep clips); the **lamp is a floor lamp of 1.5 m** (piece height 6 steps, light at 1.3 m). Batch 2 (shelf, rug, plant, picture, lantern, crystal lamp, rift shelf) plus the chest after the user's references (`art/references/inspo/furniture_interior/`) |
| Prop stage | New fast review tool `game/tests/capture_prop_stage.gd` (~3 s): only the props beside the player in the game's camera and light, presets or `furniture:<kind>` / `prop:<id>` entries, day/night shots and a size report; extended piece by piece |
| Sizes (binding) | Props at their rendered size (upright quad rows `pixel_size / cos(elevation)`, square texels), the Rifthollow frame 3.4 m (reads ~1.75 m instead of 2.2 m), camera zoom 21 (14.5–24); details in `domains/art-and-presentation/prop-and-ground-decisions.md` (2026-09-29) |
| Creature sizes (built) | Checked on the prop stage (preset `creatures`): fox ~0.9 m (juvenile 0.63 m), moosling ~0.9 m, slimes 0.5 / 0.7 / 1.0 m; sprites stand square like props. **Wander slower**: only the calm pace follows the size (fox 0.75 → 0.3 m/s, moosling 1.1 → 0.58 m/s, walk cycles rescaled, feet stay planted; wander legs end after the old distance; the curious approaches slow down with it, user: keep); flee (fox 2.6, moosling 1.65), pounce 3.0, catch-up 4.4, the companion's follow (1.1) and slime hops stay; the moosling flee and follow walk play at the 3.5x animation cap until the A7 strides. **Body follows size**: capsules, depth radius, grass push and trail, contact shadows, ledge guard, taming prompt; each slime class has its own body. **Contact follows body**: slime lunge hit at both radii + 0.27 m (normal ~0.86 m instead of 1.05 m); attack start, sensing, leash and follow distances stay (lunges from the very edge may fall short, user: keep); fox hop heights stay. **Player attacks reach from the target's edge** (user): punch 1.04 m, rift slash 1.94 m beyond the slime's body (the old reach against the old normal slime). **Pixel density**: finer creature texels until A7 (re-render there) |
| Chest look | The **A4 plot chest gets the look of the user's reference chest** (rounded lid, metal bands) in C+, four rotations, lid open/closed; its function stays (storage feeding building and fusion). Built with furniture batch 2 |
| New furnishing and props (user picks) | In C+, real metric sizes, checked on the prop stage; costs, unlocks and comfort kinds asked per batch. **Batch 2**: shelf, rug, plant, picture, lantern, crystal lamp, rift shelf and the new chest look. **Batch 3 (inside)**: barrels and crates, round table and stool, candles and bottles (need a new function: decoration standing on furniture tops), signposts, hanging sign and notice board, fireplace/stove (warm light, embers, strong comfort), wardrobe and wall shelf, herb bundles and cauldron (rift shimmer), workbench and tool wall. **Batch 4 (plot outside)**: raised beds and flower boxes, wood pile, hay bales and wheelbarrow, well and trough, bench and scarecrow (rift-crystal eyes). **World props (queue 4 continued)**: fallen logs, stumps and mushroom clusters; flowers and ferns in the ground cover per biome; fireflies at night and butterflies by day (light particles); rift shard fields with a soft shimmer |
| Villages and NPCs | **Own phase after A7** ("A7.5 Villages and NPCs", own question round): generated villages with NPCs, houses and market stalls after the user's references (`art/references/inspo/village_houses/`, `market_stalls/`); NPCs need AI, dialogue/trade and the A5 network. House and stall looks come earlier as C+ mockups |

## 8. Creatures

- Catching like **Pokémon Ranger, plus element**: draw loops around a creature
  with the tool; it attacks the energy line and touching breaks it; enough
  loops bind it; the player's element changes difficulty/effects.
- Caught creatures: **companion** (one active), **field abilities** (help
  building/exploring), **base residents** (later production), **collection**
  (the Dämmerkodex "Wesen" chapter, §15.2; discovery XP).
- The Moosling is canonically a **fragment of Sylvaroth** (`AncientRegistry`,
  always nature); further fragment creatures (fire, ice, moon, …) come after
  the Playtest (§14).
- Slime is the **combat test** for the tool's fight mode (no priority on
  broad mob content). Moosling is the natural first catchable companion.
- **Fadenfuchs** (user 2026-09-26/27): in the game as a rare wild animal
  (element per individual, 30 % juveniles). Catching arrives with the A7
  mechanic, then its companion behaviour (follow, attack against slimes; clips
  exist). Catching a second animal swaps the active companion; the previous one
  is **not released** but stored, later parked in the base. Juveniles are
  catchable and grow up later. Details: `docs/pipeline/README.md` "Fadenfuchs".

### 8.1 Fragment mobs (user 2026-09-29)

Three fragment creatures come into the Alpha **now, as an own package** on
their own branch (like the Fadenfuchs): **Glutkäfer** (flame · Pyrathos,
hostile, new ash fields in the stone mountains), **Eisschnepfe** (frost ·
Iskariel, hostile flier, dive ambush on snow ridges) and **Kiesel-Molch**
(earth · Gaiathyr, neutral, curls up and rams). Biome style reference (ash fields and
every future biome): `art/references/inspo/biomes/`. Blender pixel pipeline from
the user's Meshy models (eight directions, C+), state machine now (brain B
with A7), drops as matter plus a rare element ingredient, status effects as
briefed with a general **buff / debuff system**. Brief, decisions and open
points: [domains/entities/fragment-mobs-brief.md](../domains/entities/fragment-mobs-brief.md).
Build-session decisions (2026-09-29, branch `feature/fragment-mobs`): medium
sizes, the complete clip list, the "härter" values, scarce drops (2–5 matter,
8 % ingredient), a new buildable material **Basalt**, the three ingredients
stored in the matter memory with one fusion recipe each, three ash-field
mockup variants, effect icons + figure feedback in the HUD, Eisklang becomes
the Eisschnepfe's codex entry, effects host-authoritative **and saved**.

Status (2026-09-30): WP1–WP8 are built on `feature/fragment-mobs` (shared
creature builder, all 29 clips, buff/debuff system, ash fields, AIs and
spawner, Basalt and ingredients, v1 runtime export, individual sizes, and the
lava as a second liquid of the A4.7 stream system, approved by the user) and
merged into `main` on 2026-09-30 (`8ae9bd6d`). Build state, verification and
open points: [progress/fragment-mobs.md](../progress/fragment-mobs.md).

## 9. Audio

- Style: **calm, magical** music (soft ambient/folk, lots of space, dreamy at
  night) plus UI, ambience and effect sounds.
- Sources: **sound effects from the ElevenLabs Sound Effects API** (user
  decision 2026-09-30; catalogue, prompts and generator in
  [audio/sfx-master-plan.md](../audio/sfx-master-plan.md), per-take manifest as
  license proof); **CC0 libraries** (license proof per file) and
  **code-synthesised sounds** remain allowed; no AI music service for now.
- **Title theme** (user, 2026-09-30): "A Chapter Of Cold Ink", composed by
  the user (full rights; `game/assets/runtime/audio/music/a_chapter_of_cold_ink.mp3`,
  sha256 `286c0c68…`). Title menu: plays, rests 12 s, plays again. In the
  world: subtle, first after 3–6 min, then every 10–20 min, 10 dB below the
  title, 8 s fade-in; fades out on world start (`MusicDirector`). Own music
  volume slider in the audio settings.
- **Time-of-day music** (user, 2026-09-30, both composed by the user): in
  the world the piece follows the clock: morning 06:00–10:00 "Sun Dappled
  Glade", day 10:00–17:00 "Midday at the Hollow Creek", dusk and night the
  title theme. Crossing dusk or dawn while a piece plays crossfades (8 s)
  into the next phase's piece; morning → day lets the morning piece finish.
  Frequency and level as above. More pieces from the user later.
- Volume sliders for Master (with mute), Music, Ambience, Effects and
  Interface.
- **Sound effects in the game** (user sign-off 2026-09-30: all 638 Playtest
  takes): import pipeline, `AudioDirector`, `AmbienceDirector`, world and
  creature hooks; architecture and open hooks in
  [audio/sfx-master-plan.md §6](../audio/sfx-master-plan.md).
- **Day length** (user 2026-09-30): a game day lasts **20 real minutes**
  (was 6); mob respawn stays 2 real minutes.
- **Codex (CLI) as second implementer** (e.g. synthesis tools or the audio
  system), Claude reviews; bus layout Master/Music/Ambience/SFX/UI behind the
  existing audio settings.

## 10. Co-op and servers

Host-authoritative now (listen server via Steam invites, GodotSteam/Steam
networking), dedicated headless server with IP/port later. Edits, deltas and
catches replicate by revision; join-in-progress receives chunk deltas on
demand. Existing ENet transport tests are the starting point.

### 10.1 Co-op and dedicated server decisions (user, 2026-09-28)

Asked during the A4.5 planning (co-op timing in §7.2, phase split in §11).
Starting point in the code: `scripts/networking/duskroot_transport.gd`
(ENet, JSON packets, intent whitelist, per-peer rate windows) and a Linux
export preset.

| Topic | Decision |
|---|---|
| Server basis | **Godot headless, same code**: the dedicated server is the same project exported for Linux and run with `--headless` (no rendering, no meshing). All authorities already run without scenes; the world generator stays identical by construction (no seed desync). The listen server of the co-op core is the **same server code inside the game process**. Hot paths move into a GDExtension only when profiling shows a bottleneck |
| Transport | **Steam relay + ENet/UDP behind one transport interface**: Steam networking (relay, no port forwarding) for invites; ENet/UDP for the dedicated server with IP:port; the existing ENet transport is the start; the dedicated server needs no Steam client |
| Setup | **All four**: an official **Docker image** with one commented **`server.toml`** (name, port, password, seed, max players, whitelist, autosave, backups; worlds in a volume, updates per image tag); a **native Linux binary + install script with a systemd unit** (same `server.toml`); **console + admin commands** (also RCON); a small **web admin panel** (status, players, config, backups) |
| PufferPanel (user requirement) | **Own official PufferPanel template** (JSON): installs the Linux release or uses the Docker image, maps every `server.toml` value to a panel variable (a form instead of file editing), commands via stdin, log/chat via stdout into the panel console, `stop` saves and then exits cleanly |
| Scale | **One world per process**, several worlds as several processes/containers; Alpha target 2–4 players, **designed and measured up to 16** (per-player chunk interest, delta replication); a documented RAM/CPU budget per player for VPS plans |
| Resources (user requirement) | Adjustable by the operator in `server.toml` (panel variables): **view/simulation distance** (chunk radius per player), **worker threads and tick rate**, **memory budget** for the chunk cache (far chunks unload before it is reached; Docker/PufferPanel add hard CPU/RAM limits) and an **idle pause** (no players → time, mobs and echo decay pause, CPU near 0) |
| Identity | **Steam ID + auth ticket**, checked on the server (Steam Web API key in `server.toml`, no steamclient needed); optional password and whitelist; bans and admin rights bind to the Steam ID |
| Player data | **Per world on the server** (Minecraft style): the server stores and owns every player's personal progress (level, matter, recipes, …) per world; another server starts fresh |
| Movement | **Client + server plausibility**: the client moves immediately (movement/physics unchanged), the server checks speed, jumps, collision and teleports and resets violations; building, dissolving, combat and matter stay fully server-authoritative |
| Versions | **Same protocol version**: client and server carry a protocol version; a mismatch shows a clear message ("Server v0.5.2, you v0.5.1") instead of failing; worlds migrate automatically on a server update, after a backup |
| Chat (user requirement) | **Artefact chat bottom left**: a slim rune band in HUD style, new messages show briefly and fade (subtle, stepped); **Enter / T** opens, **/** opens with a command; pad: chat entry in the Start menu + Steam on-screen keyboard; system messages (join, death, server) coloured apart. Mockup before building |
| Console log (user requirement) | Console (and PufferPanel): readable lines `[14:03:12] [CHAT] Name: text`, plus `[JOIN]`, `[LEAVE]`, `[CMD]`, `[WARN]` …; in parallel a **rotating JSON-lines log file** (date, Steam ID, category) for tools and the web panel |
| Permissions (user) | **Three levels: console > admin > player** (no moderator level). The console and RCON may do everything; admins everything except stopping the server and granting admin; players `/help`, `/list`, `/msg`. Levels bind to Steam IDs in `server.toml` or by command; in Steam-invite co-op the **host is admin** |
| Commands (user requirement) | The **same commands in chat (admins) and console**. First version, all four groups: **moderation** (kick, ban, unban, tempban, mute, whitelist add/remove, list, msg, say), **administration** (save, backup, stop with countdown, reload config, op/deop, plot trust, seed, help), **world** (time set/add, weather, tp to player/coordinates, set spawn), **cheats/debug** (give matter, heal, xp, fly/noclip; every use logged, switchable off in `server.toml`) |
| Operations | **Automatic rotating backups** (interval/count in `server.toml`, also before every update/migration, `backup`/`restore`); **world upload/download** (single-player/co-op world to the server and back, same format, player data mapped per Steam ID); **scheduled restarts** (optional daily, chat warnings 10/5/1 min; after a crash Docker/systemd/PufferPanel restart it, the server writes a crash log); **status/metrics** (tick time, RAM, players, chunks via `status` and the web panel, overload warning) |
| Connecting | **Direct + favourites**: a server list in the world menu (new menu style): enter IP:port, save as favourite, live ping/players/version; Steam invites stay for listen co-op; no public server list |
| Phase split (user) | **A5 co-op core** builds the foundations every later piece relies on: transport interface (Steam relay + ENet), server core shared by listen and headless mode, Steam-ID identity + auth, protocol version, player data per world, movement plausibility, **chat + command system** (console/stdin and chat, permissions, log format), `server.toml` reader. **A9** packages and hardens: Docker image, native binary + systemd, PufferPanel template, RCON, web panel, backups/restore, scheduled restarts, metrics, world upload/download, reconnect polish, full adversarial suite |

## 11. Phases (order)

Each phase ends with a startable build, focused tests, captures and updated
docs; ask the user where §13 lists open points before building them.

| Phase | Scope | Main exit criteria |
|---|---|---|
| **A1 Terrain foundation** | Fine field (0.5/0.25), deterministic derivation, edit deltas, fine mesher (soft/hard), dirty rebuild with atomic swap, simple flooding, delta persistence, headless-capable edit authority with intents/revisions | Untouched land looks like today; edits persist, survive reload, never tear seams; stale/duplicate intents rejected; performance budget per edit (checks deferred, §11) |
| **A2 Rift tool core** | 3D-shader tool with mode skeleton, dissolve/build on terrain, drawing brushes (line/area/body, sizes, soft/hard), brush UI after mockups | Drawing feels good with mouse and controller; costs validated; tool-design records |
| **A3 Matter memory + discovery** | Material registry, amounts in the tool, HUD meters, combination, shape discovery, world finds, resource ADR; element ingredients from palette v2, Ancient teaser hooks in world finds (§14.3) | No inventory revival; discovery persists per player |
| **A4 Structures + base** | Structure layer (blocks, pieces, special objects), rift core, plot, protection, respawn, housing | Protection holds in co-op; save/load exact |
| **A4.5 Ledges, floors, furnishing** (§7.2) | **Plate overhangs** in look B (stepped rock nose): plates with terrain look and material layers, dissolvable; generator ledges, overhanging cliffs, arches, floating islands (magic); support 6 m. **Building on higher levels**: auto target under the cursor (terrain + plates), level lock Q / R3, Shape/Dissolve/templates on plates, pieces on plates. **Floors**: stairs piece, ladder (+ climb clip), rooms per floor (home when connected to a door room), cellar, no floor limit; cutaway 3A per floor, cellar with half-transparent terrain. **Furnishing**: own ring (G / L3, own plot only), bed (+ sleep clip, sleep to morning, respawn), warm lamps/lanterns + element crystal lamp (light repels mobs), decoration with comfort; C+ prop look via the Blender pipeline; basic pieces open, special ones from shape splinters. **QOL (§15)**: undo/redo of own strokes, pipette, material swap, lasso dimensions + grid + range ring, plot chests feed building and fusion, quick-store, real pause in single player | Overhangs, arches and islands look like the mockup at native scale and cost ≤ ~100 ms per edit (stable 60 fps; checks deferred to the final test, §11); building and dissolving on roofs, upper floors and ledges works without mis-targeting; a two-storey house with cellar is recognised floor by floor and cut away per floor without holes or leftovers; bed/sleep/respawn and light work (clips approved by the user, else fail closed); save/load exact; protection and authority checks hold (headless tests); `test_no_inventory` green; the §15 A4.5 QOL items work with mouse and controller and keep the authority model (undo is an intent) |
| **A4.7 Terrain v6** (§3.2, user 2026-09-29: before A5) | Generator v6: relief per biome (gentle grass/forest with 1.5–3 m cliffs, stone/snow mountains with 4–8 m cliffs, plateaus, gorges), natural ways up, cliff look after the user references (clean transitions), ledges/overhangs on real cliffs + rarer outcrops, bare ground (edges, patches, trails, per biome, never at props), streams + waterfalls, landmarks (rock needles/mesas, rift sites, giant trees, stone circles/ruins); v5 worlds dropped | Spike captures of three seeds and look mockups approved before the build; stable 60 fps (no frame > 16.7 ms from streaming); an edit visible in ≤ 150 ms; natural ways up exist for every cliff zone; world start inside the deadline (performance checks deferred to the final test, §11) |
| **A4.8 Depth and water** (§3.2, user 2026-09-30: water behaviour when editing and depth variation in one phase after the A4.7 merge, cleanly structured) | **Part 1, water model** (the base both parts use): digging diverts streams (the old bed dries); dug pits fill from a stream or fall up to the rim, then the water flows on; channels dug from a lake carry water downhill as a stream; no damming (a filled bed makes the water take the next way around); deterministic settled state per edit (server-authoritative) plus a 1–2 s visual fill animation; unlimited sources, lakes stay full; reach as the generator's streams (lake, hollow with a basin, or ~128 m); always recomputed from the current terrain; replaces the first build's "edited stream cells hide their water". **Part 2, depth forms** in the generator on that model: gorges and passages, craters and sinkholes, mountain lakes on higher terraces (with and without an outflow), real stepped lake beds visible through the water; depth up to 16 m (ground below lake level fills with water, dig limit −16 m); medium frequency (~one form per 150–250 m); landscape only for now. **Part 3, visibility**: wider deeper gorges plus a camera cutaway of the near wall. **Part 4, check at the end** (user 2026-09-30): every mob against every ground cover (the snow and sand layers, grass, swamp reeds, stone gravel): it must render correctly in the cover and act on it like the player (the user saw slimes and foxes drawn wrong in deep snow and leaving no trace in it, probably in every cover); and no generator ramps or old stacked rock forms remain (they are gone on the A4.7 branch since `d6b4b362` and leave `main` with its merge) | Spike and captures approved by the user before the build; every mob checked in every cover; settled water state deterministic per edit (server-authoritative) and reversible; performance (frame rate, edit latency, world start) waits for the final test (§11); further exit criteria with the user at the phase start |
| **A5 Co-op core** (user 2026-09-28: before A6/A7) | Host authority over the network, Steam invites, replication of terrain, structures, matter memory, players and day/night, join-in-progress; server foundations of §10.1 (transport interface Steam relay + ENet, one server core for listen and headless mode, Steam-ID auth, protocol version, player data per world, movement plausibility, chat + commands with permissions and console log, `server.toml`); **QOL (§15)**: undo co-op safe over the network, co-op sleep rule, other players on the map data | 2–4 players (designed for 16); stale/duplicate intents rejected over the network; join-in-progress sees the same world; the headless server starts from `server.toml` and chat/commands work in chat and console. Server packaging and hardening move to A9 (§10.1) |
| **A5.5 Map + compass** (§15, user 2026-09-28: own small package after the A5 core) | Full map of explored chunks with core, echo, own pins and co-op players; compass arrow to the own core and the own matter echo | Map readable at native scale, markers persist per player, co-op players shown; map rendering goes into the final performance test (§11) |
| **A4.6 Caves** (after the A5 core) | Own cave layer (3D volume under the heightfield, entrances as holes), deep cave systems, horizontal digging/building, perspective transition if needed; network-aware from the start | Own question round and mockups first |
| **A6 Progression** | XP sources, energy tree, element abilities + terrain reactions for palette v2, matrix v2 balance | Personal, persistent, balanced first pass |
| **A7 Creatures** | Ranger-style catching (+element), companion, field abilities, collection (Moosling as Sylvaroth fragment), Slime combat test; **Dämmerkodex** integration (§15.2: the animated book as its own menu, pages drawn from the entry data, findings in the save); **creature re-render at the player's texel density** (one Blender pass for slime, moosling, fox + juvenile, with longer walk/flee strides so flee and catch-up keep the feet planted; user 2026-09-29) | Catch works with mouse/controller; Slime tests fight mode; the Dämmerkodex opens, turns, flips and jumps by tab with mouse and controller, shows the player's real findings (save/load exact, personal in co-op) and takes a new being from one entry file |
| **A7.5 Villages and NPCs** (user 2026-09-29: after A7) | Generated villages with NPCs: houses and market stalls in C+ after the user's references, NPC behaviour, dialogue/trade; network-aware (A5) | Own question round and mockups first |
| **A8 Audio** (parallel from A2) | Music, ambience, UI, effects; license register | Settings buses drive real audio |
| **A9 Playtest release** | Server package and co-op hardening (§10.1): Docker image, native binary + systemd, PufferPanel template, RCON, web panel, backups/restore, scheduled restarts, metrics, world upload/download, server list with favourites, reconnect, full adversarial suite; Windows/macOS exports, signing/notarization, Steamworks/Playtest app, store assets, AI disclosure, licenses (tile-pack commercial licence check!), crash logs, tutorial; **QOL (§15)**: bug-report key, UI scale + text size, colour-independent element cues, toggle instead of hold, screen shake/flash off, controller rebinding, separate volume sliders | Valve review passed; smoke tests on exported builds |

A1–A3 follow-up (2026-09-26): suite baseline, register reconciliation and
the remaining open points in [progress/alpha-a1-a3-followup.md](../progress/alpha-a1-a3-followup.md).

A4 (merged into `main` 2026-09-28, `813d2a8e`): state and verification in
[progress/alpha-a4.md](../progress/alpha-a4.md).

Order after A4 (user decision 2026-09-28, A4.7 and A7.5 added 2026-09-29):
**A4.5 → A4.7 terrain v6 → A5 co-op core → A5.5 map + compass → A4.6 caves →
A6 → A7 → A7.5 villages and NPCs**; A8 stays parallel, A9 (the closed
Playtest) last, then the final performance test and the alpha release. A4.7
decisions: §3.2; A7.5: §7.2 follow-ups. Planned after the A4.7 merge (user
2026-09-30, §3.2): the phase **A4.8 Depth and water** (water behaviour when
editing and depth variation together, table above) and one package for the
**magic and ash biomes** (mockups first). A4.8 comes next (user
2026-09-30); the magic and ash package's place against the A5 co-op core is
not set here yet.

**Visual finish** (§16, user 2026-09-28): atmosphere, lighting and
post-processing come last, once the game stands and only the visual finish is
missing, as the final phase **before the A9 Playtest release**.

**Alpha release** (user 2026-09-30): the A9 Playtest is a closed Playtest in
a private setting (target Spring 2027, §1); the alpha release follows it,
date open.

**Performance** (user decision 2026-09-30): no performance checks during
development (frame rate, edit latency, world start); the dedicated
performance session planned after the A4.7 merge is shelved and A4.8
follows directly. The final performance test and its optimisations run
between the closed Playtest (A9) and the alpha release (user 2026-09-30),
so they include the effects of the visual finish. The test measures on the
target hardware (§13.8) in the densest scenes, and fixes never cost image
quality. The deferral covers the frame rate (60 fps, 16.7 ms frames), the
edit latency (≤150 ms, §3.1) and the world start (inside 10 s, §7.2), also
where the exit criteria of phases name them (A1, A4.5, A4.7). The targets
stay those of the final test, and the 10 s start fail-safe in the code
(`START_DEADLINE_USEC`) stays active.
Findings and the measurement method of the first session (2026-09-30):
[progress/performance.md](../progress/performance.md).

## 12. Mapping to M0–M8

A1/A4/A4.5/A4.6/A4.7 → M2/M3; A5.5 → M8 (QOL) (world basis, world building); A2/A6 → M1/M6 (rift tool,
energy tree, magic); A3 → M3 (resource ownership); A5 → M7 (co-op); A7 →
M4/M6 (entities, Slime); A7.5 → M4/M7 (villages, NPCs); A8/A9 → M8. R3/R4 visual debts (e.g. `render_spike`
27 failures, `ART-009`) are tracked but do not block the Alpha unless they
affect the phases above.

## 13. Open questions (ask the user; do not decide)

1. ~~Brush/shape/material UI~~ — answered 2026-09-25: hybrid, see §4.1.
2. The concrete element abilities and terrain reactions per element (A6;
   five base elements since palette v2, §14).
3. ~~First material list and first combination/shape set (A3)~~ — answered 2026-09-26, see §5.1.
4. ~~Tool modes list and names~~ — answered 2026-09-25, see §4.1.
5. ~~Plot size, number of bases per player/group, protection rules in co-op (A4)~~ —
   answered 2026-09-27, see §7.1.
6. Which creature species are catchable in the Alpha; field abilities per
   species (A7).
7. Audio shortlist: first music moods/tracks and CC0 sources to review (A8).
8. Minimum target hardware for Windows/macOS (A9).
9. Licence of the Desktop tile pack used in the world (A9 blocker if not
   commercial).
10. ~~Whether the fine terrain should also refine the natural generator
    output~~ — answered 2026-09-24: yes (option B), see §3.1.
11. ~~The Ancients / eight forces~~ — answered 2026-09-26, see §14.
12. ~~Which Ancient teasers go into the Playtest~~ — answered 2026-09-26:
    **all of §14.3** (A3 remnant signature + tier-1 line + trace props, A6
    element-core name, A7 Moosling hint, A8 ambience cue, A9 store text).
    The A3 teaser is built as its own step after A3 is merged.
13. ~~A3 fusion: recipes for the new element ingredients earth and water~~ —
    answered 2026-09-26: sand + earth → stone, clay + earth → brick, earth +
    water → clay, snow + water → ice (all 2 → 1, see §5.1).
14. ~~Display names of flame/frost~~ — answered 2026-09-26: keep
    **"Flamme"/"Frost"** (ids stay).
15. QOL details (§15), ask when the item is built. ~~Undo depth and what
    blocks an undo; pipette binding on pad; which chests feed building and
    their order against the matter memory; quick-store minimum~~ — answered
    2026-09-28, see §15.1. Open: map look (mockup), pin kinds and limit; how
    strong the discovery-book hints are; bug-report destination and consent
    text.
16. Visual finish (§16). ~~Before or after the Playtest~~ — answered
    2026-09-28: before the A9 Playtest release. Answered 2026-09-29:
    ~~lightning gameplay effects~~ yes, all proposed ones (W7);
    ~~storm frequency~~ often, more often at special events and times (W1);
    ~~further weather states~~ yes, fog and snow (W8); ~~transition motif~~
    rift, one unified style (16.8); ~~region names~~ yes (U6);
    ~~seasons~~ no (T7 dropped); ~~planar reflections~~ depends, decided once
    R1 + R2 run (R3). Ask at phase start: which tier-1/2 items to prototype
    first; engine glow or the stepped pixel halo; a separate moon light
    direction (night shadows fall differently); whether sky events and the
    giant shadow are Ancient teasers (§14.3) or come later; staying on the
    Compatibility renderer (recommended: yes); which events and times raise
    the storm rate; W7 details (damage to players and creatures, fire,
    strikes on protected plots, the rare material and its uses); where snow
    falls; who names the regions and how. ~~When W7 is built~~ — answered
    2026-09-29: with the storm in this last phase. (Number 15 is taken by
    the QOL details on the A4.5/A5.5 branches.)

17. Avatars (§17). ~~When; costume technique; which forms; unlock; crack
    colours; Aurelion's shadow mobs; movement passives; effects look~~ —
    answered 2026-09-29, see §17.6. ~~Nerevyth's replacement for the
    stamina passive~~ — momentum (§17.6). Open at build time: duration,
    cooldown, key, shrines and barriers, balance, invisibility in co-op.
18. Dämmerkodex integration (§15.2), ask at A7 start: the key that opens
    the book; pausing in single player; page sounds (A8); English texts.
19. Work planned "after the Playtest" (the full resonance system §14.4,
    the avatars §17): between the closed Playtest and the alpha release, or
    after the alpha release (user 2026-09-30: the alpha release follows the
    closed Playtest)? Ask when it is reached.

## 14. The Ancients (user decisions 2026-09-26)

Canon: [domains/narrative-and-cultures/ancients.md](../domains/narrative-and-cultures/ancients.md)
(eight Ancients, eight forces, resonance loop, three-tier lore, deliberately
open questions). Models: `art/blender/ancients/` (Git LFS).

### 14.1 Decisions

| Topic | Decision |
|---|---|
| Element palette v2 | **Light and Shadow removed**, **Storm becomes Water**, **Earth and Water added**. Base (terrestrial, selectable): nature, earth, water, flame, frost. Special (celestial, evolution only): sun, moon, star |
| Rarity | Sun, Moon and Star are **all extremely rare**, bound to lore (Slime spawns: 0.9 % celestial instead of 6 %) |
| Matrix | **Rebuilt** (ElementMatrix v2): each terrestrial element beats two and yields to two; sun > moon > star > sun; first pass, balanced in A6 |
| Ancients in the Alpha | **Teaser only**; the full resonance system is documented here and built after the Playtest |
| Moosling | Fragment of Sylvaroth; always nature (the former rare moon/star Moosling variants are gone) |
| Models | **Git LFS**; built **last** in the Blender queue, after the animals and props |

### 14.2 Done in the palette-v2 pass (branch `feature/ancients-elements`)

`Entity.BASE_ELEMENTS`/`SPECIAL_ELEMENTS`/`ELEMENT_TINTS`/`LEGACY_ELEMENTS`,
`ElementMatrix` v2, `RiftFx.STYLES` (water and earth slashes), world-menu
element choice with new texts, `ui.json`, player particle drift, Slime and
Moosling spawn elements, save migration (`SaveSchema.migrate_elements`),
`AncientRegistry` (static canon, no Entities), tests and domain docs.

### 14.3 Alpha teasers (confirmed by the user 2026-09-26, §13.12)

A3 teaser state (2026-09-26): **built** — rift remnants carry the signature
(colour + glyph) of the terrestrial Ancient of their biome; taking one shows
a lore card with the next of three approved tier-1 lines
([ancient-teaser-lines.md](../domains/narrative-and-cultures/ancient-teaser-lines.md)),
stored per player (readable collection with A7). Trace props: placement
built, art requested from the Blender pipeline
([ancient-traces-brief.md](../domains/narrative-and-cultures/ancient-traces-brief.md));
they stay invisible until the art exists.

| Phase | Teaser |
|---|---|
| A3 | Rift remnants carry the **force signature** of one Ancient (colour/glyph) and, when taken, show a **tier-1 line** (folk belief) about it; rare **trace props** as world finds (giant root, footprint in stone, frozen ruin shard, meteorite shard) |
| A6 | The element core in the energy tree names the player's force and its Ancient (tier-1 wording only) |
| A7 | The Moosling's Dämmerkodex entry hints at "something very old" in it; the Moosling reacts to Sylvaroth traces (looks up, stops) |
| A8 | A short silence/ambience cue near traces |
| A9 | Store/playtest text mentions the Ancients as a mystery only |

No Ancient appears in full in the Playtest; no manifestation, no resonance
values, no dungeons.

### 14.4 After the Playtest (documented, not scheduled)

1. **Resonance manager**: per region a resonance value 0.0–1.0 per force,
   changed by player actions (restore a grove, clean a river, seal a moon
   rift), persisted in the world; authority-validated like terrain edits.
2. **Traces → observation → resonance → world reaction → manifestation →
   insight** as the loop; manifestations subtle (antler glimpse, silence).
3. **World generation** biased by resonance signatures and cross-force
   combinations (nature+water lush forest, nature+moon bioluminescence,
   earth+star crystal monoliths, flame+earth volcanic rifts, frost+water
   frozen cascades, sun+nature growth, moon+water dream waters).
4. **Dungeons** as resonance remnants (caves layer): growing root network,
   living mountain, shifting waterways, heating/cooling chambers, preserved
   ruin, night-changing rooms, non-euclidean star rooms.
5. **Fragment creatures** for further forces (never mini-bosses); Glutkäfer,
   Eisschnepfe and Kiesel-Molch moved into the Alpha (user 2026-09-29, §8.1).
6. **Consequences**: supporting one force can harm another (floods, blocked
   paths); no morality system.
7. **Three-tier lore** content; tier 3 stays open.
8. The **eight Ancient models** through the Blender pipeline (last in the queue).
9. **Avatars**: the player's temporary resonance form of an Ancient (costume,
   crack colour, aura, signature skill), §17.

## 15. Quality-of-life features (user decisions 2026-09-28)

Proposed from a code inventory plus genre research (Terraria block swap and
ruler, Enshrouded/Valheim crafting from nearby chests, Core Keeper map
markers, accessibility practice) and chosen by the user. Fitted to the
no-inventory design (§5): nothing here brings back items, slots or stacks.
Details are asked when an item is built (§13.15).

| Feature | What | Phase |
|---|---|---|
| Undo / redo | Ctrl+Z / Ctrl+Y for the player's own last strokes and piece placements (material and energy come back); an undo is an **intent** through the authorities, refused when someone else built over the area since | A4.5 (co-op safe over the network in A5) |
| Pipette | Middle click on a column, plate or piece picks its material, piece or template and height | A4.5 |
| Material swap | Re-material existing columns/plates in place without dissolving and rebuilding; the old material is refunded 1:1 | A4.5 |
| Dimensions, grid, range | Live width × depth × steps at the lasso; toggleable 0.5 m grid near the cursor; a subtle range ring when aiming out of reach (today only a silent `range` refusal) | A4.5 |
| Chests feed building | Chests on the player's own plot (trusted) count as a source for building and fusion | A4.5 |
| Quick-store | "Store all except a minimum" in the chest panel; store into nearby chests | A4.5 |
| Real pause | Single player: the world (clock, mobs, echo decay) stops while the menu is open; in co-op it keeps running | A4.5 |
| Sleep skips the night | Already decided in §7.2 (bed, co-op: all players) | A4.5 (co-op rule verified in A5) |
| Map + markers | Explored chunks, core, echo, own pins, co-op players | A5.5 |
| Compass | Arrow to the own core and to the own matter echo (it decays after a day) | A5.5 |
| Discovery book | Found materials, recipes, shapes and lore cards with hints towards the undiscovered; **combined with the bestiary** (user). Named **Dämmerkodex** (EN "Dusk Codex", user 2026-09-29): an animated book as its own menu with contents and coloured chapter tabs; decisions, review state and the A7 integration in §15.2 | A7 |
| Bug-report key | Screenshot + log + save + short text for the Steam Playtest | A9 |
| Accessibility | UI scale and text size as settings; elements readable without colour (symbols/patterns, colour-blind mode); toggle instead of hold (radial, fusion); screen shake/flash off; controller rebinding; separate volume sliders (with the A8 buses) | A9 (volume sliders with A8) |

Declined: photo mode. Not chosen for now: blueprints (copy/paste building),
co-op ping, recall to the core.

### 15.1 A4.5 QOL details (user, 2026-09-28, §13.15)

| Item | Decision |
|---|---|
| Undo / redo | **20 steps per player, for the session** (not saved); one tool action (a stroke with its terrain, plate and cut parts, a placement, a removal) is one step; refused without partial changes when **someone changed or built over the area since**, or the material or energy to reverse it is missing (message); a step that took a **rift remnant or shape splinter stays** (the find was taken). Keys: **Ctrl+Z / Ctrl+Y** by key label (macOS also Cmd), pad **LB held + d-pad left/right**; pad LB alone rotates a piece **on release**, only when no LB chord was pressed |
| Pipette | **Middle click**, pad **LB held + Y** (Y alone stays sit). A piece: piece + rotation. A plate: material, its thickness as the stroke height, soft/hard. A terrain column: material of its top step, soft/hard, height = **built height above the natural ground** (unbuilt or dug columns keep the height); plates and columns switch to the Shape stroke with the current template |
| Material swap | Own template **"swap"** in the radial (Shape mode): the lasso turns the **top N steps** (tool height) of the columns and plates under it into the chosen material; the old steps come back 1:1 (natural ground counted like dissolving), **no energy**; as far as the material goes |
| Dimensions, grid, range | Live width × depth and height next to the crystal while drawing; **N** (pad **Back held 0.5 s**; a short Back stays the fusion panel) toggles fine 0.5 m grid lines in a **7 × 7** square around the cursor; out of reach a **thin stepped 10 m ring** around the player and a **grey crystal** |
| Focus crystal | No longer on the pointer (the pointer may be hidden later): it floats **centred over the selected 0.5 m cell** (mouse and pad) |
| Chests feed building | **All chests on the plot the player stands on** (own or trusted; not villages) feed building and fusion; the **matter memory pays first, then the chests nearest first**; cost displays count both; storing into a chest takes from the memory only |
| Quick-store | Two sockets on the chest lid: **keep 20** of every material in the memory and store the rest into this chest, or into the chests **within 12 m on the same plot**, a material into a chest that already holds it first |
| Real pause | Single player: **only the pause menu** (Esc / Start) stops the world (clock, mobs, echo decay, streaming); chest, core and fusion panels keep it running; with a network peer (co-op) nothing pauses |

### 15.2 Dämmerkodex (discovery book + bestiary, user 2026-09-29)

The A7 discovery book, combined with the bestiary and renamed by the user.
Built as a Blender pixel-pipeline artefact on `feature/dusk-codex` for
review; **not integrated**. Pipeline, files and checks:
[docs/pipeline/README.md](../../docs/pipeline/README.md) "Dämmerkodex";
references `art/references/inspo/codex/`.

| Topic | Decision |
|---|---|
| Name | **Dämmerkodex** (EN "Dusk Codex"); "Bestiarium" alone no longer fits |
| Presentation | an animated 3D book rendered to pixel frames, orthographic from the South at **70°**, open ~380×256 native px at **2×**, as **its own full menu** with everything else hidden |
| Look | rift artefact in the Duskroot style: navy leather, bronze caps and clasp, a rift crystal in a bronze medallion, **glowing energy-charged rift cracks** ending in crystal shards, tooled roots, stitched seam, breathing runes; parchment pages with gilt edges; navy outline, C+ tones |
| Clips | open, close, turn forward / back (**sanft**, 7 × 100 ms), fast flip both ways (also sanft), idle (lively: cracks and runes breathe, energy pixels rise, ribbon sways, a page corner lifts) |
| Chapters | contents page and **coloured tabs** on both page blocks, each on the side its chapter lies on, in this order: Chronik, Wesen, Gefährten, Materialien & Fusionen, Bauformen, Elemente, Zauber, Orte & Spuren, Uralte & Lore, **Avatare last**; the closed book shows all tabs |
| Tabs in motion | a tab whose chapter a turn or flip crosses **travels with the page**, the front half's tabs travel with the cover while the book opens or closes, all **in perspective** |
| Pages | cards filling the pages, detailed like a **Pokédex**: a spread per being (profile: number, name, portrait, the eight elements, hearts, level, stats, kind; details: variants, home, size, nature, element rule, lore, sightings / catches); important entries such as the **Ancients take several pages of longer text** (profile, folk belief, traces, the sealed avatar bond) |
| Script | everything readable in an own 5×7 pixel font; **runes only for the undiscovered** (names, unfound lines) as a gimmick, with a hint |
| Elements | an element-matrix page after the user's circle reference, **subtly animated**; relations and colours read from `ElementMatrix` / `Entity` |
| Scaling | **data-driven, no hardcoding**: an entry is one JSON file (`entries/<chapter>/<id>.json`), the Ancients come from `AncientRegistry` and `ui.json`, the player's findings live apart (the save); contents, page numbers, chapter starts and tabs follow by themselves |
| Localization (user 2026-09-29) | **the whole book in German and English**, and it must localize **automatically for every kind of entry** (scalability): every reader-facing text is `{"de", "en"}` or a `ui.json` key, the book's own labels live in `strings.json`, and the build **fails** when any entry of any layout lacks a language (`codex_data._localized`). One build per language (`DUSK_CODEX_LANG`) |
| Concealed Ancients (user 2026-09-29) | an undiscovered Ancient's card shows **only runes and question marks**, no placeholder portrait; the one readable line is a fragment the player already knows (e.g. "Fragment: Moosling") |

**Integration in A7** (ask the open points at phase start):

1. Runtime export of the frames with their maps (UV, tabs, glow) into
   `game/assets/runtime/ui/dusk_codex/v1/` with provenance hashes; a dated
   backup and the integration gates of AGENTS.md apply.
2. A menu scene: the book at 2× native scale, everything else hidden; the
   game draws each page at runtime (pixel font, the entry's layout) into a
   page texture and maps it through the frames' UV maps with the C+ tone
   table, as the review player does; carried tabs from the clips' tab paths.
3. The entry data moves to game data (the same JSON), findings into the
   per-player save (personal in co-op, serialisable, host-validated like the
   A3 lore cards); hooks: A3 lore cards and shape / material discovery, A7
   seen / caught / defeated, Ancient lines and traces, the element circle.
   **Localization is automatic for every kind of entry** (user 2026-09-29):
   the runtime page renderer resolves every text through the game's language
   setting, new entry kinds and layouts get their texts in all languages by
   the same rule, and the export/import check rejects an entry that lacks a
   language, so the book scales without per-entry localization work.
4. Input: open / close, turn, fast flip, chapter jump by tab, with mouse and
   controller.

Open for A7 (§13.18): the key that opens the book; whether it pauses single
player (co-op never pauses); page sounds (A8); how strong the hints are
(§13.15).

English creature names (user 2026-09-30): Slime, Moosling, Threadfox
(Fadenfuchs), Frost Snipe (Eisschnepfe), Ember Beetle (Glutkäfer), Pebble Newt
(Kiesel-Molch). The invented teaser placeholders "Eisklang" and "Sandecho" are
removed (the Eisschnepfe is the real frost being).

## 16. Visual finish (user decision 2026-09-28)

Scheduled **last** (user, 2026-09-28): this phase starts only when the game
stands and the visual finish is the only thing missing. Nothing below is built
earlier, and nothing may be added before as a stopgap (see
[post-processing.md](../domains/art-and-presentation/post-processing.md)).
It runs **before the A9 Playtest release** (user, 2026-09-28), so the
Playtest build carries it. Open points: §13.16.

Goal: a mystical world with character, not a generic RPG sandbox. In the
spirit of the Ancients' guiding sentence (§14: *"it was here the whole time"*)
the light makes the world feel old, alive and inhabited by forces: **air**
(mist, haze, light shafts), **transitions** (dusk carries the game's name) and
**light that comes from the world itself**.

### 16.1 Frame

Binding rules from post-processing.md: real post-processing, never a UI
overlay; HUD and text stay outside and crisp; pixel art stays pixel-exact;
asset palettes survive (`tools/blender_pixel/compare.py` before/after); light
and world shaders first, a global grade last and restrained; every parameter
is a user decision; performance is measured in the final test before the
alpha release (§11), never bought with image quality.

Renderer support (Godot 4.6 Compatibility, checked against the 4.6 docs on
2026-09-28; re-check at phase start):

| Available | Not available |
|---|---|
| Tonemap; adjustments + colour-correction LUT; depth and height fog; glow (simplified: no levels, blend mode or map); SSAO (simplified, new in 4.6: radius + intensity only); custom full-screen passes via a camera-attached quad with `hint_screen_texture` / `hint_depth_texture` (HUD CanvasLayers stay outside by construction) | Volumetric fog, SSIL, SDFGI, SSR, depth-of-field/tilt-shift blur, auto exposure, `CompositorEffect` |

Light budget: at most 8 omni + 8 spot lights per mesh (Rendering > Limits >
OpenGL), so many world lights need a pool.

Baseline 2026-09-28 (re-inventory at phase start): the `Environment` has a
background colour, colour ambient and linear tonemap only; one
`DirectionalLight3D` is sun and moon, lerped between two states by
`TimeSystem.night_factor`; hard stepped shadows with `SpriteSunShadow` +
`ContactShadow`; the only local light is the player's rift night light; every
glow is an additive shader effect (nothing blooms); night fireflies/wisps in
`WindParticles`; weather `cloudy` has no visual, `rain` is drop particles only;
three unlinked wind concepts, and `wind_strength` in
`world_prop_wind.gdshader` is never set.

### 16.2 Tier 1: biggest mood gain, cheap

1. **Dusk as the signature.** Time-of-day keyframes (dawn, day, golden hour,
   blue hour, night) for light colour, ambient, background and fog replace the
   two-state lerp; the moon gets its own direction and arc. The authoritative
   clock (`world.state.minute`) stays the only time source.
2. **Ground mist and haze.** Height fog for depth plus stylised mist layers
   (noise quads, dithered edges, depth fade) that gather in hollows between
   terraces and over water, strongest at dawn and night.
3. **Cloud shadows.** A drifting world-space noise sampled in the terrain,
   sprite and prop lighting (one global shader uniform); gives weather
   `cloudy` its look.
4. **Bioluminescence.** Glowing fungi, moss, crystal veins and Ancient traces
   as real lights (no shadows) plus emissive pixels, coloured from palette v2.
   A light pool keeps the nearest N lights real and the rest emissive only.
   Night becomes islands of light.

### 16.3 Tier 2: signature effects

5. **Light shafts** through canopies and at Ancient places (mesh god rays:
   noise, stepped alpha, dust inside). Screen-space rays do not fit: the sun is
   never on screen in the iso view.
6. **Real glow only for magic** (rift, element cracks, fireflies, crystals):
   engine glow with a high threshold, or the existing stepped pixel halo
   extended (§13.16).
7. **One shared wind** (global shader uniform: direction, strength, gusts)
   for props, particles, mist, cloud shadows and water, with visible gusts
   crossing the land. Replaces the unlinked wind concepts and the dead
   `wind_strength`.
8. **Stepped falloffs + ordered dithering** for every soft gradient (mist,
   light radii, cones, glow edges): 3–5 bands with Bayer dither, like the
   3-tone lake shader, so atmosphere stays pixel art.
9. **SSAO** for contact darkness in terrace joints, walls and roots; check
   the look against the hard pixel shadows (its cost goes into the final
   performance test, §11).
10. **One-pixel rim light at night** on the side facing the moon or a rift
    light, in the shared sprite lighting include; creatures stay readable.

### 16.4 Tier 3: moments with character (lore-bound ideas, each needs the user)

11. **Biome light character:** frost clear and cold with diamond dust; forest
    green-gold light and spores; wetland haze and wisps; flame heat shimmer
    (offsets in whole pixels) and embers.
12. **Rare sky events** for the celestial Ancients (sun/moon/star): a pale
    moon, star fall, an eclipse, a giant shadow crossing the land (reuses the
    cloud shadows). Must respect §14 (the Alpha only teases).
13. **The world answers the rift tool:** a short real light pulse on
    dissolve; traces glow on.

The sky mirror moved to 16.6 (R2), the after-rain mood to 16.5 (W6).

### 16.5 Weather and thunderstorms (user request 2026-09-29)

Today `Weather.for_day` picks `clear`, `cloudy` or `rain` per day from the
seed (the save schema accepts exactly these three); `rain` is 70 drop
particles, hidden indoors.

- **W1 Thunderstorm as its own weather state** (`storm`): authority-side like
  the others, deterministic from seed and day, persisted; the save schema
  gains the value and old saves stay valid. A storm builds up and passes:
  the front arrives (wind rises, cloud cover closes, light drops), the peak
  (heavy rain, lightning), the tail (distant flicker, rain eases, mist
  rises). Phases derive from the authoritative minute, so every co-op client
  sees the same storm. Storms come **often**, and **more often at special
  events and times** (user 2026-09-29; which ones is open, §13.16).
- **W2 Darkening sky.** The iso camera hardly sees the sky, so the world
  carries it: cloud shadows close to full cover, sun/moon and ambient energy
  drop, colours shift to slate and green-grey, background and fog darken, and
  the sky mirror (R2) shows heavy, fast clouds. Readability floor as at
  night: the world never goes black.
- **W3 Lightning.** Far strikes are sheet lightning: the clouds in the sky
  mirror and the ambient light flicker for 2–3 frames, no bolt. Near strikes
  draw a pixel bolt (stepped, branching, 2–4 frames, then a dithered
  after-image) and a 1–2 frame light burst: the directional light turns
  white-blue, a strong omni light sits at the strike point, and every sprite
  shadow snaps away from the strike for that moment. Strikes are
  deterministic (seed + minute) or a host event, so all players see the same
  strike at the same time. Photosensitivity: no full-screen white flash (the
  burst is world light, not an overlay), at most three flashes per second
  (WCAG 2.3.1), and the A9 accessibility toggle "flash off" (§15) reduces
  bursts to a soft light change.
- **W4 Thunder feel.** Thunder follows the flash with the distance delay
  (~343 m/s: near strikes crack at once, far ones rumble seconds later);
  sound in A8 (§9). Near strikes add a short camera rumble in whole pixels
  (respects "screen shake off") and a wind gust that jolts props and
  particles.
- **W5 Rain done properly.** Rain slants with the shared wind (7), splashes
  pixels on the ground and rings on water, and moves across the land as
  darker dithered rain curtains; indoors it stays audible and lightning lights
  up doors and windows.
- **W6 After the rain.** The ground is darker and glossy, puddles fill hollows
  and dry over time, mist rises.
- **W7 Lightning changes the world** (user 2026-09-29: yes, all proposed
  effects). Strikes hit terrain and trees, leave charred ground and can
  leave a rare material such as fulgurite (storm glass). Because strikes now
  change the world, the host decides them: they run through the existing
  edit-intent authority (A1) and the material registry (A3), never a
  parallel system, and persist like any edit. Storm stays no element
  (palette v2, §14). Built together with the storm in this phase, not
  earlier (user 2026-09-29). Details are open (§13.16).
- **W8 Fog and snow** as further weather states (user 2026-09-29): fog
  mornings through the height fog and mist layers (2), snow with snow cover
  (T3) and trails (T2). Weather only, no seasons (T7).

### 16.6 Reflections in the pixel style

The Compatibility renderer has no SSR; `ReflectionProbe` exists in 4.6 but
reflects a cube map, not pixel-exact sprites. Reflections therefore follow
classic pixel art:

- **R1 Mirror twins for sprites.** The player, creatures and props near water
  get a flipped twin below the surface (same idea as the `SpriteSunShadow`
  twin), clipped to the water, tinted and darkened by it and broken by ripple
  offsets in whole pixels; only near visible water (budget).
- **R2 Sky mirror.** A stylised sky layer (clouds, stars, moon, aurora, storm
  clouds and lightning, shooting stars) sampled by the water shaders: water
  is the window to a sky the camera never shows.
- **R3 Terrain and structure reflections** (optional, larger lakes): a
  low-resolution planar reflection camera (SubViewport at game pixel size,
  nearest filter), only if R1 + R2 are not enough and only after measuring.
  The user decides once R1 + R2 run in the game ("depends", 2026-09-29).
- **R4 Wet reflections.** Puddles and wet ground mirror lamps, rift glow and
  lightning as short stepped streaks (extends `terrain_puddle.gdshader`);
  ice mirrors dimmer and dithered.
- **R5 Glints.** Crystals, ice, wet stone and the rift core catch the sun or
  moon with a stepped pixel glint that moves with the light.
- **R6 Water interaction.** Ring ripples where the player and creatures wade,
  rain rings, stepped shoreline foam.

### 16.7 Terrain surfaces

- **T1 Stepped ambient occlusion from the level field.** The contour mesher
  already knows terrace joints and hollows; 2–3 AO steps baked into vertex
  colours on rebuild (worker thread). Cheaper and more pixel-consistent than
  SSAO (9); compare both and keep one.
- **T2 Trails.** Footprints and trails in snow, sand and mud (stepped decals
  that fade); the standing grass cover bends where someone walks.
- **T3 Snow and frost.** Snow settles on terrace and prop tops during snow and
  melts again; frost rims plants on frost nights.
- **T4 Worked ground remembers.** Dug or dissolved ground starts darker and
  moist and weathers into the biome colour; built surfaces age subtly (moss
  in the joints over days).
- **T5 Water edges.** Stepped animated caustics on shallow ground, depth
  bands, a wet dark rim along shores.
- **T6 Height haze.** Lower terraces read slightly hazier than the plateau
  the player stands on (aerial perspective through the height fog, 2).
- ~~**T7 Seasons**~~ — dropped (user 2026-09-29): no seasonal visuals.

### 16.8 Transitions and UI motion

Transitions are UI effects on their own layer that run only while the
transition plays; afterwards the image is untouched (no screen filter by the
back door).

**One rift style for every transition** (user 2026-09-29): U1–U3 and the
cutaway wipe in U7 share one transition system with one rift look (palette,
dither pattern, edge shape, timing, sound cue); no per-screen variants.

- **U1 Scene transitions** (title → loading → world, back to the title, world
  switch): a rift opens from the player (or the screen centre) as a dithered
  pixel wipe, instead of a hard cut or a soft black fade.
- **U2 Sleep and wake** (bed, A4.5): the rift wipe closes into a dithered
  night with a few stars, time lapses visibly (light sweeps over the land),
  wake-up at dawn.
- **U3 Respawn.** The rift pulls the player back: dissolve into rift pixels,
  reassembly at the bed or core.
- **U4 Pause, menus and map.** The world behind is dimmed and desaturated
  through the real post pass (world only, HUD crisp), in steps instead of an
  alpha fade; the map overlay (A5.5, T3) uses the same look.
- **U5 HUD motion.** Panels move and fade in whole pixels with stepped easing
  (no sub-pixel smear); gains, losses and element feedback flicker in palette
  colours; one shared tween helper, not one per panel.
- **U6 Region entry.** Crossing into another biome crossfades its light
  character (11) over a few seconds; the first visit shows a short, quiet
  region name (user 2026-09-29: yes; who names them and how is open).
- **U7 Inside and outside.** Entering a house crossfades to warm interior
  light, the cutaway opens with a dithered wipe instead of popping, and lit
  windows glow outward at night.
- **U8 Pixel-stable camera.** Check for pixel creep and shimmer while the
  camera moves (texel-grid snap plus a screen-space offset, as in the
  David Holland/t3ssel8r technique); every effect above looks cheaper on a
  shimmering world.

### 16.9 Final grade and what stays out

Last step: a restrained colour grade per time of day (`Environment`
adjustment LUT), only once 16.2–16.8 carry the mood. Stays out, because it
reads generic or breaks the pixel art: chromatic aberration, lens flares,
depth of field/tilt-shift, film grain on sprites, global darkening overlays,
full-screen white flashes, blur filters.

### 16.10 Order and exit criteria

Suggested order: dusk + moon → mist, cloud shadows, shared wind → weather
and storms (W1–W8, built on those three) → sky mirror and reflections →
bioluminescence + light pool → light shafts + glow → terrain surfaces →
transitions and UI motion (U1–U8, can run in parallel once the post pass
exists) → final grade; tier-3 items as the user picks them.

Exit: captures of every biome at dawn, day, golden hour, blue hour and night,
plus a storm, reviewed by the user; `compare.py` palette check before/after
for every pipeline asset; HUD crisp above every effect; the densest scene
(lights, particles, mist, storm) goes into the final performance test (§11);
lightning
never exceeds three flashes per second and honours "flash off";
multiplayer-safe (presentation only reads authoritative time and weather; the
same strike on every co-op client); lightning edits (W7) are host-decided,
persist through save/load and respect the protection rules.

References (research 2026-09-28): Godot 4.6 *Environment and
post-processing* docs; David Holland, *3D Pixel Art Rendering* (Godot: cloud
shadows, volumetrics, grain/vignette); t3ssel8r-style pixel 3D; *Sea of Stars*
(dynamic light on pixel art, eclipses); *Octopath Traveler* HD-2D (bloom, fog,
vignette; its depth of field is often switched off by players); LUT-based
day/night grading. Added 2026-09-29: WCAG 2.3.1 (three flashes or below
threshold) for lightning; Godot 4.6 `ReflectionProbe` support in
Compatibility.

## 17. Avatars — resonance forms of the Ancients (user briefing 2026-09-29)

Source: the user's briefing "Kanonische Mythologie, Ancient-Avatare &
Skill-Tree-Synergie" (2026-09-29) and the costume reference
`art/references/inspo/avatars/avatar_costumes_8_forces.png` (the player
figure eight times: nature, earth, water, flame, frost, sun, moon, star).
**Status: documented, built after the Playtest** (user 2026-09-29, §17.6);
the Alpha shows the sealed bond in the Dämmerkodex. Remaining open points:
§17.5. Canon of the forces and Ancients: §14 and
[ancients.md](../domains/narrative-and-cultures/ancients.md).

### 17.1 Principle

- The player figure (Rifthollow: compact dark body, face, glowing rift
  cracks) always stays the same. An avatar is a **temporary resonance state**
  (about 20–30 s) with one Ancient's force.
- A form changes three things: the **crack colour** (blended in and out
  smoothly), a light **costume** on head and shoulders, and an elemental
  **aura** of particles; while it lasts the player has the form's
  **passive** and its **signature skill**.
- Avatars are the "bonds with the Ancients" of the Dämmerkodex: its last
  chapter "Avatare" and each Ancient's sealed "Avatar-Bund" page (§15.2).

### 17.2 The eight forms

Fragment creatures as named in the briefing (the Moosling is canon, §8;
the others are the briefing's names for the post-Playtest fragments, §14.4.5).

| Force · Ancient | Fragment creature | Crack colour (briefing; the game's tints win, §17.6) | Costume (reference) | Passive (aura) | Signature skill | Effects (briefing) |
|---|---|---|---|---|---|---|
| Nature · Sylvaroth | Moosling (passive) | `#2ECC71` | twig antlers with leaves, moss / leaf collar | Life pulse: steady health regeneration for the player and allies | Thorn weave: roots break from the ground, hold and wound | subsurface glow, tendril particles |
| Earth · Gaiathyr | Kiesel-Molch (neutral, defensive) | `#F39C12` | basalt shoulders, pebble fist plates | Tectonic mass: super armour (no knockback), +40 % armour | Granite break: heavy ram with a rock shock wave | screen shake, ground crack decal, dust burst |
| Water · Nerevyth | Gezeiten-Fragment | `#00BCD4` | fin ears, wave scarf, dripping drops | Eternal current: glides over swamp; **momentum** (user, replaces the briefing's stamina passive; the game has no stamina or roll): sprinting builds up speed steadily (up to +35 %, first value, balanced in A6), turns keep the momentum, jumps out of a sprint carry further | Tide whip: pulls enemies in, douses burning status and fire mobs | refraction water, splashes |
| Flame · Pyrathos | Glutkäfer (hostile, aggressive) | `#FF4500` | obsidian horns, flame hair | Ember trail: a burning trail; attacks set on fire (damage over time) | Magma eruption: 360° blast that throws enemies away | heat distortion, lava decals |
| Frost · Iskariel | Eisschnepfe (hostile, lurking hunter) | `#AEEEEE` | frost-crystal antlers, rime collar | Aura of stillness: enemies −30 % speed; silent steps | Frost lance: piercing ice spear that freezes | fresnel glow, ice shards |
| Sun · Aurelion | Solar-Fragment | `#FFD700` | golden feather crest, solar halo, feather shoulders | Solar corona: burns **night and rift creatures** passively and keeps them off (user; the briefing's shadow mobs no longer exist); full view distance | Solar flare: vertical light beam that blinds and burns | bloom, volumetric beam |
| Moon · Selunara | Mond-Fragment | `#9B59B6` | moth feelers, crescent, star veil | Veil of night: fully invisible while standing still | Crescent phasing: blink teleport, leaves a decoy mirror image | dither dissolve, ghost particles |
| Star · Astravae | Stern-Fragment | `#4B0082` | orbiting star shards | Zero gravity: −50 % gravity, high jumps, gliding | Singularity pulse: a vacuum pulls mobs in, then a nova | space-warp vortex |

### 17.3 Energy-tree synergy (briefing)

- The avatar system is a **multiplier**, not a rival of the energy tree
  (§6): the tree keeps the permanent values (damage, cooldowns, element
  affinity, …).
- One **resonance node per force** unlocks its form; higher levels of that
  force lengthen it: `duration = base_duration + element_level × 1.5 s`.
- Every avatar skill **inherits the character's multipliers** (points in
  area radius also widen Pyrathos' magma eruption).
- World hooks: **resonance shrines** and barriers that react to a form
  (a rock wall that answers the earth avatar).

### 17.4 Fitted to the binding project rules

The briefing's technical tasks assume a 3D-rigged player; Duskroots draws
sprites (binding presentation decision, AGENTS.md). Fit confirmed by the user 2026-09-29 (§17.6); the costume layer touches the
player's sprites, so building it needs the user's go (plan header):

| Briefing | In Duskroots |
|---|---|
| Costume as a Blender mesh on a `BoneAttachment3D` (`Head_Socket`, `Spine_Socket`), `.glb` export | Costume meshes built by script in Blender and parented to the **Rifthollow rig's** head / shoulder bones there; rendered through the pixel pipeline as a **separate overlay layer per clip and direction** (the body as holdout, so the costume sits behind or in front correctly), exported like the Rifthollow frames and played as a synced `AnimatedSprite3D` layer beside the existing glow overlay |
| `player_body.gdshader` with `crack_color` / `emission_strength` tweens | the player already tints its cracks by element (`player.gd`, ENTITY-002, white-glow shader): extend that path with a tweened avatar colour in the **game's element tints** (`Entity.ELEMENT_TINTS`, user); no second body shader |
| `enum AncientElement { NONE, NATURE, EARTH, WATER, FIRE, ICE, SUN, MOON, STAR }` | the existing element ids (`Entity.BASE_ELEMENTS` / `SPECIAL_ELEMENTS`: nature, earth, water, **flame**, **frost**, sun, moon, star) and `AncientRegistry`; no parallel enum |
| `SkillManager` autoload, `res://scripts/player/...`, `res://scenes/world/interactables/` | the A6 energy tree (§6) and the existing folders (`game/scripts/gameplay/`, `game/scripts/entities/`); new: an avatar resonance state (state, countdown, costume layer) and an avatar ability handler |
| GPUParticles3D, heat distortion, bloom, volumetric beam, screen shake | **a mix** (user): effects on the figure in the C+ pixel look (pipeline-rendered sprites, pixel-sized palette-bound particles like `RiftFx`), large effects (the solar beam, the singularity vortex, heat distortion) as engine shaders snapped to the pixel grid; no full-screen filter outside §16; screen shake honours the A9 "shake off" setting |
| — | multiplayer-ready: the form is an intent the host validates, its state (force, remaining time, cooldown) is serialisable and replicated; co-op clients see the same form |

### 17.5 Open points

1. At build time: base duration, cooldown, the key / button, the shrine and
   barrier set per force, balance against the energy tree (A6), how
   invisibility (Selunara) reads for co-op partners.

### 17.6 Decisions (user 2026-09-29, two question rounds)

| Topic | Decision |
|---|---|
| When | **after the Playtest**, with the full resonance system (§14.4); the Alpha shows the sealed avatar bond in the Dämmerkodex as a teaser |
| Costume technique | **overlay layer**: the costume is modelled in Blender on the Rifthollow rig and rendered as its own sprite layer per clip and direction, played in sync over the figure; the body is never re-rendered |
| Which forms | **all eight**, each unlocked by resonance with its Ancient, independent of the starting element; the celestial ones stay hard through their rarity |
| Unlock | **bond + node**: first the resonance / bond with the Ancient (its Dämmerkodex page opens), then the force's resonance node in the energy tree |
| Crack colours | the **game's element tints** (`Entity.ELEMENT_TINTS`), one colour per force everywhere; not the briefing's hex values |
| Aurelion | the solar corona burns **night and rift creatures** and keeps them off (like the lamps' light) |
| Movement passives | **built as briefed**, even where they change movement and physics: Astravae's low gravity, high jumps and gliding, Nerevyth gliding over swamp, Selunara's invisibility while standing still (this is the user's explicit go for those movement changes) |
| Effects look | **mix**: pixel effects on the figure, large effects as engine shaders on the pixel grid |
| Nerevyth | the stamina passive becomes **momentum**: sprinting builds speed (up to +35 %), turns keep it, sprint jumps carry further; gliding over swamp stays |
