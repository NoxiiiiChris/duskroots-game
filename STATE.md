# Duskroots state — 2026-10-16

At most 60 lines. Order and status: `Documentation/alpha-plan.md`; older pages: `Project_Knowledge/project-state/history/2026-10-06/`.

## Release path

Closed Playtest A9 (private builds, Spring 2027), then the only performance
test, then the alpha release (Steam Playtest app, date open).

## Done and in `main`

- Phases A1 to A4.5 and A4.7 (terrain v6, closed 2026-09-30).
- Rifthollow: 31 clips plus the movement batch (wade, trudge, stagger,
  knockback, death, respawn, swim, the way through a rift); planned locomotion; runtime v6 (cast clips, hold walk, hand anchors).
- World contact for every actor: `ActorContact`, `Footfalls`, `WorldImpacts`, `BlowHold`.
- Locomotion rework, complete (2026-10-09): foundation, Moosling, Rifthollow, Fadenfuchs,
  Kiesel-Molch, Glutkäfer, Eisschnepfe, Slime (hops by a gait table, gel spit, v4;
  forms by element: sprout, magma, puddle, halo with a glow shader and real light).
- Ancients, test stage only: Sylvaroth and Gaiathyr complete.
- Fragment mobs with lava, audio system and sounds, Dämmerkodex review build.
- World props batch 1, bare-biome plants, volcanic and basalt sets, rock recolour,
  water plants; props answer bodies, wind, weather, with touch sounds (`sfx_prop_*`).
- Code graph; mode wheel concept (`tools/ui_concepts/`); setup of 2026-10-06 (lean
  `CLAUDE.md`, role agents, the `workflow-core` mod for model routing and usage).

## In progress

- A4.8: caves with discovery, the way through a rift, finds (placeholders), light islands, wall spots and own mobs
  built (world.md §3.2), the earth and the flame elemental on their test stage (v1 each; flame with shader fire, play test passed 2026-10-15), three cave creatures in the game (play test open); tunnels: hollow layer, bodies, view, light and the tool Graben built (3 of 3; Graben accepted with its apply frame read and in `main` since 2026-10-16); underground water and lava in tunnels in `main` since 2026-10-16 (`e9a17a122`: the water model walks the hollows, looks and rules approved on captures); creature spawn sites in `main` since 2026-10-18 (warden chamber in the deepest hall with four to six protected pillars, cave slimes, arrival hall shelter); order (user 2026-10-16/18): cave waters (lakes, lava pools and springs by the water model's rules, looks approved 2026-10-18, count run clean, in `main` since 2026-10-20, `d65feafd7`; their plan at the rift's key made on a worker, `CavePlan`, in `main` since 2026-10-20 (`1beef7a89`): no frame over 18.2 ms round the key instead of 52.1 ms, release), the global build rework (part 8, building on `feature/a48-build-rework`), the large decorated boss rooms (`boss-rooms-research.md`), the phase end; the Riss-Sog leftovers (everything drawn in the world goes with the cave view and the Riss-Sog: `piece_discards`, `WorldPieces`, `CutawayPieces`) in `main` since 2026-10-18 (looks approved 2026-10-17, count run clean); `dr_creature_crack_glow`, `dr_creature_unlit` and the Hohlspinne's thread follow CreatureLook's merge.
- A4.95 menu codex: menus, settings, loading, element symbols in `main`
  (2026-10-09); open: controls (after the wheel), world prewarm, final check.
- Slime: habitat and all eight forms in `main` (2026-10-10); the five reworked mobs await
  the play test. `test_eisschnepfe_gaits` wobbles (touch pose height, 3 of 6 runs red).
- Nerevyth (water, the third Ancient): phase 1 in its own session.
- Player simulation, in `main` (2026-10-10): intent, actor id, stillness, phases, `player.gd`
  split, authority tick; `Documentation/plan/player-simulation.md`. A5 builds on it.
- Ability icons, player HUD, status effects (schema 9), creature bars, world cold: in `main` (2026-10-11); `plan/ability-icons.md`; later effect sounds, effects on mobs. UI polish in
  `main` (2026-10-15): animals hurt but never die, bars after the first blow, vials B, HUD in whole pixels, prompt, title scene + menu codex v2, texts (Riss, Stufe, Title Case), XP and loading bars with a liquid fill.
- Rissgeflecht (`plan/progression.md` §6.2): look and 28 node symbols in main (icon atlas v5 since the tunnel package); the screen is built on `feature/riftweave-screen` (unmerged): art v1, tree data, opening by K / Back held, page, sockets, focus, strip, detail panel and its stone face (packages 3b to 6e, approved on the renderer 2026-10-16), its sounds (package 7), the first opening read on the renderer (6f, glyphs rastered at the app's start; all 2026-10-16); main merged in 2026-10-16; next the merge into main on the user's word.
- Performance clean-up (`Documentation/plan/performance.md`; its section 8 binds new work, section 9 is the résumé): in `main` since 2026-10-15 (`47e1509ae`); the next performance session starts by the order and start conditions of section 6. The engine in `.tools/Godot.app` is Godot 4.6 built from
  source with four patches (no per-frame GL timestamp queries; GDScript's exit cleanup; a whole-number upscale of the 3D picture copies texels; no default shader program of every variant on Apple's OpenGL), 4.5.2 kept beside it. Built 2026-10-13: the ground's shadow passes
  without the cutaway's discard, `graphics/render_resolution` (default: the screen's own pixels), the frame cap's default Automatic: the user's full screen reads 59.6 FPS over 15 minutes (40.7 before). Since the afternoon of 2026-10-13 the scripted walk compiles no shader after the reveal and has no frame over 26.0 ms (the warm-up proven, `GeneratedLooks`, the fourth patch). Every creature's library comes through the frame loader with a guard (caves, Ancients and Elementals too), sounds are preloaded. Evening readings in the release build at thermal level 0: 15 minutes by real input and 15 minutes of generating at a mean 60.0 FPS (1 % low 54.2 and 52.1), two frames of the second with a long render phase unexplained (no repeat showed them; a clean one is owed). Night of 2026-10-13: night and snow compile nothing in play, a frame probe for the engine's draw stages (uninstalled), and the scripts' peak found: a creature's first ticks, 12.8 to 20.4 ms in one tick at the same places of the walk. 2026-10-14: the owed count runs taken (no compile in play); a cave's creature libraries load from the way in (no wait); the canvas warm-up built; the heavy physics ticks found (a new creature's second motion test, swept from the world's origin) and fixed for every creature and the player, fail-safe (`ActorContact.enter`, `hold_body`; plan section 8, rule 10): the windowed walk has no physics step of 8 ms, its longest frame 22.3 ms. 2026-10-15: the canvas warm-up proven on the renderer (no compile in play); from Codex's read k1 a watcher holds every walking body once a tick (`PlacementWatch`), the loader guard reads scripts whole, and screens are refused canvas features the warm-up cannot draw; one lifetime for every creature library (owner counting, released 20 s after its last owner) and an Ancient's ground sets loaded round the figure: Gaiathyr's stage holds 2.9 GB of textures instead of 5.5 GB; main merged in. Open: 6s in its own session (the Slime's sheets measured first); the creature architecture (a thin base with parts, traits, every kind in turn: `plan/creature-architecture.md`); a kind loaded ahead of residency built and measured on `perf/kinds-ahead` (2026-10-16: no wait in play after the start's tail; the reveal waits for the start's creature libraries on `perf/start-creatures`, no wait after it; at x2 speed one Slime form waited 1.3 s in 240 s; the wait adds 3.5 to 4.0 s to a world start); the chunk cache in memory built on `perf/chunk-cache` (item 3a: a chunk's mesher result kept, 128 MB, a cave entered again finds its chunks; walking back a chunk is resident a median 150 to 166 ms after its request instead of 350 to 367 ms; the disk cache waits for item 5); a built chunk keeps its mesher's pieces alone (item 3b, in `main`, `TerrainMeshData`, plan section 8 rule 12: 3.9 MB less a resident chunk, 98 MB at the world start, the release footprint 133 to 152 MB lower; the edit swap unchanged; a small frame gap between its release runs unexplained; the collision's faces copy, 0.74 MB a chunk, left as it is by the user's choice); the chamber's click of Graben grew to 247 to 290 ms with the underground water (the lake gate search read every hollowed column) and reads 34.7 ms again on release since the search reads each column once and only beside a lake (`perf/graben-chamber-click`, unmerged; plan section 8 rule 14); count runs of 2026-10-16, 17 and 20: the flame fight, Graben's apply frame, the Rissgeflecht screen, the earth stage, the cave-view leftovers and the cave waters compile nothing in play; generation integer-deterministic for A5 (decided); the terrain edit's swap kept as it is (the user, 2026-10-16); chunks leaving in two steps (out of the tree at once, freed one a frame) built on `perf/edit-swap`: at a border crossing the world step at most 3.6 ms instead of 11.8 ms, the walk's longest frame 21.4 ms instead of 36.5 ms; a clean long walk; the Windows reading. On the same branch: the Animation Lab (F6) and the player's showcase state removed on the user's word (2026-10-13).

## Next

A4.9 (rest of the magic and ash biomes, mockups first), the movement package (swim, pull-up, glide) after A4.8,
then A5 co-op core, A5.5 map and compass, A6 progression, A7 creatures, A7.5 villages and NPCs, A8.5 visual finish, A9.

## Open points

- Props: slag sounds, world checks, the `ground_cover.gd` split, the magic cover check, a single re-run for `bp_bush_44`; the props queue is paused.
- Sounds in the backlog: plant/reed/bush rustle, ember crackle, Ancients' blows, fox, newt. Promo clip 03 awaits its capture release.
- Ancients: Gaiathyr's fight (test values), the 127 MB export in git; splits due with the creature architecture: `ancient_actor.gd` (623 lines), `elemental_actor.gd` (606).
- Creature architecture packages 1 to 6b (branch `claude/compassionate-booth-b12b33`, unmerged until every kind is through, user 2026-10-18): `CreatureLook` (a look per channel) and one library builder (split rest clips as data, a layered export's strips through a bridge until their repack); the thin `Creature` base with kinds' traits in `game/data/creatures/kinds.json` and the one library store (`Creature.library_of`); every thing flung (the spell's bolt, the Elemental's splinter too) a `ProjectileSpec` flown by `MobProjectile`, one throw path `Flinging`; every ground effect (the Elementals' embers, columns, puddles and ground fire, the Glutkaefer's and a flame Slime's slag) a `GroundEffectSpec` (`game/data/effects/`) played by `GroundEffect`, one placing path `GroundEffect.leave`, the kinds naming what they leave; the sheet system: an export is read from its sheets only released (`game/data/creatures/sheet_release.json`, its verified output pinned; the project setting `duskroot/creatures/sheets` the emergency stop), the 21 exports of the fragment kinds, the projectiles, the Moosling, the fox and the Slime released after their window A/B; the fragment kinds, the Moosling, the fox, the Slime and the Elementals (`ElementalFigure`, a mob's splinter by the user's rules) moved, golden trace and window A/B identical where nothing was to change; the Slime's double lunge marker fixed; every ground effect goes with the views (the cuts whole, the Riss-Sog by the Elementals' own raster, user 2026-10-23); next (user 2026-10-21/23): a real light for the slag puddles, then the Ancients with the strips' repack, then the slag's picture as shader fire (`plan/creature-architecture.md` 9.4, 10, 11, 12).
- World contact, known limits: ponds slow a body but do not count as water; a 45 degree facing snap at a walk's start.

## Validation

`python3 tools/check.py`: Godot import, file audits, roadmap check and `game/tests/` (each phase adds
the tests that guard it). Performance is not checked during development (`Documentation/progress/performance.md`).
