class_name ChestPanel
extends ArtefactPanel
## Chest panel (A4, alpha-plan §7.1; layout user 2026-09-27): the rune
## casket opens beside the chest (its lid in hard frames, the chest in the
## world opens with it). The casket is cut from casket_open: the open lid on
## top, a grid of cells in the box (what the chest holds), the box front
## below with a recessed strip of the player's matter (3 + 3 between the
## corner fittings and the clasp). Amounts only: click / A in the strip stores 1, in the grid
## takes 1; Shift-click / X moves 10, holding keeps moving (MOVE_RATE per
## second); the wheel scrolls grid or strip. Numbers count, moves burst.
## A4.5 quick-store (alpha-plan §15, user 2026-09-28): two sockets on the
## lid store everything but QUICK_KEEP of every material, into this chest
## (left) or into the chests nearby on the plot (right, StructureAuthority
## "stash"); hovering names them above the lid, a store shows its total.

const OPEN := "casket_open"
const CLOSED := "casket_closed"
## Casket cut (HD texels of casket_open): widened at WIDEN_AT columns by
## WIDEN each, lid rows [0, LID_END), one interior row RAIL repeated for the
## grid (the central strap STRAP cleared), box rows from BOX_START on; the
## front planks start at FRONT_START.
const WIDEN_AT := [44,92]
const WIDEN := 40
const LID_END := 64
const RAIL := 66
const STRAP := Vector2i(63,73)
const BOX_START := 70
const FRONT_START := 76
## The front grows by repeating its plank row FRONT_ROW, so that the strip
## holds whole discs.
const FRONT_ROW := 82
const FRONT_EXTRA := 10
const INTERIOR := Color8(22,35,62)
## Grid: chest contents, a cell per 48 px material disc with its amount
## below (layout B of the mockup, user 2026-10-11).
const COLUMNS := 6
const ROWS := 2
const CELL := Vector2(26,32)
const GRID_TOP := 2.0
## Where a cell's disc and its amount sit.
const DISC_Y := 13.0
const AMOUNT_RISE := 1.0
## Strip: the player's matter, two halves around the clasp.
const STRIP_CELL := Vector2(26,32)
const STRIP_PER_HALF := 3
const STRIP_Y := 25.0
const CLASP_HALF := 13.0
const MOVE_RATE := 5.0
## Quick-store: what stays in the memory, the socket centres on the lid's
## top board (panel units), their half size, and the caption baseline: just
## above the lid, since the lid's middle carries the clasp gem and strap.
const QUICK_KEEP := 20
const STORE_KEEP := Vector2(40,9)
const STORE_NEAR := Vector2(96+2*WIDEN,9)
const SOCKET := 7.0
const CAPTION_Y := -4.0
const NOTE_SECONDS := 1.6

var chest_id := ""
var _scroll_grid := 0
var _scroll_strip := 0
var _held := {}
var _held_time := 0.0
## Result of the last quick-store (shown in the lid) and its time left.
var _note := ""
var _note_time := 0.0
static var _casket: Texture2D
static var _casket_glow: Texture2D

func open(id: String) -> void:
	chest_id = id
	var chest := _chest()
	if chest.is_empty(): return
	var column: Vector2i = chest.column
	open_at(Vector3((column.x+0.5)*TerrainEdits.COLUMN_METRES,int(chest.level)*TerrainEdits.STEP_METRES+0.5,(column.y+0.5)*TerrainEdits.COLUMN_METRES))

func _opened() -> void:
	_scroll_grid = 0
	_scroll_strip = 0
	_held = {}
	_note = ""
	_note_time = 0.0
	_lid(true)

func _finish_close() -> void:
	_lid(false)
	super._finish_close()

## The world chest's lid swings with the panel (stepped).
func _lid(open_it: bool) -> void:
	var view: StructurePresenter = app.world_root.structure_view if app.world_root is GeneratedWorld else null
	var node := view.chest_node(chest_id) if view!=null else null
	if node!=null and node.has_node("Lid"):
		StructurePresenter.swing(node.get_node("Lid"),-1.1 if open_it else 0.0)
		if app.audio!=null: app.audio.play(&"sfx_bld_chest_open" if open_it else &"sfx_bld_chest_close",node.global_position)

func _chest() -> Dictionary:
	if app==null or app.world_root==null or not app.world_root is GeneratedWorld: return {}
	var value: Dictionary = app.world_root.structures.piece(chest_id)
	return value if not value.is_empty() and value.kind=="chest" else {}

func _still_valid() -> bool:
	return not _chest().is_empty()

# --- The cut casket -------------------------------------------------------------------

## The open casket with its grid box, built once from casket_open.
static func casket() -> Texture2D:
	if _casket!=null: return _casket
	var source := art(OPEN)
	if source==null: return null
	var image := source.get_image()
	if image.is_compressed(): image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	for column: int in [WIDEN_AT[1],WIDEN_AT[0]]: image = _widen(image,column,WIDEN)
	var width := image.get_width()
	var middle := int(ROWS*CELL.y+GRID_TOP*2.0)
	var box := image.get_height()-BOX_START
	var result := Image.create(width,LID_END+middle+box+FRONT_EXTRA,false,Image.FORMAT_RGBA8)
	result.blit_rect(image,Rect2i(0,0,width,LID_END),Vector2i.ZERO)
	var rail := image.get_region(Rect2i(0,RAIL,width,1))
	# The central strap does not run through the grid.
	for x in range(STRAP.x+WIDEN,STRAP.y+WIDEN+1): rail.set_pixel(x,0,INTERIOR)
	for y in range(middle): result.blit_rect(rail,Rect2i(0,0,width,1),Vector2i(0,LID_END+y))
	var upper := FRONT_ROW-BOX_START
	result.blit_rect(image,Rect2i(0,BOX_START,width,upper),Vector2i(0,LID_END+middle))
	for y in range(FRONT_EXTRA): result.blit_rect(image,Rect2i(0,FRONT_ROW,width,1),Vector2i(0,LID_END+middle+upper+y))
	result.blit_rect(image,Rect2i(0,FRONT_ROW,width,box-upper),Vector2i(0,LID_END+middle+upper+FRONT_EXTRA))
	_casket = ImageTexture.create_from_image(result)
	_casket_glow = RiftUiArt.glowing(_casket)
	return _casket

## Repeats pixel column `column` `extra` times (the planks run across, so
## the casket simply grows wider).
static func _widen(image: Image, column: int, extra: int) -> Image:
	var height := image.get_height()
	var result := Image.create(image.get_width()+extra,height,false,Image.FORMAT_RGBA8)
	result.blit_rect(image,Rect2i(0,0,column,height),Vector2i.ZERO)
	var slice := image.get_region(Rect2i(column,0,1,height))
	for i in range(extra): result.blit_rect(slice,Rect2i(0,0,1,height),Vector2i(column+i,0))
	result.blit_rect(image,Rect2i(column,0,image.get_width()-column,height),Vector2i(column+extra,0))
	return result

func _panel_size() -> Vector2:
	var texture := casket()
	return Vector2(texture.get_size()) if texture!=null else Vector2(164,174)

func _grid_origin() -> Vector2:
	return Vector2(floorf((_panel_size().x-COLUMNS*CELL.x)*0.5),LID_END+GRID_TOP)

## Top-left of the two strip halves on the front (either side of the clasp).
func _strip_halves() -> Array[Vector2]:
	var extent := _panel_size()
	var front := extent.y-(art_size(OPEN).y-FRONT_START)-FRONT_EXTRA
	var width := STRIP_PER_HALF*STRIP_CELL.x
	var centre := extent.x*0.5
	var top := front+STRIP_Y-STRIP_CELL.y*0.5
	return [Vector2(floorf(centre-CLASP_HALF-width),top),Vector2(floorf(centre+CLASP_HALF),top)]

# --- Drawing ------------------------------------------------------------------------

func _memory_ids() -> Array[String]:
	var result: Array[String] = []
	var memory: MatterMemory = app.session.world.player_matter(app.session.actor_id)
	if memory==null: return result
	for id: String in MaterialRegistry.IDS:
		if memory.knows(id) and memory.amount(id)>0: result.append(id)
	return result

func _chest_ids(chest: Dictionary) -> Array[String]:
	var result: Array[String] = []
	for id: String in MaterialRegistry.IDS:
		if int(chest.data.matter.get(id,0))>0: result.append(id)
	return result

func _draw_panel(_at: Vector2) -> void:
	var chest := _chest()
	if chest.is_empty() or casket()==null: return
	var extent := _panel_size()
	# The lid: closed for the first transition frames, then open.
	if _frame<2 and not _closing:
		draw_art(CLOSED,Vector2(floorf((extent.x-art_size(CLOSED).x)*0.5),extent.y-art_size(CLOSED).y))
		return
	draw_texture(_casket_glow,-Vector2.ONE*RiftUiArt.GLOW_PAD)
	var stored: Dictionary = chest.data.matter
	_draw_grid(_chest_ids(chest),func(id: String) -> int: return int(stored.get(id,0)))
	var memory: MatterMemory = app.session.world.player_matter(app.session.actor_id)
	_draw_strip(_memory_ids(),func(id: String) -> int: return memory.amount(id) if memory!=null else 0)
	_draw_quick_store(extent)

## The two quick-store sockets and their caption (or the last result).
func _draw_quick_store(extent: Vector2) -> void:
	var keep := target("stash",Rect2(STORE_KEEP-Vector2(SOCKET,SOCKET),Vector2(SOCKET,SOCKET)*2.0),{"nearby":false})
	var near := target("stash",Rect2(STORE_NEAR-Vector2(SOCKET,SOCKET),Vector2(SOCKET,SOCKET)*2.0),{"nearby":true})
	icon("act_store_keep",STORE_KEEP,11.0,hovered(keep))
	icon("act_store_near",STORE_NEAR,11.0,hovered(near))
	var caption := _note
	if hovered(keep): caption = DuskrootLocale.t("CHEST_STORE_KEEP") % QUICK_KEEP
	elif hovered(near): caption = DuskrootLocale.t("CHEST_STORE_NEAR") % QUICK_KEEP
	if not caption.is_empty(): text(Vector2(0,CAPTION_Y),caption,HORIZONTAL_ALIGNMENT_CENTER,extent.x,7,ACCENT,true)

func _draw_grid(ids: Array[String], amount: Callable) -> void:
	var origin := _grid_origin()
	var start := _scroll_grid*COLUMNS
	# All cells first: a wide number may reach over its cell's rim and must
	# not be painted over by the next cell.
	for slot in range(COLUMNS*ROWS):
		recess(Rect2(origin+Vector2((slot%COLUMNS)*CELL.x,(slot/COLUMNS)*CELL.y)+Vector2(1,1),CELL-Vector2(2,2)))
	for slot in range(COLUMNS*ROWS):
		var at := origin+Vector2((slot%COLUMNS)*CELL.x,(slot/COLUMNS)*CELL.y)
		var rect := Rect2(at+Vector2(1,1),CELL-Vector2(2,2))
		var index := start+slot
		if index>=ids.size(): continue
		var id := ids[index]
		var entry := target("take",rect,{"id":id})
		icon("mat_"+id,at+Vector2(CELL.x*0.5,DISC_Y),11.0,hovered(entry))
		text(at+Vector2(0,CELL.y-AMOUNT_RISE),_short(counted("take"+id,amount.call(id))),HORIZONTAL_ALIGNMENT_CENTER,CELL.x,6.5,ACCENT if hovered(entry) else IDLE)
	var side := origin.x+COLUMNS*CELL.x+1
	if ids.size()>start+COLUMNS*ROWS: arrow(Vector2(side+3,origin.y+ROWS*CELL.y-6),Vector2.DOWN)
	if _scroll_grid>0: arrow(Vector2(side+3,origin.y+6),Vector2.UP)

func _draw_strip(ids: Array[String], amount: Callable) -> void:
	var halves := _strip_halves()
	var start := _scroll_strip*STRIP_PER_HALF
	# The grooves cut into the planks, both before any content.
	for origin: Vector2 in halves: recess(Rect2(origin-Vector2(2,2),Vector2(STRIP_PER_HALF*STRIP_CELL.x+4,STRIP_CELL.y+4)),RECESS_WOOD)
	for half in range(2):
		var origin: Vector2 = halves[half]
		for slot in range(STRIP_PER_HALF):
			var index := start+half*STRIP_PER_HALF+slot
			if index>=ids.size(): continue
			var at := origin+Vector2(slot*STRIP_CELL.x,0)
			var rect := Rect2(at,STRIP_CELL)
			var id := ids[index]
			var entry := target("store",rect,{"id":id})
			icon("mat_"+id,at+Vector2(STRIP_CELL.x*0.5,DISC_Y),9.0,hovered(entry))
			text(at+Vector2(0,STRIP_CELL.y-AMOUNT_RISE),_short(counted("store"+id,amount.call(id))),HORIZONTAL_ALIGNMENT_CENTER,STRIP_CELL.x,6.5,ACCENT if hovered(entry) else IDLE)
	var right: Vector2 = halves[1]
	if ids.size()>start+STRIP_PER_HALF*2: arrow(right+Vector2(STRIP_PER_HALF*STRIP_CELL.x+4,STRIP_CELL.y*0.5),Vector2.RIGHT)
	if _scroll_strip>0:
		var left: Vector2 = halves[0]
		arrow(left+Vector2(-5,STRIP_CELL.y*0.5),Vector2.LEFT)

static func _short(value: int) -> String:
	return str(value) if value<1000 else "%dk" % (value/1000)

# --- Moving matter --------------------------------------------------------------------

func _sound_prefix() -> String: return "sfx_ui_chest"

func _activate(entry: Dictionary) -> void:
	if entry.kind=="stash":
		_stash(entry)
		return
	_move(entry,10 if Input.is_key_pressed(KEY_SHIFT) else 1)
	_held = entry
	_held_time = 1.0/MOVE_RATE*2.0

## Quick-store: everything but QUICK_KEEP of each material into chests.
func _stash(entry: Dictionary) -> void:
	if app.base==null: return
	var result: Dictionary = app.base.submit("stash",{"id":chest_id,"keep":QUICK_KEEP,"nearby":bool(entry.nearby)})
	sfx(&"sfx_ui_quick_store" if result.ok else &"sfx_ui_error")
	if not result.ok:
		_note = DuskrootLocale.t("CHEST_STORE_NOTHING") % QUICK_KEEP
	else:
		var total := 0
		for id: String in result.moved: total += int(result.moved[id])
		_note = DuskrootLocale.t("CHEST_STORED") % [total,(result.chests as Array).size()]
		burst((entry.rect as Rect2).get_center(),12,["mote_spark","mote_bronze"])
	_note_time = NOTE_SECONDS

func _move(entry: Dictionary, count: int) -> bool:
	if app.base==null or not entry.has("id"): return false
	var amount := count if entry.kind=="store" else -count
	var result: Dictionary = app.base.submit("chest",{"id":chest_id,"material":entry.id,"amount":amount})
	if result.ok:
		burst((entry.rect as Rect2).get_center(),6,["mote_spark","mote_bronze"])
		sfx(&"sfx_ui_store" if amount>0 else &"sfx_ui_take")
	return result.ok

func _input(event: InputEvent) -> void:
	if visible and not _closing and event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_X:
		if focus>=0 and focus<_targets.size():
			if _targets[focus].kind=="stash": _stash(_targets[focus])
			else: _move(_targets[focus],10)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed: _held = {}
	if event is InputEventJoypadButton and event.button_index==JOY_BUTTON_A and not event.pressed: _held = {}
	super._input(event)

func _process(delta: float) -> void:
	if _note_time>0.0:
		_note_time -= delta
		if _note_time<=0.0: _note = ""
	if not _held.is_empty() and visible:
		_held_time -= delta
		if _held_time<=0.0:
			_held_time += 1.0/MOVE_RATE
			if not _move(_held,1): _held = {}
	super._process(delta)

func _scroll(direction: int) -> void:
	var mouse := _to_panel(get_viewport().get_mouse_position())
	if mouse.y<_grid_origin().y+ROWS*CELL.y+4:
		_scroll_grid = clampi(_scroll_grid+direction,0,maxi(0,ceili(_chest_ids(_chest()).size()/float(COLUMNS))-ROWS))
	else:
		_scroll_strip = clampi(_scroll_strip+direction,0,maxi(0,ceili(_memory_ids().size()/float(STRIP_PER_HALF))-2))
