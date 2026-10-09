class_name ElementSymbols
extends RefCounted
## The symbols of the eight elements (user review 2026-10-09), one shape per
## element in two styles and two sizes, from the approved atlases in
## `assets/runtime/ui/element_symbols/v1` (built by
## tools/element_symbols/build_element_symbols.py): "element" in the
## element's colour for the HUD, the energy tree and every dark ground, "ink"
## as a pen drawing with accents in the element's colour for codex pages.
## A missing index, atlas or symbol fails closed: null.

const FOLDER := "res://assets/runtime/ui/element_symbols/v1/"
const INDEX_FILE := "index.json"
const ATLAS_EXTENSION := ".png"
const STYLE_ELEMENT := "element"
const STYLE_INK := "ink"
const STYLES := [STYLE_ELEMENT,STYLE_INK]
## 21 texels: rows, nodes, HUD slots. 9 texels: text lines and the core.
const SIZE_LARGE := "large"
const SIZE_SMALL := "small"
const SIZES := [SIZE_LARGE,SIZE_SMALL]
const RECT_NUMBERS := 4
## Generous bound for any atlas coordinate read from the index.
const MAX_COORDINATE := 65536

## Validated index: element -> size -> Rect2i; empty when unusable.
static var _index: Dictionary = {}
static var _index_loaded := false
static var _atlases: Dictionary = {}
static var _textures: Dictionary = {}

## The symbol of `element` as an AtlasTexture, or null when there is none.
static func texture(element: String, style: String = STYLE_ELEMENT, size: String = SIZE_LARGE) -> Texture2D:
	var key := "%s|%s|%s" % [style,size,element]
	if not _textures.has(key): _textures[key] = _make(element,style,size)
	return _textures[key]

static func has(element: String) -> bool:
	return _data().has(element)

## Side of a symbol of `size` in texels (0 when the index is unusable).
static func side(size: String = SIZE_LARGE) -> int:
	for element: String in _data():
		return (_data()[element][size] as Rect2i).size.x if (_data()[element] as Dictionary).has(size) else 0
	return 0

## Validated copy of an index.json text; empty when it is not usable: every
## symbol needs both sizes as [x, y, w, h] of whole, non-negative numbers.
static func parse_index(text: String) -> Dictionary:
	if text=="": return {}
	var root: Variant = JSON.parse_string(text)
	if typeof(root)!=TYPE_DICTIONARY or typeof(root.get("symbols"))!=TYPE_DICTIONARY: return {}
	var result := {}
	for element: Variant in root["symbols"]:
		var entry: Variant = root["symbols"][element]
		if typeof(element)!=TYPE_STRING or typeof(entry)!=TYPE_DICTIONARY: return {}
		var rects := {}
		for size: String in SIZES:
			var numbers: Variant = entry.get(size)
			if typeof(numbers)!=TYPE_ARRAY or numbers.size()!=RECT_NUMBERS: return {}
			var whole: Array[int] = []
			for number: Variant in numbers: whole.append(_whole(number))
			if whole.min()<0 or whole[2]<=0 or whole[3]<=0: return {}
			rects[size] = Rect2i(whole[0],whole[1],whole[2],whole[3])
		result[element] = rects
	return result

static func atlas(style: String) -> Texture2D:
	if not _atlases.has(style):
		var path := FOLDER+style+ATLAS_EXTENSION
		_atlases[style] = load(path) as Texture2D if style in STYLES and ResourceLoader.exists(path) else null
	return _atlases[style]

## The validated index, read once (empty and one warning when unusable).
static func _data() -> Dictionary:
	if _index_loaded: return _index
	_index_loaded = true
	var path := FOLDER+INDEX_FILE
	_index = parse_index(FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else "")
	if _index.is_empty(): push_warning("ElementSymbols: %s is missing or malformed; no element symbols." % path)
	return _index

static func _make(element: String, style: String, size: String) -> Texture2D:
	var sheet := atlas(style)
	if sheet==null or not _data().has(element) or not size in SIZES: return null
	var region: Rect2i = _data()[element][size]
	if not Rect2i(Vector2i.ZERO,Vector2i(sheet.get_size())).encloses(region):
		push_warning("ElementSymbols: %s (%s) lies outside the %s atlas." % [element,size,style])
		return null
	var result := AtlasTexture.new()
	result.atlas = sheet
	result.region = Rect2(region)
	return result

## A non-negative whole number read from JSON (it parses as float), else -1.
static func _whole(value: Variant) -> int:
	match typeof(value):
		TYPE_INT: return value if value>=0 else -1
		TYPE_FLOAT: return int(value) if value>=0.0 and value<=MAX_COORDINATE and value==floorf(value) else -1
	return -1
