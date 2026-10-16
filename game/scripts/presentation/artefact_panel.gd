class_name ArtefactPanel
extends Control
## Base of the A4 "rift artefact" panels (alpha-plan §7.1, UI look): a panel
## is one of the user's generated artefacts (art/2d/ui/a4, drawn from their
## HD versions: one HD texel per native unit), unfolds beside its object in
## the world, and moves subtly: a stepped open/close transition (hard
## frames, pixel-snapped), a few idle pixel motes, small pixel bursts on
## actions, numbers that count toward their value, a thin rounded outline on
## the hovered target and a slowly pulsing crystal. Motes are single pixels
## (never sprites: at panel scale the sparkle sprites read as plus signs and
## covered what they sat on, user 2026-09-27). Little text: icons and
## numbers first.
##
## Input: mouse clicks on targets, controller d-pad walks the targets, A
## activates, B / Esc / E closes; walking away closes too. Subclasses fill
## `_targets` in `_draw_panel` and act in `_activate`.

signal closed

const ACCENT := RiftToolHud.ACCENT
const IDLE := RiftToolHud.IDLE
const DIM := RiftToolHud.DIM
const WARN := RiftToolHud.WARN
const TEAL := Color("3fc9b8")
const ART := "res://art/2d/ui/a4/"
## Stepped transition: scale and alpha per frame, frame length.
const OPEN_SCALE := [0.72,0.86,0.96,1.0]
const OPEN_ALPHA := [0.35,0.65,0.9,1.0]
const FRAME_SECONDS := 0.045
const MOTE_FPS := 12.0
const IDLE_MOTES := 3
## Idle motes stay small and quiet (never over numbers for long).
const IDLE_MOTE_NAMES := ["mote_diamond","mote_glint"]
## Pixel colour of each mote kind.
const MOTE_COLOURS := {"mote_spark":Color("8ff0e0"),"mote_bronze":Color("e8b45a"),"mote_essence":Color("c7a6ff"),
	"mote_glint":Color("f4fbff"),"mote_diamond":Color("9fd8ff"),"mote_ember":Color("ff9a5a")}
## Hover outline and recess colours.
const HOVER := Color(0.56,0.94,0.88,0.75)
const RECESS_FILL := Color8(22,35,62)
const RECESS_SHADE := Color8(8,14,30)
const RECESS_EDGE := Color8(58,32,14)
## Dark wood: the floor of a groove cut into planks.
const RECESS_WOOD := Color8(40,22,11)
const RECESS_LIGHT := Color8(214,150,74)
## The name of a hovered target: text size, the width it is centred in and
## its gap to the target.
const TIP_SIZE := 7.0
const TIP_WIDTH := 160.0
const TIP_GAP := 3.0
const CLOSE_DISTANCE := 3.2
const MOTES := ["mote_spark","mote_diamond","mote_glint"]

var app: Node
## World point the panel unfolds beside (null: screen centre).
var anchor: Variant = null
var focus := -1
## Physical pixels per native unit (the tool layer cancels the engine's
## stretch): never below AbilityDisc.LEAST_PIXEL, a disc texel a pixel.
var _pixel := 2.0
## The player's size for this segment (1.0 = 100 %; user 2026-10-16,
## through HudScaleSettingsAdapter).
var hud_size := 1.0
var _frame := 0
var _frame_time := 0.0
var _closing := false
var _targets: Array = []
var _hover := -1
var _motes: Array = []
var _mote_time := 0.0
var _counts := {}
var _time := 0.0
## Screen position of the panel's top-left while drawing.
var _offset := Vector2.ZERO
static var _art := {}
var _text_layer: Control
## Text queued by text() this frame, drawn by the text layer.
var _texts: Array = []

func configure(owner_app: Node) -> void:
	app = owner_app
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# Text goes on its own layer with linear filtering: the canvas is scaled
	# (stretch mode), and nearest sampling drops whole columns of the smooth
	# glyphs (an 8 read as a 3, a 0 lost its side).
	_text_layer = Control.new()
	_text_layer.name = "Text"
	_text_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text_layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_text_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_text_layer.draw.connect(_draw_texts)
	add_child(_text_layer)
	hide()

func is_open() -> bool:
	return visible and not _closing

func open_at(point: Variant) -> void:
	anchor = point
	focus = -1
	_frame = 0
	_frame_time = 0.0
	_closing = false
	_motes.clear()
	_counts.clear()
	show()
	if app.player!=null and is_instance_valid(app.player): app.player.stillness.block_input(PlayerStillness.PANEL)
	if not _sound_prefix().is_empty(): sfx(StringName(_sound_prefix()+"_open"))
	_opened()

func close() -> void:
	if not visible or _closing: return
	_closing = true
	if not _sound_prefix().is_empty(): sfx(StringName(_sound_prefix()+"_close"))
	_frame = OPEN_SCALE.size()-1
	_frame_time = 0.0
	# The panel hands the controls back at once (the fold-away frames play
	# on their own); a pause menu over it keeps its own hold.
	if app!=null and app.player!=null and is_instance_valid(app.player): app.player.stillness.unblock_input(PlayerStillness.PANEL)

func _finish_close() -> void:
	_closing = false
	hide()
	closed.emit()

## Subclass hooks.
func _opened() -> void: pass
## Sound id prefix of this artefact ("sfx_ui_core", …); "" stays silent.
func _sound_prefix() -> String: return ""

## Plays a UI sound through the app's AudioDirector (silent without one).
func sfx(id: StringName) -> void:
	if app!=null and app.audio!=null: app.audio.play(id)
func _panel_size() -> Vector2: return Vector2(100,100)
func _draw_panel(_at: Vector2) -> void: pass
func _activate(_target: Dictionary) -> void: pass
func _still_valid() -> bool: return true

# --- Art -----------------------------------------------------------------------

## The HD source of a piece (layout size), or null.
static func art(name: String) -> Texture2D:
	if not _art.has(name):
		var path := ART+name+"_hd.png"
		if not ResourceLoader.exists(path): path = ART+name+".png"
		_art[name] = load(path) if ResourceLoader.exists(path) else null
	return _art[name]

## The drawn version: the piece with the icons' teal glow outline, which
## closes the frayed cut-out edges (user 2026-09-27); motes stay bare.
static func drawn(name: String) -> Texture2D:
	var texture := art(name)
	if texture==null or name.begins_with("mote_"): return texture
	return RiftUiArt.glowing(texture)

## Draws an HD artefact piece with its top-left at `at` (native units).
func draw_art(name: String, at: Vector2, tint: Color = Color.WHITE) -> void:
	var texture := drawn(name)
	if texture==null: return
	var pad := Vector2.ZERO if name.begins_with("mote_") else Vector2.ONE*RiftUiArt.GLOW_PAD
	draw_texture(texture,at.floor()-pad,tint)

func art_size(name: String) -> Vector2:
	var texture := art(name)
	return Vector2(texture.get_size()) if texture!=null else Vector2(40,40)

## Crisp outlined text at screen resolution inside the panel transform
## (`at`, `width`, `points` in panel units).
func text(at: Vector2, value: String, align: int, width: float, points: float, colour: Color, bold: bool = false) -> void:
	var factor := float(_pixel)*_scale()
	var px := maxi(8,roundi(points*factor))
	# Whole pixels, and an outline that grows with the size: a thick outline
	# on small digits closes their counters.
	_texts.append({"font":DuskrootTypography.SCREEN_BOLD if bold else DuskrootTypography.SCREEN_REGULAR,"at":(_offset+at*factor).round(),
		"value":value,"align":align,"width":width*factor if width>0.0 else -1.0,"px":px,"outline":clampi(px/6,2,roundi(factor*1.5)),"colour":colour})

func _draw_texts() -> void:
	for entry: Dictionary in _texts:
		var colour: Color = entry.colour
		var outline := Color(RiftUiArt.OUTLINE,RiftUiArt.OUTLINE.a*colour.a)
		_text_layer.draw_string_outline(entry.font,entry.at,entry.value,entry.align,entry.width,entry.px,entry.outline,outline)
		_text_layer.draw_string(entry.font,entry.at,entry.value,entry.align,entry.width,entry.px,colour)

## A number that counts toward `value` (stepped, a few frames).
func counted(key: String, value: int) -> int:
	var shown := int(_counts.get(key,value))
	if shown!=value:
		var step := maxi(1,absi(value-shown)/4)
		shown = mini(value,shown+step) if value>shown else maxi(value,shown-step)
	_counts[key] = shown
	return shown

## Slow stepped pulse 0..1 (crystals): 8 frames per cycle.
func pulse() -> float:
	return [0.0,0.25,0.55,0.8,1.0,0.8,0.55,0.25][int(_time*5.0)%8]

## Motes flying out from `at`; `start` > 0 lets them start on a ring of
## that radius (never over what sits at `at`, e.g. a result icon).
func burst(at: Vector2, count: int = 10, names: Array = MOTES, start: float = 0.0) -> void:
	for i in range(count):
		var angle := TAU*i/count+randf()*0.4
		_motes.append({"pos":at+Vector2(cos(angle),sin(angle))*start,"vel":Vector2(cos(angle),sin(angle))*(14.0+randf()*10.0),"name":names[i%names.size()],"life":0.35+randf()*0.2})

# --- Loop and input ----------------------------------------------------------------

func _process(delta: float) -> void:
	if not visible: return
	if app==null or not app.started or app.menu_open or not _still_valid():
		if not _closing: close()
	if anchor is Vector3 and app.player!=null and is_instance_valid(app.player) and not _closing:
		var feet: Vector3 = app.player.global_position
		if Vector2(feet.x-(anchor as Vector3).x,feet.z-(anchor as Vector3).z).length()>CLOSE_DISTANCE: close()
	_time += delta
	_pixel = DuskrootUiScale.segment_scale(DuskrootUiScale.render_size(get_viewport()),hud_size,AbilityDisc.LEAST_PIXEL)
	_frame_time += delta
	while _frame_time>=FRAME_SECONDS:
		_frame_time -= FRAME_SECONDS
		if _closing:
			_frame -= 1
			if _frame<0:
				_finish_close()
				return
		elif _frame<OPEN_SCALE.size()-1:
			_frame += 1
	_mote_time += delta
	var step := 1.0/MOTE_FPS
	while _mote_time>=step:
		_mote_time -= step
		_step_motes(step)
	queue_redraw()

func _step_motes(step: float) -> void:
	var area := _panel_size()
	for mote: Dictionary in _motes:
		mote.pos = (mote.pos as Vector2)+(mote.vel as Vector2)*step
		mote.life = float(mote.life)-step
	_motes = _motes.filter(func(mote: Dictionary) -> bool: return float(mote.life)>0.0)
	var idle := _motes.filter(func(mote: Dictionary) -> bool: return mote.get("idle",false)).size()
	if idle<IDLE_MOTES and randf()<0.25:
		_motes.append({"pos":Vector2(randf()*area.x,area.y*(0.4+randf()*0.6)),"vel":Vector2(0,-6.0-randf()*6.0),"name":IDLE_MOTE_NAMES[randi()%IDLE_MOTE_NAMES.size()],
			"life":1.2+randf()*1.0,"idle":true})

func _input(event: InputEvent) -> void:
	if not visible or _closing or app==null: return
	if event.is_action_pressed("menu") or event.is_action_pressed("interact") or (event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_B):
		close()
	elif event is InputEventMouseMotion:
		focus = -1
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		focus = -1
		var index := _target_at(_to_panel(event.position))
		if index>=0: _activate(_targets[index])
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		_scroll(-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
	elif event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_A:
		if focus>=0 and focus<_targets.size(): _activate(_targets[focus])
	elif event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_UP]:
		focus = posmod(focus-1,maxi(1,_targets.size()))
	elif event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_DOWN]:
		focus = posmod(focus+1,maxi(1,_targets.size()))
	else:
		return
	get_viewport().set_input_as_handled()

func _scroll(_direction: int) -> void: pass

func _target_at(point: Vector2) -> int:
	for index in range(_targets.size()):
		if (_targets[index].rect as Rect2).has_point(point): return index
	return -1

func _scale() -> float:
	return float(OPEN_SCALE[clampi(_frame,0,OPEN_SCALE.size()-1)])

## Panel origin (native units, before the transition scale): beside the
## anchor's screen position, kept on screen; screen centre without anchor.
func _origin() -> Vector2:
	var screen := Vector2(DuskrootUiScale.render_size(get_viewport()))/_pixel
	var area := _panel_size()
	var at := (screen-area)*0.5
	if anchor is Vector3 and app.camera!=null:
		var point: Vector2 = app.camera.unproject_position(anchor)*DuskrootUiScale.stretch_of(get_viewport())/_pixel
		at = point+Vector2(28,-area.y*0.6)
		if at.x+area.x>screen.x-8: at.x = point.x-28-area.x
	return at.clamp(Vector2(8,8),(screen-area-Vector2(8,8)).max(Vector2(8,8))).floor()

## Viewport position (logical, as events and the mouse give it) ->
## panel-local native units (inverse of the draw transform on the tool
## layer's physical pixels).
func _to_panel(screen_point: Vector2) -> Vector2:
	return (screen_point*DuskrootUiScale.stretch_of(get_viewport())-_offset)/(_pixel*_scale())

func _draw() -> void:
	var origin := _origin()
	var factor := _scale()
	var centre := origin+_panel_size()*0.5
	# Stepped unfold around the panel centre, snapped to whole pixels.
	_offset = ((centre-_panel_size()*0.5*factor)*float(_pixel)).floor()
	draw_set_transform(_offset,0.0,Vector2.ONE*float(_pixel)*factor)
	modulate.a = float(OPEN_ALPHA[clampi(_frame,0,OPEN_ALPHA.size()-1)])
	_targets.clear()
	_texts.clear()
	_draw_panel(Vector2.ZERO)
	_text_layer.queue_redraw()
	var mouse := _to_panel(get_viewport().get_mouse_position())
	_hover = focus if focus>=0 else _target_at(mouse)
	if _hover>=0 and _hover<_targets.size():
		rounded_outline((_targets[_hover].rect as Rect2).grow(1.0),HOVER)
		_draw_tip(_targets[_hover].rect as Rect2,_tip(_targets[_hover]))
	for mote: Dictionary in _motes:
		var fade := clampf(float(mote.life)*2.0,0.0,1.0)
		var colour: Color = MOTE_COLOURS.get(str(mote.name),Color.WHITE)
		# Fresh burst motes are 2 x 2, then single pixels.
		var dot := 2.0 if not mote.get("idle",false) and float(mote.life)>0.2 else 1.0
		draw_rect(Rect2((mote.pos as Vector2).floor(),Vector2(dot,dot)),Color(colour,colour.a*fade))

## The name shown beside the hovered target `entry` ("" for none): the matter
## a target carries as `id`. A panel names its other targets itself.
func _tip(entry: Dictionary) -> String:
	return matter_name(str(entry.id)) if entry.has("id") else ""

## The player-facing name of material or element `id`.
static func matter_name(id: String) -> String:
	if MaterialRegistry.is_element(id): return DuskrootLocale.t("ELEMENT_"+MaterialRegistry.element_of(id).to_upper())
	return DuskrootLocale.t("MAT_"+id.to_upper())

## The name of a hovered target: outlined text alone, centred above `rect`
## (below it when it would leave the screen's top), no plate (user 2026-10-11).
func _draw_tip(rect: Rect2, value: String) -> void:
	if value.is_empty(): return
	var baseline := rect.position.y-TIP_GAP
	if _offset.y+(baseline-TIP_SIZE)*float(_pixel)*_scale()<0.0: baseline = rect.end.y+TIP_GAP+TIP_SIZE
	text(Vector2(rect.get_center().x-TIP_WIDTH*0.5,baseline),value,HORIZONTAL_ALIGNMENT_CENTER,TIP_WIDTH,TIP_SIZE,ACCENT,true)

## A 1-unit outline with the corner pixels left out (rounded like the art).
func rounded_outline(rect: Rect2, colour: Color) -> void:
	var r := Rect2(rect.position.floor(),rect.size.floor())
	draw_rect(Rect2(r.position+Vector2(1,0),Vector2(r.size.x-2,1)),colour)
	draw_rect(Rect2(Vector2(r.position.x+1,r.end.y-1),Vector2(r.size.x-2,1)),colour)
	draw_rect(Rect2(r.position+Vector2(0,1),Vector2(1,r.size.y-2)),colour)
	draw_rect(Rect2(Vector2(r.end.x-1,r.position.y+1),Vector2(1,r.size.y-2)),colour)

## A recess cut into the artefact: a dark rim with 2-unit rounded corners,
## the `fill` inside with 1-unit rounding, a shadow along the top inside and
## a light bevel under the bottom edge, in the casket's own colours.
func recess(rect: Rect2, fill: Color = RECESS_FILL) -> void:
	var r := Rect2(rect.position.floor(),rect.size.floor())
	_rounded_fill(r,2.0,RECESS_EDGE)
	var inner := r.grow(-1.0)
	_rounded_fill(inner,1.0,fill)
	draw_rect(Rect2(inner.position+Vector2(1,0),Vector2(inner.size.x-2,2)),RECESS_SHADE)
	draw_rect(Rect2(Vector2(r.position.x+2,r.end.y),Vector2(r.size.x-4,1)),Color(RECESS_LIGHT,0.6))

func _rounded_fill(r: Rect2, radius: float, colour: Color) -> void:
	for step in range(int(radius)+1):
		var inset := radius-step
		draw_rect(Rect2(r.position+Vector2(inset,step),Vector2(r.size.x-inset*2.0,r.size.y-step*2.0)),colour)

## Small icon with the glow outline (emphasised when hovered) in panel units.
func icon(name: String, centre: Vector2, extent: float, emphasis: bool = false, tint: Color = Color.WHITE) -> void:
	# A material is its 48 px disc wherever it shows (user 2026-10-11); a disc keeps its size.
	var disc := AbilityIcons.texture(name) if AbilityIcons.has(name) else null
	if disc!=null:
		if emphasis: AbilityDisc.glow(self,centre,_pixel,tint.a)
		AbilityDisc.draw(self,disc,centre,_pixel,tint.a)
	else: RiftUiArt.icon(self,name,centre,extent,tint,emphasis)

## A small pixel arrow (the screen fonts lack the arrow glyphs): `direction`
## one of Vector2.UP/DOWN/LEFT/RIGHT, `centre` in panel units; it steps
## one unit back and forth with the pulse.
func arrow(centre: Vector2, direction: Vector2, colour: Color = ACCENT) -> void:
	var tip := (centre+direction*(2.0+float(int(_time*4.0)%2))).floor()
	var side := Vector2(-direction.y,direction.x)
	draw_colored_polygon(PackedVector2Array([tip+direction,tip-direction*3.0+side*3.0,tip-direction*3.0-side*3.0]),colour)

## A small four-point star (the tree-node mark).
func star(centre: Vector2, colour: Color) -> void:
	for direction: Vector2 in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
		var side := Vector2(-direction.y,direction.x)
		draw_colored_polygon(PackedVector2Array([centre+direction*3.0,centre+side,centre-side]),colour)

func target(kind: String, rect: Rect2, fields: Dictionary = {}) -> int:
	var entry := {"kind":kind,"rect":rect}
	entry.merge(fields)
	_targets.append(entry)
	return _targets.size()-1

func hovered(index: int) -> bool:
	return index==_hover
