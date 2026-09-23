# Duskroot HUD art

## Active HQ-v3 art

Runtime uses `hq_v3/`: 14 reviewed generated RGBA slices, nine-patch bar
frames, a 64px portrait and 16px icons. `manifest.json` records exact regions,
dimensions and hashes. Full prompts, immutable generated sources, alpha-repair
candidate and reference composition are in `artifacts/ui-quality-v3/`.
The old `sliced/` material below is retained for explicit rollback/reference.
See [quality-v3](../../../../Documentation/domains/ui-and-input/quality-v3.md).

## Deprecated floating HUD before HQ-v3

The superseded HUD consumed `sliced/` derivatives of
`duskroot_hud_tileset_v1.png`. The historical helper is `tools/slice_hud.py`;
source rectangles, source SHA256 and native sizes are in `sliced/regions.json`.
The original source PNG is preserved. Runtime clipping uses `bar_mask.png`
and `CanvasItem.CLIP_CHILDREN_ONLY`; `dr_ui_fluid_bar.gdshader` supplies the animated
pixel-quantized fill. The source contains filled bars, so extraction also
punches their exact inner window out of the frame derivatives.

The portrait is 52x52 native pixels and each bar is 106x10. Decorations, clock
and compass are from this tileset. No large panel, V2 accent overlay or text
glint is instantiated. The fixed upper-body character retains its colour-sync
shader. Rubik is bundled for screen UI and Pixelify Sans for lore/world text
under `game/art/fonts/`, each with OFL license and immutable upstream provenance. No runtime font or art service is called.

See [complete setup and hierarchy](../../../../Documentation/domains/ui-and-input/minimal-hud.md).

## Deprecated V1/V2 implementation (not active)

The following records the superseded implementation and retained sources.
All present-tense descriptions below are historical, not active runtime claims.
The 2026-09-12 usage audit finds no current consumer of
`duskroot_hud_frame.gd`; it is retained pending an explicit narrow cleanup.
Do not rebuild or reactivate old slices/shaders from this history.

`duskroot_hud_tileset_v1.png` is the generated modular pixel-art source for
the gameplay HUD. It is intentionally transparent around each part so the
world remains visible through the HUD layer.

The runtime consumes these regions through `duskroot_hud.gd`: avatar ring,
compass, status icons and small energy accents. The frame itself is drawn by
`duskroot_hud_frame.gd` as a transparent pixel cutout layer so NinePatch
repetition cannot create opaque seams at different resolutions.

The player portrait uses `dr_ui_avatar.gdshader`. It fixes the portrait
to `idle_south`, clips the lower body and applies the active player/rift color
and night factor. The crop is an alpha cutout because Godot 4.5 exposes the
stencil buffer to 3D materials, not CanvasItem HUD shaders; the visual contract
is therefore kept in a dedicated, testable mask shader rather than pretending
that a CanvasItem stencil pass exists.

Runtime shader layers are deliberately separate and CanvasItem-only:

- `dr_ui_bar.gdshader` renders segmented Health/Stamina/Energy bars with
  scrolling texture noise, motion, edge glow, HDR-compatible intensity and a
  low-value pulse.
- `dr_ui_portrait.gdshader` adds the portrait-frame sweep, alpha-aware
  edge light, inner shadow and mouse-driven micro-parallax. The controller in
  `game/scripts/presentation/duskroot_hud.gd` updates `mouse_offset` from the
  normalized cursor position each frame.
- `dr_ui_icon.gdshader` adds alpha-rim light and interval-based sparkle
  highlights to the three placeholder status icons.
- `dr_ui_panel.gdshader` gives the transparent panel a procedural grain
  and vignette; `dr_ui_text_glint.gdshader` applies the timed glint to
  the placeholder player name.
- `dr_ui_frame.gdshader` and `dr_ui_accent.gdshader` animate the
  restrained Rift edge and the generated transparent accent overlays.

The generated GPT Image 2.0 accent sheet is kept as a modular source at
`duskroot_hud_accents_v2.png`. Only small atlas regions are placed in the HUD;
the sheet itself is never shown as an opaque rectangle. All shader materials
use nearest filtering and remain attached to the HUD controls, not to the
full-screen post-process layer.

Generated reference and source provenance:

- `concept-art/duskroot-hud-reference-v1.png`
- `game/art/2d/ui/duskroot_hud_tileset_v1.png`
- `game/art/2d/ui/duskroot_hud_accents_v2.png`
Binding game typography: **Rubik** (SIL OFL), Regular 400 / Bold 700 for all screen UI; **Pixelify Sans** (SIL OFL), Regular 400 / Bold 700 for lore, dialogue and Label3D world text.
All game text and future instructions must follow the two-role
[typography contract](../../../../Documentation/domains/ui-and-input/typography.md).
