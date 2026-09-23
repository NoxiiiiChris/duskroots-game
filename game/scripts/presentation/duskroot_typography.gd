class_name DuskrootTypography
extends RefCounted
## Screen UI is Rubik; Pixelify is reserved for diegetic lore and world text.
const SCREEN_REGULAR: Font = preload("res://art/fonts/screen_regular.tres")
const SCREEN_BOLD: Font = preload("res://art/fonts/screen_bold.tres")
const LORE_REGULAR: Font = preload("res://art/fonts/regular.tres")
const LORE_BOLD: Font = preload("res://art/fonts/bold.tres")
# Compatibility aliases deliberately resolve to the screen role. New lore UI
# must opt in explicitly so Controls cannot accidentally use Pixelify.
const REGULAR: Font = SCREEN_REGULAR
const BOLD: Font = SCREEN_BOLD
const THEME: Theme = preload("res://art/fonts/theme.tres")
