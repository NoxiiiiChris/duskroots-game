class_name AbilityIcons
extends RefCounted
## The ability icons of the mode wheel and, later, the Rissgeflecht
## (Documentation/plan/ability-icons.md, user review 2026-10-11): fight icons,
## spells, the wheel's modes, layers, works, templates, building pieces and
## furniture, the materials and the Rissgeflecht's node symbols, as 48 px
## discs of pixel art. The approved
## atlas in FOLDER (built by tools/ability_icons/export.py, whose SHIPPED
## names the same version) has a column per icon and a row per
## element's colour, in bands. An icon follows the player's element unless it
## is bound to one colour row: an element-bound spell to its element, a
## material, which keeps its own colours, to the first. A missing index, atlas
## or icon fails closed: null.

const FOLDER := "res://assets/runtime/ui/ability_icons/v6/"
const INDEX_FILE := "index.json"
const ATLAS_FILE := "ability_icons.png"
## The colour of a player without an element, and of an unknown one.
const RIFT := "rift"
## Generous bound for the cell size read from the index.
const MAX_SIZE := 1024

## Validated index: {"size", "icons", "colours", "bound"}; empty when unusable.
static var _index: Dictionary = {}
static var _index_loaded: bool = false
static var _atlas: Texture2D
static var _atlas_loaded: bool = false
static var _textures: Dictionary = {}

## Icon `id` as an AtlasTexture, or null: in its own element's colour when it
## is bound to one, else in the colour of `element`.
static func texture(id: String, element: String = RIFT) -> Texture2D:
	var colour := bound(id)
	if colour.is_empty(): colour = element if element in colours() else RIFT
	var key := colour+"|"+id
	if not _textures.has(key): _textures[key] = _make(id,colour)
	return _textures[key]

static func has(id: String) -> bool:
	return id in icons()

static func icons() -> Array:
	return _data().get("icons",[])

static func colours() -> Array:
	return _data().get("colours",[])

## The element icon `id` keeps whatever the player's is ("" when it follows the player).
static func bound(id: String) -> String:
	return str((_data().get("bound",{}) as Dictionary).get(id,""))

## Side of an icon in texels (0 when the index is unusable).
static func side() -> int:
	return int(_data().get("size",0))

## Validated copy of an index.json text; empty when it is not usable: a whole
## positive size, two lists of distinct names, and every bound icon and its
## element among them.
static func parse_index(text: String) -> Dictionary:
	if text=="": return {}
	var root: Variant = JSON.parse_string(text)
	if typeof(root)!=TYPE_DICTIONARY: return {}
	var size: Variant = root.get("size")
	if typeof(size)!=TYPE_FLOAT and typeof(size)!=TYPE_INT: return {}
	if float(size)<1.0 or float(size)>MAX_SIZE or float(size)!=floorf(float(size)): return {}
	var result := {"size":int(size)}
	# Icons across the atlas; further icons start a new band of colour rows.
	var columns: Variant = root.get("columns",MAX_SIZE)
	if (typeof(columns)!=TYPE_FLOAT and typeof(columns)!=TYPE_INT) or float(columns)<1.0 or float(columns)!=floorf(float(columns)): return {}
	result["columns"] = int(columns)
	for list: String in ["icons","colours"]:
		var names: Variant = root.get(list)
		if typeof(names)!=TYPE_ARRAY or names.is_empty(): return {}
		var clean: Array[String] = []
		for name: Variant in names:
			if typeof(name)!=TYPE_STRING or name=="" or name in clean: return {}
			clean.append(name)
		result[list] = clean
	var bound_to: Variant = root.get("bound",{})
	if typeof(bound_to)!=TYPE_DICTIONARY: return {}
	var clean_bound := {}
	for id: Variant in bound_to:
		var colour: Variant = bound_to[id]
		if typeof(id)!=TYPE_STRING or typeof(colour)!=TYPE_STRING or not id in result.icons or not colour in result.colours: return {}
		clean_bound[id] = colour
	result["bound"] = clean_bound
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
	if _index.is_empty(): push_warning("AbilityIcons: %s is missing or malformed; no ability icons." % path)
	return _index

static func _make(id: String, colour: String) -> Texture2D:
	var sheet := atlas()
	if sheet==null or not has(id) or not colour in colours(): return null
	var cell := side()
	var place := icons().find(id)
	var columns := int(_data().get("columns",MAX_SIZE))
	var region := Rect2i(place%columns*cell,(place/columns*colours().size()+colours().find(colour))*cell,cell,cell)
	if not Rect2i(Vector2i.ZERO,Vector2i(sheet.get_size())).encloses(region):
		push_warning("AbilityIcons: %s (%s) lies outside the atlas." % [id,colour])
		return null
	var result := AtlasTexture.new()
	result.atlas = sheet
	result.region = Rect2(region)
	return result
