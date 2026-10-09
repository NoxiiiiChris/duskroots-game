class_name ModeWheelHud
extends Control
## The mode wheel (A4.8 part 6, rift-tool.md §4.2; concept
## tools/ui_concepts/hud_wheel): a quarter dial in the lower right corner. The
## hub shows the mode, an inner band the layers, the outer band the entries of
## the active layer with the chosen one at a fixed pointer; beside it stand the
## entry's name, what the use button does and cost / stock. At rest it
## collapses to hub and chosen entry. It only reads the tool's ModeWheel.
## Drawn in native pixels scaled like the HUD; angles in degrees, clockwise
## from +x.

const ACCENT := RiftToolHud.ACCENT
const IDLE := RiftToolHud.IDLE
const DIM := RiftToolHud.DIM
const SELECT := RiftToolHud.SELECT
const WARN := RiftToolHud.WARN
const BRONZE := RiftToolHud.BRONZE
const BRONZE_DARK := Color("825a30")
const GOLD := RiftToolHud.GOLD
const TEAL := RiftToolHud.TEAL
const GAIN := Color("9ae6a0")
const GEM_CORE := Color("3a7cf0")
const GEM_OFF := Color("1a2030")
const FILL := Color(0.05,0.07,0.12,0.9)
const BAND_FILL := RiftToolHud.RADIAL_FILL
const GAUGE_OFF := Color(0.63,0.6,0.53,0.45)

## Dial geometry (native px; the concept's stage values halved).
const MARGIN := 38.0
const HUB := 22.0
const TAB_RADIUS := 41.0
const TAB_BAND := 17.0
const BAND_RADIUS := 67.0
const BAND := 26.0
const POINTER_DEG := 225.0
const SPAN_DEG := 62.0
const STEP_DEG := 24.0
const ARC_DEG := Vector2(166.0,284.0)
const TAB_STEP_DEG := 21.0
const GAUGE_STEP_DEG := 6.0
const FADE_DEG := 12.0
const LABEL_GAP := 24.0
const RIM := 0.75
const ARC_POINTS := 24
## Collapsed: the chosen entry rests this far outside the hub on a disc.
const REST_GAP := 20.0
const REST_DISC := 15.0
const REST_ALPHA := 0.8
const ENTRY_ICON := 20.0
const SELECTED_ICON := 22.0
const TAB_ICON := 12.0
const BLOCKED_ALPHA := 0.6
## Position dots along the band for lists of this many entries or more.
const DOTS_FROM := 6
const DOT := 0.75
const DOT_INSET := 2.25
const DOT_MARGIN_DEG := 10.0
## Stepped motion (one frame = FRAME seconds): entry scroll, hub pulse, opening.
const FRAME := 0.045
const SCROLL_FRAMES := [0.66,0.33,0.12,0.0]
const PULSE_FRAMES := [0.72,0.86,0.96,1.0]
const OPEN_STEP := 0.25
## Status block left of the wheel (offset of its right baseline from the hub).
const STATUS_OFFSET := Vector2(-94.0,24.0)
const TITLE_RISE := 13.0
const HINT_RISE := 28.0
const MESSAGE_RISE := 42.0
const TEXT_WIDTH := 320.0
## Matter: gain / loss flashes above the wheel and the held full list.
const FLASH_SECONDS := 1.6
const FLASH_RISE := 87.0
const FLASH_ROW := 13.0
const LIST_RISE := 102.0
const LIST_ROWS := 8
const LIST_COLUMN := 58.0
const LIST_ROW := 14.0
const EDGE := 8.0

const MODE_KEYS := {ModeWheel.BUILD:"WHEEL_MODE_BUILD",ModeWheel.FIGHT:"TOOL_MODE_FIGHT",ModeWheel.MAGIC:"WHEEL_MODE_MAGIC",ModeWheel.BIND:"TOOL_MODE_BIND"}
const LAYER_KEYS := {ModeWheel.WORK:"WHEEL_LAYER_WORK",ModeWheel.TEMPLATE:"WHEEL_LAYER_TEMPLATE",ModeWheel.MATERIAL:"WHEEL_LAYER_MATERIAL",
	ModeWheel.BUILDS:"WHEEL_LAYER_BUILDS",ModeWheel.FURNISH:"WHEEL_LAYER_FURNISH",ModeWheel.FORM:"WHEEL_LAYER_FORM"}
const LAYER_ICONS := {ModeWheel.WORK:"mode_shape",ModeWheel.TEMPLATE:"tpl_free",ModeWheel.MATERIAL:"mat_stone",
	ModeWheel.BUILDS:"ring_bauten",ModeWheel.FURNISH:"furn_chair",ModeWheel.FORM:"mode_fight"}
const MODE_ICONS := {ModeWheel.BUILD:"mode_shape",ModeWheel.FIGHT:"mode_fight",ModeWheel.BIND:"mode_bind_locked"}
const BUILD_ICONS := {"core":"bld_core","door":"bld_door","window":"bld_window","fence":"bld_fence","chest":"bld_chest",
	"plate":"bld_plate","roof_gable":"roof_gable","roof_hip":"roof_hip",
	# A4.5 placeholders until the GPT icons are reviewed.
	"stairs":"tpl_stairs","ladder":"mat_fibre"}

var tool: RiftTool
var _pixel: int = 2
var _open: float = 1.0
var _open_age: float = 0.0
var _seen_amounts: Dictionary = {}
## Material -> [delta, seconds left].
var _flashes: Dictionary = {}

func configure(owner_tool: RiftTool) -> void:
	tool = owner_tool
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_preset(Control.PRESET_FULL_RECT)

## Display name of entry `id` of list `list`.
static func entry_name(list: String, id: String) -> String:
	match list:
		ModeWheel.WORK: return DuskrootLocale.t("TOOL_MODE_"+id.to_upper())
		ModeWheel.TEMPLATE: return DuskrootLocale.t(RiftToolHud.OPTION_KEYS[id])
		ModeWheel.MATERIAL: return DuskrootLocale.t("MAT_"+id.to_upper())
		ModeWheel.BUILDS, ModeWheel.FURNISH: return RiftTool.build_name(id)
		ModeWheel.FORM: return DuskrootLocale.t("WHEEL_FORM_"+id.to_upper())
	return ""

## Icon name (RiftUiArt) of entry `id` of list `list`.
static func entry_icon(list: String, id: String) -> String:
	match list:
		ModeWheel.WORK: return "mode_"+id
		ModeWheel.TEMPLATE: return "tpl_"+id
		ModeWheel.MATERIAL: return "mat_"+id
		ModeWheel.BUILDS: return str(BUILD_ICONS.get(id,""))
		ModeWheel.FURNISH: return "furn_"+id
		ModeWheel.FORM: return "mode_fight" if id==ModeWheel.STRIKE else "form_"+id
	return ""

func _process(delta: float) -> void:
	visible = tool!=null and is_instance_valid(tool) and tool.visible
	if not visible: return
	_pixel = DuskrootUiScale.hud_scale(Vector2i(get_viewport_rect().size))
	var target := 0.0 if tool.wheel.collapsed() else 1.0
	_open_age += delta
	if _open!=target and _open_age>=FRAME:
		_open = move_toward(_open,target,OPEN_STEP)
		_open_age = 0.0
	_track_matter(delta)
	queue_redraw()

func _track_matter(delta: float) -> void:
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

## The hub's centre (native px): the corner, lifted above the vitals panel
## when the player moved that panel to the same corner.
func centre(screen: Vector2) -> Vector2:
	var at := screen-Vector2(MARGIN,MARGIN)
	var hud: Control = tool.app.hud if tool.app!=null else null
	if hud!=null and hud.get("output")!=null and int(hud.get("corner"))==DuskrootHud.Corner.BOTTOM_RIGHT:
		var frame: Rect2 = (hud.output as Control).get_global_rect()
		var layer: CanvasLayer = hud.get("output_layer")
		if layer!=null: frame = Rect2(frame.position*layer.scale,frame.size*layer.scale)
		at.y = frame.position.y/_pixel-MARGIN
	return at

func _draw() -> void:
	if tool==null: return
	var p := float(_pixel)
	var screen := get_viewport_rect().size/p
	draw_set_transform(Vector2.ZERO,0.0,Vector2(p,p))
	var wheel := tool.wheel
	var c := centre(screen)
	var whole := REST_ALPHA if wheel.collapsed() else 1.0
	var list := wheel.list()
	var items := wheel.entries(list)
	var chosen := wheel.index_of(list)
	var rest_radius := lerpf(HUB+REST_GAP,BAND_RADIUS,_open)
	if not list.is_empty(): _band(c,BAND_RADIUS,BAND,whole*_open)
	_draw_layers(c,wheel,list,whole*_open)
	if not list.is_empty() and tool.using and tool.terrain_mode(): _draw_gauge(c,whole)
	elif not items.is_empty(): _draw_entries(c,wheel,list,items,chosen,rest_radius,whole)
	_draw_hub(c,wheel,whole)
	_draw_label(c,wheel,list,items,chosen,rest_radius,whole)
	_draw_status(c,wheel,list,whole)
	_draw_flashes(Vector2(screen.x-EDGE,c.y-FLASH_RISE))
	if tool.dial.matter_held: _draw_matter(Vector2(screen.x-EDGE,c.y-LIST_RISE))

func _at(c: Vector2, degrees: float, radius: float) -> Vector2:
	return c+Vector2.from_angle(deg_to_rad(degrees))*radius

func _text(at: Vector2, value: String, align: int, width: float, size: float, colour: Color, font: Font = DuskrootTypography.SCREEN_REGULAR) -> void:
	RiftUiArt.text(self,font,at,value,align,width,size,colour,float(_pixel))

## Text ending at `at` (right aligned).
func _right(at: Vector2, value: String, size: float, colour: Color, font: Font = DuskrootTypography.SCREEN_REGULAR) -> void:
	_text(at-Vector2(TEXT_WIDTH,0),value,HORIZONTAL_ALIGNMENT_RIGHT,TEXT_WIDTH,size,colour,font)

func _sector(c: Vector2, inner: float, outer: float, from: float, to: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for k in range(ARC_POINTS+1): points.append(_at(c,lerpf(from,to,float(k)/ARC_POINTS),outer))
	for k in range(ARC_POINTS+1): points.append(_at(c,lerpf(to,from,float(k)/ARC_POINTS),inner))
	return points

## A translucent ring band over the dial's arc with hairline bronze rims.
func _band(c: Vector2, radius: float, width: float, alpha: float) -> void:
	if alpha<=0.0: return
	draw_colored_polygon(_sector(c,radius-width*0.5,radius+width*0.5,ARC_DEG.x,ARC_DEG.y),Color(BAND_FILL,BAND_FILL.a*alpha))
	draw_arc(c,radius+width*0.5,deg_to_rad(ARC_DEG.x),deg_to_rad(ARC_DEG.y),ARC_POINTS,Color(BRONZE,alpha),RIM)
	draw_arc(c,radius-width*0.5,deg_to_rad(ARC_DEG.x),deg_to_rad(ARC_DEG.y),ARC_POINTS,Color(BRONZE_DARK,alpha),RIM)

## The chosen slot: a teal ring sector with a gold rim.
func _wedge(c: Vector2, inner: float, outer: float, degrees: float, half: float, alpha: float) -> void:
	if alpha<=0.0: return
	var points := _sector(c,inner,outer,degrees-half,degrees+half)
	draw_colored_polygon(points,Color(TEAL,0.42*alpha))
	points.append(points[0])
	draw_polyline(points,Color(GOLD,0.95*alpha),RIM)

func _gem(at: Vector2, radius: float, lit: bool, alpha: float) -> void:
	for part: Array in [[radius,GOLD if lit else BRONZE_DARK],[radius*0.5,GEM_CORE if lit else GEM_OFF]]:
		var r: float = part[0]
		draw_colored_polygon(PackedVector2Array([at+Vector2(0,-r),at+Vector2(r,0),at+Vector2(0,r),at+Vector2(-r,0)]),Color(part[1] as Color,alpha))

## The layer band: one icon per layer, the active one on a wedge, layers
## without effect dimmed in place.
func _draw_layers(c: Vector2, wheel: ModeWheel, list: String, alpha: float) -> void:
	var layers := wheel.layers()
	if layers.size()<2 or alpha<=0.0: return
	_band(c,TAB_RADIUS,TAB_BAND,alpha)
	for index in range(layers.size()):
		var id := str(layers[index])
		var degrees := POINTER_DEG+(index-(layers.size()-1)*0.5)*TAB_STEP_DEG
		if id==list: _wedge(c,TAB_RADIUS-TAB_BAND*0.5,TAB_RADIUS+TAB_BAND*0.5,degrees,TAB_STEP_DEG*0.5-1.5,alpha)
		var shade := 1.0 if id==list else (0.5 if wheel.usable(id) else 0.2)
		RiftUiArt.icon(self,str(LAYER_ICONS[id]),_at(c,degrees,TAB_RADIUS),TAB_ICON,Color(1,1,1,alpha*shade))

## While a stroke is drawn the band shows its height: 16 steps of 0.25 m.
func _draw_gauge(c: Vector2, alpha: float) -> void:
	for step in range(RiftTool.MIN_STEPS,RiftTool.MAX_STEPS+1):
		var degrees := POINTER_DEG+(step-(RiftTool.MAX_STEPS+1)*0.5)*GAUGE_STEP_DEG
		var inset := 3.0 if step==tool.steps else 6.0
		draw_line(_at(c,degrees,BAND_RADIUS-BAND*0.5+inset),_at(c,degrees,BAND_RADIUS+BAND*0.5-inset),
			Color(SELECT,alpha) if step<=tool.steps else Color(GAUGE_OFF,GAUGE_OFF.a*alpha),2.0)

func _draw_entries(c: Vector2, wheel: ModeWheel, list: String, items: Array, chosen: int, rest_radius: float, alpha: float) -> void:
	_wedge(c,BAND_RADIUS-BAND*0.5,BAND_RADIUS+BAND*0.5,POINTER_DEG,STEP_DEG*0.5-1.5,alpha*_open)
	if _open<1.0:
		var disc := _at(c,POINTER_DEG,rest_radius)
		draw_circle(disc,REST_DISC,Color(FILL,FILL.a*alpha*(1.0-_open)))
		draw_arc(disc,REST_DISC,0.0,TAU,ARC_POINTS*2,Color(SELECT,alpha*(1.0-_open)),1.0)
	var frame := int(wheel.turn_age/FRAME)
	var offset := float(wheel.turn_dir)*float(SCROLL_FRAMES[frame]) if frame<SCROLL_FRAMES.size() else 0.0
	for index in range(items.size()):
		var id := str(items[index])
		var away := posmod(index-chosen,items.size())
		if away>items.size()/2: away -= items.size()
		var place := float(away)+offset
		var seen := clampf((SPAN_DEG-absf(place)*STEP_DEG)/FADE_DEG,0.0,1.0)
		var blocked := not tool.dial.blocked(list,id).is_empty()
		var shade := (1.0 if index==chosen else seen*_open*maxf(0.35,0.8-0.12*absf(place)))*(BLOCKED_ALPHA if blocked else 1.0)
		if shade<=0.0: continue
		var at := _at(c,POINTER_DEG+place*STEP_DEG,rest_radius if index==chosen else BAND_RADIUS)
		_entry_icon(list,id,at,SELECTED_ICON if index==chosen else ENTRY_ICON,alpha*shade,index==chosen and not blocked,blocked)
	if items.size()>=DOTS_FROM and _open>0.0:
		var from := ARC_DEG.x+DOT_MARGIN_DEG
		var sweep := ARC_DEG.y-ARC_DEG.x-2.0*DOT_MARGIN_DEG
		for index in range(items.size()):
			draw_circle(_at(c,from+sweep*index/float(items.size()-1),BAND_RADIUS-BAND*0.5-DOT_INSET),DOT*2.0 if index==chosen else DOT,
				Color(SELECT if index==chosen else DIM,alpha*_open))
	# Gold marker outside the band, pointing at the chosen entry.
	var tip := _at(c,POINTER_DEG,rest_radius+BAND*0.5+1.5)
	var out := Vector2.from_angle(deg_to_rad(POINTER_DEG))
	var side := Vector2(-out.y,out.x)
	draw_colored_polygon(PackedVector2Array([tip,tip+out*5.0+side*3.0,tip+out*5.0-side*3.0]),Color(SELECT,alpha))

## One entry: its icon ("?" for an undiscovered shape), a padlock on what
## cannot be picked.
func _entry_icon(list: String, id: String, at: Vector2, size: float, alpha: float, emphasis: bool, blocked: bool) -> void:
	var unknown := list==ModeWheel.TEMPLATE and blocked
	var icon := "shape_unknown" if unknown else entry_icon(list,id)
	if RiftUiArt.tex(icon+"_hd")==null and RiftUiArt.tex(icon)==null and not icon.begins_with(RiftUiArt.ELEMENT_PREFIX): icon = "padlock"
	RiftUiArt.icon(self,icon,at,size,Color(1,1,1,alpha),emphasis)
	if blocked and not unknown and icon!="padlock":
		RiftUiArt.icon(self,"padlock",at+Vector2(size,size)*0.5-Vector2(4,4),RiftUiArt.SMALL,Color(1,1,1,alpha))

## The hub: the mode's icon (pulsing in steps after a switch) and one gem
## per mode.
func _draw_hub(c: Vector2, wheel: ModeWheel, alpha: float) -> void:
	draw_circle(c,HUB,Color(FILL,FILL.a*alpha))
	draw_arc(c,HUB,0.0,TAU,ARC_POINTS*2,Color(BRONZE,alpha),1.0)
	var pulse: float = PULSE_FRAMES[clampi(int(wheel.switch_age/FRAME),0,PULSE_FRAMES.size()-1)]
	var at := c-Vector2(0,3.5)
	if wheel.mode_id()==ModeWheel.MAGIC:
		# Magic shows the player's element symbol (user 2026-10-09), locked until A6.
		RiftUiArt.icon(self,RiftUiArt.ELEMENT_PREFIX+tool.element,at,ENTRY_ICON*pulse,Color(1,1,1,alpha*BLOCKED_ALPHA))
		RiftUiArt.icon(self,"padlock",at+Vector2(6,6),RiftUiArt.SMALL,Color(1,1,1,alpha))
	else:
		RiftUiArt.icon(self,str(MODE_ICONS[wheel.mode_id()]),at,ENTRY_ICON*pulse,Color(1,1,1,alpha))
	var count := ModeWheel.MODES.size()
	var gap := minf(5.5,31.0/count)
	for index in range(count):
		_gem(c+Vector2((index-(count-1)*0.5)*gap,HUB-6.5),2.25 if index==wheel.mode else 1.25,index==wheel.mode,alpha)

## Name and second line of the chosen entry beside the pointer (while a
## stroke is drawn: its height and the keys that set and drop it).
func _draw_label(c: Vector2, wheel: ModeWheel, list: String, items: Array, chosen: int, rest_radius: float, alpha: float) -> void:
	var at := _at(c,POINTER_DEG,rest_radius+LABEL_GAP)
	var bold := DuskrootTypography.SCREEN_BOLD
	if tool.using and tool.terrain_mode():
		_right(at,_height_text(),10,Color(ACCENT,alpha),bold)
		_hint_keys(at+Vector2(0,11),[["wheel_entry_prev",DuskrootLocale.t("TOOL_HEIGHT")],["wheel_layer_next",DuskrootLocale.t("HINT_WORD_CANCEL")]],alpha)
		return
	if items.is_empty():
		_right(at,DuskrootLocale.t(MODE_KEYS[wheel.mode_id()]),10,Color(DIM,alpha),bold)
		return
	var id := str(items[chosen])
	var why: String = tool.dial.blocked(list,id)
	var name := entry_name(list,id)
	var sub := why
	if list==ModeWheel.TEMPLATE and not why.is_empty(): name = DuskrootLocale.t("WHEEL_UNKNOWN_SHAPE")
	elif why.is_empty() and list==ModeWheel.MATERIAL: sub = DuskrootLocale.t("WHEEL_STOCK") % _short(tool.world.builds.supply.available("local",id))
	elif why.is_empty() and list==ModeWheel.WORK: sub = DuskrootLocale.t("WHEEL_SUB_"+id.to_upper())
	_right(at,name,10,Color(DIM if not why.is_empty() else ACCENT,alpha),bold)
	if not sub.is_empty() and _open>0.0: _right(at+Vector2(0,11),sub,8,Color(WARN if not why.is_empty() else IDLE,alpha*_open))

func _height_text() -> String:
	var metres := tool.steps*TerrainEdits.STEP_METRES
	if tool.current_mode()==ModeWheel.SHAPE and not tool.swapping(): return "%s +%.2f m" % [DuskrootLocale.t("TOOL_HEIGHT"),metres]
	return "%s −%.2f m" % [DuskrootLocale.t("WHEEL_DEPTH"),metres]

## Key hints ending at `at`: the icon of each action's input on the device
## in use (InputIcons), followed by its word.
func _hint_keys(at: Vector2, hints: Array, alpha: float) -> void:
	var x := at.x
	var unit := float(maxi(1,_pixel/2))/float(_pixel)
	for index in range(hints.size()-1,-1,-1):
		var word := str(hints[index][1])
		_right(Vector2(x,at.y),word,8,Color(IDLE,alpha))
		x -= RiftUiArt.text_width(DuskrootTypography.SCREEN_REGULAR,word,8,float(_pixel))+2.0
		var inputs := InputIcons.action_inputs(str(hints[index][0]),tool.pad)
		var texture := InputIcons.texture(inputs[0]) if not inputs.is_empty() else null
		if texture!=null:
			var size := Vector2(texture.get_size())*unit
			draw_texture_rect(texture,Rect2(Vector2(x-size.x,at.y-size.y+1.0),size),false,Color(1,1,1,alpha))
			x -= size.x
		x -= 6.0

## What the use button does now and cost / stock (warning colour when
## short); above it the names of all modes or layers after a switch, and the
## tool's message.
func _draw_status(c: Vector2, wheel: ModeWheel, list: String, alpha: float) -> void:
	var at := c+STATUS_OFFSET
	var bold := DuskrootTypography.SCREEN_BOLD
	var title := DuskrootLocale.t(MODE_KEYS[wheel.mode_id()])
	if not list.is_empty(): title += " · "+DuskrootLocale.t(LAYER_KEYS[list])
	_right(at-Vector2(0,TITLE_RISE),title,10,Color(ACCENT,alpha),bold)
	var x := at.x
	for cost: Array in costs():
		var value := "%s / %s" % [_short(int(cost[1])),_short(int(cost[2]))] if int(cost[1])>0 else _short(int(cost[2]))
		_right(Vector2(x,at.y),value,9,Color(WARN if int(cost[1])>int(cost[2]) else ACCENT,alpha),bold)
		x -= RiftUiArt.text_width(bold,value,9,float(_pixel))+TAB_ICON*0.5+3.0
		RiftUiArt.icon(self,"mat_"+str(cost[0]),Vector2(x,at.y-3.5),TAB_ICON,Color(1,1,1,alpha))
		x -= TAB_ICON*0.5+6.0
	_right(Vector2(x,at.y),status_line(),9,Color(IDLE,alpha))
	if wheel.hint_left>0.0: _draw_hint(at-Vector2(0,HINT_RISE),wheel)
	if not tool.message.is_empty(): _right(at-Vector2(0,MESSAGE_RISE),tool.message,9,WARN,bold)

## What the use button does with the current selection (it does not repeat
## the entry's label in fight mode).
func status_line() -> String:
	var wheel := tool.wheel
	if not wheel.locked().is_empty(): return DuskrootLocale.t("TOOL_LOCKED") % wheel.locked()
	if not tool.terrain_mode(): return ""
	var template := entry_name(ModeWheel.TEMPLATE,tool.current_template())
	if not tool.dial.blocked(ModeWheel.TEMPLATE,tool.current_template()).is_empty(): template = DuskrootLocale.t("WHEEL_UNKNOWN_SHAPE")
	var status := ""
	if tool.current_mode()==ModeWheel.DISSOLVE:
		status = "%s · %s · %s" % [DuskrootLocale.t("TOOL_MODE_DISSOLVE"),template,_height_text()]
	elif tool.build=="":
		status = "%s · %s · %s" % [template,_height_text(),DuskrootLocale.t("TOOL_STYLE_"+tool.style.to_upper())]
	else:
		status = RiftTool.build_name(tool.build)
		if tool.build in RiftTool.LIDS: status += " · +%.2f m" % ((tool.steps-RiftTool.MIN_STEPS)*TerrainEdits.STEP_METRES)
	if tool.level_lock: status += " · "+DuskrootLocale.t("TOOL_LEVEL_TAG") % (float(tool.lock_level)*TerrainEdits.STEP_METRES)
	return status

## What the current action charges: [material, need, have] rows. A piece
## lists its materials; a stroke the chosen material (need known while drawing).
func costs() -> Array:
	var rows: Array = []
	if tool.current_mode()!=ModeWheel.SHAPE or not tool.wheel.locked().is_empty(): return rows
	var supply: StructureSupply = tool.world.builds.supply
	if not tool.cost_preview.is_empty():
		for id: String in tool.cost_preview: rows.append([id,int(tool.cost_preview[id]),supply.available("local",id)])
	elif tool.build=="" or tool.build in RiftTool.LIDS:
		rows.append([tool.material,tool.need if tool.using else 0,tool.have if tool.using and tool.need>0 else supply.available("local",tool.material)])
	return rows

## The names of all modes or layers, the active one bright, right aligned,
## led by the key that switches them.
func _draw_hint(at: Vector2, wheel: ModeWheel) -> void:
	var modes := wheel.hint==ModeWheel.HINT_MODE
	if not modes and wheel.layers().size()<2: return
	var ids: Array = ModeWheel.MODES if modes else wheel.layers()
	var x := at.x
	for index in range(ids.size()-1,-1,-1):
		var id := str(ids[index])
		var on := id==(wheel.mode_id() if modes else wheel.list())
		var font: Font = DuskrootTypography.SCREEN_BOLD if on else DuskrootTypography.SCREEN_REGULAR
		var word := DuskrootLocale.t((MODE_KEYS if modes else LAYER_KEYS)[id])
		var shade := 1.0 if modes or wheel.usable(id) else 0.4
		_right(Vector2(x,at.y),word,8.5,Color(ACCENT if on else DIM,shade),font)
		x -= RiftUiArt.text_width(font,word,8.5,float(_pixel))
		if index>0:
			_right(Vector2(x,at.y),"  ·  ",8.5,DIM)
			x -= RiftUiArt.text_width(DuskrootTypography.SCREEN_REGULAR,"  ·  ",8.5,float(_pixel))
	_hint_keys(Vector2(x-4.0,at.y),[["wheel_mode_next" if modes else "wheel_layer_next",""]],1.0)

func _draw_flashes(at: Vector2) -> void:
	var row := 0
	for id: String in _flashes:
		var delta: int = _flashes[id][0]
		var alpha := clampf(float(_flashes[id][1])/FLASH_SECONDS*4.0,0.0,1.0)
		_right(at-Vector2(0,row*FLASH_ROW),"%s%d %s" % ["+" if delta>0 else "−",absi(delta),DuskrootLocale.t("MAT_"+id.to_upper())],9,
			Color(GAIN if delta>0 else WARN,alpha),DuskrootTypography.SCREEN_BOLD)
		row += 1

## The full matter list (M / pad L3 held): icon and amount per known
## material in columns, the building material marked. `corner` is its lower
## right corner.
func _draw_matter(corner: Vector2) -> void:
	var memory := tool.matter()
	if memory==null or memory.known.is_empty(): return
	var ids: Array[String] = []
	for id: String in MaterialRegistry.IDS:
		if memory.knows(id): ids.append(id)
	var size := Vector2(ceili(ids.size()/float(LIST_ROWS))*LIST_COLUMN+4.0,mini(ids.size(),LIST_ROWS)*LIST_ROW+10.0)
	var origin := (corner-size).max(Vector2(4,4))
	RiftUiArt.frame(self,"panel",Rect2(origin,size))
	for index in range(ids.size()):
		var id := ids[index]
		var row := origin+Vector2(6+(index/LIST_ROWS)*LIST_COLUMN,5+(index%LIST_ROWS)*LIST_ROW)
		var selected := id==tool.material
		if selected: draw_style_box(RiftUiArt.box("row_highlight"),Rect2(row-Vector2(2,1),Vector2(LIST_COLUMN-4,LIST_ROW)))
		RiftUiArt.icon(self,"mat_"+id,row+Vector2(6,6),RiftUiArt.SMALL,Color.WHITE if memory.amount(id)>0 else Color(1,1,1,0.4))
		_text(row+Vector2(16,10),_short(memory.amount(id)),HORIZONTAL_ALIGNMENT_LEFT,0,8,ACCENT if selected else (IDLE if memory.amount(id)>0 else DIM))

## Amounts over 9999 as "12k" (the cells are narrow).
static func _short(value: int) -> String:
	return str(value) if value<10000 else "%dk" % (value/1000)
