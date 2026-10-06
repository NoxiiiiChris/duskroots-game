# Ancients rigging and animation briefing (user, 2026-09-30)

The user's original briefing for the eight Ancients, kept verbatim below as the reference for each Ancient's
rig archetype, bone names and animation suite. **Binding decisions that replace parts of it** (question rounds
2026-09-30 and the rules of 2026-10-01/02, see `docs/pipeline/README.md` "Ancients: order and production
pattern" and "Ancients pilot", and skill `duskroot-blender-sprites` §2, §4C and §5):

- **No animated GLB export to Godot**: Blender masters through the Blender pixel pipeline, 2.5D sprites in the
  game (the sprite rule stands); the Ancients are built one after another, each in its own fresh session.
- **Rigs**: the briefing's per-archetype rigs and bone names apply to every Ancient, built as our own rig from
  the UniRig guide joints (`creature_master` / `creature_rig`). Exception: Gaiathyr's source model is two-armed (a
  colossus on fists and feet) and stays so as delivered (user 2026-10-02); the four-armed archetype of §1.2 does
  not apply to it.
- **Motion**: procedural (harmonics, envelopes, springs), sampled at the key poses and keyed stepped (CONSTANT),
  on a natural stance, never on the rig's T/A-pose.
- **Locomotion** (CLAUDE.md, locomotion quality rule): gaits as functions of time at the world's 100 ms beat,
  start and stop transitions, turns in steps so a foot never turns or slides on the ground, motion data
  exported with the sprites (`feet_m`, `travel_m`); from the first version of every Ancient.
- **Clips**: the briefing's suite (Idle_Ambient, Resonance_Awaken, Attack_Primordial, locomotion) plus movement
  and combat clips per Ancient (Sylvaroth: 29 with his gaits, Gaiathyr: 39), boss fights end with calming, never
  death.
- **Environment attacks**: self-modelled FX layer (built from triangles, no polygon limit since 2026-10-02 but
  built efficiently (Sylvaroth keeps his 5-10k per effect group), rigged where sensible, ground-torn parts wear
  the ground), mandatory for every Ancient.
- **World contact** (CLAUDE.md, world contact rule): the body stands in the world through `ActorContact`,
  footfalls through `Footfalls`, every ability is a blow through `WorldImpacts` (`character.json` `abilities`);
  on the test stage only, with test values.
- **Look**: Duskroot pixel look C+ for the FX layer and (Sylvaroth's pick) the body.

---

# TASK: Automated Rigging & Animation Pipeline for the 8 Duskroot Ancients in Blender & Godot
You are the Lead Technical Animator and Python Pipeline Engineer for the dark fantasy game **Duskroot**.

We have downloaded 3D models (.glb format) of all **8 primordial Ancients** into our project directory: `./assets/models/ancients/raw/` (Files: `sylvaroth.glb`, `gaiathyr.glb`, `nerevyth.glb`, `pyrathos.glb`, `iskariel.glb`, `aurelion.glb`, `selunara.glb`, `astravae.glb`).

Your goal is to write and execute a batch Python script for Blender (`blender --background --python rig_and_animate_ancients.py`) that:
1. Imports each Ancient model.
2. Generates an anatomically correct Armature/Skeleton tailored to its unique silhouette.
3. Automatically weights the mesh to the bones (Voxel Heat Diffuse Skinning / Automatic Weights fallback).
4. Procedurally bakes a suite of canonical animations into NLA Action tracks.
5. Exports the game-ready animated models to `./assets/models/ancients/animated/` as GLTF/GLB with full PBR materials and Godot-compatible animation names.
---
## 1. THE 8 ANCIENTS: ANATOMY & RIGGING BLUEPRINTS
The Ancients do NOT share the same rig. Each belongs to a fundamentally different anatomical archetype:
### 1. Sylvaroth (Nature) — Humanoid Forest Colossus
- **Archetype:** Heavy Humanoid / Treant Biped.
- **Bone Hierarchy:** `Root` -> `Hips` -> `Spine_01..03` -> `Chest` -> `Neck` -> `Head` -> `Antler_L_01..03`, `Antler_R_01..03`.
  - Arms: `Clavicle` -> `Shoulder` -> `Elbow` -> `Wrist` -> `Fingers`.
  - Legs: `Thigh` -> `Knee` -> `Ankle` -> `Root_Foot`.
  - Foliage/Vines: 4 secondary dangle bones for hanging roots.
### 2. Gaiathyr (Earth) — Four-Armed Subterranean Colossus
- **Archetype:** Heavy Quad-Armed Brute (Centauric/Trogg).
- **Bone Hierarchy:** `Root` -> `Pelvis` -> `Lower_Spine` -> `Upper_Spine` -> `Broad_Head` (integrated, no long neck).
  - Upper Arms (Primary): Massive shoulder/elbow/hand bones for giant fists.
  - Lower Arms (Secondary): Smaller utility limbs beneath the chest.
  - Heavy Legs: Short, thick pillars with 2 bend joints each.
### 3. Nerevyth (Water) — Serpentine Aquatic Leviathan
- **Archetype:** Serpentine / Chinese Dragon / Sea Wyrm (No conventional legs).
- **Bone Hierarchy:** `Root` -> Chain of 16-24 Spine bones (`Spine_01` to `Spine_24`) with diminishing scale.
  - Head with 4 fin/whisker dangle bones.
  - Dorsal/Pectoral Fins: 4 bones per large fin for undulating wave movement.
### 4. Pyrathos (Fire) — 4-Legged Volcanic Salamander/Beast
- **Archetype:** Heavy Quadrupedal Volcanic Reptile (Low center of gravity).
- **Bone Hierarchy:** `Root` -> `Spine_01..04` -> `Heavy_Neck` -> `Wide_Head` -> `Lower_Jaw`.
  - 4 massive sprawled legs (`Hip` -> `Knee` -> `Ankle` -> `Foot` with IK targets).
  - Tail: 6 bone chain (`Tail_01..06`).
  - Carapace plates: 2 subtle breather bones along dorsal vents.
### 5. Iskariel (Ice) — Elegant Stalker / Frost Cervid
- **Archetype:** Slender Quadruped / Deer-Wolf hybrid with enormous antlers.
- **Bone Hierarchy:** `Root` -> `Spine_01..03` -> `Long_Neck_01..03` -> `Head` -> `Antler_Left_Tree`, `Antler_Right_Tree` (hierarchical branches).
  - Long, slender legs with high hocks (ungulate leg rig).
  - Tail: 4 mist-strand bones.
### 6. Aurelion (Sun) — Celestial Avian Organism
- **Archetype:** Four-Winged Bird of Light (Floating/Flying biped).
- **Bone Hierarchy:** `Root` -> `Torso` -> `Neck` -> `Crown_Head`.
  - Wings: 4 independent wing rigs (`Upper_Wing_L/R` with 4 bones, `Lower_Wing_L/R` with 4 bones).
  - Tail: 5 flowing celestial streamer bones.
  - Talons: 2 hanging landing legs.
### 7. Selunara (Moon) — Floating Moth / Manta Entity
- **Archetype:** Floating Ethereal Flyer (Non-humanoid).
- **Bone Hierarchy:** `Root` -> `Small_Core_Body` -> `Mask_Head` -> `Antenna_L/R` (flexible chains).
  - Wing Mantle: 2 massive crescent wings with 3 radial spine bones each for flapping and rippling.
  - Trailing Veil: 4 vertical hanging veil-chains (5 bones each) driven by physics/sine waves.
### 8. Astravae (Star) — Abstract Cosmic Organism
- **Archetype:** Orbital Floating Star-Core with Disconnected Shards.
- **Bone Hierarchy:** `Root` -> `Central_Nova_Core` (pulsing scale).
  - 6 to 8 floating satellite bones orbiting the core at varying distances and speeds.
  - Trailing energetic ribbons: 3 spline bone chains.
---
## 2. REQUIRED ANIMATION SUITE (ACTIONS PER ANCIENT)
For every Ancient, generate clean, looping Keyframe actions using procedural math (sin/cos harmonic motion, noise, spring physics) baked onto the bones:
1. **`Idle_Ambient` (Loop, 3-5s):**
   - Slow, majestic primordial breathing.
   - Secondary motion: Antlers/fins/feathers sway gently; earth/stone shifts with immense weight.
   - For floating Ancients (Nerevyth, Aurelion, Selunara, Astravae): undulating hover bobbing.
2. **`Resonance_Awaken` (One-shot, 4-6s):**
   - The Ancient reacts to player resonance.
   - Rears back, expands body/wings/plates, raises head, then pulses power outward.
   - Returns to an elevated, alert stance.
3. **`Manifestation_Cast` / `Attack_Primordial` (One-shot, 3-5s):**
   - Signature cosmic/elemental attack telegraph:
     - *Sylvaroth / Gaiathyr:* Massive ground slam / tectonic shockwave.
     - *Nerevyth:* Coiling serpentine strike and tidal surge.
     - *Pyrathos:* Throat expands, rears up, and stomps forward in eruption.
     - *Iskariel:* Lowering antlers, charging frost pulse.
     - *Aurelion:* 4 wings flare forward in a blinding solar corona discharge.
     - *Selunara:* Wings fold inward, veil expands, then releases an eclipse burst.
     - *Astravae:* Orbiting shards collapse into the core, then nova-explode outward.
4. **`Locomotion` (Loop, 2-4s):**
   - *Sylvaroth & Gaiathyr:* `Walk_Heavy` — Tremendous, slow, weighty ground-shaking strides.
   - *Pyrathos & Iskariel:* `Prowl_Quadruped` / `Gallop_Graceful`.
   - *Nerevyth:* `Swim_Serpentine` — Sine-wave undulation propagating from head to tail.
   - *Aurelion, Selunara, Astravae:* `Fly_Drift` — Majestic gliding and flapping through the air.
---
## 3. TECHNICAL SPECIFICATIONS & SCRIPT STRUCTURE
Write a standalone script: `scripts/pipeline/rig_and_animate_ancients.py`
```python
import bpy
import math
import os
from mathutils import Vector, Euler, Matrix
# Ensure headless operation and clean scene
bpy.context.preferences.view.show_splash = False
ANCIENTS_DIR = "./assets/models/ancients/raw/"
OUTPUT_DIR = "./assets/models/ancients/animated/"
os.makedirs(OUTPUT_DIR, exist_ok=True)
# Process loop:
# 1. Clean scene
# 2. Import GLB
# 3. Create Armature & Bone hierarchy based on detected Ancient name
# 4. Bind Mesh to Armature (Parent with Automatic Weights)
# 5. Build Keyframe Actions (Idle, Awaken, Attack, Locomotion)
# 6. Push Actions to NLA Tracks for Godot compatibility
# 7. Export GLTF (.glb) with:
#    - export_animations=True
#    - export_nla_strips=True
#    - export_format='GLB'
#    - export_apply=True
```

Key Requirements for Godot 4:

* All bone names must follow clean standard conventions (`Spine`, `Head`, `Arm_L`, etc.).
* Root motion / center-of-mass must remain on `Root` at `(0, 0, 0)` on the ground plane.
* Push all generated actions to individual NLA Tracks so Godot's `AnimationPlayer`parses them as separate animations automatically.
* Ensure transforms are normalized: Rotation `(0,0,0)`, Scale `(1,1,1)`.

Run this pipeline now and confirm the exported files are ready in Godot.
