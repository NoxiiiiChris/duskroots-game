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
## UI pass (2026-09-26): icons and frames from the user's generated sheets
## (RiftUiArt, 24 px icons), text crisp at screen resolution with an outline.

const GEM := preload("res://art/2d/ui/hq_v3/cap_left.png")
const ACCENT := Color("e1c682")
const IDLE := Color("cec8b2")
const DIM := Color("a09a86")
## Bright gold of the active hotbar slot.
const SELECT := Color("ffd76a")
const PANEL := Color(0.07,0.08,0.12,0.86)
const FRAME := Color("5a5040")
const SLOT := 26
const GAP := 4
const RADIUS := 50.0
const RADIUS_OUTER := 96.0
const ROW := 14
## Material list icons: the 24 px art at half size (exact texels).
const LIST_ICON := 12
const BRONZE := Color("c88a4a")
const WARN := Color("ffb49a")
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
	visible = tool!=null and is_instance_valid(tool) and (tool.visible or not tool.lore_card.is_empty())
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

func _text(at: Vector2, value: String, align: int, width: float, size: float, colour: Color, font: Font = DuskrootTypography.SCREEN_REGULAR) -> void:
	RiftUiArt.text(self,font,at,value,align,width,size,colour,float(_pixel))

func _draw() -> void:
	if tool==null: return
	var p := float(_pixel)
	var screen := get_viewport_rect().size/p
	draw_set_transform(Vector2.ZERO,0.0,Vector2(p,p))
	var font := DuskrootTypography.SCREEN_REGULAR
	var bold := DuskrootTypography.SCREEN_BOLD
	if not tool.visible:
		# Tool put away: only a lore card (read at an Ancient trace).
		_draw_lore(font,screen)
		return
	# Mode strip.
	var width := RiftTool.MODES.size()*SLOT+(RiftTool.MODES.size()-1)*GAP
	var origin := Vector2(floorf((screen.x-width)*0.5),screen.y-SLOT-8)
	for index in range(RiftTool.MODES.size()):
		var at := origin+Vector2(index*(SLOT+GAP),0)
		var selected := index==tool.mode
		var mode: String = RiftTool.MODES[index]
		var locked: bool = mode not in RiftTool.LIVE
		var frame := "slot_selected" if selected else ("slot_locked" if locked else "slot_normal")
		# The active slot (user 2026-09-26: "more visible"): lifted, larger,
		# a warm glow behind it, a gold outline and a marker above; the
		# others are dimmed.
		var rect := Rect2(at-Vector2(2,6),Vector2(SLOT+4,SLOT+6)) if selected else Rect2(at,Vector2(SLOT,SLOT))
		draw_style_box(RiftUiArt.box(frame),rect)
		if not selected: draw_rect(rect.grow(-1),Color(0.02,0.03,0.06,0.45))
		RiftUiArt.icon(self,"mode_"+mode+("_locked" if locked else ""),rect.get_center(),RiftUiArt.ICON+(2.0 if selected else 0.0),
			Color.WHITE if selected else Color(0.62,0.62,0.66,0.8))
		if selected:
			draw_rect(rect.grow(1.0),SELECT,false,2.0)
			draw_rect(Rect2(rect.position.x+3,rect.end.y+3,rect.size.x-6,2),SELECT)
			var tip := Vector2(rect.get_center().x,rect.position.y-3)
			draw_colored_polygon(PackedVector2Array([tip,tip+Vector2(-5,-5),tip+Vector2(5,-5)]),SELECT)
		_text(rect.position+Vector2(3,9),str(index+1),HORIZONTAL_ALIGNMENT_LEFT,0,7.5,DIM if not selected else ACCENT)
	var mode_name := DuskrootLocale.t(MODE_KEYS[tool.mode])
	_text(Vector2(0,origin.y-31),mode_name,HORIZONTAL_ALIGNMENT_CENTER,screen.x,10,ACCENT,bold)
	if tool.terrain_mode():
		var sign := "+" if tool.current_mode()=="shape" else "−"
		var status := "%s · %s %s%.2f m · %s" % [DuskrootLocale.t(OPTION_KEYS[tool.current_template()]),DuskrootLocale.t("TOOL_HEIGHT"),
			sign,tool.steps*TerrainEdits.STEP_METRES,DuskrootLocale.t("TOOL_STYLE_"+tool.style.to_upper())]
		if tool.current_mode()=="shape":
			status = DuskrootLocale.t("MAT_"+tool.material.to_upper())+" · "+status
		_text(Vector2(0,origin.y-18),status,HORIZONTAL_ALIGNMENT_CENTER,screen.x,9,IDLE)
		if tool.current_mode()=="shape" and tool.using and tool.need>0:
			var short := tool.need>tool.have
			_text(Vector2(0,origin.y-57),DuskrootLocale.t("TOOL_NEED") % [tool.need,tool.have],HORIZONTAL_ALIGNMENT_CENTER,screen.x,9,
				WARN if short else ACCENT,bold)
	_draw_memory(font,screen)
	_draw_lore(font,screen)
	if not tool.message.is_empty():
		_text(Vector2(0,origin.y-45),tool.message,HORIZONTAL_ALIGNMENT_CENTER,screen.x,9,WARN,bold)
	if tool.radial_open: _draw_radial(font)

func _draw_radial(font: Font) -> void:
	var centre := _radial_centre/float(_pixel)
	var choice := radial_choice()
	var materials := ring_materials()
	if not materials.is_empty():
		draw_arc(centre,RADIUS_OUTER,0.0,TAU,96,PANEL,30.0)
		draw_arc(centre,RADIUS_OUTER+15.0,0.0,TAU,96,BRONZE,1.0)
		draw_arc(centre,RADIUS_OUTER-15.0,0.0,TAU,96,BRONZE.darkened(0.3),1.0)
		for index in range(materials.size()):
			var id: String = materials[index]
			var angle := -PI*0.5+TAU*index/materials.size()
			var at := centre+Vector2(cos(angle),sin(angle))*RADIUS_OUTER
			if "mat:"+id==choice or id==tool.material:
				draw_circle(at,14.0,Color(ACCENT,0.25 if "mat:"+id==choice else 0.12))
				draw_arc(at,14.0,0.0,TAU,24,ACCENT if "mat:"+id==choice else IDLE,1.0)
			RiftUiArt.icon(self,"mat_"+id,at)
		if choice.begins_with("mat:"):
			_text(centre+Vector2(-60,-RADIUS_OUTER-22),DuskrootLocale.t("MAT_"+choice.trim_prefix("mat:").to_upper()),HORIZONTAL_ALIGNMENT_CENTER,120,10,ACCENT,DuskrootTypography.SCREEN_BOLD)
	draw_circle(centre,RADIUS+22.0,PANEL)
	draw_arc(centre,RADIUS+22.0,0.0,TAU,64,BRONZE,1.0)
	var memory := tool.matter()
	for index in range(OPTIONS.size()):
		var option: String = OPTIONS[index]
		var angle := -PI*0.5+TAU*index/OPTIONS.size()
		var at := centre+Vector2(cos(angle),sin(angle))*RADIUS
		var known := memory==null or memory.has_shape(option)
		var active := option==tool.current_template()
		if option==choice or active:
			draw_circle(at,15.0,Color(ACCENT,0.25 if option==choice else 0.1))
		RiftUiArt.icon(self,"tpl_"+option if known else "shape_unknown",at-Vector2(0,3),RiftUiArt.ICON,Color(1,1,1,1.0 if known else 0.7))
		var label := DuskrootLocale.t(OPTION_KEYS[option]) if known else "?"
		_text(at+Vector2(-40,17),label,HORIZONTAL_ALIGNMENT_CENTER,80,8.5,ACCENT if option==choice else (IDLE if known else DIM))
	RiftUiArt.icon(self,"radial_centre",centre-Vector2(0,4))
	_text(centre+Vector2(-30,17),"%.2f m" % (tool.steps*TerrainEdits.STEP_METRES),HORIZONTAL_ALIGNMENT_CENTER,60,8,ACCENT,DuskrootTypography.SCREEN_BOLD)

## Ancient lore card (A3 teaser): glyph, title and one tier-1 line, top
## centre, fading out over its last second.
const LORE_WIDTH := 260
func _draw_lore(font: Font, screen: Vector2) -> void:
	if tool.lore_card.is_empty(): return
	var ancient: String = tool.lore_card.ancient
	var force := str(AncientRegistry.data(ancient).get("force",""))
	var look := RiftFx.style(force)
	var alpha := clampf(float(tool.lore_card.time),0.0,1.0)
	var key := "ANCIENT_"+ancient.to_upper()
	var line := DuskrootLocale.t(key+"_LINE_%d" % int(tool.lore_card.line))
	var lines := _wrap(font,line,LORE_WIDTH-52,8.5,float(_pixel))
	var height := 30+lines.size()*12+8
	var at := Vector2(floorf((screen.x-LORE_WIDTH)*0.5),24)
	draw_style_box(RiftUiArt.box("panel"),Rect2(at,Vector2(LORE_WIDTH,height)))
	RiftUiArt.icon(self,"element_"+force,at+Vector2(22,21),RiftUiArt.ICON,Color(1,1,1,alpha))
	_text(at+Vector2(42,20),DuskrootLocale.t(key+"_TITLE"),HORIZONTAL_ALIGNMENT_LEFT,0,10,Color(look.core.lerp(ACCENT,0.5),alpha),DuskrootTypography.SCREEN_BOLD)
	for index in range(lines.size()):
		_text(at+Vector2(42,34+index*12),lines[index],HORIZONTAL_ALIGNMENT_LEFT,0,8.5,Color(IDLE,alpha))

## Greedy word wrap (native width, native font size).
static func _wrap(font: Font, text: String, width: float, size: float, scale: float) -> PackedStringArray:
	var result := PackedStringArray()
	var current := ""
	for word: String in text.split(" "):
		var next := word if current.is_empty() else current+" "+word
		if RiftUiArt.text_width(font,next,size,scale)>width and not current.is_empty():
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
	var height := ids.size()*ROW+10
	var x := 16.0/_pixel
	var y := screen.y-height-(16.0+100.0*_pixel)/_pixel-4.0
	var hud: Control = tool.app.hud if tool.app!=null else null
	if hud!=null and hud.get("output")!=null:
		# The HUD layer cancels the window stretch (physical pixels); this
		# layer works in stretched canvas units, so convert the frame first.
		# Without it the list sat below the screen in large windows.
		var frame: Rect2 = (hud.output as Control).get_global_rect()
		var layer: CanvasLayer = hud.get("output_layer")
		if layer!=null: frame = Rect2(frame.position*layer.scale,frame.size*layer.scale)
		x = frame.position.x/_pixel
		y = frame.position.y/_pixel-height-4.0 if frame.position.y>screen.y*_pixel*0.5 else frame.end.y/_pixel+4.0
	# Never off screen, whatever the HUD corner or window size.
	x = clampf(x,4.0,screen.x-70.0)
	y = clampf(y,4.0,screen.y-height-4.0)
	draw_style_box(RiftUiArt.box("panel"),Rect2(Vector2(x,y),Vector2(66,height)))
	for index in range(ids.size()):
		var id := ids[index]
		var row := Vector2(x+6,y+5+index*ROW)
		var selected := id==tool.material and tool.current_mode()=="shape"
		if selected: draw_style_box(RiftUiArt.box("row_highlight"),Rect2(row-Vector2(2,1),Vector2(58,ROW)))
		RiftUiArt.icon(self,"mat_"+id,row+Vector2(LIST_ICON,LIST_ICON)*0.5,RiftUiArt.SMALL)
		_text(row+Vector2(16,10),str(memory.amount(id)),HORIZONTAL_ALIGNMENT_LEFT,0,8,ACCENT if selected else IDLE)
		if _flashes.has(id):
			var delta: int = _flashes[id][0]
			var alpha := clampf(float(_flashes[id][1])/FLASH_SECONDS*2.0,0.0,1.0)
			_text(row+Vector2(64,10),("+%d" % delta) if delta>0 else str(delta),HORIZONTAL_ALIGNMENT_LEFT,0,8,
				Color(Color("9ae6a0") if delta>0 else WARN,alpha),DuskrootTypography.SCREEN_BOLD)
