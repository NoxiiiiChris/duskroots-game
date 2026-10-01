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
