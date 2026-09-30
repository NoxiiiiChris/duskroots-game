# Fragment mobs — Glutkäfer, Eisschnepfe, Kiesel-Molch (2026-09-29/30)

Branch `feature/fragment-mobs` (worktree `.claude/worktrees/fragment-mobs`).
Decisions: [alpha-plan §8.1](../plan/creatures.md#81-fragment-mobs-user-2026-09-29);
brief with all user decisions (question rounds, build session, review):
[domains/entities/fragment-mobs-brief.md](../domains/entities/fragment-mobs-brief.md).

Status (2026-09-30): **WP1–WP8 merged into `main`** (fast-forward to
`8ae9bd6d`, on the user's word). The lava runs on the A4.7 water system; the
user approved it. Remaining work: [Open points](#open-points).

## Build state (2026-09-30)

| WP | Commit | State |
|---|---|---|
| 1 shared creature builder, reference cutter, model gate, look options | `d2437572` | built |
| — build-session decisions | `58889c8c` | recorded in the brief |
| 2 rigs, all 29 clips, style variants, three-mob preview page | `05588a62` | built (preview: `python3 tools/blender_pixel/compare.py --creatures glutkaefer,eisschnepfe,kieselmolch --name fragment_mobs`) |
| 3 buff/debuff system: host-authoritative `StatusEffects`, save schema 8, HUD effect icons, figure feedback, lava damage rules | `8f40fa15` | built |
| 4 ash fields biome, decal lava lakes | `1efd6559` | built (decal pools are the interim look, see open points) |
| 5 AIs (Glutkäfer, Eisschnepfe, Kiesel-Molch), `FragmentSpawner`, Basalt and three ingredients with fusion recipes, codex entries | `6c550ce8` | built |
| 6 v1 runtime export (`game/assets/runtime/creatures/<id>/v1`, `library.json` schema 2, provenance hashes), Godot imports, doubled walk strides, size check | `19661fad` | built |
| 7 individual sizes, ash ground look, calmer decal lava, code-check fixes, review capture | `419a6a01` | built |
| — merge of `main` (A4.7, A8): decal lava removed, Dämmerkodex DE+EN (`eisschnepfe.json`, English texts), ash kept | `d4eb0f1a` | merged |
| 8 lava rebuild on the stream system: lava springs, traces, lakes and falls, uneven ash ground, lava shader, embers, cracks at the lava rim, gameplay queries | commit "Fragment mobs WP8" | built, approved (user 2026-09-30) |

## Review decisions (user, 2026-09-29/30)

All of them are in the brief ("Review decisions"); the ones that shaped the
code:

- All 29 clips use the neutral pose style.
- The Eisschnepfe's flight feet move.
- Walk strides are doubled: Glutkäfer patrol 0.3 m/s and chase 0.43 m/s,
  Kiesel-Molch walk 0.5 m/s and ram 2 m/s.
- Stagger also blocks attacks.
- Natural plates wear the tone of their biome in all biomes.
- No generator version bump.
- Every creature has an individual size (0.85–1.2, elders up to 1.3). Health
  scales with size^1.5; damage, reach, burn and knockback scale linearly; drops
  scale; speeds stay.
- Ash ground: moss greyed, evenly spread glowing cracks.
- Lava is a second liquid of the A4.7 water system (user 2026-09-30: "look at
  how the water does it"; approved 2026-09-30):
  - `TerrainStreams` gives the ash fields their own springs (the highest
    inner-ash cell of 8 tries per 64 m region, chance 0.9). A lava trace
    stays on inner ash (all eight neighbours ash, so a rim of cracked ash
    surrounds it), runs at most 40 cells and always ends in a lava lake (a
    rounded basin of radius 2 cells, as shallow as a water basin so its rim
    mostly stays within a jump: user 2026-09-30). Ash constants, the uneven
    ground and the gameplay reading of lava live in `TerrainAsh`
    (`terrain_ash.gd`). Falls of 1 m and more get a plunge
    pool, as with water.
  - The generator sinks lava beds 2 steps (water 1) and adds uneven ash ground
    (mounds and hollows up to 1 m, faded in at the field's border).
  - `TerrainContourStream` draws lava into surface "lava"
    (`terrain_lava.gdshader`, darker and calmer liquid look, curtains glowing
    at falls). A lava trace's end never pours onto bare ground.
    `WaterfallSpray` throws embers at lava falls.
  - The ash cracks close into a dense, brighter net within 1 m of lava ("dense
    at the rim, loose elsewhere").
  - Frequency as built (about 55–70 lava streams with lakes within 640 m of
    the spawn for seeds 1–3); no lava within 48 m of the spawn; water streams
    end before the ash in a small basin (all user 2026-09-30).
  - Gameplay: `lava_at` burns within 0.1 m above the lava surface, `lava_cell`
    keeps burning creatures out, lava slows like a pond, a dug or filled cell
    holds no lava, and stream beds (water or lava) are no open ground for
    props and spawns.

## Verification (2026-09-29/30)

- All changed GDScript files pass Godot `--check-only`.
- Blender pipeline QA is green for every exported clip.
- UID check: 11,343 uids, no duplicates, every new PNG has its `.import`.
- Backup: `~/Desktop/Duskroot_Archive/2026-09-29_fragment_mobs_v1_export.zip`,
  sha256 `0c48f4ffcb5d21e55ca9e82e31af5209ead1e75f7c4268aca0f48b5c050bb32c`.
- Size check on the prop stage (`capture_prop_stage.gd -- fragments`), measured
  against target: Glutkäfer 0.75 m (0.76), Eisschnepfe 0.78 m (0.77),
  Kiesel-Molch 0.98 m (0.97).
- In-game review `game/tests/capture_fragment_review.gd` (seed 1): fragments
  spawn in their biomes with individual sizes; lava deals 25/s plus burn with
  the HUD icon; a flame hit on a Glutkäfer deals 0; a defeated Glutkäfer is
  removed, drops 3–5 basalt and returns after the respawn cooldown as a new
  generation.
- WP8 (2026-09-30): the review capture finds the lava lake and a lava fall
  through the lava traces (seed 1: lake at (-159, -27), 10 m fall at (77, 465));
  `lava_at` is true in the lake and false 1 m above it; 1 s in the lava takes
  health from 100 to 63.1 with the burn. Headless probe (seeds 1–3, 441
  regions): 56–71 lava traces, 5.5–5.8 cells mean, 5–9 falls of 2 m and more,
  about 175 ms for all traces. Codex cards build in German and English.
- Note: under heavy machine load (other sessions rendering) the world start can
  exceed its 10 s deadline and fall back to the bootstrap surface; on an idle
  machine it starts normally.

## Open points

- Codex texts approved by the user in German (2026-09-30); English from the
  TikTok session (Frost Snipe, Ember Beetle, Pebble Newt).
- Basalt and slag boulders come with the props queue (volcano/ash props).
- Ash cliffs show the mountain stone rock (no basalt rock set yet); ask with
  the props queue.
- Remove the old worktree `strange-mirzakhani-e6e4ff` (already in `main`),
  now that this branch is merged (user 2026-09-30). A worktree-isolated
  session cannot do it: the user runs `git worktree remove`.
- Merge order (user 2026-09-30): A4.7 → this branch (done) →
  `claude/gracious-chatterjee-b048ef` (creature_master split, built on this
  branch). That session was not running at the merge; tell it when it
  resumes: merge `main` in, pipeline files unchanged since its base `7d8c974d`.
- Wire the existing sounds (audio phase check, `Documentation/audio/sfx-backlog.md`):
  `sfx_cr_glut_*`, `sfx_cr_snipe_*`, `sfx_cr_newt_*`, `sfx_cr_drop_ingredient`,
  the status-effect sounds (`sfx_ply_burn_loop` and others) and the lava and
  volcano sounds (`sfx_wx_lava_*`, `sfx_amb_volcano_*`).
- `generated_world.gd` is 610 lines (600 on `main` before): split it with the
  A4.8 terrain session, which reworks it anyway.
- Performance: the lava traces cost about 175 ms for 441 regions (headless);
  world start and frame time with lava go into the one final performance test
  before the alpha release (user 2026-09-30: no performance checks during
  development).
