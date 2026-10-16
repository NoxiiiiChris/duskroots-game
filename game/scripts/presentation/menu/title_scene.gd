class_name TitleScene
extends Control
## The title's scene round the codex (user 2026-10-15, after the title's
## ChatGPT mockup): the altar the book floats over, rune stones round it, two
## floating islands in the far sky and rock pillars in the bottom corners.
## Pixel art from tools/title_scene/title_scene_parts.py at the book's own
## pixel scale (one art pixel = one book pixel), so book and scene are one
## picture. Presentation only.
##
## Motion on the world's 100 ms beat, in whole art pixels: the resting book
## and the stones bob, the islands drift, the runes breathe with the book's
## glow, the waterfalls flow, and the altar lights the book from below
## (CodexBook.underglow). release() hands the book back (Play): the scene
## goes on moving, the book leaves it.

const FOLDER := "res://assets/runtime/ui/title_scene/v1/"
const SHADER := preload("res://art/shaders/ui/dr_ui_title_part.gdshader")
const INDEX := "index.json"
const MASK_SUFFIX := "_mask"
const ALTAR := "altar"
const ISLAND_LEFT := "island_left"
const ISLAND_RIGHT := "island_right"
const PILLAR_LEFT := "pillars_0"
const PILLAR_RIGHT := "pillars_1"
## Drawn back to front.
const ORDER: Array[String] = ["island_left","island_right","pillars_0","pillars_1","altar",
	"stone_0","stone_1","stone_2","stone_3","stone_4"]
## The altar's middle stands this many art pixels below the resting book's
## lower edge (the mockup: the book hovers over its rune circle).
const ALTAR_BELOW := 22
## The row of entries may stand over the altar's front rim (user 2026-10-15:
## so the book keeps two physical pixels per book pixel at 1080p): this many
## of the altar's lowest art pixels take no room of their own.
const ALTAR_UNDER_ROW := 34
## The stones' middles from the resting book's middle, in art pixels (mockup).
const STONE_SPOTS := {"stone_0":Vector2i(-102,63),"stone_1":Vector2i(-127,-67),"stone_2":Vector2i(116,53),
	"stone_3":Vector2i(133,-87),"stone_4":Vector2i(-182,3)}
## An island's middle: this many art pixels in from its side edge, at a share
## of the screen's height, at least ISLAND_GAP art pixels clear of the book.
const ISLAND_EDGE := 130
const ISLAND_HEIGHTS := {"island_left":0.38,"island_right":0.435}
const ISLAND_GAP := 8
## The pillars stand this far past the side edge and below the bottom edge.
const PILLAR_OVERHANG := Vector2i(10,6)
## Motion: amplitudes in art pixels, periods in seconds.
const BOOK_BOB := 2
const BOOK_BOB_SECONDS := 6.0
const STONE_BOB := 2
const STONE_BOB_SECONDS := {"stone_0":3.6,"stone_1":4.2,"stone_2":3.2,"stone_3":4.6,"stone_4":3.9}
const ISLAND_DRIFT := Vector2i(1,3)
const ISLAND_DRIFT_SECONDS := Vector2(13.0,9.0)
## The water's streaks repeat every this many rows (the shader's STREAK).
const FLOW_PERIOD := 7
const BEAT_SECONDS := MedallionOrbit.BEAT_SECONDS

## Canvas units per art pixel (the book's pixel_scale) and physical pixels
## per canvas unit.
var unit := 1.0
var gui := 1
## name -> TextureRect of each part.
var parts := {}
## Art pixels the water's streaks have moved down (0..FLOW_PERIOD-1).
var flow := 0
## Beats since the scene started (its motion is a function of them).
var beats := 0
var _book: CodexBook
var _slot: Control
var _holds_book := false
var _clock := 0.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

## Loads the parts of an export. False when anything is missing or its size
## disagrees with the index; the title then stands without its scene.
func configure(folder: String = FOLDER) -> bool:
	if not FileAccess.file_exists(folder+INDEX): return false
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(folder+INDEX))!=OK: return false
	var index: Variant = json.data
	if not index is Dictionary or not index.get("parts") is Dictionary: return false
	for key: String in ORDER:
		var sizes: Dictionary = index.parts
		if not sizes.has(key) or not sizes.has(key+MASK_SUFFIX): return false
		var art := load("%s%s.png" % [folder,key]) as Texture2D
		var marks := load("%s%s%s.png" % [folder,key,MASK_SUFFIX]) as Texture2D
		var size_px := Vector2i(int(sizes[key][0]),int(sizes[key][1]))
		if art==null or marks==null or Vector2i(art.get_size())!=size_px or Vector2i(marks.get_size())!=size_px: return false
		parts[key] = _part(key,art,marks)
	for part: TextureRect in parts.values(): add_child(part)
	_apply_scale()
	return true

func _part(part_name: String, art: Texture2D, marks: Texture2D) -> TextureRect:
	var part := TextureRect.new()
	part.name = part_name
	part.texture = art
	part.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	part.stretch_mode = TextureRect.STRETCH_SCALE
	part.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	part.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shading := ShaderMaterial.new()
	shading.shader = SHADER
	shading.set_shader_parameter("mask",marks)
	shading.set_shader_parameter("art_size",art.get_size())
	shading.set_shader_parameter("glow_tint",CodexBook.GLOW_TINT)
	part.material = shading
	return part

## Art pixels the altar takes below the resting book's lower edge (its
## front rim under the row of entries left out).
func room_below() -> int:
	var altar := art_size(ALTAR)
	return maxi(0,ALTAR_BELOW+altar.y-altar.y/2-ALTAR_UNDER_ROW)

func art_size(part_name: String) -> Vector2i:
	var part := parts.get(part_name) as TextureRect
	return Vector2i(part.texture.get_size()) if part!=null else Vector2i.ZERO

## The scene stands round `book`, which rests in `slot`: it bobs the book and
## lights it from below until release().
func follow(book: CodexBook, slot: Control) -> void:
	_book = book
	_slot = slot
	_holds_book = true
	book.underglow = 1.0
	set_art_scale(book.pixel_scale,gui)

## Hands the book back (Play): no bob, no light from below; the scene stays.
func release() -> void:
	_holds_book = false
	if is_instance_valid(_book): _book.underglow = 0.0

func holds_book() -> bool:
	return _holds_book

func set_art_scale(art_unit: float, physical: int) -> void:
	unit = art_unit if is_finite(art_unit) and art_unit>0.0 else 1.0
	gui = maxi(1,physical)
	_apply_scale()
	layout()

func _apply_scale() -> void:
	for key: String in parts:
		(parts[key] as TextureRect).size = Vector2(art_size(key))*unit

func _process(delta: float) -> void:
	advance(delta)

## Steps the motion on whole beats.
func advance(seconds: float) -> void:
	if seconds<=0.0: return
	_clock += seconds
	var count := MedallionOrbit.beats_in(_clock)
	if count<=0: return
	_clock -= count*BEAT_SECONDS
	beats += count
	flow = (flow+count)%FLOW_PERIOD
	var strength := _book.glow_strength() if is_instance_valid(_book) else CodexBook.GLOW_OPACITY*CodexBook.BREATH_LOW
	for part: TextureRect in parts.values():
		var shading := part.material as ShaderMaterial
		shading.set_shader_parameter("glow_strength",strength)
		shading.set_shader_parameter("flow",float(flow))
	layout()

## Whole art pixels of a sine motion at the scene's time.
func swing(amplitude: int, seconds: float, phase: float = 0.0) -> int:
	return roundi(amplitude*sin(TAU*beats*BEAT_SECONDS/seconds+phase))

## Places every part for the current canvas, scale and time.
func layout() -> void:
	if parts.is_empty() or not is_instance_valid(_slot) or not is_instance_valid(_book) or not _slot.is_inside_tree(): return
	var rest := _book.rest_box
	var origin := _snap(_slot.global_position-global_position)
	var middle := rest.size/2
	if _holds_book: _book.position = -Vector2(rest.position)*unit+Vector2(0,swing(BOOK_BOB,BOOK_BOB_SECONDS))*unit
	var altar := art_size(ALTAR)
	_place(ALTAR,origin,Vector2i(middle.x-altar.x/2,rest.size.y+ALTAR_BELOW-altar.y/2))
	var index := 0
	for key: String in STONE_SPOTS:
		var spot: Vector2i = middle+STONE_SPOTS[key]-art_size(key)/2
		_place(key,origin,spot+Vector2i(0,swing(STONE_BOB,STONE_BOB_SECONDS[key],index)))
		index += 1
	var screen := Vector2i((size/unit).floor())
	var book_left := int(floorf(origin.x/unit))
	var book_right := book_left+rest.size.x
	for key: String in [ISLAND_LEFT,ISLAND_RIGHT]:
		var island := art_size(key)
		var left := key==ISLAND_LEFT
		var centre_x := ISLAND_EDGE if left else screen.x-ISLAND_EDGE
		centre_x = mini(centre_x,book_left-ISLAND_GAP-island.x/2) if left else maxi(centre_x,book_right+ISLAND_GAP+island.x/2)
		var phase := 0.0 if left else PI
		var drift := Vector2i(swing(ISLAND_DRIFT.x,ISLAND_DRIFT_SECONDS.x,phase),swing(ISLAND_DRIFT.y,ISLAND_DRIFT_SECONDS.y,phase))
		_place(key,Vector2.ZERO,Vector2i(centre_x-island.x/2,roundi(screen.y*ISLAND_HEIGHTS[key])-island.y/2)+drift)
	# The pillars hang from the canvas's own corners (its size need not be whole art pixels).
	var pillar_left := art_size(PILLAR_LEFT)
	var pillar_right := art_size(PILLAR_RIGHT)
	_place(PILLAR_LEFT,Vector2(0,size.y),Vector2i(-PILLAR_OVERHANG.x,PILLAR_OVERHANG.y-pillar_left.y))
	_place(PILLAR_RIGHT,size,PILLAR_OVERHANG-pillar_right)

func _place(part_name: String, origin: Vector2, art_pixels: Vector2i) -> void:
	(parts[part_name] as TextureRect).position = _snap(origin+Vector2(art_pixels)*unit)

## Canvas units on whole physical pixels.
func _snap(at: Vector2) -> Vector2:
	return (at*gui).round()/gui
