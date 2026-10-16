# HUD bars, generation briefing (Codex, built-in image tool)

New pixel art for the loading screen's bar and the HUD's experience bar
(user 2026-10-14: Codex draws these two, every sheet reviewed by the user
before integration). Run with `python3 tools/ability_icons/panel_sheet.py
<SHEET>`; the sheets land untouched in `~/Downloads/Inspo/hud_mockups/bars/`,
`bar_parts.py` snaps and cuts them. The old item atlas and the old UI icons
are never a style reference.

Attachments of every sheet, in order: R1 the in-game HUD
(`2026-10-11_hud_ingame_stage_r4.png`: the bronze medallion, the sockets, the
plaque), R2 the title screen (`artifacts/title-scene/title_scene_pixel_2026-10-15.png`
copied as `ref_title.png`: the night palette, the book's slate and bronze),
then L, the sheet's layout (`layout_<SHEET>.png`, dark boxes on magenta).

## Rules (appended to every sheet)

```
Rules: real pixel art for a 2D game on a coarse, even pixel grid: every game pixel is one square block of the same size; crisp hard edges, no anti-aliasing, no blur, no soft gradients, no noisy dithering; at most 8 colours per piece; a closed 1-pixel dark outline (near-black indigo) round every piece. The pieces stand on a solid flat pure magenta background (#FF00FF) that touches nothing else: no shadow, no glow, no stars, no text, no labels, no letters, no numbers on the sheet. Match the attached references' bronze and night palette; nothing glossy or photographic.
```

## Sheets

**L1 loading bar (key colour flat magenta #ff00ff)**

```
Sheet of the loading bar of Duskroot's loading screen; the bar sits under the glowing slate spellbook of R2. Two style variants. Follow the layout L exactly: four long thin bars in four rows, each filling its dark box (aspect 25:2), then one row of four small separate pieces, each in its own small box, with empty magenta between all pieces.
In game pixels a bar is about 200 pixels long and 12 pixels tall.
Row 1, variant A empty: a frame of warm aged bronze like the medallion's rim in R1: a bevelled rim with one light row on top and one shade row below, small diamond-shaped bronze end caps at both ends, a few rivets; inside a recessed empty track of near-black indigo, 6 game pixels tall.
Row 2, variant A full: exactly the same frame, pixel for pixel, but the track filled with glowing rift energy from blue on the left (#587fff) to teal on the right (#6ff2e0) in hard stepped bands, a lighter top row, a few single sparkle pixels.
Row 3, variant B empty: a frame of dark blue-black slate like the book's cover in R2, edged with thin bronze lines, small bronze end caps each set with one tiny cyan crystal rivet; inside the same recessed empty indigo track.
Row 4, variant B full: exactly the same frame as row 3, pixel for pixel, the track filled like row 2.
Row 5, four small pieces: (1) a glowing cyan rift crystal shard standing upright, as tall as the bar, that rides at the head of the fill (variant A); (2) the crystal for variant B, slimmer and set in a tiny bronze collar; (3) a small bronze notch that marks a border between loading phases on the bar's top edge (a short tick with a tiny cap), dull; (4) the same notch lit teal, for a phase that is done.
```

**X1 experience bar (key colour flat magenta #ff00ff)**

```
Sheet of the experience bar of Duskroot's HUD; it lies under the bronze portrait medallion of R1, below the level text, where R1 shows a thin dark line today. Three style variants, one per row; in each row the left bar is empty and the right bar is full. Follow the layout L exactly: each bar fills its dark box (aspect about 9:1), empty magenta between all bars.
In game pixels a bar is about 52 pixels long and 6 pixels tall.
Row 1, variant A: a slim frame of warm bronze like the medallion's rim, with a tiny bronze diamond at each end like the medallion's four knobs; the track inside is near-black indigo, 2 to 3 game pixels tall.
Row 2, variant B: a frame of dark slate edged with one bronze line, with small square bronze end caps like the corners of the plaque in R1 (top right).
Row 3, variant C: a chain-like rail of small bronze links that holds the track, ending in a small round bronze knob at each end, like the links between the medallion and the sockets in R1.
In every full bar the frame stays exactly the same, pixel for pixel, and the track is filled with a neutral pale silver-white glow in 3 stepped tones (light top row, darker bottom row): the game tints this fill with the player's element colour, so it must not have a hue of its own.
```
