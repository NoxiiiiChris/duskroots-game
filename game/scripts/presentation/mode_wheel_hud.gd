class_name ModeWheelHud
extends Control
## The mode wheel (A4.8 part 6, rift-tool.md §4.2; concept
## tools/ui_concepts/hud_wheel): a quarter dial in the lower right corner. The
## hub shows the mode, an inner band the layers, the outer band the entries of
## the active layer with the chosen one at a fixed pointer; beside it stand the
## entry's name, what the use button does and cost / stock. At rest it
## collapses to hub and chosen entry. It only reads the tool's ModeWheel.
## The name hint after a switch and the tool's messages go to the speech
## bubble over the player (OverheadBubbles, user 2026-10-24: a hint shows
## only the new name); the HUD draws them only where no bubble can show them.
## The matter flashes stay in the HUD. Drawn in native pixels scaled like the
## HUD; angles in degrees, clockwise from +x.

const ACCENT := RiftToolHud.ACCENT
const IDLE := RiftToolHud.IDLE
const DIM := RiftToolHud.DIM
const SELECT := RiftToolHud.SELECT
const WARN := RiftToolHud.WARN
const BRONZE_DARK := RiftToolHud.BRONZE_DARK
const GOLD := RiftToolHud.GOLD
const GAIN := Color("9ae6a0")
const GEM_CORE := Color("3a7cf0")
const GEM_OFF := RiftToolHud.GEM_OFF
const FILL := Color(0.05,0.07,0.12,0.9)
const BAND_FILL := RiftToolHud.RADIAL_FILL
const GAUGE_OFF := Color(0.63,0.6,0.53,0.45)

## Dial geometry (native px; the concept's stage values halved).
const MARGIN := 38.0
const HUB := 22.0
const TAB_RADIUS := 42.0
const BAND_RADIUS := 68.0
const BAND := 25.0
const POINTER_DEG := 225.0
const SPAN_DEG := 66.0
const STEP_DEG := 26.0
const ARC_DEG := Vector2(166.0,284.0)
const TAB_STEP_DEG := 24.0
const FADE_DEG := 12.0
const LABEL_GAP := 30.0
const RIM := 0.75
const ARC_POINTS := 24
## A socket's bronze stays this much clearer than the fading disc it holds.
const SOCKET_LIFT := 0.2
## The active layer's ring around its small socket.
const TAB_RING := 9.25
## Collapsed: the chosen entry rests this far outside the hub in its socket.
const REST_GAP := 11.0
## Open, the hub and the chosen entry are larger than the chain (user 2026-10-11); at rest both shrink to its size.
const HUB_GROW := 1.5
const CHOSEN_GROW := 1.25
const REST_ALPHA := 0.8
const ENTRY_ICON := 20.0
const SELECTED_ICON := 22.0
const TAB_ICON := 12.0
const BLOCKED_ALPHA := 0.6
## Entries beside the pointer fade by their distance: alpha next to it, the
## loss per slot and the floor.
const NEAR_ALPHA := 0.8
const SLOT_FADE := 0.12
const FAR_ALPHA := 0.35
## Layer icons that are not active: usable, and without effect right now.
const LAYER_ALPHA := 0.5
const LAYER_IDLE_ALPHA := 0.2
## Position dots along the band for lists of this many entries or more.
const DOTS_FROM := 6
const DOT := 0.75
const DOT_INSET := 2.25
const DOT_MARGIN_DEG := 10.0
## Gold marker outside the chosen socket (beyond the position dots): gap to the socket, length and half width.
const MARKER_GAP := 4.5
const MARKER_LENGTH := 5.0
const MARKER_HALF := 3.0
## Height gauge of a drawn stroke: degrees per step, inset of the ticks (the
## current step's is longer) and their width.
const GAUGE_STEP_DEG := 6.0
const GAUGE_INSET := 6.0
const GAUGE_INSET_CURRENT := 3.0
const GAUGE_WIDTH := 2.0
## Hub: the mode's disc in its frame; one gem per mode set into the frame's
## lower rim, either side of its stud (radius, degrees from the stud to the
## first gem and between two gems).
const HUB_GEM_RADIUS := 13.5
const HUB_GEM_FIRST_DEG := 22.0
const HUB_GEM_STEP_DEG := 22.0
const HUB_STUD_DEG := 90.0
const GEM_ACTIVE := 2.25
const GEM_REST := 1.25
## Stepped motion (one frame = FRAME seconds): entry scroll, hub pulse, opening.
## The hub's disc is pixel art and keeps its size: after a switch it comes in
## over these steps of its alpha.
const PULSE_FRAMES := [0.72,0.86,0.96,1.0]
const FRAME := 0.045
const SCROLL_FRAMES := [0.66,0.33,0.12,0.0]
const OPEN_STEP := 0.25
## Text sizes (native px): entry name and title, status and messages, the
## second line, the name hint.
const NAME_SIZE := 10.0
const STATUS_SIZE := 9.0
const SUB_SIZE := 8.0
const HINT_SIZE := 8.5
## The second line under the entry's name.
const SUB_DROP := 11.0
## Status block left of the wheel (offset of its right baseline from the hub).
const STATUS_OFFSET := Vector2(-94.0,24.0)
## The lines above the status line stand clear of the cost row's discs.
const TITLE_RISE := 24.0
const HINT_RISE := 39.0
const MESSAGE_RISE := 53.0
const TEXT_WIDTH := 320.0
const HINT_SEPARATOR := "  ·  "
## A layer without effect in the name hint.
const HINT_IDLE_ALPHA := 0.4
## Cost rows: the icon's rise over the baseline, gap between icon and number,
## gap to the next row.
const COST_ICON_RISE := 3.5
const COST_ICON_GAP := 3.0
const COST_GAP := 6.0
## Key hints: gap between a key icon and its word, between two hints, and the
## icon's drop under the baseline.
const KEY_WORD_GAP := 2.0
const KEY_GAP := 6.0
const KEY_DROP := 1.0
## Matter: gain / loss flashes above the wheel (fading over the last part of
## their time) and the held full list.
const FLASH_SECONDS := 1.6
const FLASH_FADE := 0.25
const FLASH_RISE := 87.0
const FLASH_ROW := 13.0
const LIST_RISE := 102.0
## A row holds a material's 48 px disc and its amount.
const LIST_ROWS := 6
const LIST_COLUMN := 72.0
const LIST_ROW := 26.0
const LIST_FRAME := Vector2(4,10)
const LIST_PAD := Vector2(6,5)
const LIST_ICON_AT := Vector2(13,13)
const LIST_TEXT_AT := Vector2(29,17)
const LIST_MARK_INSET := Vector2(2,1)
const LIST_EMPTY_ALPHA := 0.4
const EDGE := 8.0
const SCREEN_PAD := 4.0

const MODE_KEYS := {ModeWheel.BUILD:"WHEEL_MODE_BUILD",ModeWheel.FIGHT:"TOOL_MODE_FIGHT",ModeWheel.MAGIC:"WHEEL_MODE_MAGIC",ModeWheel.BIND:"TOOL_MODE_BIND"}
const LAYER_KEYS := {ModeWheel.WORK:"WHEEL_LAYER_WORK",ModeWheel.TEMPLATE:"WHEEL_LAYER_TEMPLATE",ModeWheel.MATERIAL:"WHEEL_LAYER_MATERIAL",
	ModeWheel.BUILDS:"WHEEL_LAYER_BUILDS",ModeWheel.FURNISH:"WHEEL_LAYER_FURNISH",ModeWheel.FORM:"WHEEL_LAYER_FORM",
	ModeWheel.SPELLS:"WHEEL_LAYER_SPELLS",ModeWheel.ELEMENT:"WHEEL_LAYER_ELEMENT"}
const BUILD_ICONS := {"core":"bld_core","door":"bld_door","window":"bld_window","fence":"bld_fence","chest":"bld_chest",
	"plate":"bld_plate","roof_gable":"roof_gable","roof_hip":"roof_hip",
	# A4.5 placeholders until the GPT icons are reviewed.
	"stairs":"tpl_stairs","ladder":"mat_fibre"}
## Ability icons: the prefix of a list's entries and of a mode's disc.
const DISC_PREFIX := {ModeWheel.WORK:"work_",ModeWheel.TEMPLATE:"tpl_",ModeWheel.MATERIAL:"mat_",ModeWheel.BUILDS:"bld_",ModeWheel.FURNISH:"furn_"}
const MODE_DISC := "mode_"
const LAYER_DISC := "layer_"
## The element discs (AbilityIcons): the Element layer's entries.
const ELEMENT_DISC := "element_"
## Stand-ins until the Magie layers and the bolt have discs of their own
## (spells.md §7: the bolt's icon comes through the duskroot-icons skill).
const LAYER_STAND_IN := {ModeWheel.SPELLS:"mode_magic"}

var tool: RiftTool
## Physical pixels per HUD unit (the tool layer cancels the engine's
## stretch): never below AbilityDisc.LEAST_PIXEL, a disc texel a pixel.
var _pixel: float = 2.0
## The player's size for this segment (1.0 = 100 %; user 2026-10-16,
## through HudScaleSettingsAdapter).
var hud_size := 1.0
var _open: float = 1.0
var _open_age: float = 0.0
var _seen_amounts: Dictionary = {}
## Material -> [delta, seconds left].
var _flashes: Dictionary = {}
## The wheel's last hint and the tool's last message sent to the player's
## bubble, and whether the bubble shows them (the HUD then does not draw them).
var _hint_seen := 0
var hint_in_bubble := false
var _message_seen := 0
var message_in_bubble := false

func configure(owner_tool: RiftTool) -> void:
	# A new tool (another space): its counters start from what it has said so
	# far, and nothing of the old tool's stands in a bubble.
	if owner_tool!=tool and owner_tool!=null:
		_hint_seen = owner_tool.wheel.hint_serial
		_message_seen = owner_tool.message_serial
		hint_in_bubble = false
		message_in_bubble = false
	tool = owner_tool
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_preset(Control.PRESET_FULL_RECT)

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

## How far the wheel is open: 1 open, 0 collapsed (it moves in steps).
func openness() -> float:
	return _open

## Whether the tool belongs to the open world: a tool outside the tree is a
## parked or closing world's (it lives until the frame's end, its world's
## structures already released), and nothing of it is drawn.
func live() -> bool:
	return tool!=null and is_instance_valid(tool) and tool.is_inside_tree()

func _process(delta: float) -> void:
	visible = live() and tool.visible
	if not visible: return
	_pixel = DuskrootUiScale.segment_scale(DuskrootUiScale.render_size(get_viewport()),hud_size,AbilityDisc.LEAST_PIXEL)
	step(delta)
	queue_redraw()

## One frame of the wheel's own motion and bookkeeping.
func step(delta: float) -> void:
	var target := 0.0 if tool.wheel.collapsed() else 1.0
	_open_age += delta
	if _open!=target and _open_age>=FRAME:
		_open = move_toward(_open,target,OPEN_STEP)
		_open_age = 0.0
	_track_matter(delta)
	_route_hint()
	_route_message()

## Sends a new name hint to the player's bubble once.
func _route_hint() -> void:
	var wheel := tool.wheel
	if wheel.hint_serial==_hint_seen: return
	_hint_seen = wheel.hint_serial
	var text := hint_text(wheel)
	var bubbles := player_bubbles()
	hint_in_bubble = text.is_empty() or (bubbles!=null and wheel.hint_left>0.0 and bubbles.say(text,OverheadBubbles.HINT,wheel.hint_left))

## Sends a new tool message to the player's bubble once, for the time the
## message still stands (RiftTool.MESSAGE_SECONDS when fresh).
func _route_message() -> void:
	if tool.message_serial==_message_seen: return
	_message_seen = tool.message_serial
	var bubbles := player_bubbles()
	var left := tool.message_left()
	message_in_bubble = bubbles!=null and not tool.message.is_empty() and left>0.0 and bubbles.say(tool.message,OverheadBubbles.HINT,left)

## The name a hint shows: the mode after a mode switch, the layer after a
## layer switch ("" in a mode with one layer, which shows no hint).
static func hint_text(wheel: ModeWheel) -> String:
	if wheel.hint==ModeWheel.HINT_MODE: return DuskrootLocale.t(MODE_KEYS[wheel.mode_id()])
	if wheel.layers().size()<2 or wheel.list().is_empty(): return ""
	return DuskrootLocale.t(LAYER_KEYS[wheel.list()])

## The bubbles over the player, or null without a player.
func player_bubbles() -> OverheadBubbles:
	var player: Variant = tool.app.get("player") if tool.app!=null else null
	return OverheadBubbles.of(player,OverheadBubbles.PLAYER_HEAD) if player is Node3D else null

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

## The gains and losses flashing right now: material -> amount.
func flashes() -> Dictionary:
	var result := {}
	for id: String in _flashes: result[id] = int(_flashes[id][0])
	return result

## The hub's centre (native px): the corner, lifted above the vitals panel
## when the player moved that panel to the same corner.
func centre(screen: Vector2) -> Vector2:
	var at := screen-Vector2(MARGIN,MARGIN)
	var hud: Control = tool.app.get("hud") if tool.app!=null else null
	if hud!=null and hud.get("output")!=null and int(hud.get("corner"))==DuskrootHud.Corner.BOTTOM_RIGHT:
		# Both layers draw in physical pixels.
		var frame: Rect2 = (hud.get("output") as Control).get_global_rect()
		at.y = frame.position.y/_pixel-MARGIN
	return at

func _draw() -> void:
	# A redraw queued before the world closed in the same frame draws nothing.
	if not live(): return
	var p := float(_pixel)
	var screen := Vector2(DuskrootUiScale.render_size(get_viewport()))/p
	draw_set_transform(Vector2.ZERO,0.0,Vector2(p,p))
	var wheel := tool.wheel
	var c := centre(screen)
	var whole := REST_ALPHA if wheel.collapsed() else 1.0
	var list := wheel.list()
	var items := wheel.entries(list)
	var chosen := wheel.index_of(list)
	var rest_radius := lerpf(HUB+REST_GAP,BAND_RADIUS,_open)
	_draw_layers(c,wheel,list,whole*_open)
	if not list.is_empty() and _drawing(): _draw_gauge(c,whole)
	elif not items.is_empty(): _draw_entries(c,wheel,list,items,chosen,rest_radius,whole)
	_draw_hub(c,wheel,whole)
	_draw_label(c,wheel,list,items,chosen,rest_radius,whole)
	_draw_status(c,wheel,list,whole)
	_draw_flashes(Vector2(screen.x-EDGE,c.y-FLASH_RISE))
	if tool.dial.matter_held: _draw_matter(Vector2(screen.x-EDGE,c.y-LIST_RISE))

## True while a terrain stroke is drawn (the band is its height gauge;
## Graben has no height, its slope shows in the label).
func _drawing() -> bool:
	return tool.using and tool.terrain_mode() and not tool.digging()

func _at(c: Vector2, degrees: float, radius: float) -> Vector2:
	return c+Vector2.from_angle(deg_to_rad(degrees))*radius

func _text(at: Vector2, value: String, align: int, width: float, size: float, colour: Color, font: Font = DuskrootTypography.SCREEN_REGULAR) -> void:
	RiftUiArt.text(self,font,at,value,align,width,size,colour,float(_pixel))

## Text ending at `at` (right aligned).
func _right(at: Vector2, value: String, size: float, colour: Color, font: Font = DuskrootTypography.SCREEN_REGULAR) -> void:
	_text(at-Vector2(TEXT_WIDTH,0),value,HORIZONTAL_ALIGNMENT_RIGHT,TEXT_WIDTH,size,colour,font)

func _width(value: String, size: float, font: Font = DuskrootTypography.SCREEN_REGULAR) -> float:
	return RiftUiArt.text_width(font,value,size,float(_pixel))

func _sector(c: Vector2, inner: float, outer: float, from: float, to: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for k in range(ARC_POINTS+1): points.append(_at(c,lerpf(from,to,float(k)/ARC_POINTS),outer))
	for k in range(ARC_POINTS+1): points.append(_at(c,lerpf(to,from,float(k)/ARC_POINTS),inner))
	return points

## The size of what grows with the wheel: `most` while it is open, 1 at rest
## (in the steps the wheel opens in).
func _grown(most: float) -> float:
	return lerpf(1.0,most,_open)

## Slots from the pointer to entry `index` of `count`, the short way round.
static func _away(index: int, chosen: int, count: int) -> int:
	var away := posmod(index-chosen,count)
	return away-count if away*2>count else away

## How clearly the entry `place` slots from the pointer shows (the chosen one
## whole): entries fade by their distance and leave at the span's ends.
func _slot_shade(place: float, is_chosen: bool) -> float:
	if is_chosen: return 1.0
	var seen := clampf((SPAN_DEG-absf(place)*STEP_DEG)/FADE_DEG,0.0,1.0)
	return seen*_open*maxf(FAR_ALPHA,NEAR_ALPHA-SLOT_FADE*absf(place))

func _gem(at: Vector2, radius: float, lit: bool, alpha: float) -> void:
	RiftUiArt.gem(self,at,radius,Color(GOLD if lit else BRONZE_DARK,alpha),Color(GEM_CORE if lit else GEM_OFF,alpha))

## The layer chain: a layer's half disc in a small socket each, the active
## one ringed, layers without effect dimmed in place.
func _draw_layers(c: Vector2, wheel: ModeWheel, list: String, alpha: float) -> void:
	var layers := wheel.layers()
	if layers.size()<2 or alpha<=0.0: return
	var shades: Array[float] = []
	for id: String in layers: shades.append(1.0 if id==list else (LAYER_ALPHA if wheel.usable(id) else LAYER_IDLE_ALPHA))
	# The links of the chain lie under the sockets they join.
	for index in range(layers.size()-1):
		WheelChain.link(self,_at(c,POINTER_DEG+(index-(layers.size()-2)*0.5)*TAB_STEP_DEG,TAB_RADIUS),WheelChain.SMALL_LINK,
			alpha*minf(1.0,minf(shades[index],shades[index+1])+SOCKET_LIFT))
	for index in range(layers.size()):
		var id := str(layers[index])
		var at := _at(c,POINTER_DEG+(index-(layers.size()-1)*0.5)*TAB_STEP_DEG,TAB_RADIUS)
		var shade := shades[index]
		WheelChain.draw_half(self,AbilityIcons.texture(layer_disc(id,tool.element),tool.element),at,_pixel,alpha*shade)
		WheelChain.draw(self,WheelChain.SMALL,at,_pixel,alpha*minf(1.0,shade+SOCKET_LIFT))
		if id==list: draw_arc(at,TAB_RING,0.0,TAU,ARC_POINTS*2,Color(SELECT,alpha),RIM)

## While a stroke is drawn a dark band shows its height: 16 steps of 0.25 m.
func _draw_gauge(c: Vector2, alpha: float) -> void:
	var half := (RiftTool.MAX_STEPS-RiftTool.MIN_STEPS+2)*0.5*GAUGE_STEP_DEG
	draw_colored_polygon(_sector(c,BAND_RADIUS-BAND*0.5,BAND_RADIUS+BAND*0.5,POINTER_DEG-half,POINTER_DEG+half),Color(BAND_FILL,BAND_FILL.a*alpha))
	for level in range(RiftTool.MIN_STEPS,RiftTool.MAX_STEPS+1):
		var degrees := POINTER_DEG+(level-(RiftTool.MAX_STEPS+1)*0.5)*GAUGE_STEP_DEG
		var inset := GAUGE_INSET_CURRENT if level==tool.steps else GAUGE_INSET
		draw_line(_at(c,degrees,BAND_RADIUS-BAND*0.5+inset),_at(c,degrees,BAND_RADIUS+BAND*0.5-inset),
			Color(SELECT,alpha) if level<=tool.steps else Color(GAUGE_OFF,GAUGE_OFF.a*alpha),GAUGE_WIDTH)

func _draw_entries(c: Vector2, wheel: ModeWheel, list: String, items: Array, chosen: int, rest_radius: float, alpha: float) -> void:
	var frame := int(wheel.turn_age/FRAME)
	var offset := float(wheel.turn_dir)*float(SCROLL_FRAMES[frame]) if frame<SCROLL_FRAMES.size() else 0.0
	# The links of the chain lie under the sockets they join (none while it folds away).
	for index in range(items.size()):
		var away := _away(index,chosen,items.size())
		if (away+1)*2>items.size(): continue
		var joined := minf(_slot_shade(away+offset,away==0),_slot_shade(away+1+offset,away==-1))
		if joined>0.0: WheelChain.link(self,_at(c,POINTER_DEG+(away+offset+0.5)*STEP_DEG,BAND_RADIUS),WheelChain.LINK,alpha*_open*minf(1.0,joined+SOCKET_LIFT))
	# The chosen entry is drawn last: it is larger and lies over its neighbours.
	var order: Array = range(items.size())
	order.erase(chosen)
	order.append(chosen)
	for index: int in order:
		var id := str(items[index])
		var place := float(_away(index,chosen,items.size()))+offset
		var blocked := not tool.dial.blocked(list,id).is_empty()
		# Every entry is a disc: in the player's element colour, a material in its own.
		var picture := AbilityIcons.texture(entry_disc(list,id,tool.magic.cast_element()),tool.element)
		# A disc that cannot be used is dimmed by its own state, not by its alpha.
		var shade := _slot_shade(place,index==chosen)*(BLOCKED_ALPHA if blocked and picture==null else 1.0)
		if shade<=0.0: continue
		var at := _at(c,POINTER_DEG+place*STEP_DEG,rest_radius if index==chosen else BAND_RADIUS)
		var grown := _grown(CHOSEN_GROW) if index==chosen else 1.0
		if picture!=null: AbilityDisc.draw(self,picture,at,_pixel,alpha*shade,disc_state(list,id),false,disc_veil(list,id),grown)
		else: _entry_icon(list,id,at,SELECTED_ICON if index==chosen else ENTRY_ICON,alpha*shade,index==chosen and not blocked,blocked)
		# Its socket: the chosen entry's is the notched gold one.
		WheelChain.draw(self,WheelChain.CHOSEN if index==chosen else WheelChain.SOCKET,at,_pixel,alpha*minf(1.0,shade+SOCKET_LIFT),grown)
	if items.size()>=DOTS_FROM and _open>0.0:
		var from := ARC_DEG.x+DOT_MARGIN_DEG
		var sweep := ARC_DEG.y-ARC_DEG.x-2.0*DOT_MARGIN_DEG
		for index in range(items.size()):
			draw_circle(_at(c,from+sweep*index/float(items.size()-1),BAND_RADIUS+WheelChain.SOCKET_RADIUS*CHOSEN_GROW+DOT_INSET),DOT*2.0 if index==chosen else DOT,
				Color(SELECT if index==chosen else DIM,alpha*_open))
	# Gold marker outside the chosen entry's socket, pointing at it.
	var tip := _at(c,POINTER_DEG,rest_radius+WheelChain.SOCKET_RADIUS*_grown(CHOSEN_GROW)+MARKER_GAP)
	var out := Vector2.from_angle(deg_to_rad(POINTER_DEG))
	var side := Vector2(-out.y,out.x)
	draw_colored_polygon(PackedVector2Array([tip,tip+out*MARKER_LENGTH+side*MARKER_HALF,tip+out*MARKER_LENGTH-side*MARKER_HALF]),Color(SELECT,alpha))

## The ability icon (AbilityIcons) of entry `id` of list `list`. A spell
## without a disc of its own (the bolt) shows its element's disc meanwhile.
static func entry_disc(list: String, id: String, element: String = "") -> String:
	match list:
		ModeWheel.MATERIAL: return RiftUiArt.ingredient(id)
		ModeWheel.FORM: return id
		ModeWheel.ELEMENT: return ELEMENT_DISC+id
		ModeWheel.SPELLS: return id if AbilityIcons.has(id) else ELEMENT_DISC+element
	return str(DISC_PREFIX.get(list,""))+id

## The disc of layer `id`: its own, or a stand-in (the Element layer shows
## the element of the player, `element`).
static func layer_disc(id: String, element: String) -> String:
	if id==ModeWheel.ELEMENT: return ELEMENT_DISC+element
	return str(LAYER_STAND_IN.get(id,LAYER_DISC+id))

## How the disc of entry `id` of list `list` stands: a rune disc for a shape
## that is not discovered, locked for what cannot be picked, starved while
## the pool does not hold a slash.
func disc_state(list: String, id: String) -> AbilityDisc.State:
	if not tool.dial.blocked(list,id).is_empty(): return AbilityDisc.State.UNKNOWN if list==ModeWheel.TEMPLATE else AbilityDisc.State.LOCKED
	if list==ModeWheel.FORM and id==ModeWheel.STRIKE and not tool.fight.can_afford(): return AbilityDisc.State.STARVED
	if list==ModeWheel.SPELLS and not tool.magic.can_afford(id): return AbilityDisc.State.STARVED
	return AbilityDisc.State.READY

## The steps of the cooldown veil still closed on the disc of entry `id`.
func disc_veil(list: String, id: String) -> int:
	if list==ModeWheel.SPELLS: return AbilityDisc.veil_steps(tool.magic.cooldown_left(id),tool.magic.cooldown_of(id))
	return AbilityDisc.veil_steps(tool.fight.cooldown_left(),RiftToolFight.COOLDOWN) if list==ModeWheel.FORM and id==ModeWheel.STRIKE else 0

## An entry without a disc (a material that is an element): its icon, the
## padlock on what cannot be picked. An entry without any art shows the
## padlock alone.
func _entry_icon(list: String, id: String, at: Vector2, size: float, alpha: float, emphasis: bool, blocked: bool) -> void:
	var icon := entry_icon(list,id)
	if RiftUiArt.tex(icon+"_hd")==null and RiftUiArt.tex(icon)==null:
		AbilityDisc.lock(self,at,_pixel,alpha)
		return
	RiftUiArt.icon(self,icon,at,size,Color(1,1,1,alpha),emphasis)
	if blocked: AbilityDisc.lock(self,at+AbilityDisc.LOCK_OFFSET,_pixel,alpha)

## The hub medallion: the mode's disc (a locked mode dimmed with the padlock)
## in its frame, and one gem per mode on the frame's lower rim, half of them
## to either side of its stud.
func _draw_hub(c: Vector2, wheel: ModeWheel, alpha: float) -> void:
	var mode := wheel.mode_id()
	var pulse: float = PULSE_FRAMES[clampi(int(wheel.switch_age/FRAME),0,PULSE_FRAMES.size()-1)]
	var grown := _grown(HUB_GROW)
	draw_circle(c,AbilityDisc.SIZE*0.5*grown,Color(FILL,FILL.a*alpha))
	AbilityDisc.draw(self,AbilityIcons.texture(MODE_DISC+mode,tool.element),c,_pixel,alpha*pulse,
		AbilityDisc.State.LOCKED if not wheel.locked_phase(mode).is_empty() else AbilityDisc.State.READY,false,0,grown)
	WheelChain.draw(self,WheelChain.HUB,c,_pixel,alpha,grown)
	var count := ModeWheel.MODES.size()
	@warning_ignore("integer_division")
	var left := count/2
	for index in range(count):
		var away := HUB_GEM_FIRST_DEG+(left-1-index)*HUB_GEM_STEP_DEG if index<left else -HUB_GEM_FIRST_DEG-(index-left)*HUB_GEM_STEP_DEG
		_gem(_at(c,HUB_STUD_DEG+away,HUB_GEM_RADIUS*grown),GEM_ACTIVE if index==wheel.mode else GEM_REST,index==wheel.mode,alpha)

## Name and second line of the chosen entry beside the pointer (while a
## stroke is drawn: its height and the keys that set and drop it).
func _draw_label(c: Vector2, wheel: ModeWheel, list: String, items: Array, chosen: int, rest_radius: float, alpha: float) -> void:
	var at := _at(c,POINTER_DEG,rest_radius+LABEL_GAP+WheelChain.SOCKET_RADIUS*(_grown(CHOSEN_GROW)-1.0))
	var bold := DuskrootTypography.SCREEN_BOLD
	if tool.using and tool.digging():
		_right(at,tool.digger.slope_text(),NAME_SIZE,Color(ACCENT,alpha),bold)
		_hint_keys(at+Vector2(0,SUB_DROP),[["wheel_entry_prev",DuskrootLocale.t("TOOL_DIG_SLOPE")],["wheel_layer_next",DuskrootLocale.t("HINT_WORD_CANCEL")]],alpha)
		return
	if _drawing():
		_right(at,_height_text(),NAME_SIZE,Color(ACCENT,alpha),bold)
		_hint_keys(at+Vector2(0,SUB_DROP),[["wheel_entry_prev",DuskrootLocale.t("TOOL_HEIGHT")],["wheel_layer_next",DuskrootLocale.t("HINT_WORD_CANCEL")]],alpha)
		return
	if items.is_empty():
		_right(at,DuskrootLocale.t(MODE_KEYS[wheel.mode_id()]),NAME_SIZE,Color(DIM,alpha),bold)
		return
	var id := str(items[chosen])
	var why: String = tool.dial.blocked(list,id)
	var title := RiftToolWheel.entry_name(list,id,tool.magic.cast_element())
	var sub := why
	if list==ModeWheel.TEMPLATE and not why.is_empty(): title = DuskrootLocale.t("WHEEL_UNKNOWN_SHAPE")
	elif why.is_empty() and list==ModeWheel.MATERIAL: sub = DuskrootLocale.t("WHEEL_STOCK") % _short(_stock(id))
	elif why.is_empty() and list==ModeWheel.WORK: sub = DuskrootLocale.t("WHEEL_SUB_"+id.to_upper())
	_right(at,title,NAME_SIZE,Color(DIM if not why.is_empty() else ACCENT,alpha),bold)
	if not sub.is_empty() and _open>0.0: _right(at+Vector2(0,SUB_DROP),sub,SUB_SIZE,Color(WARN if not why.is_empty() else IDLE,alpha*_open))

## What the player can build with of material `id`: memory plus feeding chests.
func _stock(id: String) -> int:
	if tool.world!=null and tool.world.builds!=null: return tool.world.builds.supply.available(tool.actor(),id)
	var memory := tool.matter()
	return memory.amount(id) if memory!=null else 0

func _height_text() -> String:
	var metres := tool.steps*TerrainEdits.STEP_METRES
	if tool.current_mode()==ModeWheel.SHAPE and not tool.swapping(): return "%s %s m" % [DuskrootLocale.t("TOOL_HEIGHT"),DuskrootLocale.decimal(metres,2,true)]
	return "%s −%s m" % [DuskrootLocale.t("WHEEL_DEPTH"),DuskrootLocale.decimal(metres,2)]

## Key hints ending at `at`: the icon of each action's input on the device
## in use (InputIcons), followed by its word.
func _hint_keys(at: Vector2, hints: Array, alpha: float) -> void:
	var x := at.x
	var texel := maxf(1.0,floorf(_pixel*0.5))/_pixel
	for index in range(hints.size()-1,-1,-1):
		var word := str(hints[index][1])
		if not word.is_empty():
			_right(Vector2(x,at.y),word,SUB_SIZE,Color(IDLE,alpha))
			x -= _width(word,SUB_SIZE)+KEY_WORD_GAP
		var inputs := InputIcons.action_inputs(str(hints[index][0]),tool.pad)
		var texture := InputIcons.texture(inputs[0]) if not inputs.is_empty() else null
		if texture!=null:
			var size := Vector2(texture.get_size())*texel
			draw_texture_rect(texture,Rect2(Vector2(x-size.x,at.y-size.y+KEY_DROP),size),false,Color(1,1,1,alpha))
			x -= size.x
		x -= KEY_GAP

## What the use button does now and cost / stock (warning colour when
## short); above it the names of all modes or layers after a switch, and the
## tool's message.
func _draw_status(c: Vector2, wheel: ModeWheel, list: String, alpha: float) -> void:
	var at := c+STATUS_OFFSET
	var bold := DuskrootTypography.SCREEN_BOLD
	var title := DuskrootLocale.t(MODE_KEYS[wheel.mode_id()])
	if not list.is_empty(): title += " · "+DuskrootLocale.t(LAYER_KEYS[list])
	_right(at-Vector2(0,TITLE_RISE),title,NAME_SIZE,Color(ACCENT,alpha),bold)
	var x := at.x
	for cost: Array in costs():
		var need := int(cost[1])
		var have := int(cost[2])
		var value := "%s / %s" % [_short(need),_short(have)] if need>0 else _short(have)
		_right(Vector2(x,at.y),value,STATUS_SIZE,Color(WARN if need>have else ACCENT,alpha),bold)
		x -= _width(value,STATUS_SIZE,bold)+AbilityDisc.SIZE*0.5+COST_ICON_GAP
		_material(str(cost[0]),Vector2(x,at.y-COST_ICON_RISE),alpha)
		x -= AbilityDisc.SIZE*0.5+COST_GAP
	_right(Vector2(x,at.y),status_line(),STATUS_SIZE,Color(IDLE,alpha))
	if wheel.hint_left>0.0 and not hint_in_bubble: _draw_hint(at-Vector2(0,HINT_RISE),wheel)
	if not tool.message.is_empty() and not message_in_bubble: _right(at-Vector2(0,MESSAGE_RISE),tool.message,STATUS_SIZE,WARN,bold)

## What the use button does with the current selection (it does not repeat
## the entry's label in fight mode).
func status_line() -> String:
	var wheel := tool.wheel
	if not wheel.locked().is_empty(): return DuskrootLocale.t("TOOL_LOCKED") % wheel.locked()
	if not tool.terrain_mode(): return ""
	if tool.digging():
		# Graben: its width and slope (rift-tool.md §4.2 row "Graben").
		return "%s · %s · %s" % [DuskrootLocale.t("TOOL_MODE_DIG"),tool.digger.width_text(),tool.digger.slope_text()]
	var template :=RiftToolWheel.entry_name(ModeWheel.TEMPLATE,tool.current_template())
	if not tool.dial.blocked(ModeWheel.TEMPLATE,tool.current_template()).is_empty(): template = DuskrootLocale.t("WHEEL_UNKNOWN_SHAPE")
	var status := ""
	if tool.current_mode()==ModeWheel.DISSOLVE:
		status = "%s · %s · %s" % [DuskrootLocale.t("TOOL_MODE_DISSOLVE"),template,_height_text()]
	elif tool.build=="":
		status = "%s · %s · %s" % [template,_height_text(),DuskrootLocale.t("TOOL_STYLE_"+tool.style.to_upper())]
	else:
		status = RiftTool.build_name(tool.build)
		if tool.build in RiftTool.LIDS: status += " · %s m" % DuskrootLocale.decimal((tool.steps-RiftTool.MIN_STEPS)*TerrainEdits.STEP_METRES,2,true)
	if tool.level_lock: status += " · "+DuskrootLocale.t("TOOL_LEVEL_TAG") % DuskrootLocale.decimal(float(tool.lock_level)*TerrainEdits.STEP_METRES,2,true)
	return status

## What the current action charges: [material, need, have] rows. A piece
## lists its materials; a stroke the chosen material (need known while drawing).
func costs() -> Array:
	var rows: Array = []
	if tool.current_mode()!=ModeWheel.SHAPE or not tool.wheel.locked().is_empty(): return rows
	if not tool.cost_preview.is_empty():
		for id: String in tool.cost_preview: rows.append([id,int(tool.cost_preview[id]),_stock(id)])
	elif tool.build=="" or tool.build in RiftTool.LIDS:
		var charged := tool.using and tool.need>0
		rows.append([tool.material,tool.need if charged else 0,tool.have if charged else _stock(tool.material)])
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
		var shade := 1.0 if modes or wheel.usable(id) else HINT_IDLE_ALPHA
		_right(Vector2(x,at.y),word,HINT_SIZE,Color(ACCENT if on else DIM,shade),font)
		x -= _width(word,HINT_SIZE,font)
		if index>0:
			_right(Vector2(x,at.y),HINT_SEPARATOR,HINT_SIZE,DIM)
			x -= _width(HINT_SEPARATOR,HINT_SIZE)
	_hint_keys(Vector2(x-KEY_GAP,at.y),[["wheel_mode_next" if modes else "wheel_layer_next",""]],1.0)

func _draw_flashes(at: Vector2) -> void:
	var row := 0
	for id: String in _flashes:
		var delta: int = _flashes[id][0]
		var alpha := clampf(float(_flashes[id][1])/(FLASH_SECONDS*FLASH_FADE),0.0,1.0)
		_right(at-Vector2(0,row*FLASH_ROW),"%s%d %s" % ["+" if delta>0 else "−",absi(delta),DuskrootLocale.t("MAT_"+id.to_upper())],STATUS_SIZE,
			Color(GAIN if delta>0 else WARN,alpha),DuskrootTypography.SCREEN_BOLD)
		row += 1

## The full matter list (G / pad L3 held): icon and amount per known
## material in columns, the building material marked. `corner` is its lower
## right corner.
func _draw_matter(corner: Vector2) -> void:
	var memory := tool.matter()
	if memory==null or memory.known.is_empty(): return
	var ids: Array[String] = []
	for id: String in MaterialRegistry.IDS:
		if memory.knows(id): ids.append(id)
	var size := Vector2(ceili(ids.size()/float(LIST_ROWS))*LIST_COLUMN+LIST_FRAME.x,mini(ids.size(),LIST_ROWS)*LIST_ROW+LIST_FRAME.y)
	var origin := (corner-size).max(Vector2(SCREEN_PAD,SCREEN_PAD))
	RiftUiArt.frame(self,"panel",Rect2(origin,size))
	for index in range(ids.size()):
		var id := ids[index]
		@warning_ignore("integer_division")
		var row := origin+LIST_PAD+Vector2((index/LIST_ROWS)*LIST_COLUMN,(index%LIST_ROWS)*LIST_ROW)
		var selected := id==tool.material
		var amount := memory.amount(id)
		if selected: draw_style_box(RiftUiArt.box("row_highlight"),Rect2(row-LIST_MARK_INSET,Vector2(LIST_COLUMN-LIST_FRAME.x,LIST_ROW)))
		_material(id,row+LIST_ICON_AT,1.0 if amount>0 else LIST_EMPTY_ALPHA)
		_text(row+LIST_TEXT_AT,_short(amount),HORIZONTAL_ALIGNMENT_LEFT,0,SUB_SIZE,ACCENT if selected else (IDLE if amount>0 else DIM))

## Material `id` centred on `at`: its 48 px disc, or the small icon of one
## without a disc.
func _material(id: String, at: Vector2, alpha: float) -> void:
	var picture := AbilityIcons.texture(RiftUiArt.ingredient(id))
	if picture!=null: AbilityDisc.draw(self,picture,at,_pixel,alpha)
	else: RiftUiArt.icon(self,RiftUiArt.ingredient(id),at,TAB_ICON,Color(1,1,1,alpha))

## Amounts over 9999 as "12k" (the cells are narrow).
static func _short(value: int) -> String:
	return DuskrootLocale.short_count(value,DuskrootLocale.SHORT_COUNT_WIDE)
