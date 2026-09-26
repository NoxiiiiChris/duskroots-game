class_name FusionPanel
extends Control
## Fusion panel (A3, alpha-plan §5.1): F / controller Back opens it. Two
## ingredient slots take known materials or element ingredients; holding
## the fuse button (LMB / A) converts continuously (FUSE_RATE results per
## second) through DuskrootWorld.fuse until released or out of ingredients
## or energy. A matching pair is discovered on the first try (+XP) and then
## listed under known recipes (click a row to fill both slots); a wrong pair
## costs nothing. Drawn in native pixels like the rift-tool HUD, with the
## generated frames/icons (RiftUiArt) and crisp outlined text.

signal closed

const ACCENT := RiftToolHud.ACCENT
const IDLE := RiftToolHud.IDLE
const DIM := RiftToolHud.DIM
const PANEL := Color(0.07,0.08,0.12,0.94)
const FRAME := RiftToolHud.FRAME
const WIDTH := 236
const CELL := 26
const COLUMNS := 8
const FUSE_RATE := 5.0
const MESSAGE_SECONDS := 1.8

var app: Node
var hud: RiftToolHud
var slots: Array[String] = ["",""]
var message := ""
var fusing := false
## Controller focus index over targets() (-1: mouse).
var focus := -1
var _pixel := 2
var _message_time := 0.0
var _fuse_timer := 0.0
var _targets: Array = []

func configure(owner_app: Node, tool_hud: RiftToolHud) -> void:
	app = owner_app
	hud = tool_hud
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_preset(Control.PRESET_FULL_RECT)
	hide()

func is_open() -> bool:
	return visible

func toggle() -> void:
	if visible: close()
	else: open()

func open() -> void:
	fusing = false
	focus = -1
	show()
	# The panel owns the buttons while open (A would also jump).
	if app.player!=null and is_instance_valid(app.player): app.player.controls_enabled = false

func close() -> void:
	fusing = false
	hide()
	if app!=null and not app.menu_open and app.player!=null and is_instance_valid(app.player): app.player.controls_enabled = true
	closed.emit()

func memory() -> MatterMemory:
	return app.session.world.player_matter("local") if app!=null and app.session!=null and app.session.world!=null else null

## Ingredients offered: known materials, then the element ingredients.
func ingredients() -> Array[String]:
	var result: Array[String] = []
	var known := memory()
	if known==null: return result
	for id: String in MaterialRegistry.IDS:
		if known.knows(id): result.append(id)
	if not result.is_empty(): result.append_array(MaterialRegistry.elements())
	return result

func pick(id: String) -> void:
	if slots[0].is_empty(): slots[0] = id
	elif slots[1].is_empty(): slots[1] = id
	else: slots[1] = id

## One fusion step with the current slots. Returns the world result.
func fuse_once() -> Dictionary:
	if slots[0].is_empty() or slots[1].is_empty(): return {"ok":false,"reason":"nothing"}
	var result: Dictionary = app.session.world.fuse("local",slots[0],slots[1])
	if result.ok and result.discovered: _say(DuskrootLocale.t("FUSION_NEW") % _name(MaterialRegistry.result_of(result.recipe)))
	elif not result.ok: _say(DuskrootLocale.t({"nothing":"FUSION_NOTHING","energy":"TOOL_NO_ENERGY"}.get(result.reason,"FUSION_MATTER")))
	return result

func _say(text: String) -> void:
	message = text
	_message_time = MESSAGE_SECONDS

static func _name(id: String) -> String:
	if MaterialRegistry.is_element(id): return DuskrootLocale.t("ELEMENT_"+MaterialRegistry.element_of(id).to_upper())
	return DuskrootLocale.t("MAT_"+id.to_upper())

func _input(event: InputEvent) -> void:
	if app==null or not app.started or app.menu_open: return
	if event.is_action_pressed("tool_fusion"):
		toggle()
		get_viewport().set_input_as_handled()
		return
	if not visible: return
	if event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_B:
		close()
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		focus = -1
		if event.pressed: _activate(_target_at(event.position/float(_pixel)))
		else: fusing = false
	elif event is InputEventJoypadButton and event.button_index==JOY_BUTTON_A:
		if event.pressed: _activate(focus)
		else: fusing = false
	elif event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN]:
		var step: int = {JOY_BUTTON_DPAD_LEFT:-1,JOY_BUTTON_DPAD_RIGHT:1,JOY_BUTTON_DPAD_UP:-COLUMNS,JOY_BUTTON_DPAD_DOWN:COLUMNS}[event.button_index]
		focus = clampi(maxi(focus,0)+step,0,maxi(0,_targets.size()-1))
	else:
		return
	get_viewport().set_input_as_handled()

func _activate(index: int) -> void:
	if index<0 or index>=_targets.size(): return
	var target: Dictionary = _targets[index]
	match str(target.kind):
		"ingredient": pick(target.id)
		"slot": slots[int(target.index)] = ""
		"recipe": slots.assign(MaterialRegistry.RECIPES[target.id].pair)
		"fuse":
			fusing = true
			_fuse_timer = 0.0

func _target_at(point: Vector2) -> int:
	for index in range(_targets.size()):
		if (_targets[index].rect as Rect2).has_point(point): return index
	return -1

func _process(delta: float) -> void:
	if visible and (app==null or not app.started or app.menu_open):
		close()
		return
	if not visible: return
	_pixel = DuskrootUiScale.hud_scale(Vector2i(get_viewport_rect().size))
	_message_time = maxf(0.0,_message_time-delta)
	if _message_time<=0.0: message = ""
	if fusing:
		_fuse_timer -= delta
		if _fuse_timer<=0.0:
			_fuse_timer += 1.0/FUSE_RATE
			if not fuse_once().ok: fusing = false
	queue_redraw()

func _text(at: Vector2, value: String, align: int, width: float, size: float, colour: Color, bold: bool = false) -> void:
	RiftUiArt.text(self,DuskrootTypography.SCREEN_BOLD if bold else DuskrootTypography.SCREEN_REGULAR,at,value,align,width,size,colour,float(_pixel))

func _draw() -> void:
	var p := float(_pixel)
	var screen := get_viewport_rect().size/p
	draw_set_transform(Vector2.ZERO,0.0,Vector2(p,p))
	var known := memory()
	var items := ingredients()
	var recipes: Array[String] = known.recipes.duplicate() if known!=null else []
	var rows := ceili(items.size()/float(COLUMNS))
	var height := 30+rows*(CELL+9)+40+(16+recipes.size()*15 if not recipes.is_empty() else 0)+24
	var origin := Vector2(floorf((screen.x-WIDTH)*0.5),floorf((screen.y-height)*0.5))
	_targets.clear()
	draw_style_box(RiftUiArt.box("panel"),Rect2(origin,Vector2(WIDTH,height)))
	_text(origin+Vector2(0,18),DuskrootLocale.t("FUSION_TITLE"),HORIZONTAL_ALIGNMENT_CENTER,WIDTH,11,ACCENT,true)
	var y := origin.y+26
	if items.is_empty():
		_text(Vector2(origin.x,y+14),DuskrootLocale.t("FUSION_EMPTY"),HORIZONTAL_ALIGNMENT_CENTER,WIDTH,8,IDLE)
	var left := origin.x+(WIDTH-COLUMNS*CELL)*0.5
	for index in range(items.size()):
		var id := items[index]
		var at := Vector2(left+(index%COLUMNS)*CELL,y+(index/COLUMNS)*(CELL+9))
		var rect := Rect2(at+Vector2(1,1),Vector2(CELL-2,CELL-2))
		_targets.append({"kind":"ingredient","id":id,"rect":rect})
		draw_style_box(RiftUiArt.box("ingredient_slot"),rect)
		RiftUiArt.icon(self,RiftUiArt.ingredient(id),rect.get_center())
		if focus==_targets.size()-1 or id in slots: draw_rect(rect,ACCENT,false,1.0)
		if not MaterialRegistry.is_element(id) and known!=null:
			_text(at+Vector2(0,CELL+6),_short(known.amount(id)),HORIZONTAL_ALIGNMENT_CENTER,CELL,7.5,DIM)
	y += rows*(CELL+9)+6
	draw_style_box(RiftUiArt.box("separator"),Rect2(Vector2(origin.x+12,y-5),Vector2(WIDTH-24,6)))
	# Slots: A + B -> result.
	var result := MaterialRegistry.recipe_for(slots[0],slots[1]) if not slots[0].is_empty() and not slots[1].is_empty() else ""
	var shown := MaterialRegistry.result_of(result) if known!=null and known.has_recipe(result) else ""
	var row_x := origin.x+16
	for index in range(2):
		var rect := Rect2(Vector2(row_x+index*46,y+4),Vector2(28,28))
		_targets.append({"kind":"slot","index":index,"rect":rect})
		draw_style_box(RiftUiArt.box("ingredient_slot"),rect)
		if focus==_targets.size()-1: draw_rect(rect,ACCENT,false,1.0)
		if not slots[index].is_empty(): RiftUiArt.icon(self,RiftUiArt.ingredient(slots[index]),rect.get_center())
	_text(Vector2(row_x+28,y+23),"+",HORIZONTAL_ALIGNMENT_CENTER,18,11,IDLE,true)
	_text(Vector2(row_x+74,y+23),">",HORIZONTAL_ALIGNMENT_CENTER,18,11,IDLE,true)
	var fuse := Rect2(Vector2(row_x+94,y+4),Vector2(WIDTH-row_x+origin.x-94-16,28))
	_targets.append({"kind":"fuse","rect":fuse})
	draw_style_box(RiftUiArt.box("button_active" if fusing or focus==_targets.size()-1 else "button_normal"),fuse)
	if not shown.is_empty(): RiftUiArt.icon(self,"mat_"+shown,fuse.position+Vector2(18,14))
	_text(fuse.position+Vector2(30 if not shown.is_empty() else 0,18),"?" if shown.is_empty() else _name(shown),
		HORIZONTAL_ALIGNMENT_CENTER,fuse.size.x-(30 if not shown.is_empty() else 0),9,ACCENT,true)
	y += 40
	if not recipes.is_empty():
		_text(Vector2(origin.x+14,y+8),DuskrootLocale.t("FUSION_KNOWN"),HORIZONTAL_ALIGNMENT_LEFT,0,8.5,DIM)
		y += 16
		for id: String in recipes:
			var rect := Rect2(Vector2(origin.x+10,y),Vector2(WIDTH-20,14))
			_targets.append({"kind":"recipe","id":id,"rect":rect})
			if focus==_targets.size()-1: draw_style_box(RiftUiArt.box("row_highlight"),rect)
			var pair: Array = MaterialRegistry.RECIPES[id].pair
			var amounts: Dictionary = MaterialRegistry.RECIPES[id].amounts
			var text := "%s %s + %s = %s" % [str(amounts.get(pair[0],1)) if not MaterialRegistry.is_element(pair[0]) else "",_name(pair[0]),_name(pair[1]),_name(MaterialRegistry.result_of(id))]
			_text(rect.position+Vector2(6,10.5),text.strip_edges(),HORIZONTAL_ALIGNMENT_LEFT,0,8.5,IDLE)
			y += 15
	_text(Vector2(origin.x,origin.y+height-10),DuskrootLocale.t("FUSION_HINT"),HORIZONTAL_ALIGNMENT_CENTER,WIDTH,7.5,DIM)
	if not message.is_empty():
		_text(Vector2(0,origin.y-8),message,HORIZONTAL_ALIGNMENT_CENTER,screen.x,9,Color("ffb49a") if message==DuskrootLocale.t("FUSION_NOTHING") else ACCENT,true)

static func _short(amount: int) -> String:
	return str(amount) if amount<1000 else ("%dk" % (amount/1000))
