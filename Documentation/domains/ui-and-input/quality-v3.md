# UI quality v3 — implementation and evidence

The HUD/title/menu portions remain active. Inventory-specific sizing, layout
and visibility statements below are `Deprecated` historical implementation
notes and are removed from runtime in R2.

Rubik is mandatory for screen UI; Pixelify Sans remains mandatory for lore and world text. See [typography.md](typography.md).
The current source of truth supersedes the earlier 176x84/sliced HUD guide.

## Layout and controls

`DuskrootUiScale` owns physical UI scaling and minimum sizes. The HUD is
212x100 native / 424x200 screen pixels at 2x at both target resolutions.
Its 64x64 portrait exceeds the full 44px bar stack; bars are 124x12 and icons
16x16. The extra four native pixels over the approximate plan width allow a
64px portrait, clear gutter, icon and full-length frame without overlap.
All rendering uses integer physical bounds and Nearest. CanvasLayer inverse
stretch is intentional: it cancels the engine transform before applying an
integer physical scale; it is not fractional scaling of UI artwork.

Fullscreen GUIs use `floor(min(render_width/960,render_height/540))`, minimum
1, independently of the HUD's 2x scale. Layout uses the drawable viewport, not
the OS window including letterboxing. The tested 3840x2160 fullscreen window
renders 3456x2160, therefore GUI scale is 3x and its logical canvas 1152x720.
Menu contents scroll on short canvases. Inventory and lab panels resize to
that logical canvas; minimum readable control sizes are never reduced.

Menu, Asset Lab and Animation Lab are at least 560px wide; inventory is 840px
at 960x600 and 1440x900. Screen text is at least 18px, HUD text 10px native
(20px physical); controls target at least 44px. Long tool panels and inventory
use scrolling. Modal GUI alpha is always unchanged by the HUD controller.

## Fade and input

`DuskrootUiFadeController` exposes idle_delay=2.5, idle_alpha=0.8,
hover_alpha=1.0, fade_duration=0.2, set_hovered(), reset_fade(), advance().
Leaving the HUD restarts the grace period. Entering fades up immediately.
Visibility changes reset alpha and timers; hidden HUD rendering stays disabled.
Alpha applies once to the composited output, including shader effects.

The dedicated hover rectangle covers all floating elements and their gaps.
Pointer coordinates are transformed from logical viewport to physical pixels.
The passive texture retains MOUSE_FILTER_IGNORE: PASS may still handle GUI
mouse events, so it cannot guarantee gameplay click-through. A synthetic mouse
event regression test verifies actual unhandled-input delivery through the HUD.

## Art and provenance

Built-in image generation produced the new sheet and a separate reference.
The first checkerboard-background output was rejected; a second edit produced
true RGBA transparency. Both are retained in `artifacts/ui-quality-v3/` with
the full prompts in generation.json. The tool does not expose a model ID;
GPT Image 2.0 was requested, but no inferred model attribution is claimed.
The reference was exported at 1440x900 from the tool's 1586x992 original.
Its world/character art is a non-runtime mood reference, not gameplay evidence.

`tools/build_hud_hq.py` slices measured source regions with Nearest, binary
alpha and source hashes, then writes candidates for contact-sheet review.
Reviewed slices are copied into `game/art/2d/ui/hq_v3/`; the old art is retained
as a manual rollback source. There is no silent fallback that masks missing
new resources. Native atlas corners and caps are available for later widgets.
NinePatch bar borders preserve endcaps; their clip window is x19/y4/w85/h5.
The shader uses that measured geometry for exact empty/full endpoints.

## Validation and limitations

New captures are under `artifacts/ui-quality-v3/`; Asset Lab captures use the
unique `ui-quality-v3-asset-lab-*` filename prefix in artifacts. Tests cover
native dimensions, glyph bounds, four corners, alpha clips, shader motion,
fade timings/reset (80% idle / 100% hover) and gameplay click-through. Aggregate checks validate the
RGBA8 dimensions and hashes of all 14 slices.

Before the fullscreen follow-up, the full aggregate passed (52 HUD headless
checks); graphical runs passed 72 checks each. Asset Lab camera offset reserves the right canvas for
the actors beside the enlarged tools. All new graphical paths were inspected.

During the first Asset Lab capture an unsupported slash in --capture-name
caused the existing helper to fall back to artifacts/asset-lab.png. That one
generic capture was overwritten; versioned historical typography/HUD captures
are retained. Subsequent captures use valid unique filenames, and invalid
names now abort without writing instead of silently replacing the default.

Health/rift-energy/stamina values and name remain placeholders. The visual
three-slot HUD framework is `Implemented`; authoritative `PlayerVitalsState`
binding is `Planned`. Accessibility and target-device acceptance
beyond the recorded desktop captures remain open; projected world text remains dependent
on camera scale. No new gameplay/stat systems are introduced.

An earlier fullscreen follow-up exposed a registry v2 / runtime-contract v1
mismatch that removed world actors and item icons. The runtime registry is now
back on the binding production profile `duskroots_rifthollow_v1`; v2 remains an
inactive staging-generation profile. Player and HUD guard missing animations
without repeated errors. Portrait textures and GUI/HUD layout are cached and
updated only when their source or viewport state changes.

Current evidence: asset pipeline 61/61, HUD headless 59/59 and graphical 79/79
at 960x600, 1440x900 and fullscreen. A 60-second day/night soak held the world
character and portrait visible, performed no stable-state portrait reassignment
or layout recomputation, and logged 0 failures. Evidence is under
`artifacts/ui-quality-v3/*runtime-fix*` and `runtime-soak-60s.log`.
