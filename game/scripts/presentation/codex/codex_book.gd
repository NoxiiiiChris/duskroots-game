class_name CodexBook
extends Control
## The codex as a menu book (A4.95; the Dämmerkodex reuses it in A7): the
## exported clip strips (art, glow, uv map) played on the world's beat, with
## live pages. A page is a Control tree in its own small SubViewport; the
## book's shader shows it through the frame's uv map, so a page bends and
## shades with a turning sheet. While the book lies open and still, mouse and
## key input goes on to the pages (their rest rectangles come from the idle
## frame's uv map); in every other clip the pages only show.
##
## On the title the closed book hovers front-on and rocks a few degrees in
## stepped poses, so one sees its page block (HOVER, user 2026-10-16; it
## replaced v2's oblique rest); to open it first swings on to its next front
## pose, a beat a pose, then opens. An export without HOVER rests closed.
##
## Presentation only. Time is stepped by advance() (fed from _process), so
## tests drive it without a scene tree clock.

signal clip_finished(clip: String)

const MENU_FOLDER := "res://assets/runtime/ui/dusk_codex_menu/v3/"
const SHADER := preload("res://art/shaders/ui/dr_ui_codex_book.gdshader")
const MANIFEST := "manifest.json"
const CLOSED := "static_closed"
const OPEN := "open"
const IDLE := "idle"
const CLOSE := "close"
const TURN_FORWARD := "turn_fwd"
const TURN_BACK := "turn_back"
## Optional: the title's rocking hover (a loop; manifest "front_frames" names
## its front poses, else frame 0).
const HOVER := "hover"
## The clips a book plays; others in a manifest are not loaded.
const PLAYED: Array[String] = [CLOSED,OPEN,IDLE,CLOSE,TURN_FORWARD,TURN_BACK,HOVER]
## Page slots a frame's uv map may name (the shader's page samplers).
const SLOTS := 4
const SLOT_MASK := 15
const RGBA_BYTES := 4
const OPAQUE_BYTE := 128
## Pages by where they lie; functions take the value as an int.
enum Side { LEFT, RIGHT, NEXT_LEFT, NEXT_RIGHT }
## Which page a slot role of a clip shows (manifest "slot_roles").
const ROLE_SIDES := {"left":Side.LEFT,"left_old":Side.LEFT,"right":Side.RIGHT,"right_old":Side.RIGHT,
	"left_new":Side.NEXT_LEFT,"right_new":Side.NEXT_RIGHT}
const MILLISECOND := 0.001
## Slack when comparing accumulated float seconds with a frame's duration.
const TIME_EPSILON := 0.0001
## The glow mask is screened on in the rift tint and breathes slowly.
const GLOW_TINT := Color(0.47,0.96,0.88)
const GLOW_OPACITY := 0.55
const BREATH_LOW := 0.35
const BREATH_HIGH := 0.95
const BREATH_SECONDS := 4.0
const BEAT_SECONDS := MedallionOrbit.BEAT_SECONDS

## Screen units per frame pixel: canvas units that make a whole number of
## physical pixels (CodexScreen.physical_scale; 1.5 at a GUI scale of 2 is 3).
var pixel_scale: float = 1.0: set = set_pixel_scale
var frame_size := Vector2i.ZERO
var page_size := Vector2i.ZERO
## In frame pixels: the closed book, and everything the menus' clips show of
## the book (the open cover rises highest), measured from the export's
## frames; the title's hover stands apart (rest_box, the title's own room).
var closed_box := Rect2i()
var motion_box := Rect2i()
## In frame pixels: the book at rest on the title (all HOVER poses, else the
## closed book).
var rest_box := Rect2i()
## clip -> {frames, durations (s), loop, front (frames), roles {slot: Side}, frame/glow/uv textures}
var clips := {}
## False until configure() found a complete export (the book then stays empty).
var ready_to_show := false
## folder -> {frame_size, page_size, clips, rest}: exports loaded so far.
static var _exports := {}
var _canvas: ColorRect
var _material: ShaderMaterial
var _views: Array[SubViewport] = []
var _rest := {}
var _clip := ""
var _frame := 0
var _elapsed := 0.0
var _then := Callable()
var _breath := 0.0
var _beat_clock := 0.0
var _active: int = Side.LEFT
## True while the hover swings on to its front pose before the book opens.
var _settling := false

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_canvas = ColorRect.new()
	_canvas.name = "BookArt"
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.material = _material
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_canvas)

## Loads an exported book (manifest and strips). False when anything is
## missing or malformed; the book then shows nothing. A loaded export is kept
## for the app's life, so the next book of the same folder starts at once.
func configure(folder: String = MENU_FOLDER) -> bool:
	ready_to_show = false
	if not _exports.has(folder) and not _load_export(folder): return false
	var export: Dictionary = _exports[folder]
	frame_size = export.frame_size
	page_size = export.page_size
	clips = export.clips
	_rest = export.rest
	closed_box = export.closed
	motion_box = export.motion
	rest_box = export.rest_box
	_build_pages()
	_material.set_shader_parameter("page_size",Vector2(page_size))
	_material.set_shader_parameter("glow_tint",GLOW_TINT)
	_apply_scale()
	ready_to_show = true
	show_closed()
	return true

func _load_export(folder: String) -> bool:
	clips = {}
	if not FileAccess.file_exists(folder+MANIFEST): return false
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(folder+MANIFEST))!=OK: return false
	var parsed: Variant = json.data
	if not parsed is Dictionary or not parsed.get("clips") is Dictionary: return false
	var sizes: Array = [parsed.get("frame_size"),parsed.get("page_size")]
	for entry: Variant in sizes:
		if not entry is Array or entry.size()!=2 or int(entry[0])<=0 or int(entry[1])<=0: return false
	frame_size = Vector2i(int(sizes[0][0]),int(sizes[0][1]))
	page_size = Vector2i(int(sizes[1][0]),int(sizes[1][1]))
	for clip: String in parsed.clips:
		if not PLAYED.has(clip): continue
		var entry: Variant = parsed.clips[clip]
		if not entry is Dictionary or not entry.get("durations_ms") is Array or entry.durations_ms.is_empty(): return false
		var record := {"frames":entry.durations_ms.size(),"durations":PackedFloat32Array(),"loop":bool(entry.get("loop",false)),"roles":{},
			"front":PackedInt32Array()}
		for duration: Variant in entry.durations_ms: record.durations.append(maxf(BEAT_SECONDS,float(duration)*MILLISECOND))
		var front: Variant = entry.get("front_frames",[0])
		if not front is Array: return false
		for index: Variant in front:
			if not (index is float or index is int) or int(index)<0 or int(index)>=int(record.frames): return false
			record.front.append(int(index))
		if record.front.is_empty(): record.front.append(0)
		var roles: Variant = entry.get("slot_roles",{})
		if roles is Dictionary:
			for slot: Variant in roles:
				if str(slot).is_valid_int() and int(slot)<SLOTS and ROLE_SIDES.has(roles[slot]): record.roles[int(slot)] = ROLE_SIDES[roles[slot]]
		for layer: String in ["frame","glow","uv"]:
			var texture := load("%s%s_%s.png" % [folder,clip,layer]) as Texture2D
			if texture==null or texture.get_width()!=frame_size.x*int(record.frames) or texture.get_height()!=frame_size.y: return false
			record[layer] = texture
		clips[clip] = record
	for needed: String in [CLOSED,OPEN,IDLE,CLOSE]:
		if not clips.has(needed): return false
	_measure_rest()
	closed_box = _shown_box([CLOSED])
	motion_box = _shown_box(clips.keys().filter(func(clip: String) -> bool: return clip!=HOVER))
	rest_box = _shown_box([HOVER]) if clips.has(HOVER) else closed_box
	if not closed_box.has_area() or not motion_box.has_area() or not rest_box.has_area(): return false
	_exports[folder] = {"frame_size":frame_size,"page_size":page_size,"clips":clips,"rest":_rest,"closed":closed_box,
		"motion":motion_box,"rest_box":rest_box}
	return true

## The union of what the frames of `names` show (alpha above zero), in
## frame pixels; empty when nothing can be read.
func _shown_box(names: Array) -> Rect2i:
	var box := Rect2i()
	for clip: Variant in names:
		var record: Dictionary = clips[clip]
		var image := (record.frame as Texture2D).get_image()
		if image==null: return Rect2i()
		for index in range(int(record.frames)):
			var used := image.get_region(Rect2i(index*frame_size.x,0,frame_size.x,frame_size.y)).get_used_rect()
			if used.has_area(): box = box.merge(used) if box.has_area() else used
	return box

func _build_pages() -> void:
	for view: SubViewport in _views: view.queue_free()
	_views.clear()
	for side: int in Side.values():
		var view := SubViewport.new()
		view.name = "Page%d" % side
		view.size = page_size
		view.transparent_bg = true
		view.disable_3d = true
		view.gui_snap_controls_to_pixels = true
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		add_child(view)
		_views.append(view)

## The pages' rectangles in the idle frame: where the uv map shows the left
## and the right page while the open book lies still.
func _measure_rest() -> void:
	_rest = {}
	var record: Dictionary = clips[IDLE]
	var image := (record.uv as Texture2D).get_image()
	if image==null: return
	image.convert(Image.FORMAT_RGBA8)
	var bytes := image.get_data()
	var row := image.get_width()*RGBA_BYTES
	var boxes := {}
	# The first frame of the strip; B holds the slot, A marks a page pixel.
	for y in range(frame_size.y):
		for x in range(frame_size.x):
			var at := y*row+x*RGBA_BYTES
			if bytes[at+3]<OPAQUE_BYTE: continue
			var slot := bytes[at+2]&SLOT_MASK
			if not record.roles.has(slot): continue
			var side: int = record.roles[slot]
			boxes[side] = (boxes[side] as Rect2i).expand(Vector2i(x,y)) if boxes.has(side) else Rect2i(x,y,0,0)
	for side: int in boxes:
		var box: Rect2i = boxes[side]
		_rest[side] = Rect2i(box.position,box.size+Vector2i.ONE)

func set_pixel_scale(value: float) -> void:
	pixel_scale = value if is_finite(value) and value>0.0 else 1.0
	_apply_scale()

func _apply_scale() -> void:
	custom_minimum_size = Vector2(frame_size)*pixel_scale
	size = custom_minimum_size

## Seconds a clip plays (its frames' durations).
func clip_seconds(clip: String) -> float:
	var total := 0.0
	if clips.has(clip):
		for duration: float in clips[clip].durations: total += duration
	return total

# --- pages --------------------------------------------------------------------

## The viewport a page's Control tree lives in.
func page(side: int) -> SubViewport:
	return _views[side] if side<_views.size() else null

## Replaces a page's content (null empties it). The content fills the page.
func set_content(side: int, content: Control) -> void:
	var view := page(side)
	if view==null: return
	for child: Node in view.get_children():
		view.remove_child(child)
		child.queue_free()
	if content==null: return
	# The content fills the page: its anchors follow the page viewport.
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.add_child(content)
	# A page tells when the key focus leaves it sideways.
	if content.has_signal("edge") and not content.is_connected("edge",_on_page_edge.bind(side)):
		content.connect("edge",_on_page_edge.bind(side))

func content(side: int) -> Control:
	var view := page(side)
	return view.get_child(0) as Control if view!=null and view.get_child_count()>0 else null

## The page rectangle on the still open book, in frame pixels.
func rest_rect(side: int) -> Rect2i:
	return _rest.get(side,Rect2i())

# --- clips --------------------------------------------------------------------

func show_closed() -> void:
	_start(CLOSED,Callable())

## The closed book at rest on the title: hovering when the export has it.
func show_rest() -> void:
	_start(HOVER if clips.has(HOVER) else CLOSED,Callable())

## True while the book lies shut and nothing is under way (closed or
## hovering, not swinging to the front to open).
func resting() -> bool:
	return (_clip==CLOSED or _clip==HOVER) and not _settling

## Opens the book, then lies open and breathes; `then` runs when it is open.
## A hovering book first swings on to its next front pose, a beat a pose.
func open(then: Callable = Callable()) -> void:
	var opened := func() -> void:
		_start(IDLE,Callable())
		if then.is_valid(): then.call()
	# Already swinging to open: the first call's callback stands.
	if _settling: return
	if _clip==HOVER and not _at_front():
		_settling = true
		_elapsed = 0.0
		_then = func() -> void: _start(OPEN,opened)
		return
	_start(OPEN,opened)

## Seconds open() takes from where the book is now (the hover's swing to the
## front included).
func opening_seconds() -> float:
	return clip_seconds(OPEN)+steps_to_front()*BEAT_SECONDS

## Poses a hovering book steps through to its next front pose (0 at one, and
## for every other clip).
func steps_to_front() -> int:
	if _clip!=HOVER or _at_front(): return 0
	var record: Dictionary = clips[_clip]
	var count := int(record.frames)
	for step in range(1,count+1):
		if record.front.has((_frame+step)%count): return step
	return 0

func _at_front() -> bool:
	return not clips.has(_clip) or clips[_clip].front.has(_frame)

## Shows the open book at once (no clip).
func show_open() -> void:
	_start(IDLE,Callable())

## Closes the book; `then` runs when it is shut.
func close(then: Callable = Callable()) -> void:
	_start(CLOSE,func() -> void:
		_start(CLOSED,Callable())
		if then.is_valid(): then.call())

## Turns one sheet: the NEXT pages become the pages. Set them before the call.
func turn(forward: bool, then: Callable = Callable()) -> void:
	var clip := TURN_FORWARD if forward else TURN_BACK
	if not clips.has(clip):
		_adopt_next()
		if then.is_valid(): then.call()
		return
	_start(clip,func() -> void:
		_adopt_next()
		_start(IDLE,Callable())
		if then.is_valid(): then.call())

func _adopt_next() -> void:
	for pair: Array in [[Side.NEXT_LEFT,Side.LEFT],[Side.NEXT_RIGHT,Side.RIGHT]]:
		var fresh := content(pair[0])
		if fresh==null: continue
		page(pair[0]).remove_child(fresh)
		set_content(pair[1],fresh)

func _start(clip: String, then: Callable) -> void:
	if not clips.has(clip): return
	# Leaving the still book: no page keeps a focused widget or a hover.
	if _clip==IDLE and clip!=IDLE: _release_pages()
	_clip = clip
	_frame = 0
	_elapsed = 0.0
	_then = then
	_settling = false
	_show_frame()

func current_clip() -> String:
	return _clip

func current_frame() -> int:
	return _frame

## True while the open book lies still: the pages take input.
func at_rest() -> bool:
	return _clip==IDLE

func _process(delta: float) -> void:
	advance(delta)

## Steps the clip and the glow's breath.
func advance(seconds: float) -> void:
	if not ready_to_show or seconds<=0.0: return
	_beat_clock += seconds
	var beats := MedallionOrbit.beats_in(_beat_clock)
	if beats>0:
		_beat_clock -= beats*BEAT_SECONDS
		_breath += beats*BEAT_SECONDS
		_material.set_shader_parameter("glow_strength",glow_strength())
	_elapsed += seconds
	var record: Dictionary = clips[_clip]
	while _elapsed>=_duration(record)-TIME_EPSILON:
		_elapsed = maxf(0.0,_elapsed-_duration(record))
		if _frame+1<int(record.frames):
			_frame += 1
		elif record.loop:
			_frame = 0
		else:
			# The last frame stays; what follows decides the next clip.
			_elapsed = 0.0
			var finished := _clip
			var then := _then
			_then = Callable()
			clip_finished.emit(finished)
			if then.is_valid(): then.call()
			return
		_show_frame()
		if _settling and _at_front():
			_settling = false
			var swung := _then
			_then = Callable()
			if swung.is_valid(): swung.call()
			return

## Seconds the current frame holds: a beat while the hover swings to the front.
func _duration(record: Dictionary) -> float:
	return BEAT_SECONDS if _settling else float(record.durations[_frame])

func glow_strength() -> float:
	return GLOW_OPACITY*lerpf(BREATH_LOW,BREATH_HIGH,0.5-0.5*cos(_breath*TAU/BREATH_SECONDS))

func _show_frame() -> void:
	var record: Dictionary = clips[_clip]
	_material.set_shader_parameter("frames",record.frame)
	_material.set_shader_parameter("glow",record.glow)
	_material.set_shader_parameter("uv_map",record.uv)
	_material.set_shader_parameter("frame_count",float(record.frames))
	_material.set_shader_parameter("frame_index",float(_frame))
	var shown := [0.0,0.0,0.0,0.0]
	for slot in range(SLOTS):
		if not record.roles.has(slot): continue
		_material.set_shader_parameter("page_%d" % slot,_views[record.roles[slot]].get_texture())
		shown[slot] = 1.0
	_material.set_shader_parameter("page_shown",Vector4(shown[0],shown[1],shown[2],shown[3]))

# --- input on the still book --------------------------------------------------

## The page that takes key and controller input.
func active_side() -> int:
	return _active

## Hands the key focus to a page (its content decides which widget takes it).
func activate(side: int) -> void:
	if side!=Side.LEFT and side!=Side.RIGHT: return
	var other := page(Side.RIGHT if side==Side.LEFT else Side.LEFT)
	if other!=null: other.gui_release_focus()
	_active = side
	var target := content(side)
	if target!=null and target.has_method("take_focus"): target.call("take_focus")

func _on_page_edge(direction: int, side: int) -> void:
	if side==Side.LEFT and direction>0: activate(Side.RIGHT)
	elif side==Side.RIGHT and direction<0: activate(Side.LEFT)

func _release_pages() -> void:
	for side: int in [Side.LEFT,Side.RIGHT]:
		var view := page(side)
		if view==null: continue
		view.gui_release_focus()
		_send_mouse_away(view)

func _send_mouse_away(view: SubViewport) -> void:
	var away := InputEventMouseMotion.new()
	away.position = Vector2(-1,-1)
	view.push_input(away,true)

func _gui_input(event: InputEvent) -> void:
	if not at_rest(): return
	if event is InputEventMouse:
		var at: Vector2 = event.position/pixel_scale
		for side: int in [Side.LEFT,Side.RIGHT]:
			var rect := Rect2(rest_rect(side))
			var view := page(side)
			if not rect.has_point(at):
				_send_mouse_away(view)
				continue
			var local := event.duplicate() as InputEventMouse
			local.position = at-rect.position
			local.global_position = local.position
			# The page under the pointer is the active one (hover takes the
			# focus inside a page, so only one page may hold a focus).
			if _active!=side:
				page(_active).gui_release_focus()
				_active = side
			view.push_input(local,true)
		accept_event()

## Keys and the controller go to the active page of the still book; what the
## page does not use (Escape, for one) stays with the screen behind the book.
## A window has one key focus: once a widget on a page holds it, no control
## outside does, so the book passes these events on itself.
func _input(event: InputEvent) -> void:
	if event is InputEventMouse or not at_rest() or not is_visible_in_tree(): return
	var target := page(_active)
	if target==null: return
	target.push_input(event,true)
	if target.is_input_handled(): get_viewport().set_input_as_handled()
