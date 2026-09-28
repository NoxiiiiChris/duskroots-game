# Art and presentation — prop and ground decisions

Binding user decisions on world props and ground contact (queue 4 of the
Blender pipeline). They extend [decisions.md](decisions.md) and are kept in
their own file while that file has pending unrelated edits in the main
checkout (2026-09-28).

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
