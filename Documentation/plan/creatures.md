# Alpha plan — Creatures

Decisions and specifications of §8 of the former single-file alpha
plan (split on 2026-09-30; section numbers kept, so references such as
"alpha-plan §8.x" still resolve here). Order, status and open questions:
the [roadmap](../alpha-plan.md). Every decision here was given by the user;
open details are asked, not decided.

## 8. Creatures

- Catching like **Pokémon Ranger, plus element**: draw loops around a creature
  with the tool; it attacks the energy line and touching breaks it; enough
  loops bind it; the player's element changes difficulty/effects.
- Caught creatures: **companion** (one active), **field abilities** (help
  building/exploring), **base residents** (later production), **collection**
  (the Dämmerkodex "Wesen" chapter, §15.2; discovery XP).
- The Moosling is canonically a **fragment of Sylvaroth** (`AncientRegistry`,
  always nature). The flame, frost and earth fragments (Glutkäfer,
  Eisschnepfe, Kiesel-Molch) are built (§8.1, 2026-09-30); the others (water,
  sun, moon, star) come after the alpha release with the avatars (§14.4;
  decided as "after the Playtest", moved on 2026-09-30).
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

### 8.2 World contact and locomotion quality for every actor (user 2026-10-01)

The Sylvaroth locomotion review (gaits with start and stop transitions, the
100 ms beat, per-foot ground contact) was approved on 2026-10-01 ("Die
Animationen sind sehr gut geworden"). The user wants this quality for all
other Ancients and for all mobs and characters.

**The locomotion quality is a binding rule** (user 2026-10-01, AGENTS.md
"Locomotion quality rule"): everything that walks moves at the 100 ms beat
with start and stop transitions, planted feet and per-foot ground contact.
Several existing mobs (and the Rifthollow) do not meet it yet and are reworked
later; which ones and when is asked, not decided.

**One world-contact rule for all actors** (player, every mob, Ancients, future
ones):

- ground following, including rift edits;
- collision;
- edit occupancy by the real body radius;
- step sound by surface plus dust, snow or splash;
- water (wading) and lava by one rule;
- steps and falls are animated, no teleporting; companions teleport only at a
  really far distance.

**Abilities act on the world, also as gameplay:** damage and knockback, cover
and props react, terrain changes, water and lava react. Ancients only on the
test stage (alpha-plan §14.3 stays), built complete and server-ready for later
encounters.

Work packages (WP1 and WP2 are on branch `feature/actor-world-contact`, not
merged; WP3 and the rework are planned):

| Package | Content |
|---|---|
| WP1 | Committed on branch `feature/actor-world-contact` (`5c11aed1`, not merged): Sylvaroth locomotion, `ActorFeet`, `Footfalls`, `CameraTremor`; see [docs/pipeline/README.md](../../docs/pipeline/README.md#sylvaroth-in-the-game-test-stage-and-script-api-branch-featuresylvaroth-integration-2026-09-3010-01) |
| WP2 | Built on the same branch (not merged, 2026-10-01): `ActorContact`, the shared world contact of every mob (ground following, steps hopped and drops fallen, wading and lava, edit occupancy by the real body radius, surface sound and particles for every stride and landing, the companion jumping to the player only beyond 30 m); the Ancient is stopped by what stops a mob; facts below, implementation in [docs/pipeline/README.md](../../docs/pipeline/README.md#world-contact-of-every-mob-actorcontact-user-2026-10-01) |
| WP3 | Abilities acting on the world (damage and knockback, cover and props, terrain, water and lava), Ancients on the stage only |
| Then | The same locomotion quality (100 ms beat, start and stop transitions, feet data, per-foot contact) for the other seven Ancients and for all mobs and characters |

WP2 as built:

- **`ActorContact`** (`game/scripts/entities/contact/actor_contact.gd`, new,
  shared, simulation only): one per mob body. It keeps the body on the ground
  under it every physics step, also when a rift edit moves that ground.
  Walking toward a rise of 0.4 m or more that `MobFooting` lets it climb (about 1 m without a plate overhead) the body
  gathers 0.1 s and hops (the sprite flies an arc, `lift()`); a drop of 0.4 m
  or more is fallen with gravity; smaller steps are eased by the sprite at
  1.5 m/s (below the ground cover's landing speed, so an eased step presses no crater; a rise that was not hopped is eased over at most 0.4 m). `pace()` slows a body where the player wades
  (`WorldRoot.speed_scale_at`: lake shore 0.55, pond and lava 0.7);
  `in_lava()` and `lava_ahead()` use `WorldRoot.lava_at` and
  `GeneratedWorld.lava_cell`; the signals are `touched_down(drop, hopped)` and
  `entered_water`. Every body joins the group `world_actors` with its radius in
  the meta `body_radius`; `WorldRoot.of(node)` finds the world.
- **Mobs on it:** Moosling; Fadenfuchs (its former private hop and fall code
  became the shared rule, it keeps its jump and fall clip frames); the fragment
  mobs; the Slime (`SlimeBrain` owns the contact); the Ancient (registered in
  the group; `AncientActor` tests each stride with `test_move` against cliffs,
  solid props, pieces and deep-water lids, ends the walk through the gait's
  stop and emits `blocked(at)` before `arrived`).
- **Lava:** fragment mobs as before (burn by their flame factor, stop at the
  edge unless immune); the Slime now burns (`DuskrootWorld.LAVA_DPS`) and keeps
  out of lava (a flame slime burns at half, the player's `FLAME_LAVA_FACTOR`); Moosling and Fadenfuchs keep out of
  lava but take no damage (they have no hurt or death path).
- **Companion** (tamed Moosling): jumps to the player only beyond 30 m (was
  22 m, and also whenever it was stuck for 1.2 s or the player stood on
  another level); blocked by a cliff or wall it now waits 2 s and tries again.
- **Seen and heard:** every creature stride also reports a footfall (the
  surface's step sound 6 dB under the creature's own, a small puff in the
  ground's colours or a splash); a landing after a hop or fall plays the
  surface sound 4 dB louder with a puff that grows with the drop; stepping into
  lake water plays `sfx_wx_splash_enter` with a splash; the Slime's landing
  after each hop reports a footfall. Footfall weights (1 is the Rifthollow):
  Moosling 0.4, Fadenfuchs 0.3 (scaled by its variant), Slime 0.5 x its size
  class, fragment mobs 0.4 x their size, Sylvaroth 8.
- **Terrain edits:** the occupants are the player (0.32 m) and every body in
  the group `world_actors` with its real body radius (before: 0.35 m for every
  body, and the Ancient was not counted).
- **Checked:** the prop stage "creatures", day and night, is pixel-identical to
  the baseline before the package (all nine creature entries standing). A
  scratch run with the real game: Kiesel-Molch and Glutkäfer hop a 0.5 m step
  (phases WINDUP, JUMP, landing reported); all six mob kinds run 4 s with
  their AI without errors; pace 1.0 on dry ground and 0.7 in a pond; the
  occupants list carries the real radii; the Ancient marching into the forest
  is blocked, takes the stop clip and emits `arrived`.
- **Open (known limits):** ponds slow a body but do not count as water for the
  splash (the same as for the player); Moosling and Fadenfuchs cannot burn;
  `MobFooting.HEADROOM` (1.0 m) still assumes mobs no taller than the large
  slime (the 6 m Ancient would pass under a plate); mobs do not collide with
  each other; mobs without jump clips hop with their walk clip.
