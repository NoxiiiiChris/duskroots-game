# Neurobiological creature AI (research + proposal)

Status: `Research / proposal` (2026-09-28); user decisions of the same day in
§20. Nothing is integrated into the game. Choices not listed in §20 remain
proposals. This file is the single source of truth for the
topic; `Documentation/domains/entities/README.md` points here.

Question this file answers: can Duskroot creatures feel like a small
biological world the player observes (own perception, priorities, reactions
and, in a limited way, experience) instead of programmed opponents, and does
Drosophila connectome research help with that?

**Short answer.** Yes, but the value comes from **perception limits, internal
states, bounded memory and structured distortion**, not from simulating a real
brain. A small, biologically inspired network on top of classical movement
does the job; the real connectome is useful **offline, as a design and lore
source**, not as a runtime brain.

## 0. Three levels, never mixed

Every statement in this file carries one of these tags:

- **[SCIENCE]**: established, with a source.
- **[OPEN]**: not established, speculative, contested or hype.
- **[FICTION]**: Duskroot game fiction, freely invented.

## 1. Scientific basis (checked 2026-09-28)

### 1.1 Connectomes [SCIENCE]

| Dataset | Size | Licence (commercial use) | Source |
|---|---|---|---|
| FlyWire, adult female whole brain (2024) | 139,255 neurons, ~50 million synapses, 8,453 cell types | **CC BY-NC 4.0 (no commercial use)** | [Dorkenwald 2024](https://www.nature.com/articles/s41586-024-07558-y), [Schlegel 2024](https://www.nature.com/articles/s41586-024-07686-5), [flywire.ai/guidelines](https://flywire.ai/guidelines) |
| Hemibrain (2020) | ~25,000 neurons, part of the central brain | CC-BY (yes, with attribution) | [Janelia hemibrain](https://www.janelia.org/project-team/flyem/hemibrain) |
| Larval brain (Winding 2023) | 3,016 neurons, ~548,000 synapses | CC BY 4.0 (yes) | [Science 2023](https://www.science.org/doi/10.1126/science.add9330) |
| MANC, male nerve cord (2023) | ~23,000 neurons | CC-BY (yes) | [Janelia MANC](https://www.janelia.org/project-team/flyem/manc-connectome) |
| MaleCNS, male brain + nerve cord | v0.9 2025-10-05, **v1.0 2026-06-08** | CC-BY (yes) | [male-cns.janelia.org](https://male-cns.janelia.org/release/) |
| BANC, female brain + nerve cord | bioRxiv preprint 2025; access partly gated | unclear | [repo](https://github.com/jasper-tms/the-BANC-fly-connectome) |

### 1.2 Computational and embodied models [SCIENCE]

- **Shiu et al. 2024** (Nature): a leaky integrate-and-fire model of the
  whole FlyWire brain (Brian2). Excitatory/inhibitory signs come from
  *predicted* neurotransmitters. It correctly predicted neurons of the
  sugar/water feeding pathways and antennal grooming. Code MIT, **data
  FlyWire (non-commercial)**. No authoritative runtime figure is published.
  Sources: [PubMed](https://pubmed.ncbi.nlm.nih.gov/39358519/),
  [repo](https://github.com/philshiu/Drosophila_brain_model).
- **Lappalainen et al. 2024** (Nature, "flyvis"): a connectome-constrained
  network of the motion-vision pathway predicts neural activity. MIT
  licence. Source: [repo](https://github.com/TuragaLab/flyvis).
- **NeuroMechFly v2 / FlyGym** (Nature Methods 2024): a biomechanical fly
  in MuJoCo with vision, olfaction and terrain. Apache-2.0. Source:
  [paper](https://www.nature.com/articles/s41592-024-02497-y).
- **flybody** (Vaxenburg et al., Nature 2025): whole-body fly physics with a
  trained controller. Apache-2.0. Source:
  [repo](https://github.com/TuragaLab/flybody).

### 1.3 Small circuits with known function (the useful part) [SCIENCE]

| Circuit | What it does | Game-relevant idea |
|---|---|---|
| Central-complex ring attractor (E-PG/P-EN): 16 ellipsoid-body wedges, an activity bump tracks heading | Head direction, angular path integration, landmark anchoring ([Seelig & Jayaraman 2015](https://www.nature.com/articles/nature14446), [Kim 2017](https://www.science.org/doi/10.1126/science.aal4835)) | A compass that can drift, be re-anchored by light, or be "misled" |
| Mushroom body: ~2,000 Kenyon cells per side (sparse code), 34 MBONs of 21 types in 15 compartments, dopaminergic neurons as valence teachers | Associative learning of odour/context → approach/avoid ([Aso 2014 a](https://elifesciences.org/articles/04577), [b](https://elifesciences.org/articles/04580)) | Bounded memory: "this place/stimulus is good/bad" |
| Lateral horn | Innate odour valence, state-dependent ([eLife 2022](https://elifesciences.org/articles/74637)) | Innate preferences, unlearned |
| Looming escape (LPLC2 size + LC4 velocity → giant fibre) | Escape timing from the size and speed of an approaching object ([Ache 2019](https://www.cell.com/current-biology/fulltext/S0960-9822(19)30138-1)) | Creatures bolt at a fast, large approach, not at a slow sneak |
| Hunger/satiety (NPF, insulin-like peptides, dopamine on the mushroom body) | Internal state changes stimulus weighting ([eLife](https://elifesciences.org/articles/35264)) | Drives act as gains on perception |
| Sleep homeostasis (R5 → dorsal fan-shaped body) | Accumulated sleep need gates arousal ([Donlea](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC5779612/)) | Fatigue integrator, sleep spots |
| Grooming suppression hierarchy | A fixed priority order of competing motor programs; finishing one releases the next ([Seeds 2014](https://elifesciences.org/articles/02951)) | Readable action sequences |
| Persistent states (P1 → persistently active pCd integrator) | A short trigger leaves a lasting state ([Jung 2020](https://www.sciencedirect.com/science/article/pii/S0896627319309237)) | Fear/arousal that decays slowly |
| Walking direction command (Moonwalker descending neurons) | Single command neurons switch the motor program ([Bidaye 2014](https://www.science.org/doi/abs/10.1126/science.1249964)) | Intentions as a few command channels |
| Insects at artificial light | Not attraction: the dorsal light response keeps the back toward the brightest spot, so flight circles a lamp ([Fabian 2024](https://www.nature.com/articles/s41467-024-44785-3)) | A future moth-like creature that orbits lamps for a real reason |

### 1.4 Not established [OPEN]

- A connectome alone does not determine behaviour. It misses gap junctions,
  neuromodulation/neuropeptides, certain synaptic weights and signs,
  individual variability and plasticity
  ([JEB 2021](https://journals.biologists.com/jeb/article/224/21/jeb242740),
  [Curr Biol 2023](https://www.cell.com/current-biology/fulltext/S0960-9822(23)00843-6)).
- Consciousness, a "complete digital individual", "uploading" an animal,
  human-like memory, or free autonomous intelligence of a simulated
  connectome are not supported by any primary paper.
- **Eon Systems, March 2026 ("we've uploaded a fruit fly").** The claim is
  contested. Critics showed that the brain model picked from a small menu of
  pre-programmed behaviours, that NeuroMechFly controllers did the actual
  movement, that the brain-body mapping was tuned by hand and that the
  activity view was partly decorative. A rule-based script would have looked
  the same ([LessWrong](https://www.lesswrong.com/posts/ybwcxBRrsKavJB9Wz/no-we-haven-t-uploaded-a-fly-yet),
  [Carboncopies](https://carboncopies.org/Blog/Posts/FruitFlyNotUploaded/Post/)).
  A 2025 brain-emulation report describes the demo favourably
  ([arXiv 2510.15745](https://arxiv.org/pdf/2510.15745)). The conflict is
  unresolved.
- The lesson for Duskroot from the Eon debate: **a real brain behind a
  behaviour menu looks exactly like a script**. The value must come from what
  the player can observe.

## 2. Duskroot today (code, checked 2026-09-28)

| Area | State | Evidence |
|---|---|---|
| Creatures | Slime (FSM idle/wander/chase/return/dead), Moosling (idle/wander/curious/wary/follow, trust → taming), Fadenfuchs (idle/wander/curious/wary/rest/pounce + hop/fall physics). **Wurzelferkel does not exist; Mottenwesen, Spinne and Milo exist only as placeholder names** in a "Phase 2, do not implement" list (`docs/pipeline/DUSKROOT_BLENDER_PIXEL_PIPELINE.md`) | `game/scripts/entities/mobs/` |
| AI | Hand-written FSMs in `_physics_process` at 60 Hz, each creature node is brain + presentation | `slime_brain.gd`, `moosling.gd`, `fadenfuchs.gd` |
| Perception | **Omniscient within a radius**: reads `player.global_position`, `sprinting()` and `attack_active` directly; no line of sight, hearing, light or smell; mobs ignore day/night and weather | `moosling.gd:148-153` |
| Navigation | No pathfinding, direct vectors + `move_and_slide`; only the fox hops steps; **mobs do not collide with `STRUCTURES`** (player-built walls/plates) | `physics_layers.gd`, `mob_director.gd:206` |
| Spawning | Deterministic per chunk from the world seed, xorshift RNG per spawn, wild mobs are **not saved** (rebuilt from the seed) | `mob_director.gd:85-235` |
| Entity | Serialisable `Entity` (`RefCounted`) with a component allowlist; `perception`, `fsm`, `navigation` are declared names without code | `entity.gd:29-30` |
| Save | `mobs = {companion: {spawn_id, element}, defeated: {…}}`, schema 7, `save.json` capped at 2 MiB | `save_schema.gd`, `save_system.gd` |
| Multiplayer | Mob state is not replicated; A5 does not list mobs | `domains/multiplayer/current-state.md` |
| Combat | Slime only; `ElementMatrix.multiplier` exists but is not called by combat | `mob_director.gd:268-279` |
| Audio / light | No sound system yet; `night_factor` is lighting only; lamps come with A4.5 | `audio_settings_adapter.gd:3` |
| Ecology / farming | None; dissolved props never regrow; farming is not in the Alpha | `generated_world.gd:273` |
| Debug | `--debug-ui` FPS label, animation lab; no creature inspector | `app.gd:538` |
| Tone | Canon is "calm, magical" (alpha-plan §9); **no horror or corruption concept exists**. Moon-energy rifts are a canonical but deliberately open mystery (Selunara: dream, memory, forgetting) | `domains/narrative-and-cultures/ancients.md:42,85,142` |

Consequence: the natural seam is **between "what the creature knows" and "what
it does"**. Movement, hop physics, animation, spawning and taming can stay;
the omniscient reads and the per-creature FSM decisions are what a new layer
would replace.

## 3. Terms

- **Stimulus**: a world fact a creature could perceive (player body, noise
  event, light level, scent trail, other creature, trace).
- **Sensor**: turns stimuli into a normalised value 0..1 under physical
  limits (range, line of sight, occlusion, falloff, attention).
- **Drive**: a slow internal state (hunger, fear, curiosity, fatigue, trust),
  a leaky integrator.
- **Gain**: a modulation of how strongly a sensor counts, set by drives
  (hunger raises food gain). This is the "neuromodulation" analogue.
- **Network**: a small fixed weight matrix from sensors and drives to
  action units with mutual inhibition (winner-take-all with hysteresis).
- **Intention**: the winning action unit plus a target (flee from X, approach
  Y, rest at Z); the only thing handed to classical AI.
- **Memory trace**: a bounded, decaying association context → valence
  (mushroom-body style).
- **Corruption profile**: a named, data-only set of perturbations applied to
  sensors, gains, weights or memory.

## 4. Variants compared (§3 of the brief)

| Criterion | **A** bio-inspired small network | **B** connectome-inspired sub-circuits | **C** real simulated connectome |
|---|---|---|---|
| What | 10–20 sensors → 4–6 drives → 6–10 action units, hand-authored weights | A plus circuit models with published structure: mushroom-body memory, looming detector, suppression hierarchy, ring-attractor compass | Whole-brain LIF (Shiu) or a large sub-network at runtime |
| Complexity | Low | Medium | Very high |
| CPU | ~100–300 multiply-adds per brain tick | ~1–3k per tick (sparse code) | ~127k neurons, ~50M synapses: one brain at best near real time on a fast CPU (third-party ports, unverified); many creatures impossible |
| Memory | < 1 KB per creature | 1–4 KB per creature, shared weights | Hundreds of MB of weights |
| Determinism | Full (fixed tick, seeded RNG, host-authoritative) | Full (same) | Hard (large float state, solver order) |
| Debuggability | Every number has a name | Good if every unit is named | Practically a black box |
| Multiplayer | Host runs it, clients get intentions | Same | Host cost per brain far too high |
| Save/load | Drives + memory ≈ 100–300 bytes | Same + a few KB of memory weights | Full neuron state, impractical |
| Modifiable | Weights are data (JSON/Resource) | Same | Needs neuroscience tooling |
| Licence | Own work | Own implementation of published principles; any real topology only from **CC-BY** data (hemibrain/MaleCNS), with attribution | FlyWire data **non-commercial**; the MIT code does not change that |
| Commercial use | Yes | Yes (CC-BY attribution) | Not with FlyWire without permission |
| Gameplay value | High, the value is in the inputs and states | High plus learning and structured corruption | **No gain over A/B**: its outputs must still be mapped to a hand-made behaviour menu (the Eon lesson) |
| Risk | Low | Medium (tuning) | Very high |
| Maintainability | High | Medium | Low |

**Honest note (§14 of the brief).** Variant A **is** a utility AI with
leaky-integrator states, just written as a weight matrix. A well-built
utility AI with the same sensors gives about the same moment-to-moment
behaviour. The matrix form is still worth choosing because it gives
**memory, corruption and debugging one shared representation**: a corruption
is a named edit of a weight; a memory is a learned gain on an edge; the
inspector shows the same numbers the creature uses. Without memory and
corruption, a utility AI is the simpler and better choice.

**Recommendation: A as the backbone, selected B modules where they create
observable play, no C at runtime.** Real connectome data only offline
(§12).

## 5. Architecture (hybrid)

```text
WORLD (host)                    stimuli: players, noise events, light, scents,
  ↓                             creatures, traces, rift energy, weather
SENSORS  (per creature, tiered)  range, line of sight, falloff, attention
  ↓                             → normalised sensor vector
DRIVES + GAINS                  leaky integrators; hunger/fear/… scale sensors
  ↓
NETWORK (weights as data)       action units, mutual inhibition, hysteresis
  ↓   ↖ MEMORY (bounded traces modulate gains/weights)
  ↓   ↖ CORRUPTION PROFILE (named perturbations)
INTENTION                       {action, target, urgency}
  ↓
CLASSICAL AI (existing)         steering, hop/fall, obstacle checks, taming, combat
  ↓
ANIMATION (existing)            clips, OctantFacing, speed-matched cycles
```

Why hybrid and not full neural control: the network never produces
coordinates or motor output. Navigation over terraces, the fox's hop physics
and the stepped pixel animation already work and stay deterministic. A full
neural motor controller (like flybody) would only reproduce what the
existing clips already express, at high cost and risk.

**Code shape (proposal).**
- `CreatureSenses` (pure data): builds the sensor vector from a stimulus
  query and needs no scene.
- `StimulusField` (host): a spatial hash of stimuli per chunk. Noise events
  come from the rift tool (dissolve, fight), sprinting, doors and falls;
  later A8 audio reuses the same events.
- `CreatureBrain` (pure data): drives, weights, memory, corruption and
  `tick(senses, dt) → Intention`.
- `BrainProfile` (Resource/JSON): per species weights, gains, time constants
  and memory limits.
- Existing creature nodes: keep movement, animation and interaction, and
  execute the `Intention` instead of their own `match state` decisions.
- `CreatureSimulation` (host): owns every brain, ticks them in batches at a
  fixed rate and handles LOD (§9).
- Serialisable end to end, so it runs headless on the dedicated server.

## 6. Perception instead of omniscience

| Sensor | Model | Needs |
|---|---|---|
| Sight | Cone + range, one line-of-sight ray (tiered), darkness shortens range (`night_factor`, lamps) | ray budget |
| Looming | Angular size + closing speed of any body (the LPLC2/GF idea) → escape trigger | positions, velocities |
| Noise | Events with loudness falloff; walls damp them | new noise event bus |
| Vibration | Nearby dissolve, fall, heavy build (ground-borne, ignores walls) | same bus |
| Light | Local light level (sun/moon curve + lamp budget from A4.5) | light query |
| Scent | Decaying trail points (player path, food, blood/echo), wind-free diffusion by age | trail buffer per chunk |
| Touch | Collision/contact | physics |
| Creatures | Nearby kin/prey/predator, alarm events | spatial hash |
| Change | "Novelty": the terrain edit revision in the home range changed → curiosity or fear | edit revisions |

Gameplay that follows: sneaking up (slow = no looming), approaching with the
wind of your trail, night approaches, loud rift work scaring animals away,
hiding behind walls. It also changes A7 catching: the loop line becomes a
stimulus the creature perceives and reacts to.

## 7. Creatures as biological systems (examples)

Only **Moosling** and **Fadenfuchs** exist. The others are [FICTION]
proposals, and their existence is a user decision.

**Fadenfuchs** (wild, rare, rich clip set, not yet tameable)
- Sensors: sight cone, looming, noise, scent trail, light.
- Drives: fear, curiosity, fatigue.
- Behaviour: rests in day spots (sit/sleep clips); watches the player from a
  distance (curious); a fast approach triggers the looming escape;
  a slow, calm approach lets curiosity win.
- Memory: "danger here" traces at places where it was scared (hit, loud
  dissolve); it avoids them for a few days and then forgets.
- Prey/pounce: pounce at small movers (later small critters, or particles
  as a stand-in).

**Moosling** (Sylvaroth fragment, companion-capable)
- Sensors: calm or hectic player, kin, Sylvaroth traces, light.
- Drives: trust (already exists), fear, curiosity, fatigue.
- Behaviour: groups loosely with kin, sleeps under roots or trees at dusk,
  approaches slowly.
- Memory: "this player was calm/fed me" → faster trust; "hit me" → slower.
- Trace: reacts to Sylvaroth traces (looks up, stops). This is already
  planned for A7 (§14.3).

**Mottenwesen** [FICTION, does not exist]
- Orbits lamps through a dorsal-light rule (the real mechanism, §1.3).
- Dark is safe, light is a trap; swarms by local alignment.
- A clean example of real behaviour that looks magical.

**Wurzelferkel** [FICTION, does not exist]
- Roots up soil and plants by scent, defends a territory.
- Needs ecology/farming (§11); fits only after farming.

**Slime**: stays a combat test with its FSM; **no change** (no gain).

## 8. Learnable normal behaviour

The player learns creatures by observing them. That only works if normal
behaviour is **consistent, routine-based and visible**:

- Daily routines come from drives plus the clock, so the same creature does
  the same things at the same times: forage in the morning, rest at noon,
  sleep at its spot at dusk.
- Stable individual traits: each spawn gets small seeded weight offsets
  (bold/shy), constant over its life, readable ("this fox is bold").
- **Bestiary as observation log** (A7 discovery book). Watching a creature
  do something fills a behaviour note ("Sleeps under roots at dusk", "Flees
  from running"). This turns observation into discovery XP and makes
  deviations **legible**, because the book shows what is normal.
- Later deviation (§10) is only meaningful against this baseline.

## 9. Performance and LOD

The brain is cheap; the **sensor queries** are the cost. A fixed brain tick
decoupled from the 60 Hz motion:

| Tier | Who | Brain | Sensors |
|---|---|---|---|
| Active | within ~24 m of any player or on any player's screen | 10 Hz | full (line-of-sight rays budgeted per frame) |
| Nearby | resident chunks | 2 Hz | cheap (distance, no rays) |
| Background | non-resident, but with state worth keeping (memory, corruption, tamed/stored) | event-based: closed-form drive and memory decay on wake-up | none |
| Sleeping | everything else | none; rebuilt from the seed like today | none |

Budget target (to measure in the prototype): **≤ 1 ms per frame on the host
for 100 active creatures**, sensors included. Batching over
`PackedFloat32Array` in one `CreatureSimulation` loop, not per-node
`_physics_process`. GDScript first; a GDExtension only if profiling shows
it. No GPU (the Compatibility renderer and a headless server give no useful
compute path). No ONNX/PyTorch at runtime (nothing to infer; weights are
authored or learned by simple rules).

## 10. Memory and learning (bounded)

```text
experience (stimulus + outcome)
  → valence signal (reward: calm contact, fed; punishment: hit, loud blast, fall)
  → memory trace {context key, valence −1..1, strength 0..1, last game minute}
  → gain on the matching sensors / bias on approach-avoid units
  → future reaction
```

- Context keys: a **place cell** (8 m grid cell), a **stimulus kind** (noise
  type, scent kind), an **actor** (player id). This is the mushroom-body
  idea: sparse context, one learned valence per context.
- Capacity: ≤ 8 traces per creature; the weakest is evicted.
- Decay: half-life per species (e.g. fear of a place 2 game days, trust in a
  player 10 game days). The formula is closed-form, so sleeping creatures
  decay correctly on wake-up.
- Bounds: valence is clamped; memory only adjusts gains within ± a
  species-defined range. It cannot create new actions or remove fleeing
  entirely, so "a creature breaks unpredictably" is impossible by
  construction.
- Save: only creatures with traces, corruption or a companion role get a
  record (~200 bytes); everything else stays seed-rebuilt. The records live
  in per-region files like `edits/*.dkst`, not in the capped `save.json`.
- Debug: every trace is visible and editable in the inspector (§13); a
  `forget` debug action exists.

## 11. Ecosystem (controllable emergence)

Plant → stimulus → creature → behaviour → environment change → other
creatures can work if the loop is **bounded by design**:

- Populations never reproduce freely; spawn slots stay seeded per chunk
  (as today). Ecology changes **weights and routines**, not counts, except
  through explicit, capped slot states.
- Resources are deterministic patches with fixed regrowth timers (a new
  concept; today dissolved props never regrow, and that rule stays for
  player-dissolved props).
- Effects are bounded modifiers with decay (e.g. a scent-rich meadow raises
  foraging in that region by at most X).
- Every cross-creature effect goes through stimuli, so it shows up in the
  debugger.

Verdict: meaningful only with farming/food, which is **not in the Alpha**.
Proposal: after the Playtest, together with farming.

## 12. Distortion instead of stronger stats ("corruption")

A corruption profile edits the same representation the healthy creature
uses:

| Perturbation | Example | Scenario |
|---|---|---|
| Dead sensor | player sensor gain 0 → ignores the player completely | 1 |
| Phantom stimulus | several creatures receive the same stimulus at a spot with nothing there | 2 |
| Gain shift | light gain ×3 → leaves food and seeks lamps | 3, 4 |
| Sign flip | threat → approach instead of flee | 4 |
| Latency / jitter | reactions 1–2 s late, or one frame of a wrong clip in a routine | 5 |
| Swapped memory | trust trace inverted | 6 |

```text
NORMAL                         CORRUPTED
food ↑  threat ↑  light ↓      food ↑  threat ↑  light ↑↑
→ search food                  → go to the light source
threat → flee                  threat → approach
```

Assessment of the six scenarios:

| # | Scenario | Works? | Why |
|---|---|---|---|
| 1 | No longer reacts to the player | **Yes, strong and cheap** | Only against a learned baseline (§8) |
| 2 | Several animals react to an empty spot | **Yes, the strongest** | Readable, cheap, works in a calm tone too ("animals sense a trace"); ties into the resonance loop |
| 3 | Ignores normal food | Later | No food system yet |
| 4 | Reacts to an ignored stimulus | **Yes** | A gain change is enough, e.g. drawn to rift energy |
| 5 | Normal with a small error | Risky | Easily read as a bug; needs a subtle cue (A8 silence cue, pixel shimmer) and must be repeatable |
| 6 | A known creature returns slightly changed | **Yes, for persistent individuals** | The companion/stored creatures from A7 |

Rules against the "looks like a bug" risk:
- It is always repeatable.
- It is always accompanied by a subtle presentation cue.
- It is always recorded in the bestiary as "not normal".

**Tone is a user decision.** Canon is calm and magical today; scenarios 2
and 4 fit that tone as mystery, while 1, 5 and 6 lean towards unsettling
horror.

## 13. Debugging (no black box)

- **Brain inspector** (dev mode): click a creature to open a `CanvasLayer`
  panel with sensors, drives, gains, network outputs as bars, the chosen
  intention, a 10 s sparkline history, memory traces and the active
  corruption (edited weights highlighted against the species baseline).
- **World overlays**: the sight cone and line-of-sight ray, noise/vibration
  rings, scent trail points, place cells with learned valence (red/green),
  the intention target line (ImmediateMesh). A `Label3D` above each creature
  shows its top action.
- **Trace recorder** (headless too): per-creature JSONL of sensors → action
  per tick, for bug reports and balancing.
- **Scenario tests**: scripted stimuli → expected intention (golden
  behaviour tests in `game/tests/`), including every corruption perturbation
  and memory decay.

```text
ENTITY: fadenfuchs_c12_-4
SENSORS   sight_player 0.55  looming 0.08  noise 0.12  light 0.34  scent 0.20
DRIVES    fear 0.13  curiosity 0.61  fatigue 0.40
OUTPUT    approach 0.61  flee 0.07  rest 0.22  idle 0.10
INTENTION approach(player_1)  urgency 0.4
MEMORY    place(-3,7) −0.6 s0.8 · actor(player_1) +0.3 s0.5
```

## 14. Save, multiplayer, determinism

- The host owns every brain; clients get position, animation and an
  intention id. The inspector reads host data (dev only).
- Mob replication is **not in A5** today, so it has to be added when this
  lands (A7 at the latest).
- Fixed brain tick, xorshift RNG per spawn (already in the code), no global
  RNG; state is saved at full precision (JSON `full_precision`, the 64-bit
  RNG state as a string), so load/save is exact (proven in the prototype).
- Save schema bump with migration (existing pattern); creature records in
  region files, not in `save.json`.

## 15. Lore connection (options, nothing forced) [FICTION]

The existing canon already has the right hook: the resonance loop **Trace →
Observation → Resonance → World reaction → Manifestation → Insight**.
"Observation" can literally mean observing creature behaviour.

| Option | Fit | Changes canon? |
|---|---|---|
| Ancient forces act on perception: near traces, creatures' stimulus weights shift (animals look toward an empty spot = scenario 2) | Very good; the A7 Moosling-Sylvaroth reaction is exactly this | No, it is an interpretation of "World reaction" |
| Fragments carry an original pattern: all Mooslings share Sylvaroth's weights and synchronise near its traces | Good | Adds a detail to "fragments" |
| Moon-energy rifts (Selunara: dream, memory, forgetting) distort perception and memory → corruption | Good for tone, but the rifts are a **deliberately open mystery** | Partly answers it; only as tier-1 folk belief |
| The player reads patterns (a diegetic, simplified inspector as a "resonance lens" field ability) | Interesting, later | New ability |
| The Ancients' "language" consists of stimulus changes | Poetic, hard to make playable | Adds canon |
| A dungeon shows a being's inner processing | See §16 | New content (dungeons are planned post-Playtest) |

## 16. A dungeon that works like a network

Rooms as units: sensory chamber (inputs: light, sound, element), relay
corridors (weights), inhibitory rooms (block when active), integrator rooms
(fill slowly, stay active = persistent state), a ring room (a rotating
activity bump = head-direction attractor, re-anchored by light), a memory
room (remembers what the player did last visit = mushroom body), output
gates. The player learns by experiment which room activates, blocks, relays
or remembers.

- Feasibility: good as a puzzle grammar on the cave layer (A4.6) and the
  planned resonance dungeons (§14.4).
- **This is the one place where real connectome data makes sense**: a small
  CC-BY motif (e.g. the central-complex ring from hemibrain/MaleCNS,
  extracted offline with attribution) as a layout seed, static, with no
  runtime cost.
- After the Playtest.

## 17. Three concepts

### Concept A: low risk, "The fox that notices" (Fadenfuchs)

- **Lore**: a shy wild animal whose trust has to be earned; no new canon.
- **Gameplay**:
  - Sneaking and calm approach (looming, noise, sight at night).
  - It avoids places where it was scared for a few days.
  - It watches the player from a distance.
  - Routine rest spots.
  - Bestiary notes.
  - It prepares A7 catching, because the creature perceives the loop.
- **Architecture**: `CreatureSenses` + `CreatureBrain` (A backbone) +
  looming (B) + a ≤ 4-trace place memory. The existing fox movement, hop
  physics and clips execute intentions.
- **Data flow**: StimulusField → senses → drives → network → intention →
  `fadenfuchs.gd` motion.
- **Performance**: ~20 µs per brain tick (estimate, to measure), 10/2 Hz
  tiers.
- **Effort**: medium-small (prototype 2–3 sessions, integration 2).
- **Risks**:
  - Tuning so the behaviour stays readable.
  - The noise bus must exist.
- **Extensions**: scent trails, prey/pounce, juveniles following adults.
- **Why Duskroot**: it turns the rare fox into an observation challenge
  instead of a wandering sprite.

### Concept B: medium risk, "Fragments that remember" (Moosling)

- **Lore**:
  - Mooslings carry a shared Sylvaroth pattern.
  - They react together to its traces.
  - They remember how a player treated them.
- **Gameplay**:
  - Mushroom-body memory per actor and place (trust speeds taming, harm
    slows it).
  - Loose groups with alarm calls (one flees, kin notice).
  - Circadian sleep spots under roots.
  - Synchronised trace reactions (scenario 2 in a calm tone).
  - The companion keeps its memory.
- **Architecture**: Concept A plus:
  - Sparse context code with learned valence.
  - A kin stimulus channel.
  - A shared species profile with individual seeded offsets.
  - Records in region files.
  - Replicated intentions.
- **Performance**: ~50 µs per brain tick; memory ≤ 8 traces.
- **Effort**: medium (depends on A7 catching and A5 mob replication).
- **Risks**:
  - The existing taming flow and its test must stay green.
  - Memory must not make taming frustrating.
- **Extensions**:
  - Base residents with routines.
  - Corruption profile for a "changed" Moosling (if the tone allows).
- **Why Duskroot**: it makes the Moosling-as-fragment canon playable
  without explaining it.

### Concept C: experimental, "The listening chamber" (special place + special being)

- **Lore** [FICTION]:
  - A cave chamber (post-Playtest) where a being navigates with a visible
    ring of light, its "compass".
  - Resonance with the player's element shifts it.
- **Gameplay**:
  - A puzzle dungeon built from network rooms (§16).
  - The being's heading bump reacts to light landmarks the player places.
  - Misleading it opens paths.
- **Architecture**:
  - A ring-attractor module whose topology is extracted offline from a
    CC-BY connectome (hemibrain/MaleCNS central complex, ~50–200 units) by a
    Python script into a shipped JSON with attribution.
  - A rate model at 20 Hz; GDScript first.
- **Performance**: one instance, ~0.1 ms per tick (estimate).
- **Effort**: high (a new creature through the Blender pipeline, a dungeon,
  puzzle design).
- **Risks**:
  - Scope.
  - Players may not see the difference from a scripted compass.
  - Licence attribution must be done right.
  - Never FlyWire data without permission.
- **Extensions**: more motifs as dungeon wings (memory wing, escape wing).
- **Why Duskroot**: real science as a mystery the player decodes by
  experiment, which fits "Observation → Insight".

## 18. Prototype (built 2026-09-28, isolated)

An isolated prototype that does not touch the game:

```text
game/prototype/neuro/          (excluded from exports)
    neural/      CreatureBrain, BrainProfile, network + memory
    sensors/     CreatureSenses, StimulusField, noise events
    creatures/   a test fox driving the existing Fadenfuchs clips
    simulation/  CreatureSimulation, LOD tiers, fixed tick, replay hashing
    debug/       brain inspector, overlays, trace recorder
```

One creature (Fadenfuchs) on a flat test arena with scripted stimuli, three
swappable brains:
- **A classic**: the current FSM logic, omniscient as today.
- **B bio-inspired**: Concept A (senses, drives, network, looming, place
  memory).
- **C nearest-to-real**: B with a mushroom-body memory using realistic
  proportions (sparse context code, compartment-like valence outputs,
  dopamine-like teaching) and the Ache 2019 looming formula.

Measured comparison:
- Scenario outcomes (sneak, sprint, loud dissolve, repeated scare, night).
- Tester predictability.
- µs per tick for 1/100/500 instances.
- Determinism (replay hash).
- Save/load exactness.

Integration into the game only if B/C show an observable gain over A.

### 18.1 Results (2026-09-28)

Built as planned in `game/prototype/neuro/` (excluded from exports; no game
file changed; the lab puppets the real Fadenfuchs node with its decision code
switched off).

How to run it:
- Benchmark: `Godot --headless --path game --script res://prototype/neuro/run_benchmark.gd`
  writes `artifacts/neuro-prototype/benchmark.md` / `.json`.
- Lab: `Godot --path game res://prototype/neuro/neuro_lab.tscn`, interactive, or
  with `-- --capture` for eight comparison shots `lab_*.png`.

Behaviour, same scripted situations for each brain (M4, GDScript):

| Situation | A classic (today) | B bio | C mushroom |
|---|---|---|---|
| Player walks straight at the fox | lets you come to 1.5 m, watches | flees at 3.4 m (looming) | flees at 4.0 m |
| Player sprints at it | flees at 5.5 m | flees at 10.3 m | flees at 11.2 m |
| Sprint past, behind a wall, 5 m | **flees through the wall** (omniscient) | hears it damped, turns, stays | same as B |
| Loud rift blast 10 m away | ignores it | flees | flees |
| Player stands calmly at 5.5 m | comes to 3 m, watches | comes to 3 m (curiosity, trust) | watches from 6 m |
| Share of time near a scare place the next day (16 foxes; A with the same scare = no memory) | 78 % | **58 %** | **49 %** |
| Same after 7 game days (forgetting) | 81 % | 66 % | 69 % |
| Same run twice / save-load mid-run | identical / exact | identical / exact | identical / exact |
| Save size of one brain | 95 B | 232 B | 1.9 KB |
| Cost per brain tick | ~5–10 µs | ~40–70 µs | ~130–280 µs |
| 100 foxes, LOD tiers (10/2 Hz, background event-based) | 0.02 ms/frame | 0.1–0.15 ms/frame | 0.5 ms/frame |
| 100 foxes, all at 10 Hz | 0.1 ms/frame | 0.6–0.8 ms/frame | 2.1–2.6 ms/frame |

Verdict (Opus):
- **B shows an observable gain over A**:
  - Walls and darkness matter.
  - Noise scares.
  - A direct approach reads differently from a calm one.
  - The fox avoids a scare place for days and then forgets.
  - It stays deterministic, saves exactly and fits the ≤ 1 ms budget with LOD
    tiers.
  - The existing identity ("comes closer to a calm player") is kept.
- **C** learns and generalises more strongly but costs 3–5× more and is
  harder to read. Its inspector shows "KC synapses changed", not named traces.
  It should only return for the Moosling (Concept B) if generalisation turns
  out to matter there.
- Found by the prototype, needed before integration:
  - The game has no local obstacle avoidance; a fleeing fox runs into a wall
    and stops.
  - A noise event bus.
  - Tuning of shyness: flight distance and memory strength. These are design
    values for the user.
- Remaining limits of the prototype:
  - Flat arena, one player, no terrain steps.
  - The classic port is 1:1 apart from the documented deviations in
    `brain_classic.gd`.
  - Timings vary ±30 % between runs on a loaded machine.

## 19. What should not be built

- No runtime whole-brain simulation (C at runtime).
- No FlyWire data in the shipped game without permission.
- No neural motor control.
- No ML runtime (ONNX/PyTorch).
- No free-running population ecology.
- No neural brain for the Slime (the FSM is enough for a combat test).

## 20. Decisions (user, 2026-09-28) and open questions

| Topic | Decision |
|---|---|
| Tone | **Calm, magical mystery**: only "animals sense a trace" (scenario 2) and "reacts to a new stimulus" (scenario 4); no horror strand, no unsettling scenarios 1, 5, 6 |
| Prototype | **Build the isolated Fadenfuchs prototype now** (§18); it does not touch the game |
| Plan | If the prototype convinces: **Concept A (Fadenfuchs) and Concept B (Moosling) in A7**; Concept C not planned |
| Lore | Accepted: Ancient forces act on perception (interpretation of "World reaction"); fragments share a pattern (Mooslings/Sylvaroth); moon-energy rifts distort perception and memory, **only as tier-1 folk belief** (the rifts stay an open mystery) |

Still open (the originally listed questions 1–3 and 5 are answered above):

1. Tone: stay calm and magical (mystery only), or add unsettling/horror
   elements (corruption scenarios 1, 5, 6)?
2. Prototype: build the isolated Fadenfuchs prototype (§18) now, or keep
   this as research until A7?
3. Which concepts go into the plan (A for A7? B with A7 catching? C after
   the Playtest with caves)?
4. New creatures (Mottenwesen, Wurzelferkel, …): do they become real
   creature designs, and when?
5. Lore: which of the §15 options are acceptable, especially using the
   moon-energy rifts for perception distortion?
6. Ecology (§11): after the Playtest with farming, or not at all?

## 21. Side findings (outside this topic)

- **Mobs do not collide with player-built structures**: `STRUCTURES` is
  missing from their collision mask and ground snapping ignores plates.
- `ElementMatrix.multiplier` is not used by combat.
- `Documentation/domains/entities/current-state.md`, `known-issues.md` and
  `milestones.md` (2026-09-24) still say mobs, AI and taming do not exist.
- AGENTS.md says mobs keep `CardinalFacing`, but all three built creatures
  use `OctantFacing`; the comment in `octant_facing.gd:7` is stale too.
