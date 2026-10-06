# The Ancients (Die Uralten) — canonical mythology core

Status: `Accepted as canonical concept` (user, 2026-09-26). Implemented so far:
the element palette v2 (the eight forces as element ids) and the static
`AncientRegistry` (`game/scripts/entities/ancient_registry.gd`) with the
Moosling as Sylvaroth's fragment. The Alpha only **teases** the Ancients;
everything else is planned in [alpha-plan.md §14](../../plan/ancients.md#14-the-ancients-user-decisions-2026-09-26).
Source: the user's concept "DUSKROOT — DIE URALTEN" (long form) and its task
summary, both supplied in chat 2026-09-26. The principles below are canon; the
concrete appearances, history and final truths may be extended later.

Models: [art/blender/ancients/README.md](../../../art/blender/ancients/README.md).

## 1. Core idea

Duskroot was shaped by forces older than today's world order: **the Ancients**.
They are not gods (no thrones, sacrifices or quest-giving). In them the line
between **creature, element and landscape** blurs: an Ancient can be a being,
a force of nature, the origin of an element, part of the world and a memory of
an older age at once. The inhabitants know fragments only — gods, nature
spirits, extinct titans — and none of these explanations needs to be complete.

**Guiding sentence:** the Ancients do not *tell* Duskroot's story; they explain
why the world feels the way it does. Meeting one should read as
*"it was here the whole time"*, never *"ah, the nature boss"*.

## 2. Eight forces, eight Ancients

Five **terrestrial** forces shape landscape, climate, creatures and cycles.
Three **celestial** forces follow other rules (time, cycles, memory,
perception, creation, cosmic order, space, maybe reality itself) and are
exceptionally rare.

| # | Force | Ancient | Title | Principle | Body plan (silhouette first) | Core |
|---|---|---|---|---|---|---|
| 1 | Nature / life | **Sylvaroth** | The Warden of Roots | growth → decay → return → new growth | humanoid nature colossus of ancient wood, stone, roots, moss; branch antlers like tree crowns | living green life core |
| 2 | Earth / stone | **Gaiathyr** | The Buried Colossus | permanence, depth, matter (counterpart of water) | golem colossus on fists and feet (two huge arms, two short pillar legs; the model stays two-armed as delivered, user 2026-10-02, which replaces the four-armed rig of 2026-09-30; the golem itself replaced the earlier "quadruped, no humanoid golem", user 2026-09-30); basalt, granite, strata, mineral veins | mineral condensation |
| 3 | Water / change | **Nerevyth** | The Everflowing One | everything changes; flow, adaptation | serpentine, body dissolves into moving water | flowing sphere / water heart |
| 4 | Fire / transformation | **Pyrathos** | The Ember Sovereign | transformation (wood → ash, ore → metal, old land → new soil) | low, heavy, many-limbed volcanic organism (salamander/insect); obsidian shell, fire only inside the cracks | white-hot ember |
| 5 | Ice / preservation | **Iskariel** | The Silent Frost | preservation, stillness, memory | elegant quadruped (stag/wolf/spirit/crystal), long legs, crystal antlers | perfectly preserved crystal heart |
| 6 | Sun | **Aurelion** | The First Flame of the Sky | creation, energy, light — *what is visible* | cosmic four-winged bird (not a bird, not an angel); light, crystal, glowing membranes | miniature sun |
| 7 | Moon | **Selunara** | The Dreaming Veil | dream, memory, secret, forgetting, cycles — *what is hidden* | floating manta/moth veil, partly mist, particles, shadow | eclipse-like core |
| 8 | Star | **Astravae** | The Unwritten Star | cosmos, origin, possibility, the not-yet-existing — *what is unknown* | abstract, fragmented: star core, floating shards, energy threads, separated parts defying gravity | tiny star |

The mapping is canonical at the level of the basic idea; later design may add
facets (e.g. earth also as memory, water also as forgetting) without breaking
the identity. **Star is not "stronger magic"**: it must feel fundamentally
different from Sun and Moon.

Shared visual rules: strong readable silhouettes, organic forms, natural
materials, an elemental core that is a symbol of the being (never a generic
game crystal), controlled emission, no armour, no modern structures, no
standard fantasy-god look, high quality in the large forms; all eight must
look like the same world produced them.

## 3. Moosling = fragment of Sylvaroth

Canonical interpretation: Mooslings are fragments/splinters of the nature
energy once bound to Sylvaroth — not body parts; his essence may have broken
apart into the world. A Moosling is small, independent, maybe playful, not
necessarily intelligent, and carries a tiny part of an ancient force. The
player sees a cute creature; the world may know something very old lives in it.

**Fragment creatures** in general carry a tiny share of an Ancient's force and
are never mini-bosses. Designs may differ completely; their bond is resonance,
not look. Seeds from the concept: fire fragment stores heat, ice fragment
preserves objects, moon fragment is fully visible only at night. Essence can
also appear as plants, crystals, resources, special monsters, rare NPCs,
artefacts and phenomena.

Fragment creature names from the user's avatar briefing (2026-09-29; the
Kiesel-Molch, Glutkäfer and Eisschnepfe are built since 2026-09-30, the others
come after the alpha release): nature Moosling (passive), earth **Kiesel-Molch**
(neutral, defensive), water **Gezeiten-Fragment**, flame **Glutkäfer**
(hostile, aggressive), frost **Eisschnepfe** (hostile, lurking hunter), sun
**Solar-Fragment**, moon **Mond-Fragment**, star **Stern-Fragment**.

**Avatars**: the player's temporary resonance form of an Ancient (crack
colour, costume, aura, signature skill), unlocked by the bond with the
Ancient plus its energy-tree node; decisions in
[alpha-plan §17](../../plan/avatars.md#17-avatars--resonance-forms-of-the-ancients-user-briefing-2026-09-29).

## 4. Not element bosses — the resonance loop

Design rule: never "here is the fire boss, kill it, unlock fire". The
relationship runs

**Trace → Observation → Resonance → World reaction → Manifestation → Insight**

- **Traces** (an Ancient can exist unseen): Sylvaroth — giant roots, odd trees,
  green rifts, Mooslings, ancient stones; Gaiathyr — moving rocks, giant
  footprints, crystal veins, underground rumbling; Nerevyth — water flowing
  against the current, wandering rivers, strange water creatures; Pyrathos —
  warm rocks, rumbling, glowing cracks; Iskariel — frozen ruins, animals
  undecayed for centuries, sudden frost; Aurelion — unusual sunbeams, plants
  growing only at certain times, golden light; Selunara — dreams, blurred
  memories, moon-energy rifts, places that look different at night;
  Astravae — meteorites, strange crystals, impossible physics, stars that
  seem to move.
- **Resonance**: the player does not defeat an Ancient but resonates with its
  force (example: a dying grove near a shrine; bring water back, plant,
  remove a harmful creature; the place lives again; Sylvaroth resonance rises).
- **Manifestation** can be extremely subtle (the forest falls silent, the
  Moosling looks up, part of a giant antler shows between the trees, gone).
- **The player leaves traces**: resonance may change an area permanently (dead
  forest → new plants, animals, resources, enemies, structures, paths).
- **Ancients are neither good nor evil**; each follows its principle
  (Sylvaroth protects a forest over a village, Pyrathos burns one because fire
  belongs to the cycle, Nerevyth moves a river and floods a settlement).
  Supporting one force can hurt another — real consequences without a morality
  system.
- **Boss fights end in calming, never in death** (user 2026-09-30): an Ancient
  can be fought in phases, but the fight ends when it calms (sinks down, bows,
  withdraws into its element); it is never killed. Every Ancient therefore has
  combat clips with environment attacks and a calming clip, and body-plan rigs
  follow the user's Ancients briefing (2026-09-30).

## 5. World generation and dungeons

Regions may carry a **resonance signature** that biases generation.
Combinations from the concept: Nature+Water → lush forest with living streams;
Nature+Moon → bioluminescent flora, night rifts; Earth+Star → alien
gravity-defying crystal monoliths; Fire+Earth → volcanic rifts, magma geysers;
Ice+Water → frozen rivers/cascades, preservation zones; Sun+Nature →
exceptional growth; Moon+Water → mirroring, dreamlike waters. Single
signatures: high Sylvaroth = denser, more plants, more Mooslings, rare nature
resources; Moon = changed at night, glowing plants, other creatures, changed
light; Star = extremely rare, strange materials, alien land.

Dungeons are **remnants of a resonance**, not "temple of element X":
Sylvaroth — underground root network that grows while you play; Gaiathyr —
caves inside a living mountain; Nerevyth — cave system with shifting water
ways; Pyrathos — volcano whose rooms change by heating/cooling; Iskariel —
preserved ruin where nothing ages; Selunara — rooms and paths work differently
at night / by moon phase; Astravae — normal geometry partly stops applying.
(Aurelion has no dungeon line yet.)

## 6. Three-tier lore

1. **What the world believes** — folk tales, legends, religious readings,
   wrong explanations (dead, sleeping, defeated, sacrificed, departed).
2. **What the player discovers** — ruins, artefacts, monuments, rifts,
   resonance shrines, fragments, observations.
3. **The actual truth** — understood only very late; deliberately kept open.

## 7. Long-term role

The Ancients are long mysteries threaded through the whole game, not "end
bosses 1–8". A player may find an Astravae clue early and understand it much
later — a narrative layer parallel to survival/exploration.

## 8. Deliberately open (part of the worldbuilding, do not canonise)

Whether they created the world; whether they were originally eight; why they
vanished; whether they can die; whether they are gods; whether they act
consciously; whether Sun, Moon and Star come from the same reality; whether
Astravae is from Duskroot's world at all; whether they communicate; whether
today's world is a remnant of an older civilisation; what lies behind the
moon-energy rifts.

## 9. Decisions on the existing canon (user, 2026-09-26)

| Topic | Decision |
|---|---|
| Light, Shadow | **Removed completely** (no element, no UI, no rift style); old saves fall back to `nature` |
| Storm | **Becomes Water** (Nerevyth); old saves are rewritten `storm` → `water` |
| Earth, Water | **Added** as base elements; base (terrestrial) = nature, earth, water, flame, frost |
| Sun, Moon, Star | Stay evolutions; **all three extremely rare**, availability bound to lore (supersedes "moon energy is common") |
| Strength matrix | **Rebuilt** (ElementMatrix v2): flame > frost, nature · frost > water, nature · earth > flame, frost · nature > earth, water · water > flame, earth; sun > moon > star > sun, plus sun > frost, moon > water, star > earth. First pass, balanced in A6 |
| Resonance in the Alpha | **Teaser only**; the full system is documented and built after the alpha release (user 2026-09-30) |
| Models | Git LFS; rebuilt **last** in the Blender queue |

Ids stay `flame` and `frost` (display "Flamme"/"Frost"); the lore names
Feuer/Eis are the Ancients' forces for the same ids.

## 10. Sylvaroth in the game: promo/dev test stage only (user, 2026-09-30/10-01)

Sylvaroth's Blender clips play in the real game only on a small bounded test
stage generated in the normal grass biome (`--stage=ancient`, `AncientStage`),
where the TikTok captures steer him by script (`AncientActor`); he never
appears in normal play (§14.3). He is no Entity with health. Look as
reviewed (C+ body, mint glow) plus a green chest light; his torn soil wears
the baked ground set under him; only his body casts the sun/moon shadow; he
tramples cover like every mob; 17 sounds (wood, stone, organic with a mystic
layer). In the final promo shot only the Ancient is visible. His runtime
files ship in normal builds (user 2026-10-01). He walks at the world's 100 ms
beat in three gaits (walk, slow stride, brisk march) with start and stop
transitions and quarter turns, and each foot has its own ground contact
(shadow, push in the cover, step sound, dust, print), in main since
2026-10-02 (user 2026-10-01; idle, emerge and the attacks keep their approved
beat). On the test stage his clips deal blows through `WorldImpacts` (test
values; in main since 2026-10-02).
Technical details:
[docs/pipeline/README.md](../../../docs/pipeline/README.md#sylvaroth-in-the-game-test-stage-and-script-api-branch-featuresylvaroth-integration-2026-09-3010-01).
