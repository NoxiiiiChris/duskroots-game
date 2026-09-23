# Minimal floating Duskroot HUD

References to the existing inventory are `Deprecated`; R2 removes that modal
while preserving the HUD construction described here.

Historical v2 layout and original-atlas slicing guide. Current runtime uses
[HQ-v3](quality-v3.md), including larger native tiles and hover fading.

Implemented in the real gameplay path, 2026-09-08. Latest proportions:
portrait 52x52 native pixels; each bar 106x10; three bars occupy 34px vertically.
The 176x84 transparent HUD is presented at integer 2x (352x168 physical pixels)
at both 1440x900 and 960x600. Only the original tileset supplies decoration.
Player and text remain the explicit character/font exceptions.

## Complete runtime node tree

```text
App
└── existing CanvasLayer (menu / inventory unchanged)
    └── DuskrootHud : Control (visibility and session bindings)
        ├── NativePixels : SubViewport (176x84, transparent, nearest, 2D only)
        │   └── FloatingHud : Control (draws no panel)
        │       ├── PlayerNamePlaceholder : Label (Rubik Bold)
        │       ├── FixedUpperBody : TextureRect (52x52, south pose, colour shader)
        │       ├── PortraitFrame : TextureRect (52x52 atlas slice, foreground)
        │       ├── Heart : TextureRect (10x10)
        │       ├── HealthPlaceholder : DuskrootHudBar (106x10)
        │       │   ├── InnerShapeClip : TextureRect (bar_mask.png)
        │       │   │   │   clip_children = CLIP_CHILDREN_ONLY
        │       │   │   └── Fluid : ColorRect (dr_ui_fluid_bar.gdshader)
        │       │   └── AtlasEmptyFrame : TextureRect (bar_frame.png)
        │       ├── Lightning : TextureRect (10x10)
        │       ├── EnergyPlaceholder : DuskrootHudBar (same clip/Fluid/frame tree)
        │       ├── Moon : TextureRect (10x10)
        │       ├── ManaPlaceholder : DuskrootHudBar (legacy internal node name;
        │       │   canonical UI meaning: stamina)
        │       ├── Coordinates : Label
        │       ├── Clock : TextureRect
        │       ├── Time : Label
        │       ├── Compass : TextureRect
        │       └── Heading : Label
        └── HudPixelOutput : CanvasLayer (110)
            └── IntegerNearestOutput : TextureRect (viewport texture, integer 2x)
```

The HUD output (110), menu/inventory (120) and animation lab (130) are above
the existing world filter (100), so its grain cannot erase UI glyphs.
The output layer cancels the root canvas stretch, then uses integer screen
position and size. This avoids the previous 2/3 scale at 960x600, where an
integer logical position still resulted in subpixel output. The world filter
is unchanged; menus now also cancel root stretch for intact glyphs, while
retaining their existing visual styles. Hidden HUD stops offscreen rendering.

## Exact shader and setup code

The complete, commented shader is the canonical source:
[dr_ui_fluid_bar.gdshader](../../../game/art/shaders/ui/dr_ui_fluid_bar.gdshader).

The production setup/controller is
[duskroot_hud_bar.gd](../../../game/scripts/presentation/duskroot_hud_bar.gd);
HUD hierarchy, font binding and four corners are in
[duskroot_hud.gd](../../../game/scripts/presentation/duskroot_hud.gd).

Exposed uniforms: `liquid_color`, `highlight_color`, `fill_level`,
`resolution`, `inner_rect`, `wave_frequency`, `wave_speed`,
`wave_amplitude`, `bubble_speed`, `phase`, `animate`, `preview_time`.
The native mask bounds are x=3, y=3, width=86, height=5.

The shader quantizes UV to integer cells and time to 12 steps/second. The
horizontal percentage boundary has a one-cell wavy meniscus; a sine band
travels along the liquid, and sparse cell bubbles rise in integer steps.
Empty and full values override waves to keep the endpoints exact. Geometry
never scales with fill. Every bar owns its own ShaderMaterial.

Minimal reusable setup:

```gdscript
var bar := preload("res://scripts/presentation/duskroot_hud_bar.gd").new()
bar.configure(Color("#db3551"), 0.82)
add_child(bar)
bar.position = Vector2(70, 12) # native integer pixels

# This is already performed by configure():
bar.clip_mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
# clip_mask is a TextureRect with a white/binary-alpha inner-window mask.
# Its ColorRect child is the fluid; the cut-out frame is a sibling above it.

# Display only. Feed a future authoritative stat snapshot here.
bar.set_value(0.25) # clamps 0..1; nonfinite values become empty
bar.bar_material.set_shader_parameter("bubble_speed", 3.0)
bar.bar_material.set_shader_parameter("wave_frequency", 16.0)
bar.bar_material.set_shader_parameter("animate", false) # reduced motion
```

An empty Control has no drawn alpha and is not a usable mask by itself.
Do not put these clip nodes under another clip node or CanvasGroup.
This is the documented CanvasItem alpha-clip mechanism, not a claimed custom
hardware-stencil render pass. See
[Godot CanvasItem clipping](https://docs.godotengine.org/en/4.5/classes/class_canvasitem.html#enum-canvasitem-clipchildrenmode).

## Reproducible slicing / AtlasTexture regions

Run from the repository root:

```sh
python3 tools/slice_hud.py
tools/godot.sh --headless --editor --import --quit
```

Pillow is a development-only dependency already available locally. No runtime
Pillow, network request or newly generated art is used. The script checks the
1254x1254 source dimensions, validates region bounds, records SHA256, thresholds
alpha and resizes exclusively with nearest neighbour. It produces normalized
PNGs in `game/art/2d/ui/sliced/`, a `regions.json`, and the inspection sheet
`artifacts/hud-slices.png`.

Source Rect2 values (x, y, width, height):

| Component | Source region | Native size |
|---|---|---|
| Health frame including baked fill | 174,625,406,84 | 106x10 |
| Energy frame including baked fill | 174,759,406,84 | 106x10 |
| Stamina frame, called Mana in the historical source sheet | 174,897,406,84 | 106x10 |
| Health fill area | 185,650,329,38 | 125x7 (reference only) |
| Heart | 52,1033,193,174 | 10x10 |
| Lightning | 291,1024,158,191 | 10x10 |
| Moon | 488,1022,187,192 | 10x10 |
| Circular portrait | 731,43,489,495 | 52x52 |
| Compass | 730,577,314,324 | 10x10 |
| Clock | 1000,791,222,218 | 10x10 |

There is no independent empty bar in the sheet. A Rect2 alone cannot remove
the painted fill. The slicing tool cuts out the measured beveled interior and
exports its binary alpha as `bar_mask.png`; frame RGB outside the hole remains
from the corresponding source bar. The reference fill PNG is never the runtime
liquid. Old floating V2 accents and the large panel shaders are not instantiated.

Direct, unsized AtlasTexture access, for tools or further layout work:

```gdscript
const UI_ATLAS = preload("res://art/2d/ui/duskroot_hud_tileset_v1.png")

func atlas_part(region: Rect2) -> AtlasTexture:
    var part := AtlasTexture.new()
    part.atlas = UI_ATLAS
    part.region = region
    part.filter_clip = true
    return part

var heart := atlas_part(Rect2(52, 1033, 193, 174))
var portrait := atlas_part(Rect2(731, 43, 489, 495))
# Raw source contains painted fill; use sliced/bar_frame.png in the HUD.
var source_bar := atlas_part(Rect2(174, 625, 406, 84))
```

## Validation and limits

`test_hud.gd` checks real session data, stable portrait direction/colours,
native integer geometry/filtering, bounded fill API, four corners and modal
visibility. With `--visual`, it additionally checks rendered alpha, unchanged
pixels outside the mask, exact empty/full endpoints and temporal fluid changes.

```sh
tools/godot.sh --headless --script res://tests/test_hud.gd
tools/godot.sh --resolution 960x600 --script res://tests/test_hud.gd -- --visual
tools/godot.sh --resolution 1440x900 --script res://tests/test_hud.gd -- --visual
```

Artifacts: `hud-minimal-{resolution}-corner{0..3}.png`, day and night;
`hud-fluid-phase-{0..2}.png` are actual native viewport frames at fixed times.
Name and the health/rift-energy/stamina values are still placeholders. The
three visual slots themselves are implemented. Time, XYZ and facing are live.
Target-device performance, localization and accessibility acceptance
remain separate work. Rubik is binding for screen UI; Pixelify Sans is binding
for lore/dialogue and world text; see [typography.md](typography.md) for
rendering and licensing rules.
