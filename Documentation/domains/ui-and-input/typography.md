# Typography contract

The game uses two bundled SIL Open Font License 1.1 families and, for codex
pages only, the project's own codex pixel font. Do not generate text as
raster art and do not use system/default fonts.

- **Rubik** is mandatory for all screen UI: HUD, menus, future resource UI, developer
  diagnostics, Asset Lab, Animation Lab, inputs and RichTextLabel. Regular is
  weight 400; headings, names and buttons use 700.
- **Pixelify Sans** is mandatory for diegetic text only: existing and future
  dialogue/lore presentation and `Label3D` world text. Regular is 400 and Bold
  is 700.
- **Duskroot Codex** (user decision 2026-10-08, A4.95) is for the pages of the
  codex only: the menus' codex pages and, from A7, the Dämmerkodex. It is the
  5x7 pixel font of the codex cards (`tools/blender_pixel/ui/dusk_codex/pixelfont.py`;
  user 2026-09-29: Pixelify at 10 px rastered into uneven strokes there),
  exported as a bitmap font. Upper case; lower-case letters show the same
  glyphs; any other character falls back to Pixelify Sans.

## Runtime contract

`game/art/fonts/` bundles the unmodified variable TTFs, separate OFL license
files, pinned upstream revisions and SHA-256 provenance. `DuskrootTypography`
exposes `SCREEN_REGULAR` / `SCREEN_BOLD` for Rubik and `LORE_REGULAR` /
`LORE_BOLD` for Pixelify Sans. The legacy `REGULAR` / `BOLD` aliases resolve to
the screen roles during migration. The global Theme and every Control therefore
default to Rubik; dialogue/lore Controls must opt into a Lore role explicitly.
`Label3D` must explicitly use a Lore role. `CODEX` (with `CODEX_SIZE`, one
glyph pixel per page texel) is the codex font; only Controls on a codex page
use it.

Pixelify imports with antialiasing disabled, Full Hinting, no subpixel
positioning and integer sizes/positions. Rubik imports with grayscale
antialiasing, Full Hinting, no subpixel positioning, no MSDF and integer
Control layout. Neither family permits system fallback, fractional UI scale or
runtime font providers. The codex font is a bitmap font (BMFont import of
`codex_pixel_v2.fnt` and `codex_pixel_v2.png`, written by
`tools/blender_pixel/ui/dusk_codex/export_font.py`, never edited by hand; a
changed glyph set is a new version with its own files, version 2 added the
sharp s on 2026-10-09);
`codex.tres` adds Pixelify Sans as its only fallback.

## Verification

`python3 tools/check.py` verifies the hashes and licenses of all three
families, that the codex font's files are exactly the glyphs of
`pixelfont.py`, importer policies, semantic runtime roles, the global Theme
and all active prompt/instruction contracts. HUD tests cover `ÄÖÜäöüß`, coordinates, time punctuation and both
font roles. Historical snapshots, changelogs and provenance retain the earlier
single-family state as evidence only.

## 2026-09-24 — Weight axis fix (user decision: fix globally)

`screen_bold.tres`, `screen_regular.tres`, `bold.tres` and `regular.tres`
stored the weight as `{"wght": …}`; Godot ignores string keys in
`variation_opentype`, so every "Bold" role rendered at 400. The axis is now
keyed by its OpenType tag (`2003265652` = `wght`). Bold roles (HUD names,
menu entries, headings) now render at 700 as this contract always required.

