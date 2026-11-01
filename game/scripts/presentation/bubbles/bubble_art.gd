class_name BubbleArt
extends RefCounted
## The bubbles' pixel art (Documentation/plan/speech-bubbles.md §3, built by
## tools/blender_pixel/bubbles/): one packed sheet and its manifest with the
## glyphs' grow steps and loop frames, the fixed 16 px emote bubble with its
## glyph field, and the text bubble's 9-slice with its tail. Read once and
## shared. Art that is missing or does not match the manifest makes it
## unavailable (shared() is null, said once): no bubble is drawn, nothing
## half-drawn (fails closed).

const ROOT := "res://assets/runtime/ui/bubbles/v1/"
const MANIFEST := "manifest.json"
const SCHEMA := 1
const NINE: Array[String] = ["tl","t","tr","l","c","r","bl","b","br"]
## Composed text bodies kept at most; the cache starts over beyond that.
const BODY_CACHE_LIMIT := 64

static var _shared: BubbleArt
static var _tried := false

var sheet: Image
var texture: Texture2D
var glyph_frame := Vector2i.ZERO
var emote_rect := Rect2i()
## The emote bubble's inner field (in the emote bubble's own pixels).
var field := Rect2i()
var corner := 0
var pieces := {}
var tail := Rect2i()
## The tail's row that lies on the body's bottom outline.
var tail_join := 0
## Glyph id -> {"grow": Array[Rect2i], "loop": Array[Rect2i]}.
var glyphs := {}
var _bodies := {}

## The game's bubble art, or null when it is missing or broken (said once).
static func shared() -> BubbleArt:
	if _tried: return _shared
	_tried = true
	var path := ROOT+MANIFEST
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	var sheet_path := ROOT+str(parsed.get("sheet","")) if parsed is Dictionary else ""
	var loaded: Texture2D = load(sheet_path) as Texture2D if not sheet_path.is_empty() and ResourceLoader.exists(sheet_path) else null
	if parsed is Dictionary and loaded!=null: _shared = from_data(parsed,loaded.get_image(),loaded)
	if _shared==null: push_warning("BubbleArt: %s missing or broken; bubbles are off" % ROOT)
	return _shared

## Art from a parsed manifest and its sheet (null when they do not match).
## `shown` is the texture the sprites draw (the imported sheet; built from
## `image` when null).
static func from_data(manifest: Dictionary, image: Image, shown: Texture2D = null) -> BubbleArt:
	if image==null or image.is_empty() or int(manifest.get("schema",0))!=SCHEMA: return null
	var art := BubbleArt.new()
	art.sheet = image
	if image.get_format()!=Image.FORMAT_RGBA8:
		art.sheet = image.duplicate()
		art.sheet.decompress()
		art.sheet.convert(Image.FORMAT_RGBA8)
	var bounds := Rect2i(Vector2i.ZERO,art.sheet.get_size())
	art.glyph_frame = _size(manifest.get("glyph_frame"))
	var emote: Variant = manifest.get("emote_bubble")
	var nine: Variant = manifest.get("nine")
	if art.glyph_frame==Vector2i.ZERO or not (emote is Dictionary) or not (nine is Dictionary): return null
	art.emote_rect = _rect(emote.get("rect"),bounds)
	art.field = _rect(emote.get("field"),Rect2i(Vector2i.ZERO,art.emote_rect.size))
	art.corner = int(nine.get("corner",0))
	art.tail = _rect(nine.get("tail"),bounds)
	art.tail_join = int(nine.get("tail_join",-1))
	if art.emote_rect.size==Vector2i.ZERO or art.field.size==Vector2i.ZERO or art.corner<1 or art.tail.size==Vector2i.ZERO: return null
	if art.tail_join<0 or art.tail_join>=art.tail.size.y: return null
	var c := art.corner
	var expected := {"tl":Vector2i(c,c),"t":Vector2i(1,c),"tr":Vector2i(c,c),"l":Vector2i(c,1),"c":Vector2i(1,1),
		"r":Vector2i(c,1),"bl":Vector2i(c,c),"b":Vector2i(1,c),"br":Vector2i(c,c)}
	var given: Variant = nine.get("pieces")
	if not (given is Dictionary): return null
	for key: String in NINE:
		var rect := _rect(given.get(key),bounds)
		if rect.size!=expected[key]: return null
		art.pieces[key] = rect
	var listed: Variant = manifest.get("glyphs")
	if not (listed is Dictionary) or listed.is_empty(): return null
	for id: Variant in listed:
		var entry: Variant = listed[id]
		if not (entry is Dictionary): return null
		var frames := {"grow":[],"loop":[]}
		for kind: String in ["grow","loop"]:
			var rects: Variant = entry.get(kind,[])
			if not (rects is Array): return null
			for value: Variant in rects:
				var rect := _rect(value,bounds)
				if rect.size!=art.glyph_frame: return null
				(frames[kind] as Array).append(rect)
		if (frames.grow as Array).is_empty(): return null
		art.glyphs[str(id)] = frames
	art.texture = shown if shown!=null else ImageTexture.create_from_image(art.sheet)
	return art

static func _size(value: Variant) -> Vector2i:
	if not (value is Array) or value.size()!=2: return Vector2i.ZERO
	var out := Vector2i(int(value[0]),int(value[1]))
	return out if out.x>0 and out.y>0 else Vector2i.ZERO

## A rect [x, y, w, h] inside `bounds`, else an empty one.
static func _rect(value: Variant, bounds: Rect2i) -> Rect2i:
	if not (value is Array) or value.size()!=4: return Rect2i()
	var rect := Rect2i(int(value[0]),int(value[1]),int(value[2]),int(value[3]))
	return rect if rect.size.x>0 and rect.size.y>0 and bounds.encloses(rect) else Rect2i()

func has_glyph(id: String) -> bool:
	return glyphs.has(id)

## The sheet rect of glyph `id` at grow step `step` (clamped).
func grow_rect(id: String, step: int) -> Rect2i:
	var steps: Array = glyphs[id].grow
	return steps[clampi(step,0,steps.size()-1)]

func loop_count(id: String) -> int:
	return (glyphs[id].loop as Array).size() if glyphs.has(id) else 0

func loop_rect(id: String, index: int) -> Rect2i:
	var frames: Array = glyphs[id].loop
	return frames[posmod(index,frames.size())]

## The top-left of a glyph frame centred in the emote bubble's field (in the
## emote bubble's own pixels).
func glyph_corner() -> Vector2i:
	return field.position+Vector2i(floori((field.size.x-glyph_frame.x)/2.0),floori((field.size.y-glyph_frame.y)/2.0))

## The smallest text body (outline included).
func min_body() -> Vector2i:
	return Vector2i(2*corner+1,2*corner+1)

## Pixels the tail reaches under a body's bottom row.
func tail_below() -> int:
	return tail.size.y-tail_join-1

## The text body of `size` pixels (outline included, at least min_body) with
## the tail centred under it: a texture of size + tail_below() rows (cached).
func body_texture(size: Vector2i) -> ImageTexture:
	size = size.max(min_body())
	if _bodies.has(size): return _bodies[size]
	if _bodies.size()>=BODY_CACHE_LIMIT: _bodies.clear()
	var image := Image.create_empty(size.x,size.y+tail_below(),false,Image.FORMAT_RGBA8)
	var c := corner
	# the middle is one pixel (from_data): filled at once, as a growing
	# bubble builds a body on each beat it types
	image.fill_rect(Rect2i(c,c,size.x-2*c,size.y-2*c),sheet.get_pixelv((pieces.c as Rect2i).position))
	for x in range(c,size.x-c):
		image.blit_rect(sheet,pieces.t,Vector2i(x,0))
		image.blit_rect(sheet,pieces.b,Vector2i(x,size.y-c))
	for y in range(c,size.y-c):
		image.blit_rect(sheet,pieces.l,Vector2i(0,y))
		image.blit_rect(sheet,pieces.r,Vector2i(size.x-c,y))
	image.blit_rect(sheet,pieces.tl,Vector2i(0,0))
	image.blit_rect(sheet,pieces.tr,Vector2i(size.x-c,0))
	image.blit_rect(sheet,pieces.bl,Vector2i(0,size.y-c))
	image.blit_rect(sheet,pieces.br,Vector2i(size.x-c,size.y-c))
	image.blend_rect(sheet,tail,Vector2i(floori((size.x-tail.size.x)/2.0),size.y-1-tail_join))
	var texture_out := ImageTexture.create_from_image(image)
	_bodies[size] = texture_out
	return texture_out

## Tests: drop the shared art so the next shared() reads the files again.
static func forget() -> void:
	_shared = null
	_tried = false
