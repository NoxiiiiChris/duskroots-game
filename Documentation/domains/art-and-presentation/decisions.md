# Decisions

## 2026-09-20 — Binding sprite-driven 2.5D presentation

Status: `ACCEPTED` as an architecture decision, not runtime implementation.
The [global architecture decision](../../architecture.md#binding-sprite-driven-presentation-architecture--2026-09-20)
owns the complete rule:

- visible characters, animals, mobs, buildings, trees, props, terrain and other
  world content default to 2D sprites/assets in a spatially composed 2.5D scene;
- Sprite Fusion is the central production workflow where applicable, without a
  blanket direction requirement for static assets; future directional output
  is limited to North, South, East and West under the global dominant-axis/
  last-facing rule;
- Node3D placement, logical height/depth, semantic terrain, collision,
  navigation, lighting, camera and invisible proxies remain valid technical
  infrastructure rather than visible 3D asset production; and
- true visible 3D requires a later concrete documented technical exception.
  Migration item 3 grants none and changes no runtime or active asset.

Older PixelLab, GPT Image, Blender/bake and class-wide real-3D target statements
below are retained only as current implementation/history or item 4 inventory
input where labelled; they do not override this decision.

- Entity element is gameplay data. Character rifts, Slime palettes and rare
  Moosling auras only visualize that state and cannot mutate it.
- Moosling-v3 and Slime-v2 are explicit user-accepted creature production
  baselines and do not count against or wait for the 0/500 world-object program.
  Do not regenerate them; technical hash/import/backup/runtime proof remains.

- Living beings, crops, ordinary items, NPC/animal assets and all other visible
  world assets default to 2D.
- `SUPERSEDED` (2026-09-20): the former class-wide real-3D exception for
  Rift-energy tools and active manifestations. Visible tools, magic and effects
  now follow the 2D default; a specific later technical exception is required
  for any true visible 3D use.
- User clarification (2026-09-11): all visible world objects must be
  high-quality 2D pixel-art sprites/tiles over isometric spatial 2.5D surfaces.
  Blender models serve as reference only. Retain the isolated feature-flagged
  3D spike as a technical comparison, never a production alternative.
  Diagnostic blockout bakes are not accepted game art. Invisible collision and
  shadow proxies remain spatial. The former energy-tool/magic exception is
  superseded by the 2026-09-20 rule above.
- Environment bake packages keep albedo, normal, depth/position, optional
  height, material/emission, visual bounds, pivots, collision and shadow proxies
  synchronized. Numeric maps are not colour-corrected.
- The clean bootstrap contains no buildings, decorative world props or fixture
  actors. Retained source assets do not imply runtime placement.
- Curve deformation is presentation-only and does not change collision.
- The opt-in R3 curve prototype keeps a flat near field, bends a subdivided
  diagnostic plane and moves upright sprites/invisible shadow references by
  the same foot-anchor drop. Physical roots remain unchanged. Far picking,
  broad foundations and combined moving-curve/raster/shadow qualification are
  explicitly open; see [curve contract](../../rebaseline/R3-curve-presentation.md).
- The R3 raster candidate is explicit and diagnostic-only. It must not replace
  the preserved smooth follow/zoom camera implicitly. Ambient-only 32-PPM
  integer-scale pixel equivalence is not combined lighting/post-process/curve
  acceptance or authorization to start production world art. Rebase-phase
  ownership remains open; an unrepresentable local pose fails closed.
- R3 backend qualification uses explicit CLI overrides only. Compatibility's
  depth-mapped sprite shadow receiver fails the new pixel regression;
  Forward+ passes the bounded comparison. No production switch or shadow-
  disabling workaround is accepted by those results alone. See
  [backend decision boundary](../../rebaseline/R3-render-backend-decision.md).
- Logical tiles must resolve into cohesive organic contour families; visible
  cube/voxel/isolated-floor-plate terrain is rejected.
- Authored animation metadata is preferred over artificial motion substitutes.
- The implemented 2D body-rift glow shader belongs to character presentation;
  it does not satisfy the separate sprite-based energy-tool action/presentation
  contract.
- `game/assets/registry/assets.json` is the canonical 2D asset runtime contract;
  the former manifest is a retained legacy import source.
- Existing generated assets remain immutable candidates: the pre-migration
  PixelLab path may write only to staging, validation is technical, and
  promotion/activation require explicit human decisions in separate steps.
  This is retained implementation evidence, not the target provider decision.
- `SUPERSEDED AS TARGET` (2026-09-21): the former
  `duskroots_rifthollow_v2` eight-view/eight-direction production requirement.
  It remains retained PixelLab implementation/history only. Future directional
  production requires the four cardinal outputs; the complete normal
  Idle/South PNG is the canonical Sprite-Fusion Rifthollow input, with identity
  references and explicit anatomy constraints retained as review evidence.
- PixelPlanets, if adopted post-R4, is a commit-pinned MIT third-party shader
  source for isolated `SubViewport`/`TextureRect` preview globes only. Its
  output is seeded presentation, never terrain, gameplay or authority data.
- `SUPERSEDED AS TARGET WORKFLOW` (2026-09-20): the GPT Image 2.0 world/object
  provider decision. Its guarded references/source/staging/runtime/previews/
  registry flow, semantic IDs, 0/500 count and first-100 gate remain item 4/18
  migration inputs; Sprite Fusion is the target central workflow where
  applicable. No provider call or generation is authorized by this decision.
- Environmental sway/pulse uses bounded versioned shaders over canonical static
  sprites, stable `WorldAddress` phase, offscreen suspension and reduced motion.
  Shader animation cannot change gameplay, collision, navigation or authority.

## 2026-09-24 — Terrace edge readability (user request)

Height steps were hard to read wherever no wall faces the camera. Terrace tops
now carry the metric distance to their own drop edge and to the foot of the
next wall up (from the contour mesher's fields, identical from every camera
position). `terrain_top.gdshader` draws a dark pixel outline (0.07 m) with a
light lip inside it and a two-step contact shade (0.5 m) at wall feet; walls
darken 30 % toward their foot. Geometric, no screen-space pass. Status:
`Implemented`, accepted by the user 2026-09-24 (tuning uniforms: outline_metres,
lip_metres, outline_dark, lip_light, foot_metres, foot_shade).


## 2026-09-27 — Binding prop look "C+" (user decision)

All world props — the Blender-pipeline props of queue 4, every future prop and
the existing props that are not replaced — follow one look: world pixel art at
24 px per metre that reads hand-drawn and fits Duskroot. Chosen from a
side-by-side comparison (pack ramps / hand-pixelled / Duskroot tone), then made
"more detailed" at the user's request: the model's own colours clustered into
material colours (greens lean teal like the pack foliage), hard five-tone ramps
with navy-leaning shadows and warm lights, tone from a light pass, texture
detail as a high-pass, dark inner lines at depth jumps (clump and rock-face
edges), the pack's navy outline. Props are scaled uniformly only (never on one
axis) and never randomly at scatter time, so the pixel grid stays 24 px/m.
Implementation: `tools/blender_pixel/props/world_props.py`; details and the
remaining work in `docs/pipeline/README.md` "World props". Status:
`Implemented` for trees, rocks, crystal rocks, bushes and the Ancient traces
(review pending). Same day the user removed every 2D pack prop (trees, bushes,
plants, rocks, wood; only the Ancient traces and crystals stay); backup
`~/Desktop/Duskroot_Archive/2026-09-27_pack_2d_props.zip`.

## 2026-09-28 — Standing ground cover, props stand in the grass (user decision)

Binding: the grass is higher and every creature and prop standing in it
really stands IN it (feet and bases covered), with no flat decal or nest on
top on covered ground ("keine doppelte Überlagerung", same colour as the
ground, physically correct). The grass bends away in pixel steps, springs
back, keeps a trampled trail, sways in a light stepped wind and throws subtle
blade bits; shadows of props and creatures fall cleanly on it. Coverage is
everywhere on grass ground with varying height. Order: grass, grove and
forest first (done, 59/59 props checked), then swamp as reeds, magic (violet,
faint glowing tips), thick snow physics (feet sink, a trail that drifts
shut, snow dust), desert (slight sinking, footprints, sparse dry tufts,
dust) and stone (sparse moss/gravel tufts, the odd pebble). Digging or
dissolving leaves the biome's bare natural ground. Grass liveliness (user
choice, strength as shown): ground patches on the tufts, cool root band, warm
blade tips, per-tuft variation with drier tufts, travelling gust bands.
Implementation and check:
`docs/pipeline/README.md` "Standing ground cover and ground contact".

