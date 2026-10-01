# Alpha plan — Avatars

Decisions and specifications of §17 of the former single-file alpha
plan (split on 2026-09-30; section numbers kept, so references such as
"alpha-plan §17.x" still resolve here). Order, status and open questions:
the [roadmap](../alpha-plan.md). Every decision here was given by the user;
open details are asked, not decided.

## 17. Avatars — resonance forms of the Ancients (user briefing 2026-09-29)

Source: the user's briefing "Kanonische Mythologie, Ancient-Avatare &
Skill-Tree-Synergie" (2026-09-29) and the costume reference
`art/references/inspo/avatars/avatar_costumes_8_forces.png` (the player
figure eight times: nature, earth, water, flame, frost, sun, moon, star).
**Status: documented, built after the alpha release** (user 2026-09-30; before: after the Playtest, user 2026-09-29, §17.6);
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
the others are the briefing's names for the fragments that come after the
alpha release, §14.4.5).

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
| When | **after the alpha release** (user 2026-09-30; decided 2026-09-29 as "after the Playtest"), with the full resonance system (§14.4); the Alpha shows the sealed avatar bond in the Dämmerkodex as a teaser |
| Costume technique | **overlay layer**: the costume is modelled in Blender on the Rifthollow rig and rendered as its own sprite layer per clip and direction, played in sync over the figure; the body is never re-rendered |
| Which forms | **all eight**, each unlocked by resonance with its Ancient, independent of the starting element; the celestial ones stay hard through their rarity |
| Unlock | **bond + node**: first the resonance / bond with the Ancient (its Dämmerkodex page opens), then the force's resonance node in the energy tree |
| Crack colours | the **game's element tints** (`Entity.ELEMENT_TINTS`), one colour per force everywhere; not the briefing's hex values |
| Aurelion | the solar corona burns **night and rift creatures** and keeps them off (like the lamps' light) |
| Movement passives | **built as briefed**, even where they change movement and physics: Astravae's low gravity, high jumps and gliding, Nerevyth gliding over swamp, Selunara's invisibility while standing still (this is the user's explicit go for those movement changes) |
| Effects look | **mix**: pixel effects on the figure, large effects as engine shaders on the pixel grid |
| Nerevyth | the stamina passive becomes **momentum**: sprinting builds speed (up to +35 %), turns keep it, sprint jumps carry further; gliding over swamp stays |
