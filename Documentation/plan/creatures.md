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

Planned work packages (not built):

| Package | Content |
|---|---|
| WP1 | Built on branch `feature/actor-world-contact` (not merged): Sylvaroth locomotion, `ActorFeet`, `Footfalls`, `CameraTremor`; see [docs/pipeline/README.md](../../docs/pipeline/README.md#sylvaroth-in-the-game-test-stage-and-script-api-branch-featuresylvaroth-integration-2026-09-3010-01) |
| WP2 | The shared world contact for every existing mob and the player (ground, collision, edits, surface sound and particles for all, water and lava, steps and falls, companion teleport only at a far distance), with a pixel-identity check of every approved character |
| WP3 | Abilities acting on the world (damage and knockback, cover and props, terrain, water and lava), Ancients on the stage only |
| Then | The same locomotion quality (100 ms beat, start and stop transitions, feet data, per-foot contact) for the other seven Ancients and for all mobs and characters |
