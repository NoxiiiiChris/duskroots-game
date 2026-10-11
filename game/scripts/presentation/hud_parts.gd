class_name HudParts
extends RefCounted
## The player HUD's free-standing pixel art (user 2026-10-11):
## `assets/runtime/ui/hud/v2`, cut by tools/ability_icons/hud_parts.py. The
## status effect icons are one atlas of CELL x CELL cells in the order of
## STATUS; a missing part fails closed (nothing is drawn), an effect without
## an icon of its own shows the rune stone (UNKNOWN).

const FOLDER := "res://assets/runtime/ui/hud/v2/"
const STATUS_ATLAS := "status"
const PLAQUE := "plaque"
const SYMBOL_CLOCK := "symbol_clock"
const SYMBOL_COMPASS := "symbol_compass"
const SYMBOL_PLACE := "symbol_place"
## The vials' symbols in the order health, rift energy, stamina.
const VITALS := ["vital_health","vital_energy","vital_stamina"]
## The atlas' cells in reading order (hud_parts.py STATUS).
const STATUS := ["burn","poisoned","chilled","wet","webbed","slag",
	"stagger","frozen","bleed","blind","weak","vulnerable",
	"exhausted","rested","fed","strength","haste","ward",
	"regeneration","fire_ward","frost_ward","poison_ward","rift_charged","unknown"]
const UNKNOWN := "unknown"
const COLUMNS := 6
const CELL := 26

static var _parts: Dictionary = {}

## Part `name` as a texture, or null.
static func part(name: String) -> Texture2D:
	if not _parts.has(name):
		var path := FOLDER+name+".png"
		_parts[name] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _parts[name]

## The atlas region of status effect `id`'s icon (the rune stone for an id
## without one).
static func status_region(id: String) -> Rect2:
	var index := STATUS.find(id)
	if index<0: index = STATUS.find(UNKNOWN)
	@warning_ignore("integer_division")
	return Rect2(Vector2(index%COLUMNS,index/COLUMNS)*CELL,Vector2(CELL,CELL))
