class_name CombatSymbols
extends RefCounted
## The combat symbols of the mode wheel (user review 2026-10-09): today's
## attack and the four focus forms as 40 px pixel art, one cell per symbol
## and one row per colour (the tool's rift teal, then the elements), from the
## approved atlas in `assets/runtime/ui/combat_symbols/v1` (built by
## tools/combat_symbols/build_combat_symbols.py). A symbol follows the
## player's element. A missing index, atlas or symbol fails closed: null.

const FOLDER := "res://assets/runtime/ui/combat_symbols/v1/"
const INDEX_FILE := "index.json"
const ATLAS_FILE := "combat_symbols.png"
## The colour of a player without an element, and of an unknown one.
const RIFT := "rift"
## Generous bound for the cell size read from the index.
const MAX_SIZE := 1024

## Validated index: {"size", "symbols", "colours"}; empty when unusable.
static var _index: Dictionary = {}
static var _index_loaded := false
static var _atlas: Texture2D
static var _atlas_loaded := false
static var _textures: Dictionary = {}

## Symbol `id` in the colour of `element` as an AtlasTexture, or null.
static func texture(id: String, element: String = RIFT) -> Texture2D:
	var colour := element if element in colours() else RIFT
	var key := colour+"|"+id
	if not _textures.has(key): _textures[key] = _make(id,colour)
	return _textures[key]

static func has(id: String) -> bool:
	return id in symbols()

static func symbols() -> Array:
	return _data().get("symbols",[])

static func colours() -> Array:
	return _data().get("colours",[])

## Side of a symbol in texels (0 when the index is unusable).
static func side() -> int:
	return int(_data().get("size",0))

## Validated copy of an index.json text; empty when it is not usable: a whole
## positive size and two lists of distinct names.
static func parse_index(text: String) -> Dictionary:
	if text=="": return {}
	var root: Variant = JSON.parse_string(text)
	if typeof(root)!=TYPE_DICTIONARY: return {}
	var size: Variant = root.get("size")
	if typeof(size)!=TYPE_FLOAT and typeof(size)!=TYPE_INT: return {}
	if float(size)<1.0 or float(size)>MAX_SIZE or float(size)!=floorf(float(size)): return {}
	var result := {"size":int(size)}
	for list: String in ["symbols","colours"]:
		var names: Variant = root.get(list)
		if typeof(names)!=TYPE_ARRAY or names.is_empty(): return {}
		var clean: Array[String] = []
		for name: Variant in names:
			if typeof(name)!=TYPE_STRING or name=="" or name in clean: return {}
			clean.append(name)
		result[list] = clean
	return result

static func atlas() -> Texture2D:
	if not _atlas_loaded:
		_atlas_loaded = true
		_atlas = load(FOLDER+ATLAS_FILE) as Texture2D if ResourceLoader.exists(FOLDER+ATLAS_FILE) else null
	return _atlas

## The validated index, read once (empty and one warning when unusable).
static func _data() -> Dictionary:
	if _index_loaded: return _index
	_index_loaded = true
	var path := FOLDER+INDEX_FILE
	_index = parse_index(FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else "")
	if _index.is_empty(): push_warning("CombatSymbols: %s is missing or malformed; no combat symbols." % path)
	return _index

static func _make(id: String, colour: String) -> Texture2D:
	var sheet := atlas()
	if sheet==null or not has(id) or not colour in colours(): return null
	var cell := side()
	var region := Rect2i(symbols().find(id)*cell,colours().find(colour)*cell,cell,cell)
	if not Rect2i(Vector2i.ZERO,Vector2i(sheet.get_size())).encloses(region):
		push_warning("CombatSymbols: %s (%s) lies outside the atlas." % [id,colour])
		return null
	var result := AtlasTexture.new()
	result.atlas = sheet
	result.region = Rect2(region)
	return result
