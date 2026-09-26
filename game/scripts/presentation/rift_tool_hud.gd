class_name RiftToolHud
extends Control
## Rift-tool UI (A2, hybrid, mockup C): a compact mode strip at the bottom
## centre, always visible, and a small brush radial at the cursor while the
## radial button (RMB / LT) is held. Drawn in native pixels and scaled like
## the HUD; HUD colours, gem and pixel font.
## A3: the matter memory list (icon + amount per known material, selected
## building material highlighted, changes flash) next to the HUD; the radial
## gets an outer ring of known building materials; undiscovered templates
## show as "?" and cannot be picked.

const GEM := preload("res://art/2d/ui/hq_v3/cap_left.png")
const ACCENT := Color("e1c682")
const IDLE := Color("cec8b2")
const DIM := Color("6e6e66")
const PANEL := Color(0.07,0.08,0.12,0.86)
const FRAME := Color("5a5040")
const SLOT := 22
const GAP := 3
const RADIUS := 40.0
const RADIUS_OUTER := 74.0
const ROW := 10
const FLASH_SECONDS := 1.6
## Radial options clockwise from the top: the stroke templates.
const OPTIONS := RiftTool.TEMPLATES
const MODE_KEYS := ["TOOL_MODE_SHAPE","TOOL_MODE_DISSOLVE","TOOL_MODE_FIGHT","TOOL_MODE_ELEMENT","TOOL_MODE_BIND"]
const OPTION_KEYS := {"free":"TOOL_TPL_FREE","stairs":"TOOL_TPL_STAIRS","ramp":"TOOL_TPL_RAMP","level":"TOOL_TPL_LEVEL",
	"wall":"TOOL_TPL_WALL","pillar":"TOOL_TPL_PILLAR"}

var tool: RiftTool
var _pixel := 2
var _radial_centre := Vector2.ZERO
var _was_open := false
var _seen_amounts := {}
## material -> [delta, seconds left]
var _flashes := {}

func configure(owner_tool: RiftTool) -> void:
	tool = owner_tool
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_preset(Control.PRESET_FULL_RECT)

func _process(delta: float) -> void:
	visible = tool!=null and is_instance_valid(tool) and tool.visible
	if not visible: return
	var screen := get_viewport_rect().size
	_pixel = DuskrootUiScale.hud_scale(Vector2i(screen))
	if tool.radial_open and not _was_open:
		_radial_centre = get_viewport().get_mouse_position() if not tool._pad else _reticle_screen()
	_was_open = tool.radial_open
	var memory := tool.matter()
	if memory!=null:
		for id: String in memory.known:
			var now := memory.amount(id)
			if _seen_amounts.has(id) and int(_seen_amounts[id])!=now:
				var before: Array = _flashes.get(id,[0,0.0])
				_flashes[id] = [(int(before[0]) if float(before[1])>0.0 else 0)+now-int(_seen_amounts[id]),FLASH_SECONDS]
			_seen_amounts[id] = now
	for id: String in _flashes.keys():
		_flashes[id][1] = float(_flashes[id][1])-delta
		if float(_flashes[id][1])<=0.0: _flashes.erase(id)
	queue_redraw()

func _reticle_screen() -> Vector2:
	var camera := get_viewport().get_camera_3d()
	return camera.unproject_position(tool.target_point) if camera!=null else get_viewport_rect().size*0.5

## Known building materials on the outer ring.
func ring_materials() -> Array[String]:
	var result: Array[String] = []
	var memory := tool.matter()
	if memory==null: return result
	for id: String in MaterialRegistry.BUILDABLE:
		if memory.knows(id): result.append(id)
	return result

## The radial option the pointer or right stick points at, or "": a
## template (inner ring) or "mat:<id>" (outer ring). Undiscovered templates
## are never returned.
func radial_choice() -> String:
	var offset: Vector2
	if tool._pad:
		# Stick half way: inner ring; pushed fully: outer ring.
		offset = Vector2(Input.get_joy_axis(0,JOY_AXIS_RIGHT_X),Input.get_joy_axis(0,JOY_AXIS_RIGHT_Y))*RADIUS_OUTER*_pixel
	else:
		offset = get_viewport().get_mouse_position()-_radial_centre
	if offset.length()<8.0*_pixel: return ""
	var materials := ring_materials()
	if offset.length()>(RADIUS+RADIUS_OUTER)*0.5*_pixel and not materials.is_empty():
		var slot := fposmod(offset.angle()+PI*0.5+PI/materials.size(),TAU)
		return "mat:"+materials[int(slot/(TAU/materials.size()))%materials.size()]
	var angle := fposmod(offset.angle()+PI*0.5+PI/OPTIONS.size(),TAU)
	var option: String = OPTIONS[int(angle/(TAU/OPTIONS.size()))%OPTIONS.size()]
	var memory := tool.matter()
	return option if memory==null or memory.has_shape(option) else ""

func _draw() -> void:
	if tool==null: return
	var p := float(_pixel)
	var screen := get_viewport_rect().size/p
	draw_set_transform(Vector2.ZERO,0.0,Vector2(p,p))
	var font := DuskrootTypography.SCREEN_REGULAR
	# Mode strip.
	var width := RiftTool.MODES.size()*SLOT+(RiftTool.MODES.size()-1)*GAP
	var origin := Vector2(floorf((screen.x-width)*0.5),screen.y-SLOT-8)
	for index in range(RiftTool.MODES.size()):
		var at := origin+Vector2(index*(SLOT+GAP),0)
		var selected := index==tool.mode
		var locked: bool = RiftTool.MODES[index] not in RiftTool.LIVE
		draw_rect(Rect2(at,Vector2(SLOT,SLOT)),PANEL)
		draw_rect(Rect2(at,Vector2(SLOT,SLOT)),ACCENT if selected else FRAME,false,1.0)
		_icon(RiftTool.MODES[index],at+Vector2(SLOT,SLOT)*0.5,ACCENT if selected else (DIM if locked else IDLE))
		draw_string(font,at+Vector2(2,8),str(index+1),HORIZONTAL_ALIGNMENT_LEFT,-1,8,DIM)
		if selected: draw_texture(GEM,at+Vector2(SLOT*0.5-6,-15))
	var mode_name := DuskrootLocale.t(MODE_KEYS[tool.mode])
	draw_string(font,Vector2(0,origin.y-22),mode_name,HORIZONTAL_ALIGNMENT_CENTER,screen.x,11,ACCENT)
	if tool.terrain_mode():
		var sign := "+" if tool.current_mode()=="shape" else "−"
		var status := "%s · %s %s%.2f m · %s" % [DuskrootLocale.t(OPTION_KEYS[tool.current_template()]),DuskrootLocale.t("TOOL_HEIGHT"),
			sign,tool.steps*TerrainEdits.STEP_METRES,DuskrootLocale.t("TOOL_STYLE_"+tool.style.to_upper())]
		if tool.current_mode()=="shape":
			status = DuskrootLocale.t("MAT_"+tool.material.to_upper())+" · "+status
		draw_string(font,Vector2(0,origin.y-10),status,HORIZONTAL_ALIGNMENT_CENTER,screen.x,9,IDLE)
		if tool.current_mode()=="shape" and tool.using and tool.need>0:
			var short := tool.need>tool.have
			draw_string(font,Vector2(0,origin.y-46),DuskrootLocale.t("TOOL_NEED") % [tool.need,tool.have],HORIZONTAL_ALIGNMENT_CENTER,screen.x,10,
				Color("ffb49a") if short else ACCENT)
	_draw_memory(font,screen)
	_draw_lore(font,screen)
	if not tool.message.is_empty():
		draw_string(font,Vector2(0,origin.y-36),tool.message,HORIZONTAL_ALIGNMENT_CENTER,screen.x,10,Color("ffb49a"))
	if tool.radial_open: _draw_radial(font)

func _draw_radial(font: Font) -> void:
	var centre := _radial_centre/float(_pixel)
	draw_circle(centre,RADIUS+16.0,PANEL)
	draw_arc(centre,RADIUS+16.0,0.0,TAU,48,FRAME,1.0)
	var choice := radial_choice()
	var materials := ring_materials()
	if not materials.is_empty():
		draw_arc(centre,RADIUS_OUTER+10.0,0.0,TAU,64,PANEL,20.0)
		draw_arc(centre,RADIUS_OUTER+20.0,0.0,TAU,64,FRAME,1.0)
		for index in range(materials.size()):
			var id: String = materials[index]
			var angle := -PI*0.5+TAU*index/materials.size()
			var at := centre+Vector2(cos(angle),sin(angle))*(RADIUS_OUTER+10.0)
			_material_icon(id,at-Vector2(3,3))
			if "mat:"+id==choice or id==tool.material:
				draw_rect(Rect2(at-Vector2(5,5),Vector2(10,10)),ACCENT if "mat:"+id==choice else IDLE,false,1.0)
		if choice.begins_with("mat:"):
			draw_string(font,centre+Vector2(-30,-RADIUS_OUTER-26),DuskrootLocale.t("MAT_"+choice.trim_prefix("mat:").to_upper()),HORIZONTAL_ALIGNMENT_CENTER,60,10,ACCENT)
	var memory := tool.matter()
	for index in range(OPTIONS.size()):
		var option: String = OPTIONS[index]
		var angle := -PI*0.5+TAU*index/OPTIONS.size()
		var at := centre+Vector2(cos(angle),sin(angle))*RADIUS
		var active := option==tool.current_template()
		var text := DuskrootLocale.t(OPTION_KEYS[option]) if memory==null or memory.has_shape(option) else "?"
		var colour := ACCENT if option==choice else (IDLE if active else DIM)
		draw_string(font,at+Vector2(-30,4),text,HORIZONTAL_ALIGNMENT_CENTER,60,10,colour)
		if option==choice: draw_texture(GEM,at+Vector2(-38,-8))
	draw_string(font,centre+Vector2(-20,4),"%.2f" % (tool.steps*TerrainEdits.STEP_METRES),HORIZONTAL_ALIGNMENT_CENTER,40,10,ACCENT)

## Ancient lore card (A3 teaser): glyph, title and one tier-1 line, top
## centre, fading out over its last second.
const LORE_WIDTH := 236
func _draw_lore(font: Font, screen: Vector2) -> void:
	if tool.lore_card.is_empty(): return
	var ancient: String = tool.lore_card.ancient
	var force := str(AncientRegistry.data(ancient).get("force",""))
	var look := RiftFx.style(force)
	var alpha := clampf(float(tool.lore_card.time),0.0,1.0)
	var key := "ANCIENT_"+ancient.to_upper()
	var line := DuskrootLocale.t(key+"_LINE_%d" % int(tool.lore_card.line))
	var lines := _wrap(font,line,LORE_WIDTH-36,8)
	var height := 22+lines.size()*10+6
	var at := Vector2(floorf((screen.x-LORE_WIDTH)*0.5),28)
	draw_rect(Rect2(at,Vector2(LORE_WIDTH,height)),Color(PANEL,PANEL.a*alpha))
	draw_rect(Rect2(at,Vector2(LORE_WIDTH,height)),Color(look.mid,alpha),false,1.0)
	var glyph: Array = RiftFx.FORCE_GLYPHS.get(force,[])
	for row in range(glyph.size()):
		for column in range(5):
			if str(glyph[row])[column]=="#": draw_rect(Rect2(at+Vector2(8+column*3,9+row*3),Vector2(3,3)),Color(look.core,alpha))
	draw_string(font,at+Vector2(30,14),DuskrootLocale.t(key+"_TITLE"),HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color(ACCENT,alpha))
	for index in range(lines.size()):
		draw_string(font,at+Vector2(30,28+index*10),lines[index],HORIZONTAL_ALIGNMENT_LEFT,-1,8,Color(IDLE,alpha))

## Greedy word wrap for draw_string.
static func _wrap(font: Font, text: String, width: float, size: int) -> PackedStringArray:
	var result := PackedStringArray()
	var current := ""
	for word: String in text.split(" "):
		var next := word if current.is_empty() else current+" "+word
		if font.get_string_size(next,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>width and not current.is_empty():
			result.append(current)
			current = word
		else:
			current = next
	if not current.is_empty(): result.append(current)
	return result

## Matter memory list: one row per known material (icon, amount, flash),
## right above (or below) the HUD panel; the building material is marked.
func _draw_memory(font: Font, screen: Vector2) -> void:
	var memory := tool.matter()
	if memory==null or memory.known.is_empty(): return
	var ids: Array[String] = []
	for id: String in MaterialRegistry.IDS:
		if memory.knows(id): ids.append(id)
	var height := ids.size()*ROW+4
	var x := 16.0/_pixel
	var y := screen.y-height-(16.0+100.0*_pixel)/_pixel-4.0
	var hud: Control = tool.app.hud if tool.app!=null else null
	if hud!=null and hud.get("output")!=null:
		var box: Rect2 = (hud.output as Control).get_global_rect()
		x = box.position.x/_pixel
		y = box.position.y/_pixel-height-4.0 if box.position.y>screen.y*_pixel*0.5 else box.end.y/_pixel+4.0
	draw_rect(Rect2(Vector2(x,y),Vector2(58,height)),PANEL)
	draw_rect(Rect2(Vector2(x,y),Vector2(58,height)),FRAME,false,1.0)
	for index in range(ids.size()):
		var id := ids[index]
		var row := Vector2(x+3,y+2+index*ROW)
		var selected := id==tool.material and tool.current_mode()=="shape"
		if selected: draw_rect(Rect2(row-Vector2(1,0),Vector2(54,ROW)),Color(ACCENT,0.18))
		_material_icon(id,row+Vector2(0,1))
		draw_string(font,row+Vector2(10,8),str(memory.amount(id)),HORIZONTAL_ALIGNMENT_LEFT,-1,9,ACCENT if selected else IDLE)
		if _flashes.has(id):
			var delta: int = _flashes[id][0]
			var alpha := clampf(float(_flashes[id][1])/FLASH_SECONDS*2.0,0.0,1.0)
			draw_string(font,row+Vector2(60,8),("+%d" % delta) if delta>0 else str(delta),HORIZONTAL_ALIGNMENT_LEFT,-1,9,
				Color(Color("9ae6a0") if delta>0 else Color("ffb49a"),alpha))

func _material_icon(id: String, at: Vector2) -> void:
	material_icon(self,id,at)

## 7x7 pixel icon per material (colour block, pattern, outline), drawn on
## `canvas` (the tool HUD or the fusion panel) inside its _draw.
static func material_icon(canvas: CanvasItem, id: String, at: Vector2) -> void:
	var colour: Color = MaterialRegistry.COLOURS.get(id,IDLE)
	canvas.draw_rect(Rect2(at,Vector2(7,7)),Color("16141c"))
	canvas.draw_rect(Rect2(at+Vector2(1,1),Vector2(5,5)),colour)
	match id:
		"stone","brick":
			canvas.draw_rect(Rect2(at+Vector2(1,3),Vector2(5,1)),colour.darkened(0.4))
			canvas.draw_rect(Rect2(at+Vector2(3,1),Vector2(1,2)),colour.darkened(0.4))
		"wood":
			canvas.draw_rect(Rect2(at+Vector2(3,1),Vector2(1,5)),colour.darkened(0.4))
		"glass","ice","snow","water":
			canvas.draw_rect(Rect2(at+Vector2(1,1),Vector2(2,1)),colour.lightened(0.6))
		_:
			canvas.draw_rect(Rect2(at+Vector2(2,4),Vector2(1,1)),colour.darkened(0.35))
			canvas.draw_rect(Rect2(at+Vector2(4,2),Vector2(1,1)),colour.lightened(0.3))

## Tiny pixel glyphs per mode.
func _icon(mode: String, c: Vector2, colour: Color) -> void:
	match mode:
		"shape":
			draw_rect(Rect2(c+Vector2(-5,0),Vector2(10,5)),colour)
			draw_rect(Rect2(c+Vector2(-2,-5),Vector2(5,4)),colour)
		"dissolve":
			for dot: Vector2 in [Vector2(-5,-3),Vector2(-1,-5),Vector2(3,-2),Vector2(-3,1),Vector2(2,3),Vector2(-5,4)]:
				draw_rect(Rect2(c+dot,Vector2(2,2)),colour)
		"fight":
			draw_arc(c,6.0,deg_to_rad(200),deg_to_rad(340),8,colour,2.0)
			draw_line(c+Vector2(-4,4),c+Vector2(4,-4),colour,1.0)
		"element":
			draw_polyline(PackedVector2Array([c+Vector2(0,-5),c+Vector2(4,3),c+Vector2(-4,3),c+Vector2(0,-5)]),colour,1.0)
		_:
			draw_arc(c,5.0,0.0,TAU,12,colour,1.0)
			draw_arc(c,2.5,0.0,TAU,8,colour,1.0)
