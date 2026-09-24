# DUSKROOT — BLENDER PIXEL-ART PRODUCTION PIPELINE
## PHASE 1: RIFTHOLLOW CHARACTER FOUNDATION

> Canonical implementation brief for the Blender-based Duskroot character pipeline.
> This file is intended to be preserved in the repository and treated as the source of truth for this workstream.

---

# 0. SESSION SAFETY / PARALLEL CLAUDE CODE WORK

This work runs **in parallel with another Claude Code session** that continues autonomous development of Duskroot.

Before modifying anything:

1. Inspect the current repository state.
2. Inspect `git status`, current branch, worktrees, uncommitted changes and recent commits.
3. Determine which files/directories appear to be actively modified by the other Claude Code session.
4. Avoid overlapping edits whenever possible.
5. Prefer a dedicated branch and dedicated Git worktree for the Blender pipeline.
6. Never discard, reset, overwrite or clean changes that may belong to the parallel session.
7. Never run destructive Git commands against unknown work.
8. Re-check Git state before touching shared documentation or integration files.
9. Keep Blender-, render-, export- and Rifthollow-specific work isolated until integration is actually required.
10. If a shared file must be changed, make the smallest possible additive change and document the reason.

Recommended conceptual isolation:

```text
branch:
feature/blender-pixel-pipeline

worktree:
../Duskroot-BlenderPipeline
```

Adapt names to the existing repository conventions.

Forbidden unless explicitly justified and known-safe:

```text
git reset --hard
git clean -fd
git checkout -- .
git restore .
force push
blind rebases over unknown parallel work
overwriting another session's uncommitted files
```

The Blender pipeline session owns primarily:

```text
Blender assets
Rifthollow master asset
render tooling
pixel post-processing
direction renderer
sprite export
sprite-sheet building
pipeline documentation
```

The parallel autonomous-development session owns primarily:

```text
general gameplay
world systems
unrelated UI
unrelated gameplay code
general game progression
other currently active features
```

Do not block the other session.

---

# 1. GOAL ARCHITECTURE

Build a professional, reproducible:

```text
REFERENCE
→ 3D MODEL
→ TEXTURE
→ RIG
→ ANIMATION
→ 8-DIRECTION RENDER
→ PIXEL PROCESSING
→ INDIVIDUAL FRAMES
→ SPRITE STRIPS
→ FINAL SPRITESHEETS
→ METADATA / GODOT-READY OUTPUT
```

pipeline for Duskroot.

The first and only production target in Phase 1 is:

# RIFTHOLLOW

The Blender master asset becomes the long-term **source of truth**.

Rendered sprites are generated build artefacts.

Do not return to manually generating every facing and animation frame separately.

---

# 2. PHASE SPLIT

## PHASE 1 — NOW

Implement only:

```text
Rifthollow
+
Blender Pixel-Art Pipeline
+
Reusable Character Rig
+
Animation Foundation
+
8-Direction Renderer
+
Pixel Processing
+
Frame Export
+
Sprite Strip Export
+
Real Sprite Sheet Builder
+
Metadata
+
Minimal Godot-ready output / preview
```

The Rifthollow must become a complete vertical slice.

---

## PHASE 2 — LATER

Do NOT implement Phase 2 assets now.

### Other characters / mobs

Examples:

```text
Milo
Fadenfuchs
Moosling
Slimes
Spinne
Froschwesen
Affenwesen
Mottenwesen
Bosses
future creatures
```

### Environment / props

Examples:

```text
trees
stumps
rocks
boulders
bushes
plants
houses
ruins
stairs
fences
collectables
structures
environment props
```

Phase 1 architecture must be reusable for these later assets, but Phase 2 must not begin until the Rifthollow pipeline is complete.

---

# 3. GIT AND BINARY ASSET SAFETY

`.blend` files are binary and not meaningfully mergeable.

Treat Blender master assets deliberately.

Preferred canonical file:

```text
art/blender/characters/rifthollow/rifthollow_master.blend
```

Only this workstream should modify that file.

Do not create chaotic variants such as:

```text
rifthollow_final.blend
rifthollow_final2.blend
rifthollow_new.blend
rifthollow_REAL_final.blend
```

Use:

```text
Git
+
clear milestones
+
Blender incremental backup only where useful
```

Commit meaningful milestones independently.

Before every commit:

- check for unrelated changes
- stage only files owned by this workstream
- verify that files from the parallel Claude session are not accidentally included

---

# 4. PRESERVE THIS FILE

This Markdown file is the canonical implementation brief.

At the beginning of work:

1. Determine its repository location.
2. Ensure it is copied or moved into an appropriate durable project documentation location if it is currently outside the repository.
3. Keep the original intact.
4. Do not silently rewrite the specification.
5. If implementation discoveries require deviations, record them separately as implementation notes.
6. Never replace this master brief with a shortened summary.

Recommended conceptual location:

```text
docs/pipeline/DUSKROOT_BLENDER_PIXEL_PIPELINE.md
```

Use the existing project documentation structure if there is already a better canonical location.

---

# 5. AUDIT THE EXISTING PROJECT FIRST

Before building anything:

Inspect the relevant Duskroot repository.

Search for:

```text
Rifthollow
idle
walk
sprite
animation
character
foundation
direction
Blender
pixel
spritesheet
render
Godot
```

Identify:

- current Rifthollow images
- current Idle frames
- current South Idle
- previous 4-direction sprites
- previous 8-direction sprites
- old foundation files
- previous animation pipeline
- old 2D skeleton experiments
- Blender files
- character documentation
- frame dimensions
- anchor/pivot conventions
- Godot SpriteFrames
- active art-style rules
- previous generated assets
- active export paths

Do not invent new standards where good standards already exist.

---

# 6. RIFTHOLLOW REFERENCE — SOUTH IS PRIMARY

The current **Idle images** are the character reference.

The most important reference is:

# SOUTH IDLE

Use the current South-facing Idle asset as the primary canonical design reference.

Some other current direction images contain strange **ear-like shapes**.

Those are NOT valid character features.

They are generation artefacts.

## Therefore:

South primarily defines:

- head shape
- silhouette
- body proportions
- arm shape
- leg shape
- foot shape
- face
- white details / cracks
- material character
- overall identity

Other directions may provide secondary information.

But:

> If another direction conflicts with South, South wins.

Especially:

# DO NOT MODEL EARS.

Do not reinterpret these artefacts as horns, ears or appendages.

---

# 7. DO NOT JUST EXTRUDE THE SOUTH SPRITE

The South asset is a design reference, not a blueprint for a flat extrusion.

Construct a plausible volumetric 3D character.

The character must work from:

```text
South
South-East
East
North-East
North
North-West
West
South-West
```

No paper-thin cutout.

No front sprite extruded backwards.

No fake geometry that only works from one camera.

---

# 8. COMMUNITY RESEARCH BEFORE FINALIZING THE PIXEL LOOK

Research current community workflows for:

```text
Blender 3D to Pixel Art
Blender Pixel Art Sprite Sheet
Blender 8 Direction Sprite Rendering
Blender RPG Sprite Generator
Blender Eevee Pixel Art
Blender Orthographic Sprite Rendering
Blender Pixel Character Animation
Blender Sprite Sheet Automation
```

Study practical implementation ideas, not just finished screenshots.

Pay particular attention to workflows inspired by:

## KitagawaGameDev
**How To Make Pixel Art In Blender – The Complete Guide**

Relevant topics:

```text
render setup
live pixel preview
camera
outlines
pixel art vs pre-rendered CGI
modeling
texturing
animation
rendering scripts
normal pass
Aseprite
final sprite sheet
```

## Efeitos Visuais Brasil
**Automatic Pixel Art Animations in Blender**

Relevant topics:

```text
automatic pixel animation
4 directions
8 directions
16 directions
Blender scripting
automatic sprite sheets
```

## Blender Studio
**Exploring 3D Pixel Art in Blender**

Relevant topics:

```text
EEVEE
NPR
pixel-style shading
render look
```

Also inspect useful open-source implementations and architectural ideas from projects such as:

```text
SpriteSheetMaker
blender_directional_spritesheets
BlenderSpriteGenerator
DirectionalSpriteBatchRender
blender_renderActions
```

Before using code from any project:

- inspect license
- inspect Blender compatibility
- inspect architecture
- avoid introducing unnecessary dependencies

Use them primarily as reference implementations.

---

# 9. DO NOT GLUE RANDOM ADD-ONS TOGETHER

Community projects are:

```text
reference implementations
architecture inspiration
algorithm examples
```

They are not automatically production dependencies.

Prefer:

```text
Blender Python
+
bpy
+
small maintainable project scripts
+
minimal external dependencies
```

If an open-source project has an excellent solution for:

```text
sprite packing
direction iteration
frame rendering
camera framing
sheet assembly
```

adapt the concept or integrate carefully after license review.

Avoid making the entire production pipeline dependent on abandoned Blender add-ons.

---

# 10. BLENDER MCP

Use the existing Blender MCP.

First verify:

```text
connection
Blender version
scene access
Python execution
object creation
material editing
armature editing
render execution
image saving
```

Do not replace a functioning MCP setup without a concrete reason.

Use MCP for interactive authoring and control.

For repetitive production tasks, implement real Blender Python tools.

Do not issue hundreds of individual MCP actions where one reusable function can do the job.

Preferred conceptual API:

```python
render_character(...)
build_sprite_sheet(...)
validate_export(...)
```

---

# 11. CANONICAL MASTER ASSET

Create one canonical Rifthollow master file.

Example:

```text
rifthollow_master.blend
```

Suggested conceptual organization:

```text
RIFTHOLLOW
│
├── CHARACTER_ROOT
├── ARMATURE
├── GEO
│   ├── body
│   ├── head
│   ├── arm.L
│   ├── arm.R
│   ├── leg.L
│   └── leg.R
│
├── MATERIALS
├── RIG_CONTROLS
└── EXPORT_ROOT

DUSKROOT_RENDER
│
├── CAMERA_RIG
├── LIGHT_RIG
├── TURN_TABLE
└── RENDER_HELPERS
```

Use a better structure if justified.

The principle is:

- semantic naming
- predictable hierarchy
- no random `Cube.001`
- no random `Material.013`
- clean collections
- reproducible scene

---

# 12. LONG-TERM REUSABLE CHARACTER

The Rifthollow must NOT be built only for Idle.

Model and rig must support future animation needs such as:

```text
Idle
Walk
Run
Sprint
Jump
Sprint Jump
Attack
Fight
Hit
Death
Sleep
Interact
Use Item
Carry
Cast
Emotes
Cutscenes
future gameplay animations
```

Do not animate all of them now.

But do not create a rig that prevents them later.

---

# 13. MODELING PRINCIPLE

The model is optimized for sprite production, not for cinematic close-ups.

Priority:

# SILHOUETTE FIRST.

Important:

- clear head shape
- readable shoulders
- readable arms
- readable hands
- readable legs
- readable feet
- obvious facing direction
- strong diagonals
- recognizable South view

Avoid:

- microscopic sculpt detail
- pores
- realistic skin noise
- unnecessary subdivisions
- tiny geometry
- complexity invisible at sprite resolution

---

# 14. PIXEL-AWARE MODELING

Community 3D→pixel workflows demonstrate an important principle:

Some forms may need slight exaggeration to survive low-resolution rendering.

Allowed when needed:

- slightly larger hands
- clearer feet
- greater arm/leg separation
- simplified head forms
- silhouette reinforcement
- controlled spacing between limbs

Do this only for sprite readability.

Do not redesign the Rifthollow into a new chibi character.

South reference identity remains authoritative.

---

# 15. TOPOLOGY

Build clean deformable topology.

Pay particular attention to:

```text
shoulders
elbows
wrists
hips
knees
ankles
neck
torso
```

The mesh must:

- deform cleanly
- support organic blob-like motion
- avoid collapsing joints
- avoid needless polycount

---

# 16. MODEL TURNAROUND QUALITY GATE

Before rigging:

Generate a turnaround:

```text
South
SE
East
NE
North
NW
West
SW
```

Still pose only.

Compare South directly against the reference.

If South does not clearly read as the same Rifthollow:

# DO NOT RIG YET.

Fix the model first.

---

# 17. TEXTURE STRATEGY

This is pixel-art production.

Do not build 4K PBR texture sets.

Prefer deliberately small textures such as:

```text
32×32
64×64
128×128
```

Use only larger maps when clearly justified.

Pixel textures must use:

```text
Closest / Nearest
```

No bilinear filtering.

Use appropriate color space:

```text
Base color → sRGB
Data masks → Non-Color
```

---

# 18. RIFTHOLLOW MATERIAL

The Rifthollow is predominantly dark.

But:

# BLACK MUST NOT BECOME SHAPELESS.

Use a small number of clear tonal bands.

Conceptually:

```text
deep shadow
shadow
body base
light
small highlight
```

Exact count is visual, not dogmatic.

Avoid smooth CGI gradients across the entire body.

---

# 19. WHITE DETAILS / CRACKS

The white markings are core character design.

They must:

- be anchored to the 3D source
- remain stable across directions
- deform correctly with animation
- preserve identity
- not randomly change per frame

Possible implementation:

```text
UV texture
mask
material layer
controlled emission component
```

Do not paint different markings independently on exported sprites.

---

# 20. PIXEL-ART MATERIAL PIPELINE

Test a controlled NPR / toon workflow in EEVEE.

Conceptually:

```text
Lighting
↓
limited shading bands
↓
hard / controlled ramp
↓
limited character palette
```

Potential techniques:

```text
Shader to RGB
Color Ramp
Constant interpolation
Emission mixing
Diffuse / Principled input
```

Choose the simplest system that produces the correct Duskroot look.

Do not build node complexity for its own sake.

---

# 21. OUTLINES

Community workflows commonly use:

```text
Freestyle
Grease Pencil
inverted hull
normal-based outlines
compositor outlines
```

Evaluate whether outlines actually improve Duskroot.

Do not add thick comic outlines just because tutorials use them.

Use outlines only when they improve:

- silhouette clarity
- readability
- consistency with existing Duskroot style

---

# 22. CAMERA

Create a permanent:

```text
DUSKROOT_SPRITE_CAMERA
```

Use:

```text
ORTHOGRAPHIC
```

No perspective-FOV distortion across directions.

Camera remains fixed.

Character rotates.

---

# 23. CAMERA ANGLE

Match the existing Duskroot visual language:

```text
top-down
3/4
2.5D
```

Avoid:

- extreme top-down
- side-scroller
- frontal JRPG camera
- perspective camera distortion

Determine a suitable elevation from the existing game art.

After selection, treat it as a pipeline constant.

---

# 24. EIGHT DIRECTIONS

Return to:

```text
N
NE
E
SE
S
SW
W
NW
```

No manually redrawn directions.

No primary mirroring workflow.

Use the actual 3D model.

Typical turntable:

```text
0°
45°
90°
135°
180°
225°
270°
315°
```

Determine the correct mapping once.

Store centrally.

---

# 25. ROTATE CHARACTER, NOT CAMERA

Preferred architecture:

```text
Camera = fixed
Lights = fixed
Character Direction Root = rotated
```

Advantages:

- consistent perspective
- consistent framing
- deterministic output
- simple export logic

If lighting demands a different approach, document the deviation clearly.

---

# 26. PIXEL LOOK — CORE PRINCIPLE

The result must NOT look like:

> normal Blender render + mosaic filter.

Target:

> convincing pixel-art sprite generated from 3D.

Pipeline concept:

```text
pixel-aware model
+
pixel-aware textures
+
limited lighting
+
orthographic camera
+
low logical resolution
+
controlled palette
+
hard pixel grid
```

---

# 27. LOGICAL RESOLUTION

Start with a small logical render.

Recommended initial candidate:

```text
64×64 logical render
```

Final frame:

```text
256×256
```

Using:

```text
4× Nearest Neighbor
```

Also test only a small number of meaningful alternatives if needed:

```text
80×80
96×96
128×128
```

Do not create endless resolution matrices.

Pick the value that visually matches Duskroot best.

---

# 28. NO HIGH-RES-FIRST DEFAULT

Avoid:

```text
2048×2048 CGI render
↓
pixel filter
↓
256×256
```

Prefer:

```text
native low-resolution composition
↓
palette control
↓
integer upscale
```

---

# 29. PIXEL GRID

Final sprites require a consistent pixel grid.

No:

- mixed pixel sizes
- subpixel shimmer
- soft interpolation
- arbitrary fractional scaling

Upscale only via:

```text
Nearest Neighbor
```

with an integer factor.

---

# 30. ANTI-ALIASING

Explicitly control:

- render samples
- film filter
- material edges
- alpha edges
- shadow edges

The final game sprite should use clean pixel clusters.

If necessary:

```text
alpha threshold
```

Final exported sprite should preferably use:

```text
Alpha ∈ {0,255}
```

---

# 31. PALETTE CONTROL

3D rendering can generate hundreds of nearly identical colors.

Avoid that.

Test deterministic palette reduction.

Reasonable starting point for Rifthollow:

```text
16–32 effective colors
```

Not a rigid target.

Visual quality wins.

Do not use dithering by default.

Only use it if it demonstrably fits the Duskroot style.

---

# 32. NORMAL / AUXILIARY PASSES

Community workflows sometimes use normal passes and other auxiliary buffers.

Evaluate:

```text
normal
depth
object mask
material mask
shadow
```

Use them only if they improve:

- pixel shading
- outline generation
- post-processing
- reliable material separation

Do not add render passes with no practical use.

---

# 33. LIVE PIXEL PREVIEW

Build or configure a fast pixel-preview workflow.

During modeling and texturing, quickly verify:

```text
hand visibility
foot visibility
face readability
silhouette readability
white marking visibility
pixel cluster quality
```

Do not wait until final export to discover that important features disappear.

---

# 34. RIG ARCHITECTURE

Build a clean reusable Rifthollow rig.

At minimum, meaningful controls for:

```text
ROOT

COG / PELVIS
SPINE
CHEST
NECK
HEAD

ARM.L
FOREARM.L
HAND.L

ARM.R
FOREARM.R
HAND.R

THIGH.L
SHIN.L
FOOT.L

THIGH.R
SHIN.R
FOOT.R
```

Potential additions:

```text
foot IK
hand IK when useful
pole controls
body squash
head squash
torso deformation
secondary blob deformation
```

---

# 35. DEFORMATION

The Rifthollow is not a normal human.

Character-specific deformation is allowed and desired.

Potential controls:

```text
body squash/stretch
subtle blob compression
head deformation
torso breathing
landing compression
attack anticipation
```

Do not make the character constantly wobble like jelly.

---

# 36. CONTROL RIG VS DEFORM RIG

Where useful, separate:

```text
CONTROL RIG
```

from:

```text
DEFORM BONES
```

Animation controls should be understandable.

Avoid chaotic auto-generated bone structures.

---

# 37. WEIGHT PAINT

Automatic weights may be used as a starting point.

Then inspect real deformation.

Pay special attention to:

```text
shoulders
elbows
hips
knees
neck
hands
feet
```

White markings must not distort badly during deformation.

---

# 38. BLENDER ACTIONS

Animations must exist as clean Blender Actions.

Examples:

```text
RIFTHOLLOW_IDLE
RIFTHOLLOW_WALK
RIFTHOLLOW_RUN
RIFTHOLLOW_JUMP
RIFTHOLLOW_ATTACK_01
RIFTHOLLOW_HURT
RIFTHOLLOW_DEATH
```

Do not bind animation data to directional duplicates.

---

# 39. ONE RIG — ONE ANIMATION — EIGHT DIRECTIONS

Critical architecture:

Do NOT create:

```text
WalkNorth
WalkSouth
WalkEast
...
```

as separate authored animations.

Instead:

```text
RIFTHOLLOW_WALK
```

exists once.

Then:

```text
Walk Animation
×
8 Character Rotations
=
8 Directional Sprite Animations
```

---

# 40. ANIMATION STYLE

Animation is authored in 3D.

Final presentation remains pixel art.

Use:

```text
clear poses
strong silhouettes
controlled timing
limited final sampled frames
```

More frames do not automatically mean better pixel animation.

---

# 41. STEPPED ANIMATION

Evaluate:

```text
Constant interpolation
Stepped keyframes
Animation on twos
Animation on threes
selected render frames
```

The internal rig motion may be smoother.

The exported sprite animation may sample only selected frames.

---

# 42. MOTION BLUR

Always disabled for sprite rendering.

```text
Motion Blur = OFF
```

---

# 43. FIRST ANIMATION — IDLE

After rigging:

# IDLE FIRST.

Idle should show:

- subtle breathing
- slight weight shift
- organic life
- minimal head motion
- subtle arm response
- planted feet

Avoid:

- exaggerated belly pumping
- permanent jelly motion
- attack stance
- large root translation

---

# 44. RIG MUST SUPPORT FUTURE ANIMATION

Do not optimize the rig only for Idle.

Before finalizing the rig, test a few extreme poses:

```text
arms raised
deep crouch
one-leg lift
torso twist
jump anticipation
attack anticipation
```

No full animations required.

The purpose is to prove the rig is reusable.

---

# 45. STATIC EIGHT-DIRECTION FOUNDATION FIRST

Before rendering the full Idle:

Use one neutral pose.

Render:

```text
N
NE
E
SE
S
SW
W
NW
```

Create a contact sheet.

Check:

- character identity
- size consistency
- silhouette
- head
- feet
- hands
- white markings
- no ears
- camera
- lighting
- pixel scale
- anchor

This is a hard quality gate.

If weak:

fix it before proceeding.

---

# 46. SOUTH QUALITY GATE

Compare rendered:

```text
SOUTH
```

against the current South Idle reference.

Do not copy pixel-for-pixel.

Ask:

```text
Does this clearly look like the same character?
```

If not:

fix model/materials before continuing.

---

# 47. SPRITE FRAME STANDARD

Final individual frames should be:

```text
256×256
RGBA PNG
transparent
```

if the existing project standard is still 256×256.

Verify the real project standard first.

---

# 48. ANCHOR

Frame placement must remain stable across:

- all directions
- all animations
- all frames

Prefer existing Duskroot convention.

Conceptually:

```text
bottom-center
```

If `[128,192]` remains the project standard, preserve it.

Do not auto-crop each frame independently for final animation placement.

That causes sprite wobble.

---

# 49. FIXED CANVAS

All frames use the same canvas dimensions.

Example:

```text
256×256
```

The character moves inside the canvas.

The canvas does not chase the character bounding box.

---

# 50. RENDER AUTOMATION

Build reusable Blender Python tooling.

Conceptual API:

```python
render_character(
    character="rifthollow",
    action="idle",
    directions=8,
    output_profile="duskroot_pixel"
)
```

The function should resolve:

- action
- frame range
- sample frames
- direction rotation
- camera
- lighting
- render profile
- naming
- output directories
- post-processing
- metadata
- sheet generation

---

# 51. CENTRAL PROFILE

Avoid magic numbers distributed across scripts.

Create one canonical profile concept:

```text
DUSKROOT_PIXEL_PROFILE
```

Containing values such as:

```text
logical_width
logical_height

output_width
output_height

integer_scale

camera_elevation
camera_rotation
ortho_scale

direction_order
direction_angles

alpha_threshold
palette_limit

render_engine
samples

frame_anchor

output_format
```

---

# 52. DIRECTION MAPPING

Conceptual example only:

```json
{
  "S": 0,
  "SW": 45,
  "W": 90,
  "NW": 135,
  "N": 180,
  "NE": 225,
  "E": 270,
  "SE": 315
}
```

Determine the real Blender orientation.

Then store it centrally.

---

# 53. FRAME SAMPLING

Each Action should have export metadata such as:

```text
action
start_frame
end_frame
sample_frames
loop
fps
```

Example:

A 24-frame Blender animation may export only 8 selected sprite frames.

Keep this deterministic.

---

# 54. INDIVIDUAL FRAMES

Generate deterministic frames first.

Naming example:

```text
rifthollow_idle_s_000.png
rifthollow_idle_s_001.png
...
rifthollow_idle_ne_000.png
...
```

Keep individual frames available for debugging and rebuilds.

---

# 55. SPRITE STRIPS

Also generate per-direction strips.

Examples:

```text
rifthollow_idle_s_strip.png
rifthollow_idle_se_strip.png
...
```

Frames arranged horizontally.

---

# 56. REAL SPRITESHEETS

Primary final product:

```text
rifthollow_idle_sheet.png
```

Recommended structure:

```text
columns = animation frames
rows    = directions
```

Canonical direction order:

```text
N
NE
E
SE
S
SW
W
NW
```

unless the project already has a different established order.

Choose one canonical order and use it everywhere.

---

# 57. SPRITESHEET DIMENSIONS

Example:

```text
8 directions
8 frames
256×256 per frame
```

Conceptually yields:

```text
2048×2048 spritesheet
```

for an 8×8 layout.

Do not hardcode this.

Calculate dimensions from:

- frame size
- direction count
- frames per direction

---

# 58. SPRITE SHEET BUILDER

Implement a reusable builder.

Conceptual API:

```python
build_sprite_sheet(
    frames,
    direction_order,
    frame_size,
    layout="directions_as_rows"
)
```

Outputs:

```text
PNG
+
metadata JSON
```

---

# 59. METADATA

Generate metadata for every sheet.

Example:

```json
{
  "character": "rifthollow",
  "animation": "idle",

  "directions": [
    "N",
    "NE",
    "E",
    "SE",
    "S",
    "SW",
    "W",
    "NW"
  ],

  "frame_size": [256, 256],

  "logical_render_size": [64, 64],

  "frames_per_direction": 8,

  "rows": 8,
  "columns": 8,

  "loop": true,

  "fps": 6,

  "anchor": [128, 192]
}
```

Actual values must be generated from configuration.

Never manually duplicate constants in multiple places.

---

# 60. OPTIONAL ASEPRITE SUPPORT

Aseprite may be used for:

```text
visual inspection
preview
palette analysis
comparison
sheet validation
```

But:

The production pipeline must NOT require manual Aseprite cleanup.

Reason:

If later we change:

```text
rig
animation
material
camera
lighting
```

we must be able to regenerate all final sprites.

Do not directly hand-edit generated frames as the canonical workflow.

If manual art corrections become truly necessary:

build a separate correction/overlay strategy.

---

# 61. POST-PROCESSING

Create deterministic post-processing.

Potential pipeline:

```text
raw logical render
↓
alpha cleanup
↓
palette quantization
↓
optional outline cleanup
↓
nearest-neighbor integer upscale
↓
frame validation
↓
sheet assembly
```

Do not use generative image models for final animation frames.

---

# 62. RAW VS FINAL OUTPUT

Keep stages separate.

Example structure:

```text
renders/raw/
renders/logical/
exports/frames/
exports/strips/
exports/sheets/
exports/metadata/
exports/contact_sheets/
```

This makes failures traceable.

---

# 63. PIXEL QA

Automate practical validation only.

Check:

```text
correct dimensions
correct frame count
all directions present
alpha channel exists
no empty frames
no unexpected crop
integer upscale confirmed
canvas identical
anchor identical
expected naming
spritesheet dimensions valid
```

Optional:

```text
palette count
bounding-box drift
foot-position drift
```

Do not build a huge conventional unit-test suite for artwork.

---

# 64. VISUAL QA

Automated tests are insufficient.

Generate contact sheets for:

```text
model turnaround
pixel turnaround
idle all directions
key poses
final idle sheet
walk all directions
final walk sheet
```

Inspect them critically.

---

# 65. NO IMAGE ROTATION AFTER RENDER

Directional sprites must come from 3D rotation.

Correct:

```text
rotate 3D character
→ render
```

Incorrect:

```text
render South PNG
→ rotate image 45°
```

---

# 66. NO DIAGONAL MIRRORING

Because a full 3D model exists:

render every direction.

Do not rely on:

```text
SE = mirror(SW)
```

Asymmetric details must remain correct.

---

# 67. LIGHTING

Create reusable:

```text
DUSKROOT_CHARACTER_LIGHT_RIG
```

Goals:

- readable dark character
- clear form
- controlled shading
- limited gradients
- stable look across frames

Lighting must be deterministic.

Avoid HDRI dependency unless there is a very strong reason.

---

# 68. SHADOWS

Evaluate whether character shadow should be:

```text
baked into character render
```

or preferably:

```text
separate shadow layer
```

A separate shadow can provide more flexibility in Godot.

Do not bake an arbitrary ground plane into every character sprite unless intentionally required.

---

# 69. TRANSPARENT BACKGROUND

Final output:

```text
Film → Transparent
PNG
RGBA
```

No baked background color.

---

# 70. GODOT OUTPUT

Outputs should be Godot-ready.

But because another Claude Code session is working on the game:

Avoid invasive integration.

First generate:

```text
exports
metadata
preview
integration notes
```

A separate isolated preview scene is acceptable.

Do not refactor the live Player scene without necessity.

---

# 71. TEXTURE FILTERING

For Godot integration, preserve:

```text
Nearest
```

No linear filtering.

Avoid mipmaps for character sprites unless there is a specific reason.

---

# 72. PREVIEW TOOL

Provide a lightweight preview method capable of:

```text
select animation
select direction
play animation
view 1×
view 2×
view 4×
cycle directions
```

Possible implementations:

```text
small isolated Godot preview scene
Python preview
generated contact sheets
```

Do not build an oversized debug application.

---

# 73. IDLE VERTICAL SLICE

The first complete production test:

```text
RIFTHOLLOW
+
IDLE
+
8 DIRECTIONS
+
REAL PIXEL RENDER
+
FINAL SPRITESHEET
```

Do not move on until this pipeline works end-to-end.

---

# 74. WALK AS SECOND TEST

Then implement:

```text
RIFTHOLLOW_WALK
```

Use it to validate:

- foot planting
- deformation
- arm swing
- direction readability
- diagonals
- frame sampling
- sheet builder

---

# 75. FUTURE RIFTHOLLOW ANIMATION FOUNDATION

After Idle + Walk succeed:

prepare clean infrastructure for future Actions.

Only implement additional animations required by current Duskroot documentation.

Do not generate dozens of unused Actions.

---

# 76. RIFTHOLLOW DEFINITION OF DONE

Phase 1 Rifthollow is complete only when at least the following exist:

```text
[ ] canonical South-driven character model
[ ] no erroneous ears
[ ] proper 3D volume
[ ] clean topology
[ ] UV layout
[ ] pixel-oriented textures
[ ] stable white markings
[ ] reusable material system
[ ] reusable character rig
[ ] useful deformation controls
[ ] future-animation-ready rig
[ ] Blender Action architecture
[ ] fixed orthographic camera
[ ] reusable lighting rig
[ ] 8-direction rotation system
[ ] static 8-direction turnaround
[ ] pixel render profile
[ ] deterministic postprocessor
[ ] individual frame exporter
[ ] sprite strip exporter
[ ] real sprite sheet builder
[ ] metadata generation
[ ] Idle animation
[ ] Idle 8-direction sprite sheet
[ ] Walk animation
[ ] Walk 8-direction sprite sheet
[ ] QA contact sheets
[ ] reproduction instructions
[ ] clean Git history
```

---

# 77. PIPELINE DEFINITION OF DONE

The pipeline must be reusable conceptually as:

```python
build_character_sprites(
    character="rifthollow",
    animations=["idle", "walk"]
)
```

And later in Phase 2:

```python
build_character_sprites(
    character="milo",
    animations=["idle", "walk"]
)
```

without rebuilding the entire infrastructure.

---

# 78. PREPARE FOR PHASE 2 — DO NOT IMPLEMENT IT

Architecture may anticipate static assets.

Conceptually:

```python
render_prop(
    asset="oak_tree",
    directions=8
)
```

or:

```python
render_prop(
    asset="rock_large",
    directions=4
)
```

But:

# DO NOT MODEL PHASE-2 ASSETS NOW.

No trees.

No rocks.

No houses.

No other mobs.

Rifthollow first.

---

# 79. DOCUMENTATION

Keep documentation concise and canonical.

Prefer updating existing project documentation rather than creating duplicates.

Required topics:

```text
BLENDER_PIXEL_PIPELINE
RIFTHOLLOW_MASTER
PIXEL_RENDER_PROFILE
SPRITESHEET_EXPORT
```

Do not create twenty overlapping Markdown files.

---

# 80. CLEAN UP ACTIVE DOCUMENTATION CONTRADICTIONS

Search active docs for older character strategies:

```text
4 directions
8 directions
2D Skeleton
Paper Mario
AI generated sprites
manual sprites
SpriteFusion
Blender bake
```

The new canonical rule for animated characters is:

```text
CANONICAL 3D BLENDER CHARACTER
→
ANIMATION ACTION
→
8-DIRECTION PIXEL RENDER
→
SPRITESHEET
```

Do not rewrite historical documentation unnecessarily.

Only update documents that would otherwise actively mislead future autonomous work.

Avoid large documentation conflicts with the parallel session.

---

# 81. GENERATED ASSETS

Clearly distinguish:

```text
SOURCE
.blend
textures
configuration
scripts
```

from:

```text
GENERATED
frames
strips
sprite sheets
metadata
contact sheets
```

Generated output must be reproducible from source.

---

# 82. NO GENERATIVE FINAL SPRITES FOR RIFTHOLLOW

For this pipeline:

Do not use an image-generation model to create final directional animation frames.

AI may:

- write code
- control Blender
- assist modeling
- analyze references
- review output
- perform QA

But final animation sprites must come from:

```text
Rifthollow 3D Master
```

This is required for consistency.

---

# 83. VISUAL SUCCESS CRITERION

Technical success is insufficient.

FAIL if the result looks like:

```text
generic low poly
voxel art
Minecraft
smooth generic toon render
normal CGI with mosaic filter
AI fantasy asset
plastic toy
```

SUCCESS when the first impression is:

```text
Pixel-Art Character
```

and only on closer inspection:

```text
This was likely rendered from 3D.
```

---

# 84. COMMUNITY WORKFLOW — USE JUDGEMENT

Community projects prove the general workflow.

Do not copy them dogmatically.

Compare techniques such as:

```text
native low-resolution render
Freestyle
toon ramp
normal pass
compositor pixelation
nearest down/upscale
palette reduction
camera rotation
character rotation
Aseprite cleanup
```

Choose the combination that visually fits Rifthollow and Duskroot best.

Document the final chosen combination briefly.

---

# 85. PERFORMANCE

Sprite bakes must be reasonably fast and reproducible.

Prefer EEVEE.

Do not use expensive Cycles rendering unless there is a concrete, demonstrated visual benefit.

Small sprite animation frames should render quickly.

---

# 86. HEADLESS CAPABILITY

Long-term pipeline should support Blender CLI rendering.

Conceptually:

```bash
blender \
  --background rifthollow_master.blend \
  --python render_character.py \
  -- \
  --character rifthollow \
  --animation idle
```

Blender MCP remains the authoring/control interface.

Batch production should not depend on manually clicking Blender UI.

---

# 87. VISUAL CHECKPOINTS

Create useful visual checkpoints:

```text
01_reference_analysis
02_model_south
03_model_turnaround
04_textured_turnaround
05_pixel_style_tests
06_final_pixel_profile
07_rig_pose_test
08_static_8_direction_pixel_test
09_idle_keyposes
10_idle_8_direction_contact_sheet
11_idle_final_sprite_sheet
12_walk_keyposes
13_walk_8_direction_contact_sheet
14_walk_final_sprite_sheet
```

Avoid dozens of meaningless variants.

---

# 88. GIT CHECKPOINTS

Reasonable commit structure:

```text
feat(blender): establish pixel sprite pipeline

feat(rifthollow): build canonical 3d model

feat(rifthollow): add pixel materials and textures

feat(rifthollow): add reusable animation rig

feat(render): add 8-direction sprite renderer

feat(render): add deterministic pixel processing

feat(export): generate sprite strips and sheets

feat(rifthollow): add idle action

feat(rifthollow): add walk action

docs(blender): document sprite production workflow
```

Adapt to repository conventions.

Before each commit:

- inspect parallel changes
- stage only owned files
- verify no accidental merge of unrelated work

---

# 89. DO NOT BLOCK THE PARALLEL SESSION

If a necessary file is being heavily modified by the other session:

Do not perform a large competing refactor.

Instead:

- keep Blender pipeline isolated
- create adapters
- document integration requirements
- defer invasive merge work
- preserve a clean future integration path

This workstream owns Blender and character asset generation.

The other session continues general game development.

---

# 90. AUTONOMOUS WORK

Work autonomously.

Do not stop for minor decisions such as:

```text
bone names
small topology choices
render samples
folder naming
script splitting
UV detail
minor shading decisions
```

Use:

```text
project evidence
South reference
community research
visual comparison
render tests
engineering judgement
```

and proceed.

Only stop for a real external blocker that cannot be solved from the repository, Blender or available tools.

---

# 91. NO ENDLESS EXPERIMENTS

A small number of meaningful render comparisons is acceptable.

Example:

```text
A: native low-res + toon ramp
B: native low-res + toon ramp + subtle outline
C: auxiliary-pass-assisted pixel shading
```

Then decide.

Do not produce thirty shader variants without progress.

---

# 92. SELF-CRITICAL VISUAL REVIEW

After important renders, explicitly check:

```text
Does this look like Duskroot?

Does it still look like the South reference?

Is the silhouette readable?

Is the pixel grid consistent?

Are there fake smooth gradients?

Are there accidental ears?

Do diagonals work?

Do feet remain readable?

Does the character stay correctly anchored?

Does animation wobble?

Would this be acceptable as a shipped game sprite?
```

If not:

fix it.

Do not mark a visual milestone PASS only because the script completed.

---

# 93. FIRST CONCRETE EXECUTION STEPS

Begin now.

## STEP A — ISOLATION

- inspect repository
- inspect Git status
- inspect branches/worktrees
- identify likely parallel-session changes
- create or use isolated worktree/branch
- define ownership boundaries

## STEP B — SECURE THIS BRIEF

- place this file in the project documentation structure
- preserve it as the canonical specification
- commit it on the Blender-pipeline branch if appropriate
- do not shorten or rewrite it

## STEP C — REFERENCE AUDIT

- find current Rifthollow Idle assets
- identify South
- establish South as primary canonical reference
- identify artefacts in other views
- explicitly reject the ear-like artefacts

## STEP D — COMMUNITY RESEARCH

Review the referenced community tutorials and open-source approaches.

Extract concrete implementation choices for:

```text
pixel rendering
camera
outlines
palette
direction rendering
frame consistency
sprite-sheet packing
```

## STEP E — BLENDER MCP AUDIT

Verify:

```text
Blender MCP
Blender version
Python API
scene control
render access
```

## STEP F — PIPELINE SKELETON

Create the reusable technical pipeline structure.

## STEP G — RIFTHOLLOW MODEL

Start actual modeling through Blender MCP.

Do not stop after planning.

---

# 94. FIRST CHAT OUTPUT

Your first chat response should be compact.

Use:

```text
STATE
PARALLEL-WORK ISOLATION
CANONICAL BRIEF LOCATION
RIFTHOLLOW REFERENCES FOUND
SOUTH REFERENCE
LEGACY ISSUES
COMMUNITY TECHNIQUES SELECTED
BLENDER MCP STATUS
FILES / SYSTEMS BEING CREATED
FIRST IMPLEMENTATION STEP
```

Then immediately implement.

Do not ask for another confirmation.

---

# 95. CONTINUOUS PARALLEL-SESSION AWARENESS

Because another Claude Code session is running concurrently, parallel-awareness is not a one-time startup task.

Re-check repository state at meaningful boundaries:

```text
before touching shared files
before committing
before merging/rebasing
before modifying active docs
before minimal Godot integration
after noticing unexpected changes
```

If new commits or modifications appear from the other workstream:

1. identify whether they overlap
2. avoid overwriting them
3. adapt locally
4. keep changes isolated
5. document any future merge requirement

Never assume the repository stayed unchanged during this session.

---

# 96. SESSION RECOVERY / HANDOFF

The Blender work may span multiple Claude Code sessions.

Maintain enough canonical state that a new session can continue without rediscovering everything.

Keep concise state such as:

```text
current phase
last completed milestone
current master blend file
current render profile
current scripts
known visual issues
known technical issues
next concrete action
parallel-integration concerns
```

Use existing project documentation/state conventions if available.

Do not create redundant logs.

The goal is recoverability, not diary writing.

---

# FINAL OBJECTIVE

At the end of Phase 1, the result must NOT merely be:

```text
one Blender model
```

It must be:

```text
                    RIFTHOLLOW MASTER
                           │
                           ▼
                  reusable animation rig
                           │
                           ▼
                    Blender Actions
                           │
                           ▼
             automatic 8-direction rendering
                           │
                           ▼
                  real pixel-art frames
                           │
              ┌────────────┴─────────────┐
              ▼                          ▼
       individual frames            sprite strips
              │                          │
              └────────────┬─────────────┘
                           ▼
                  REAL SPRITESHEETS
                           │
                           ▼
                  metadata / Godot
```

The Rifthollow must become a durable reusable character asset.

Future animations must be addable without rebuilding:

```text
model
textures
rig
camera
lighting
pixel style
direction system
export pipeline
spritesheet builder
```

# PHASE 1 ENDS ONLY WHEN REPRODUCIBLE, REAL, 8-DIRECTION PIXEL-ART SPRITESHEETS EXIST FOR THE RIFTHOLLOW.

Only then does:

# PHASE 2 — OTHER MOBS + WORLD PROPS

begin.
