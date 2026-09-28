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
const RADIUS := 44.0
const RADIUS_OUTER := 82.0
## A4 Bauten ring outside the material ring (Shape mode only).
const RADIUS_BUILD := 118.0
const BUILD_ICONS := {"core":"bld_core","door":"bld_door","window":"bld_window","fence":"bld_fence","chest":"bld_chest",
	"plate":"bld_plate","roof_gable":"roof_gable","roof_hip":"roof_hip",
	# A4.5 placeholders until the GPT ring icons are reviewed.
	"stairs":"tpl_stairs","ladder":"rope"}
## Slim radial: band width of the material ring, inner disc and hub radii,
## rim line width (native px) and colours.
const BAND := 24.0
const INNER := 64.0
const HUB := 16.0
const RIM := 0.75
const RADIAL_FILL := Color(0.06,0.08,0.13,0.72)
const TEAL := Color("1f8c8c")
const GOLD := Color("e8b45a")
const ROW := 14
## Screen margin of the matter list (native px).
const MEMORY_MARGIN := 8.0
## Matter list: rows per column and column width (native px).
const MEMORY_ROWS := 8
const MEMORY_COLUMN := 58.0
## Material list icons: the 24 px art at half size (exact texels).
const LIST_ICON := 12
const BRONZE := Color("c88a4a")
const WARN := Color("ffb49a")
const FLASH_SECONDS := 1.6
## Stroke dimensions: offset (native px) from the focus crystal.
const EXTENT_OFFSET := Vector2(12,-16)
## Radial options clockwise from the top: the stroke templates.
const OPTIONS := RiftTool.TEMPLATES
const MODE_KEYS := ["TOOL_MODE_SHAPE","TOOL_MODE_DISSOLVE","TOOL_MODE_FIGHT","TOOL_MODE_ELEMENT","TOOL_MODE_BIND"]
const OPTION_KEYS := {"free":"TOOL_TPL_FREE","stairs":"TOOL_TPL_STAIRS","ramp":"TOOL_TPL_RAMP","level":"TOOL_TPL_LEVEL",
	"wall":"TOOL_TPL_WALL","pillar":"TOOL_TPL_PILLAR","swap":"TOOL_TPL_SWAP"}

var tool: RiftTool
var _pixel := 2
var _radial_centre := Vector2.ZERO
## A4.5 furnishing ring (its own, separate ring; user 2026-09-28).
var _furnish_centre := Vector2.ZERO
var _furnish_was_open := false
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
	if tool.furnish_open and not _furnish_was_open:
		_furnish_centre = get_viewport().get_mouse_position() if not tool.pad else _reticle_screen()
		var edge := (RADIUS_OUTER+BAND*0.5+18.0)*_pixel
		_furnish_centre = _furnish_centre.clamp(Vector2(edge,edge),screen-Vector2(edge,edge))
	_furnish_was_open = tool.furnish_open
	if tool.radial_open and not _was_open:
		_radial_centre = get_viewport().get_mouse_position() if not tool.pad else _reticle_screen()
		# The whole radial stays on screen (it was cut off at the edges).
		var reach := ((RADIUS_BUILD if not ring_builds().is_empty() else RADIUS_OUTER)+BAND*0.5+18.0)*_pixel
		_radial_centre = _radial_centre.clamp(Vector2(reach,reach),screen-Vector2(reach,reach))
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

## Building materials on the outer ring: only those the memory (A4.5: or a
## feeding chest) holds now (user 2026-09-27: an empty material wastes a
## slot; it returns as soon as some is dissolved or fused again).
func ring_materials() -> Array[String]:
	var result: Array[String] = []
	var memory := tool.matter()
	if memory==null: return result
	var chests := tool.world.builds.supply.chest_stock("local")
	for id: String in MaterialRegistry.BUILDABLE:
		if memory.knows(id) and memory.amount(id)+int(chests.get(id,0))>0: result.append(id)
	return result

## A4: the Bauten ring's entries (Shape mode).
func ring_builds() -> Array:
	return RiftTool.BUILDS if tool.current_mode()=="shape" else []

## The radial option the pointer or right stick points at, or "": a
## template (inner ring), "mat:<id>" (material ring) or "bld:<id>" (Bauten
## ring). Undiscovered templates are never returned.
func radial_choice() -> String:
	var offset: Vector2
	var builds := ring_builds()
	if tool.pad:
		# Stick a little: inner ring; further: materials; fully: Bauten.
		offset = Vector2(Input.get_joy_axis(0,JOY_AXIS_RIGHT_X),Input.get_joy_axis(0,JOY_AXIS_RIGHT_Y))*(RADIUS_BUILD if not builds.is_empty() else RADIUS_OUTER)*_pixel
	else:
		offset = get_viewport().get_mouse_position()-_radial_centre
	if offset.length()<8.0*_pixel: return ""
	if not builds.is_empty() and offset.length()>(RADIUS_OUTER+RADIUS_BUILD)*0.5*_pixel:
		var slot := fposmod(offset.angle()+PI*0.5+PI/builds.size(),TAU)
		return "bld:"+str(builds[int(slot/(TAU/builds.size()))%builds.size()])
	var materials := ring_materials()
	if offset.length()>(RADIUS+RADIUS_OUTER)*0.5*_pixel and not materials.is_empty():
		var slot := fposmod(offset.angle()+PI*0.5+PI/materials.size(),TAU)
		return "mat:"+materials[int(slot/(TAU/materials.size()))%materials.size()]
	var angle := fposmod(offset.angle()+PI*0.5+PI/OPTIONS.size(),TAU)
	var option: String = OPTIONS[int(angle/(TAU/OPTIONS.size()))%OPTIONS.size()]
	var memory := tool.matter()
	return option if memory==null or memory.has_shape(option) else ""

## The furnishing ring's choice: "furn:<id>" or "" (pointer or right stick).
func furnish_choice() -> String:
	var offset: Vector2
	if tool.pad: offset = Vector2(Input.get_joy_axis(0,JOY_AXIS_RIGHT_X),Input.get_joy_axis(0,JOY_AXIS_RIGHT_Y))*RADIUS_OUTER*_pixel
	else: offset = get_viewport().get_mouse_position()-_furnish_centre
	if offset.length()<14.0*_pixel: return ""
	var pieces: Array = RiftTool.FURNISH
	var slot := fposmod(offset.angle()+PI*0.5+PI/pieces.size(),TAU)
	return "furn:"+str(pieces[int(slot/(TAU/pieces.size()))%pieces.size()])

## The furnishing ring: one band of furniture icons, special pieces dimmed
## until a shape splinter taught them; the name and cost of the choice.
func _draw_furnish(_font: Font) -> void:
	var centre := _furnish_centre/float(_pixel)
	var choice := furnish_choice()
	var pieces: Array = RiftTool.FURNISH
	var memory := tool.matter()
	draw_arc(centre,RADIUS_OUTER,0.0,TAU,128,RADIAL_FILL,BAND+6.0)
	draw_arc(centre,RADIUS_OUTER+(BAND+6.0)*0.5,0.0,TAU,128,BRONZE,RIM)
	draw_arc(centre,RADIUS_OUTER-(BAND+6.0)*0.5,0.0,TAU,128,BRONZE.darkened(0.35),RIM)
	var slot := TAU/pieces.size()
	for index in range(pieces.size()):
		var id: String = pieces[index]
		var angle := -PI*0.5+slot*index
		var locked := id in MaterialRegistry.SPECIAL_PIECES and memory!=null and not memory.has_piece(id)
		if "furn:"+id==choice or id==tool.build:
			_wedge(centre,RADIUS_OUTER-(BAND+6.0)*0.5,RADIUS_OUTER+(BAND+6.0)*0.5,angle,slot,"furn:"+id==choice)
		RiftUiArt.icon(self,"furn_"+id,centre+Vector2(cos(angle),sin(angle))*RADIUS_OUTER,RiftUiArt.ICON,
			Color(0.62,0.62,0.66,0.55) if locked else Color.WHITE,"furn:"+id==choice)
	if choice.begins_with("furn:"):
		var id := choice.trim_prefix("furn:")
		_text(centre+Vector2(-70,-RADIUS_OUTER-BAND*0.5-14),DuskrootLocale.t("FURN_"+id.to_upper()),HORIZONTAL_ALIGNMENT_CENTER,140,10,ACCENT,DuskrootTypography.SCREEN_BOLD)
		var costs := StructureAuthority.piece_cost(id)
		var x := centre.x-float(costs.size())*18.0*0.5
		for material: String in costs:
			RiftUiArt.icon(self,"mat_"+material,Vector2(x+6,centre.y+2),RiftUiArt.SMALL)
			_text(Vector2(x+12,centre.y+6),str(costs[material]),HORIZONTAL_ALIGNMENT_LEFT,24,8,IDLE)
			x += 18.0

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
		RiftUiArt.frame(self,frame,rect)
		if not selected: draw_rect(rect.grow(-1),Color(0.02,0.03,0.06,0.45))
		RiftUiArt.icon(self,"mode_"+mode+("_locked" if locked else ""),rect.get_center(),RiftUiArt.ICON+(2.0 if selected else 0.0),
			Color.WHITE if selected else Color(0.62,0.62,0.66,0.8),selected)
		if selected:
			draw_rect(rect.grow(1.0),SELECT,false,2.0)
			draw_rect(Rect2(rect.position.x+3,rect.end.y+3,rect.size.x-6,2),SELECT)
			var tip := Vector2(rect.get_center().x,rect.position.y-3)
			draw_colored_polygon(PackedVector2Array([tip,tip+Vector2(-5,-5),tip+Vector2(5,-5)]),SELECT)
		_text(rect.position+Vector2(3,9),str(index+1),HORIZONTAL_ALIGNMENT_LEFT,0,7.5,DIM if not selected else ACCENT)
	var mode_name := DuskrootLocale.t(MODE_KEYS[tool.mode])
	_text(Vector2(0,origin.y-31),mode_name,HORIZONTAL_ALIGNMENT_CENTER,screen.x,10,ACCENT,bold)
	if tool.terrain_mode():
		var sign := "+" if tool.current_mode()=="shape" and not tool.swapping() else "−"
		var status := "%s · %s %s%.2f m · %s" % [DuskrootLocale.t(OPTION_KEYS[tool.current_template()]),DuskrootLocale.t("TOOL_HEIGHT"),
			sign,tool.steps*TerrainEdits.STEP_METRES,DuskrootLocale.t("TOOL_STYLE_"+tool.style.to_upper())]
		if tool.current_mode()=="shape":
			status = DuskrootLocale.t("MAT_"+tool.material.to_upper())+" · "+status
		if tool.current_mode()=="shape" and tool.build!="":
			status = RiftTool.build_name(tool.build)
			if tool.build in RiftTool.LIDS: status = DuskrootLocale.t("MAT_"+tool.material.to_upper())+" · "+status+" · +%.2f m" % ((tool.steps-RiftTool.MIN_STEPS)*TerrainEdits.STEP_METRES)
		if tool.level_lock: status += " · "+DuskrootLocale.t("TOOL_LEVEL_TAG") % (float(tool.lock_level)*TerrainEdits.STEP_METRES)
		_text(Vector2(0,origin.y-18),status,HORIZONTAL_ALIGNMENT_CENTER,screen.x,9,IDLE)
		_draw_costs(Vector2(screen.x*0.5,origin.y-38))
		if tool.using and not tool.path.is_empty() and (tool.build=="" or tool.build in RiftTool.LIDS or tool.build=="fence"): _draw_extent()
		if tool.current_mode()=="shape" and tool.using and tool.need>0:
			var short := tool.need>tool.have
			_text(Vector2(0,origin.y-57),DuskrootLocale.t("TOOL_NEED") % [tool.need,tool.have],HORIZONTAL_ALIGNMENT_CENTER,screen.x,9,
				WARN if short else ACCENT,bold)
	_draw_memory(font,screen)
	_draw_lore(font,screen)
	if not tool.message.is_empty():
		_text(Vector2(0,origin.y-45),tool.message,HORIZONTAL_ALIGNMENT_CENTER,screen.x,9,WARN,bold)
	_draw_toast(screen)
	if tool.radial_open: _draw_radial(font)
	if tool.furnish_open: _draw_furnish(font)

## A4.5 QOL (user 2026-09-28): the stroke's live width x depth and height
## next to the focus crystal (a fence: its extent only).
func _draw_extent() -> void:
	var camera: Camera3D = tool.app.camera
	var anchor: Vector3 = tool.focus.global_position
	if camera==null or camera.is_position_behind(anchor): return
	var size := Vector2(tool.strokes.stroke_extent())*TerrainEdits.COLUMN_METRES
	var text := "%.1f × %.1f m" % [size.x,size.y]
	if tool.build!="fence":
		var sign := "+" if tool.current_mode()=="shape" and not tool.swapping() else "−"
		var steps := tool.steps-(RiftTool.MIN_STEPS if tool.build in RiftTool.LIDS else 0)
		text += " · %s%.2f m" % [sign,steps*TerrainEdits.STEP_METRES]
	var at := camera.unproject_position(anchor)/float(_pixel)+EXTENT_OFFSET
	_text(at,text,HORIZONTAL_ALIGNMENT_LEFT,0,9,ACCENT,DuskrootTypography.SCREEN_BOLD)

func _draw_radial(font: Font) -> void:
	var centre := _radial_centre/float(_pixel)
	var choice := radial_choice()
	var materials := ring_materials()
	var builds := ring_builds()
	if not builds.is_empty():
		draw_arc(centre,RADIUS_BUILD,0.0,TAU,128,RADIAL_FILL,BAND)
		draw_arc(centre,RADIUS_BUILD+BAND*0.5,0.0,TAU,128,BRONZE,RIM)
		draw_arc(centre,RADIUS_BUILD-BAND*0.5,0.0,TAU,128,BRONZE.darkened(0.35),RIM)
		var slot := TAU/builds.size()
		for index in range(builds.size()):
			var id: String = builds[index]
			var angle := -PI*0.5+slot*index
			if "bld:"+id==choice or id==tool.build:
				_wedge(centre,RADIUS_BUILD-BAND*0.5,RADIUS_BUILD+BAND*0.5,angle,slot,"bld:"+id==choice)
			var waiting := id=="ladder" and not RiftTool.CLIMB_READY
			RiftUiArt.icon(self,BUILD_ICONS[id],centre+Vector2(cos(angle),sin(angle))*RADIUS_BUILD,RiftUiArt.ICON,
				Color(0.62,0.62,0.66,0.55) if waiting else Color.WHITE,"bld:"+id==choice or id==tool.build)
		if choice.begins_with("bld:"):
			_text(centre+Vector2(-70,-RADIUS_BUILD-BAND*0.5-8),DuskrootLocale.t("BUILD_"+choice.trim_prefix("bld:").to_upper()),HORIZONTAL_ALIGNMENT_CENTER,140,10,ACCENT,DuskrootTypography.SCREEN_BOLD)
	# Slim look (user 2026-09-27: "too chunky"): translucent bands, hairline
	# bronze rims with small gem accents, the choice as a teal/gold wedge in
	# the style of the user's segment art.
	if not materials.is_empty():
		draw_arc(centre,RADIUS_OUTER,0.0,TAU,128,RADIAL_FILL,BAND)
		draw_arc(centre,RADIUS_OUTER+BAND*0.5,0.0,TAU,128,BRONZE,RIM)
		draw_arc(centre,RADIUS_OUTER-BAND*0.5,0.0,TAU,128,BRONZE.darkened(0.35),RIM)
		for index in range(4): _gem(centre+Vector2.from_angle(TAU*index/4.0)*(RADIUS_OUTER+BAND*0.5))
		var slot := TAU/materials.size()
		for index in range(materials.size()):
			var id: String = materials[index]
			var angle := -PI*0.5+slot*index
			var at := centre+Vector2(cos(angle),sin(angle))*RADIUS_OUTER
			if "mat:"+id==choice or id==tool.material:
				_wedge(centre,RADIUS_OUTER-BAND*0.5,RADIUS_OUTER+BAND*0.5,angle,slot,"mat:"+id==choice)
			RiftUiArt.icon(self,"mat_"+id,at,RiftUiArt.ICON,Color.WHITE,"mat:"+id==choice or id==tool.material)
		if choice.begins_with("mat:"):
			_text(centre+Vector2(-60,-RADIUS_OUTER-BAND*0.5-8),DuskrootLocale.t("MAT_"+choice.trim_prefix("mat:").to_upper()),HORIZONTAL_ALIGNMENT_CENTER,120,10,ACCENT,DuskrootTypography.SCREEN_BOLD)
	draw_circle(centre,INNER,RADIAL_FILL)
	draw_arc(centre,INNER,0.0,TAU,96,BRONZE,RIM)
	draw_arc(centre,HUB,0.0,TAU,48,BRONZE.darkened(0.35),RIM)
	var memory := tool.matter()
	var step := TAU/OPTIONS.size()
	for index in range(OPTIONS.size()):
		var option: String = OPTIONS[index]
		var angle := -PI*0.5+step*index
		if option==choice or (option==tool.current_template() and tool.build==""):
			_wedge(centre,HUB,INNER,angle,step,option==choice)
	for index in range(OPTIONS.size()):
		var option: String = OPTIONS[index]
		var angle := -PI*0.5+step*index
		var at := centre+Vector2(cos(angle),sin(angle))*RADIUS
		var known := memory==null or memory.has_shape(option)
		RiftUiArt.icon(self,"tpl_"+option if known else "shape_unknown",at-Vector2(0,4),RiftUiArt.ICON,Color(1,1,1,1.0 if known else 0.7),
			known and (option==choice or (option==tool.current_template() and tool.build=="")))
		var label := DuskrootLocale.t(OPTION_KEYS[option]) if known else "?"
		_text(at+Vector2(-40,15),label,HORIZONTAL_ALIGNMENT_CENTER,80,8.5,ACCENT if option==choice else (IDLE if known else DIM))
	RiftUiArt.icon(self,"radial_centre",centre-Vector2(0,4),RiftUiArt.SMALL+4.0)
	_text(centre+Vector2(-30,14),"%.2f m" % (tool.steps*TerrainEdits.STEP_METRES),HORIZONTAL_ALIGNMENT_CENTER,60,7.5,ACCENT,DuskrootTypography.SCREEN_BOLD)

## The chosen (bright) or current (faint) slot: a ring sector between `inner`
## and `outer`, `width` wide around `angle`, teal with a gold rim.
func _wedge(centre: Vector2, inner: float, outer: float, angle: float, width: float, bright: bool) -> void:
	var half := width*0.5-0.03
	var points := PackedVector2Array()
	for k in range(9): points.append(centre+Vector2.from_angle(angle-half+half*2.0*k/8.0)*outer)
	for k in range(9): points.append(centre+Vector2.from_angle(angle+half-half*2.0*k/8.0)*inner)
	draw_colored_polygon(points,Color(TEAL,0.42 if bright else 0.16))
	points.append(points[0])
	draw_polyline(points,Color(GOLD,0.95 if bright else 0.35),RIM)

## A4: a short base note (home, respawn) at the top, fading out.
func _draw_toast(screen: Vector2) -> void:
	var base: BaseController = tool.app.get("base") if tool.app!=null else null
	if base==null or base.toast.is_empty(): return
	var alpha := clampf(base.toast_time*2.0,0.0,1.0)
	var home := base.toast==DuskrootLocale.t("BASE_HOME")
	if home: RiftUiArt.icon(self,"home",Vector2(screen.x*0.5,34),RiftUiArt.ICON,Color(1,1,1,alpha),true)
	_text(Vector2(0,58 if home else 40),base.toast,HORIZONTAL_ALIGNMENT_CENTER,screen.x,10,Color(ACCENT,alpha),DuskrootTypography.SCREEN_BOLD)

## A4: what the Bauten choice costs, as icons and numbers (short: warm red).
func _draw_costs(centre: Vector2) -> void:
	if tool.cost_preview.is_empty(): return
	var ids: Array = tool.cost_preview.keys()
	var width := ids.size()*34
	var x := centre.x-width*0.5
	for id: String in ids:
		var need := int(tool.cost_preview[id])
		var short := tool.world.builds.supply.available("local",id)<need
		RiftUiArt.icon(self,"mat_"+id,Vector2(x+6,centre.y),RiftUiArt.SMALL)
		_text(Vector2(x+13,centre.y+4),str(need),HORIZONTAL_ALIGNMENT_LEFT,0,8,WARN if short else ACCENT,DuskrootTypography.SCREEN_BOLD)
		x += 34

## A small gem accent (gold diamond with a blue core) on a rim.
func _gem(at: Vector2) -> void:
	draw_colored_polygon(PackedVector2Array([at+Vector2(0,-3),at+Vector2(3,0),at+Vector2(0,3),at+Vector2(-3,0)]),GOLD)
	draw_colored_polygon(PackedVector2Array([at+Vector2(0,-1.5),at+Vector2(1.5,0),at+Vector2(0,1.5),at+Vector2(-1.5,0)]),Color("3a7cf0"))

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
	RiftUiArt.frame(self,"panel",Rect2(at,Vector2(LORE_WIDTH,height)))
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

## Matter memory list: icon + amount per known material in columns of
## MEMORY_ROWS (A4: 21 materials no longer fit one column), bottom right or
## above the HUD panel; the building material is marked, a gain or loss
## flashes beside its amount.
func _draw_memory(_font: Font, screen: Vector2) -> void:
	var memory := tool.matter()
	if memory==null or memory.known.is_empty(): return
	var ids: Array[String] = []
	for id: String in MaterialRegistry.IDS:
		if memory.knows(id): ids.append(id)
	var columns := ceili(ids.size()/float(MEMORY_ROWS))
	var rows := mini(ids.size(),MEMORY_ROWS)
	var width := columns*MEMORY_COLUMN+4.0
	var height := rows*ROW+10
	# Bottom-right corner (user 2026-09-27), clear of the centred mode strip.
	var x := screen.x-width-MEMORY_MARGIN
	var y := screen.y-height-MEMORY_MARGIN
	# If the player moved the HUD panel there, the list sits above it. The
	# HUD layer works in physical pixels, this one in stretched canvas units.
	var hud: Control = tool.app.hud if tool.app!=null else null
	if hud!=null and hud.get("output")!=null and int(hud.get("corner"))==DuskrootHud.Corner.BOTTOM_RIGHT:
		var frame: Rect2 = (hud.output as Control).get_global_rect()
		var layer: CanvasLayer = hud.get("output_layer")
		if layer!=null: frame = Rect2(frame.position*layer.scale,frame.size*layer.scale)
		y = frame.position.y/_pixel-height-4.0
	x = clampf(x,4.0,screen.x-width-4.0)
	y = clampf(y,4.0,screen.y-height-4.0)
	RiftUiArt.frame(self,"panel",Rect2(Vector2(x,y),Vector2(width,height)))
	for index in range(ids.size()):
		var id := ids[index]
		var row := Vector2(x+6+(index/MEMORY_ROWS)*MEMORY_COLUMN,y+5+(index%MEMORY_ROWS)*ROW)
		var selected := id==tool.material and tool.current_mode()=="shape"
		if selected: draw_style_box(RiftUiArt.box("row_highlight"),Rect2(row-Vector2(2,1),Vector2(MEMORY_COLUMN-4,ROW)))
		RiftUiArt.icon(self,"mat_"+id,row+Vector2(LIST_ICON,LIST_ICON)*0.5,RiftUiArt.SMALL,Color.WHITE if memory.amount(id)>0 else Color(1,1,1,0.4))
		_text(row+Vector2(16,10),_short(memory.amount(id)),HORIZONTAL_ALIGNMENT_LEFT,0,8,ACCENT if selected else (IDLE if memory.amount(id)>0 else DIM))
		if _flashes.has(id):
			var delta: int = _flashes[id][0]
			var alpha := clampf(float(_flashes[id][1])/FLASH_SECONDS*2.0,0.0,1.0)
			_text(row+Vector2(MEMORY_COLUMN-34,10),("+%d" % delta) if delta>0 else str(delta),HORIZONTAL_ALIGNMENT_RIGHT,28,7,
				Color(Color("9ae6a0") if delta>0 else WARN,alpha),DuskrootTypography.SCREEN_BOLD)

## Amounts over 9999 as "12k" (the list cells are narrow).
static func _short(value: int) -> String:
	return str(value) if value<10000 else "%dk" % (value/1000)
