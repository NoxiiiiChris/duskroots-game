---
name: duskroot-icons
description: Generate, review and ship Duskroot's 48 px disc icons (materials, abilities and spells, wheel modes/layers/works, templates, building pieces, furniture, element discs) and cut HUD parts (wheel sockets, chest casket) from generated sheets. Use whenever a new material, ability, template, piece or furniture needs an icon, an existing icon is to be changed, or a HUD panel needs new pixel art from Codex.
---

# Duskroot icons (ability icon pipeline)

Sources of truth (read before acting):
- `Documentation/plan/ability-icons.md`: decisions, format, picture grammar, palette, production path.
- `tools/ability_icons/prompts/ability_icons_v1.md`: the master prompt, every sheet with its decisions, when a sheet is regenerated instead of repaired.
- `tools/ability_icons/icons.json`: the manifest (one entry per icon: id, German name, layer, sheet, picture number, colour).
- Game side: `AbilityIcons` (atlas lookup, fails closed), `AbilityDisc` (the disc with its state overlays), `WheelChain` (sockets), `ChestPanel` (casket segments).

## Binding rules

- **The user approves every picture before it enters `game/`.** Show a review sheet or a mockup at the real size, ask through AskUserQuestion, never decide a motif, a retake or a colour yourself.
- An approved master version (`masters/vN/APPROVED`) and an exported runtime folder are **never written again**: a new or changed icon is the next version (`vN+1`), with the unchanged icons verified pixel-identical.
- Real pixel art on a 48 grid, at most 8 flat colours, a symbol that names itself. The combat symbols v1, the wheel's old icons and the old item atlas are never a style reference.
- Codex is used through its CLI (`codex exec`, image generation); it draws, it does not decide. Sheets land in `~/Downloads/Inspo/ability_icons/`, outside the repository.
- Colour: `player` (follows the player's element, painted in all nine ramps), an element name (bound to it), or `own` (keeps its painted colours: every material and the element discs).
- The worktree guard refuses heredocs, compound commands and `python3 -c` with complex strings: one plain command per call, helper scripts in the scratchpad.

## Path of a new icon (example: a new material)

1. **Manifest.** Add the icon to `icons.json` (`"id": "mat_<material id>"`, `"colour": "own"`, a new sheet id with its file name and grid). A material's id must match `MaterialRegistry`; the wheel, chest, fusion, core and matter list pick `mat_<id>` up by themselves.
2. **Prompt.** Add the sheet to `prompts/ability_icons_v1.md` (one line per picture: what it shows, in the references' vocabulary). Templates for the layout: `python3 tools/ability_icons/sheet_template.py --grid 3x2`.
3. **Generate.** `python3 tools/ability_icons/generate.py <SHEET>` (run in the background, a sheet takes minutes; `--round N` for a retake). Look at the result yourself first; a sheet with a wrong layout or mushy pixels is generated again, not repaired.
4. **Snap.** `python3 tools/ability_icons/snap.py <sheet.png> --grid 3x2 --art 48 --out <sheet>_snap48.png` (the manifest names the snapped file). Option `--mesh ppa` (run through `uv run --no-project --with proper-pixel-art==2.0.0 python tools/ability_icons/snap.py ...`) takes the model's own, uneven pixel borders from proper-pixel-art and fits them to 48 cells (narrowest cells merged, widest split; the found count is printed per picture). The default even split stays unchanged.
5. **Review.** Show the snapped pictures as discs (`proof_sheet.py --own --icons <ids> --masters ... --out ...` after step 6, or the snapped sheet's `_large` copy) and ask the user per picture: fits / retake (with what is wrong).
6. **Masters.** `python3 tools/ability_icons/tone_slots.py ~/Downloads/Inspo/ability_icons --only <ids>` writes `masters/v0`; copy `repairs/vN.json` to `repairs/vN+1.json`, add hand edits if a picture needs them, then `python3 tools/ability_icons/repair.py vN+1`. Verify the old icons are pixel-identical to `vN` (compare bytes and palette of every shared master).
7. **Approve.** After the user's yes write `masters/vN+1/APPROVED` (what was approved, on which sheet, the date).
8. **Export.** Set `SHIPPED` in `export.py`, run `python3 tools/ability_icons/export.py vN+1` (atlas, index, dated backup in `~/Desktop/Duskroot_Archive/`), set `FOLDER` in `ability_icons.gd`, remove the old runtime folder with `git rm` (its backup exists), update `ICON_COUNT` in `game/tests/test_mode_wheel.gd`.
9. **Check.** Headless import (`--headless --editor --import --quit`), `export.py --check`, `test_mode_wheel.gd`. Report what was seen rendered and what was only computed.

Element discs are not generated: `element_discs.py OUT.png` builds them from the approved element symbols and the ramps (sheet `E1`).

## HUD parts from a generated sheet

For panel art (not discs): ask Codex for the parts on flat magenta `#ff00ff` (and cyan `#00ffff` for what is cut out inside a picture), then cut them with a small tool on `parts_export.py` (snap to the art grid, key colours out, index with hashes, dated backup, version folder never rewritten). Existing ones: `dial_parts.py` (wheel sockets, `ui/mode_wheel/v1`), `chest_parts.py` (casket segments, `ui/chest/v1`), `hud_parts.py` (the player HUD: status effect icons, vial symbols, clock plaque, `ui/hud/v2`; free-standing icons are cut at the sheet's own pixel pitch with magenta as the only key, because cyan is an icon colour there; a new status icon is a new cell of its sheet, a name in `STATUS` of the tool and of `HudParts`, and the next version). Show a mockup at the real size first; a part is drawn at one texel per screen pixel beside discs (wheel) or one texel per HUD unit as panel art (casket).

## Traps

- A quantiser fed with the key colour loses the art's small accents: build the palette from the art's pixels only (`parts_export.snapped`).
- Halving a 48 px disc needs an averaged copy (`WheelChain.draw_half`), never a nearest-neighbour draw.
- The atlas is laid out in bands of 32 columns (GPU texture limits); the index carries `columns`.
- Never run `tools/check.py` beside an open Godot window; the guard blocks it.
