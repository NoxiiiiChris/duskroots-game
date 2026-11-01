# Alpha plan — Spell variants & ultimates (the Dragon-Storm)

The first ultimate, built on branch `feature/spells-ults` (off
`feature/spells-v1`, merged into main only after spells v1 and only on the
user's word). Every decision here was given by the user on 2026-10-18 and
2026-10-20; values marked *start* are proposals confirmed on the playtest,
open points are asked, not decided.

Related: spells.md (the Spell hierarchy, SpellAuthority, SpellLightning),
visual-finish.md §16.5 (photosensitivity: at most three flashes a second, no
full-frame flash) and §16.11 (look direction), combat.md, rift-tool.md §4.2
(mode wheel), coop-and-servers.md (authority).

## 1. Decisions (user, 2026-10-18 and 2026-10-20)

| Topic | Decision |
|---|---|
| Architecture | Built cleanly from the start: an ult **inherits from the main class like the spells** (`Spell` → `UltimateSpell` → `BeastSpell`); the Dragon-Storm is a data entry ("Qualität erwarte ich hoch") |
| Style | Codex mockup B: a horned western dragon's head of lightning, rift white-violet, **pure rift energy** (its blows carry no element) |
| Key | **X**; on the pad **LB+RB** (the tool chord with sprint), only in **Kampf** and **Magie** |
| Meter | Filled by **damage dealt** to creatures, with a **streak**: +0.1 per hit within 2 s, up to ×2; full at 500. It stays until used (no drain), empties on death and reset, is never saved. The developer switch keeps it **always full** |
| HUD | A **fourth vial** beside health, rift energy and stamina (open: §7) |
| Combos | The streak now; chains between spells later |
| Slow motion | **Real when solo** (Engine.time_scale), **picture only in co-op** (the picture holds, the world runs on) |
| Framing | **Cinema bands**, the HUD fades out meanwhile (bands are not a screen filter: two black bars, no post effect) |
| Cast clip | The **charge** clip now, an own clip later |
| Target | The creature **nearest the cursor** (lock), else the point aimed at (since 2026-10-23 through CombatAim's pick, below) |
| Caster | **Rooted and invulnerable** while it forms (no damage, no harmful effect, nothing used up; a guard is immune) |
| Obstacles | It **follows the ground and rises over** what stands in its way |
| Unlock | The developer switch now, the Rissgeflecht (A6) later |
| Start values | As proposed (§2) |
| Sounds | **Now, with ElevenLabs** (§6) |
| Roadmap | An **own entry** after Spells v1 |
| Look rounds | 1: built in 3D along the heading, **only lightning** (no fill). 2: a better front view, the jaw **opens while it forms and bites shut at the impact**. 3: more organic. 4: no cheap ring at the impact, the spells' **detailed lightning**, a clean link to the caster. 5: an HTML preview page. 6: "more epic": a **storm while it forms, a roar, a serpent's body, a glowing trail**; at the impact **chain lightning with extra damage, a light pillar, shockwave and dust, a burn mark**; **five caster heights**, a camera punch, storm darkness; a **flat dent**; chain **2 jumps, 4 m, 12 each**. Approved: "Passt, weiter" |
| Post-processing seams | Agreed with the visual-finish session before building, so nothing is built twice: storm darkness (W2), the strike burst (W3), the camera (W4) and the charred ground (W7) |
| Size and picture (2026-10-20) | "The spell is too big, partly off the screen": picked on stills in the game's camera **"Kleiner + Kamera folgt"**: **four caster heights**, and while the moment lasts the camera keeps the caster, the figure, the target and the impact in the picture between the bands; the pillar and the sky's bolts **may reach into the sky** |
| Moment (2026-10-20) | The **burn fades after seconds** (presentation, never saved); the world at **about 55 % of its light** from the forming to the impact; a **punch at the impact**; while the slow motion lasts the world sounds **muffled, the ult clear**. Approved on the stage: "passen im Spiel" |
| Roar (2026-10-18) | **A dragon's voice under thunder** ("Drachenstimme + Donner"); all seven sound rows now |
| HUD vial (2026-10-20) | Later: **a fitting symbol for every ult**, built to scale for future ults |
| Burn's fade (2026-10-21) | The burn mark **may crumble texel by texel** beside the rule of no see-through dithering (nothing turns see-through; the mark itself goes in whole texels) |
| Lightning look B (2026-10-23) | The spells' organic lightning (spells improvement package 3: wilder kinks, a living width, a soft halo) is the Dragon-Storm's too: shown on stills, **approved** ("passt") |
| Aim (2026-10-21/23) | The spells' aim (CombatAim, spells improvement package 2) picks its target: the creature under the pointer at the release when the run may strike it within its range, else the nearest within lock_m of the picked point |

## 2. The Dragon-Storm (`game/data/spells/combat.json`, `dragon_storm`)

Kind `beast`, cast `charge`, move `root` while held and released, figure
`dragon_head` (`game/data/figures/dragon_head.json`). *Start* values:

| Phase | Values |
|---|---|
| Forming | `forming_s` 0.6 (world time) at `time_scale` 0.35; the figure `figure_heights` 4 caster heights (7 m) above and in front of the caster; the world keeps 1 − `storm_dark` 0.45 of its light until the impact |
| Roar | `roar_s` 0.3 where it formed |
| Rush | `speed_mps` 12, `homing_deg` 180 a second, `range_m` 16, lock within `lock_m` 4 of the aim, its anchor `fly_m` 0.4 over the ground; it pierces every creature within `hit_reach_m` 1 of its way for `damage` 60, each after the first weaker by `pierce_falloff` 0.25, `push` 4 |
| Bite | `bite_s` 0.2 at its target (only a touch counts as biting it), at a point reached or at the end of its range |
| Burst | radius `burst_radius_m` 3.5, `burst_damage` 120, `burst_push` 9, a stagger of `burst_stagger_s` 1, a flat dent (`dent_radius_m` 2, `dent_steps` 2, as the world actor: never on a plot), a hit stop of `hit_stop_s` 0.09, the view kicked by `shake` 10 and punched in by `punch_share` 0.08, the ground charred for `burn_s` 12 within `burn_radius_m` 2.6 |
| Rising bolts | `rise_count` 6 on a sunflower pattern turned by the release's heading, the first `rise_from_s` 0.3 after the burst, then every `rise_every_s` 0.2; each strikes within `rise_reach_m` 0.8 for `rise_damage` 15 and leaps on `chain_jumps` 2 times to the nearest creature within `chain_reach_m` 4 for `chain_damage` 12 |

`SpellSpec` bounds every beast value (fail closed: a broken entry, a figure
that is missing, a count out of bounds or a time scale above 1 rejects it).

## 3. Code architecture

Simulation apart from presentation; the authority decides, the look shows.

| Part | Role |
|---|---|
| `Spell` (spells v1) | gains the hooks `refuse_start`, `guard`, `untouchable`, `casts_in` (modes), `follows_button` (whether the button's release lets it go) |
| `UltimateSpell` | the ult's rules: held, no start cost, refused without a full meter (`REFUSED_METER`, the developer switch always full), held until formed plus a grace, released only once formed, the meter spent at the release, immune and untouchable while forming; on the caster's side the moment (UltTempo, UltHush, UltCinema, WorldLightDip, UltFraming) opens with the forming, `at_impact` lifts the dark and punches, `finish_moment` ends all of it on every path |
| `BeastSpell` | a figure of lightning that forms, roars, hunts, pierces, bites and bursts; its run is a pooled `LightningBeast` under the tool's world |
| `UltMeter` | per actor: credit (damage × streak multiplier), share, full, spend, forget, clear; in `SpellAuthority` |
| `SpellAuthority` | `meter`, `credit` (from `WorldImpacts`, an ult's own blows (`ult`) fill nothing, overkill counts only the health that was there, found behind bodies that hand their hits on), `untouchable`, `guard` delegated to the kind, `epoch()` |
| `BeastFlight` | the pure flight (phases ROAR, RUSH, BITE, RISE, DONE; plain values, no random draw): homing, ground following with three steps of look-ahead (it slows where it could not climb over what it sees in time, so it never passes through a wall), the bite, the burst, the rising spots |
| `LightningBeast` | the run on the host's physics tick: aim, ground rays, contact, blows through `WorldImpacts` (`only`/`sure`, `ult`, `glow` only at the burst), ties by stable id, pierce within the head's height, rising spots on the local ground; it ends on a lost caster, a load (new epoch), a world that goes, its longest time |
| `BeastLook` | stages the run: `FigureLightning` (head, with `FigureStorm` and `SerpentBody`), `BeastBurst` (flash, dome, pillar, shockwave, cracks, burn, rising and chain strikes), dust, debris, sparks, rift smoke |
| `LightningBeat` / `LightningRibbons` | a beat of the figure or the burst is built over the frames before it shows (§5); the ribbon mesh builder |
| `UltTempo` | the one writer of `Engine.time_scale`: solo only (an `OfflineMultiplayerPeer`), never below 0.05, requests end on real time, the scale comes back when it goes |
| `UltCinema` | the two black bands (CanvasLayer 115, real time, a watchdog) and the HUD's veil |
| `UltFraming` | the caster's camera while the moment lasts: the points the kind names (`framing_points`) stay in the picture between the bands, shifting only as far as one would leave it, drawing back only when all no longer fit at the player's zoom (at most 40 m), gliding in real time; the punch at the impact; the app takes its size and shift like the Rissgeflecht's framing |
| `WorldLightDip` | the world's light dimmed by source: `App.apply_atmosphere` stays the one writer and hands the sun's and the ambient's values to it at its end; the ambient never below its floor, colours toward slate, cleared when the world closes |
| `BurnMark` | a box rebuilds the ground from the depth texture (no Decal in GL Compatibility, the water's technique) and chars only faces that look up, in whole terrain texels; holds, then dithers away; follows the cave cut |
| `UltHush` | while the solo slow motion lasts the world's buses (SFX, Ambience) get their own low-pass, pitch and amplify effects (never the player's volume); the ult's own sounds during it play on the runtime bus `UltClear` |
| Input | `tool_ult` (X), the pad chord LB+RB; `LocalPlayerInput.sprint_veto` holds the sprint back while the chord is held (the tool at work claims it) |

## 4. Look

`FigureLightning` (a `SpellLightning`): the head's lines stand in 3D along its
heading (mirrored lines, Catmull-Rom curves laid out at even steps, the jaw on
a hinge), each line SpellLightning's detailed fractal bolt; it lives (sway,
bob, the jaw's breath). Forming, its storm tears a rift behind it and strikes
from the sky, arcs crackle up from the hand and the ground, the body rises
from the hand; it roars with its jaws gaping; rushing, its serpent's body
snakes back along its way with a fine strand to the hand and a trail of
cracks glows out; it dives and bites shut in stepped beats. The world's 100 ms
beat throughout; the cave cut and the Riss-Sog by the ground under it
(`foot`). Photosensitivity: the pillar's light dies away smoothly (no strobe of
the light), no full-frame flash, and every flash takes its share of the
spells' shared flash limit (FlashLimiter: at most three flash moments in any
1.05 s, flashes within a beat of one counting as one; spells improvement 3b):
the burst (its flash and the dome's and pillar's re-flash) and each sky bolt
reserve their flash through a FlashGate before the dark beat it follows and
confirm it as it shows, past the budget they stay steady at its dimmed
brightness, never on and off (a flash built bright and refused only as it
shows, after a hitch or by A9's "flash off", has its beat planned anew for
that moment, dimmed only where it flashes; a sky bolt goes only after the
beat built with it has shown; Codex 2026-10-24); the rising and chain
strikes are spell strikes
and count by themselves, their sounds come as they strike (`struck`). While it forms the world darkens toward slate
so the figure stands out; at the impact the ground under the glowing cracks is
charred (a core, a scorched ring, a ragged speckled rim) and dithers away
after its hold; figures standing in it are never charred. Stills:
`game/tests/capture_dragon_storm.gd` (`DRAGON_FRAMING` renders the framing
variants in the game's own camera).

## 5. Performance

Measured headless (2026-10-18; the Mac under another session's load, so the
absolute numbers are high): a beat of the head is about 5,000 points in 600
strips; built in one frame it cost 11–20 ms, the burst's dome and pillar
7–12 ms. Now `LightningBeat` builds the next beat in parts over the frames of
the beat before it, posed for the moment it shows (each frame its share,
1.2 ms at least; main thread only): a showing frame 0.5 ms, a frame of the
burst at most 4.5 ms. A new phase shows 50 ms later (built over the frames
between), the end at once; the burst's first beat still shows at once, inside
the hit stop. The image is unchanged (stills compared).

## 6. Sounds

Family of the rift spells, bigger and heavier, the roar a dragon's voice under
thunder; rows in `Documentation/audio/sfx-master-plan.md` §4.14 (form, roar,
rush loop, bite, burst, rise, chain, and the thunder since 2026-10-23; the
standard counts). The first seven rows' 22 takes generated 2026-10-20 (about
480 credits by the measured rate, the rise and chain rows sharpened once
after the review page flagged them bright), approved by the
user ("alle passen"), imported and wired in BeastLook: each part sounds where
it happens, the forming and the roar on the runtime bus `UltClear` while
anything of the hush is left (`AudioDirector.play`'s optional last argument
`bus`; the hush lets go within about 0.1 s of the release), the rush's loop
from its first stride after the hush to the bite. The impact's thunderclap
(user 2026-10-23: a layer over the burst, heard over the whole scene, with
the impact) plays not positional; 4 takes (about 120 credits), all approved,
some fit later weather thunder (user).

## 7. Open

- **HUD vial** (user 2026-10-20: later): the meter has no HUD yet. Planned:
  a fourth vial on the vitals panel's chain after stamina
  (`ability-icons.md` §10), its liquid following `UltMeter.share`, full when
  the ult can be cast (the developer switch shows it full), its symbol from
  the equipped ult's data, a fitting one for every ult, built to scale.
  Asked when it is built: each ult's symbol (icon pipeline, the user's art
  gate), the liquid's colour, the full state (a glow or pulse, a sound), the
  socket's place. A proposal for its own session is waiting.
- **Screen shake off (A9)**: the accessibility switch is to quiet the punch
  with the tremor (no switch exists yet).
- **Tunnels**: the ground rays start 12 m above the head; under a tunnel's
  roof they could find the land above it (not seen yet; to check with the
  tunnel view).
- **Later** (decided): an own cast clip, chains between spells, the unlock
  through the Rissgeflecht (A6), co-op (the picture-only slow motion is built,
  the run's events are host-side).
