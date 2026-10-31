# Inventory glass parts, generation briefing (Codex, built-in image tool)

New pixel art for the inventory of phase A4.81 (user 2026-10-31: Codex draws the
assets, the inventory is mostly translucent so it does not get in the way; every
sheet is reviewed by the user before integration). Run with `python3
tools/ability_icons/panel_sheet.py <SHEET> --brief
tools/ability_icons/prompts/inventory_v1.md --out
~/Downloads/Inspo/hud_mockups/inventory`; the sheets land untouched there. The
old item atlas and the old UI icons are never a style reference.

The art is only what stands at the edges: rims, corners, a divider. The glass
itself is not drawn. Cyan marks where the game lays its own translucent tint
in steps of opacity, magenta is what stays empty.

Attachments of every sheet, in order: R1 the in-game HUD (`ref_hud.png`: the bronze
medallion, the sockets, the plaque), R2 the title screen (`ref_title.png`: the night
palette, the book's slate and bronze), then L, the sheet's layout
(`layout_<SHEET>.png`, dark boxes on magenta).

## Rules (appended to every sheet)

```
Rules: real pixel art for a 2D game on a coarse, even pixel grid: every game pixel is one square block of the same size; crisp hard edges, no anti-aliasing, no blur, no soft gradients, no glow halos, no noisy dithering; at most 6 colours per piece; a closed 1-pixel dark outline (near-black indigo #10141e) round the drawn rim where it meets the empty areas; lit from above: one lighter row on upper edges, one shade row on lower edges. Flat key colours only: everything outside a piece is pure flat magenta #ff00ff, everything inside a frame is pure flat cyan #00ffff, with no shading, texture, text, numbers, labels or symbols on them. No text anywhere. No drop shadows. Every piece stays inside its own box with a margin of magenta. Do not draw the dark boxes of the layout themselves.
```

## Sheets

**N1 inventory rims (key colours flat magenta #ff00ff and flat cyan #00ffff)**

```
Sheet of the rims of Duskroot's inventory screen. The inventory is a sheet of dark glass that floats over the running game, so the player keeps seeing the world through it: the frame must be light and thin, never a heavy plate, and the same family as the bronze sockets and the plaque's fine corner studs in R1 and the book's slate and bronze in R2. Two style variants, one per row. Follow the layout L exactly: seven boxes in each of the two rows, each piece filling its own box.
Sizes in game pixels, left to right: (1) outer corner top left, 24 by 24; (2) outer corner bottom left, 24 by 24; (3) a top edge piece that tiles seamlessly left to right, 24 wide by 8 tall; (4) a left edge piece that tiles seamlessly top to bottom, 8 wide by 24 tall; (5) a vertical divider piece that tiles top to bottom, with a small knob in its middle, 8 wide by 24 tall; (6) a compartment for one item, 30 wide by 27 tall; (7) the same compartment in its chosen state, pixel for pixel the same shape and size.
In pieces 1 to 5 the side that faces the panel's inside is flat cyan #00ffff up to the rim, and the outside is flat magenta #ff00ff. The rim itself is at most 2 game pixels thick; only the corners may grow a little ornament.
Pieces 6 and 7 are a thin rounded square frame, 1 game pixel of light rim on 1 game pixel of dark edge, with flat cyan #00ffff inside and flat magenta #ff00ff outside. Piece 7 has the rim in warm gold and two tiny notches at the top and bottom middle, like the notched gold socket of the chosen entry in R1.
Row 1, variant A, "bronze thread": a fine thread of warm aged bronze (#c79a4a light, #77592e shade, #4a3524 dark) with small square studs and tiny diamond knobs like the plaque's corners in R1. Corners: a small L-shaped bronze fitting with one rivet. Compartments of piece 6: a cool dark blue rim (#2f5498 light, #10141e dark), like the chest's compartments.
Row 2, variant B, "slate edge": a thin edge of broken blue-black slate (#3a4560 light, #1e2740 mid, #10141e dark) like the book's cover in R2, with hairline bronze only at the corners and, on every corner, one tiny teal rift crack (#3fc9b8, #8ff0e0) of 3 to 5 game pixels. Compartments of piece 6: slate grey-blue rim (#3a4560 light, #10141e dark).
```

**N2 inventory rims, bronze thread on an exact grid (key colours flat magenta #ff00ff and flat cyan #00ffff)**

```
Retake of the bronze thread of Duskroot's inventory screen, for a sheet of dark glass floating over the running game. The frame stays light and thin and belongs with the bronze sockets and the plaque's fine corner studs in R1. Follow the layout L exactly: five pieces in their boxes, nothing else.
The sheet has an exact coarse grid: one game pixel is one square block of exactly 12 by 12 image pixels, aligned to the image's top left corner. The whole image is 128 by 85 game pixels. Every block is one flat colour: never a shade inside a block, never a block offset from the grid. Use exactly these colours for the bronze: outline #10141e, light #e8b45a, mid #b07c34, shade #6b4a22, rivet dark #2c1f12.
The bronze thread is exactly 4 game pixels thick everywhere, the same in every piece, in this order from the outside to the inside of the frame: 1 row outline, 1 row light, 1 row shade, 1 row outline. It is perfectly straight, with no flecks, no wear and no variation along its length.
Piece 1 (top row left): outer corner top left, 32 by 32 game pixels. In the corner stands a square stud of exactly 12 by 12 game pixels: a 1 pixel outline, a 1 pixel light bevel on its top and left, a 1 pixel shade bevel on its bottom and right, mid colour inside, and in its exact middle a square rivet of 4 by 4 game pixels (1 pixel rivet dark frame round 2 by 2 light). The thread runs from the stud to the right edge of the box, centred on the stud's height, and from the stud down to the bottom edge of the box, centred on the stud's width, both ending straight at the edge of the box. Inside the corner, between the two arms and out to the box's edges: flat cyan. Outside: flat magenta.
Piece 2 (top row right): outer corner bottom left, 32 by 32 game pixels: the same stud in the bottom left corner, lit from above in the same way, the thread running up and to the right, ending straight at the box's edges, flat cyan inside, flat magenta outside. The thread's rows keep the same order seen from outside to inside.
Piece 3 (bottom row left): a compartment for one item, 40 by 34 game pixels: a thin closed frame, 1 pixel outline #10141e, 1 pixel rim #2f5498, 1 pixel outline #10141e, with a square stud of 4 by 4 game pixels on each of the four corners (1 pixel outline, 2 by 2 #5f7fc0). Flat cyan inside, flat magenta outside.
Piece 4 (bottom row middle): the same compartment in its chosen state, 40 by 36 game pixels, the same shape and the same inner size as piece 3, but the 1 pixel rim in light #e8b45a with mid #b07c34 on its lower and right sides, the four corner studs in bronze, and one small diamond of 5 by 5 game pixels on the middle of the top side and of the bottom side.
Piece 5 (bottom row right): a vertical divider, 10 by 34 game pixels: the same 4 pixel thread running straight from the top edge to the bottom edge of the box, centred, with one diamond knob of 9 by 9 game pixels in its exact middle (outline, light top left, shade bottom right). Flat magenta on both sides.
```
