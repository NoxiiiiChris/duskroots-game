# Fragment mobs — Glutkäfer, Eisschnepfe, Kiesel-Molch (2026-09-29/30)

Branch `feature/fragment-mobs` (worktree `.claude/worktrees/fragment-mobs`).
Decisions: [alpha-plan §8.1](../alpha-plan.md#81-fragment-mobs-user-2026-09-29);
brief with all user decisions (question rounds, build session, review):
[domains/entities/fragment-mobs-brief.md](../domains/entities/fragment-mobs-brief.md).

Status (2026-09-30): **WP1–WP7 built and committed on the branch; not merged
into `main`.** Merge only on the user's word. The lava rebuild waits for the
A4.7 terrain branch (see [Open points](#open-points)).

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
- Lava must become real terrain lava on the water system of the A4.7 terrain
  branch (streams, waterfalls, plunge pools, basins), after that branch is
  merged into `main`. Until then the calmer decal pools stay.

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
- Note: under heavy machine load (other sessions rendering) the world start can
  exceed its 10 s deadline and fall back to the bootstrap surface; on an idle
  machine it starts normally.

## Open points

- **Lava rebuild** on the A4.7 water system. Needs A4.7 in `main`, then
  `git merge main` into this branch. The terrain session merges A4.7 itself
  (user 2026-09-30); this branch waits for it.
- **Dämmerkodex DE+EN rule** arrives with that merge of `main`: the entry
  `entries/beings/eisklang.json` becomes `eisschnepfe.json`; the English texts
  come from the TikTok session (names Frost Snipe, Ember Beetle, Pebble Newt;
  user-confirmed 2026-09-30); placeholders are removed on `main`.
- German codex texts approved by the user (2026-09-30).
- Basalt and slag boulders come with the props queue (volcano/ash props).
- Uneven ash ground (mounds, hollows) comes with the lava rebuild.
- Merge into `main` only on the user's word, and only after the lava rebuild,
  as one package (user 2026-09-30: no rejected lava look in `main`).
- Remove the old worktree `strange-mirzakhani-e6e4ff` (already in `main`) at
  the phase end, after the merge (user 2026-09-30).
- Merge order (user 2026-09-30): A4.7 → this branch → `claude/gracious-chatterjee-b048ef`
  (creature_master split, built on this branch). Tell that session before any
  change to `creature_master.py`, `creature_actions.py` or the three
  `characters/` folders, and send it a note once this branch is in `main`.
