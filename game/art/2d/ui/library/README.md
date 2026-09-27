# UI icon library (not wired yet)

The user's library sheet (2026-09-27, `More-Blocks+Collectables+Element.png`, archived with
SHA256SUMS in `~/Desktop/Duskroot_Archive/source_models/2026-09-27_ui_sheets/`), sliced by
`tools/slice_rift_tool_ui.py` (`LIBRARY_ROWS`): future blocks (`block_*`), drops and bottled
magic (`drop_lava`, `drop_water`, `gem_*`, `amulet_moon`, `potion_*`), functional and raw items
(door, chest, key, coin, …) and food. Each icon comes as 24 px pixel art plus 40/24 px detail
versions (`_hd`, `_sm`).

User decisions 2026-09-27: icons only for now. Which blocks become building materials is
decided in A4 (structures), lava stays an icon until lava exists in the world, and items/food
need their own decision (the Alpha has no inventory, alpha-plan §13). `drop_water` already
replaces the material water icon (`mat_water`).
