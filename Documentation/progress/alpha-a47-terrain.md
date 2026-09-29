# Alpha A4.7 — Terrain v6 (decisions, 2026-09-29)

Decisions: [alpha-plan §3.2](../alpha-plan.md#32-terrain-v6-decisions-user-2026-09-29--phase-a47);
scope and exit criteria: alpha-plan §11. A4.5 follow-ups decided in the same
session: alpha-plan §7.2 ("Follow-up decisions after the A4.5 build").

Status (2026-09-29): **decided, nothing built.** Work continues on
`claude/inspiring-sammet-6288ba` (A4.5 branch pulled in, A4.5 merge into
`main` approved by the user). Order: A4.5 follow-ups first, then the A4.7
spike.

## Starting point in the code (checked 2026-09-29)

- `TerracedWorldGenerator` (v5, `CONTRACT r5-terrace-v5`): height =
  continent fBm (1/800, ×6 m) + detail fBm (1/160, ×4.5 m) + 2.2 m; 2 m bands
  with a plateau curve (`PLATEAU 3.5`) quantised to 0.25 m steps; one-cell
  spikes despeckled. 80k samples: max natural edge 1.25 m.
- Climate biomes in `climate()`: snow (h > 8.5 m or cold), stone (h > 5.5 m),
  desert, swamp, forest, grass, grove; magic is not generated.
- Water: lakes below 0 m (shore = cell grid, ice in snow), rounded ponds and
  puddles per chunk; the A1 flooding rule (generator lakes only).
- Natural rock forms: `natural_plates.gd` (A4.5), ~1 per 60 × 60 m, stone and
  snow ×2, rare floating islands.
- Ground cover: `ground_cover_field.gd` on grass/grove/forest only.

## User references (2026-09-29)

`artifacts/a47-references/` (gitignored, local evidence):

| File | Used for |
|---|---|
| `ref_cliff_forest_user_2026-09-29.jpg`, `ref_cliff_plateau_user_2026-09-29.jpg` | Mountain/cliff generation and look: clean grass top, light scalloped rock lip, rounded rock bands and pillars, dark foot shade, cast shadow; clean transitions, nothing stacked |
| `ref_waterfall_bridge_user_2026-09-29.gif`, `ref_waterfall_stonecircle_user_2026-09-29.jpg` | Waterfalls adapted to Duskroot: stepped cascades over rock ledges, bright teal water, foam bands, glints, pool with lily pads/stones; round stone plaza |
| `ref_ruins_user_2026-09-29.jpg` | Ruins: broken grey stone walls, arched window openings, lone pillars, scattered blocks |

The user asked to research proven techniques where the approach is unclear
(e.g. how to render tall heightfield cliffs in this look without visible
stacking) before the spike.

## World start measurement (2026-09-29, carried over from A4.5)

Headless and windowed probes (a temporary script, removed afterwards):
start 3.2–4.0 s; worker time per chunk ~380 ms, of which the contour mesher
~340 ms (87 %); generate, borders, pools, ring, snapshot/hash and the
admission check together ~1 s for all 25 chunks. Only 3 chunks ran at once
(Godot's WorkerThreadPool gives low-priority tasks ~30 % of its threads); 8
high-priority workers kept the same throughput (~7–8 chunks/s, ~1.1 s per
chunk) and cost the main thread time, so the mesher does not scale across
threads (lock or allocation contention suspected; profile first). The first
~5 windowed frames take ~1.5 s together (shader compilation and first loads
suspected). Ground-cover builds now start at `READY` (`337395d1`).

## Open (ask when reached, do not decide)

- Relief numbers from the spike captures (cliff frequency, mountain share,
  way-up density), stream width/density, landmark frequency.
- Cliff wall look per biome and bare-ground look per biome (mockups).
- Biome variety (magic biome in the generator, grass variants) was not
  chosen this round; ground cover for the other biomes stays on the queue 4
  list.
