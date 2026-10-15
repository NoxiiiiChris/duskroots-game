class_name ChestPanel
extends ArtefactPanel
## Chest panel (A4, alpha-plan §7.1; layout user 2026-09-27, casket user
## 2026-10-11): the rune casket opens beside the chest (its lid in hard
## frames, the chest in the world opens with it). The casket is stacked from
## the segments of `assets/runtime/ui/chest/v1` (tools/ability_icons/
## chest_parts.py): the open lid on top, a row of compartments per row of the
## chest (what it holds, a 48 px material disc each), the front wall below
## with two grooves of the player's matter (3 + 3 beside the clasp).
## Amounts only: click / A in the grooves stores 1, in the grid
## takes 1; Shift-click / X moves 10, holding keeps moving (MOVE_RATE per
## second); the wheel scrolls grid or strip. Numbers count, moves burst.
## A4.5 quick-store (alpha-plan §15, user 2026-09-28): two sockets on the
## lid store everything but QUICK_KEEP of every material, into this chest
## (left) or into the chests nearby on the plot (right, StructureAuthority
## "stash"); hovering names them above the lid, a store shows its total.

const FOLDER := "res://assets/runtime/ui/chest/v1/"
const LID := "lid"
const ROW := "row"
const FRONT := "front"
const CLOSED := "closed"
## Rows of compartments: of a chest that names none, and the most a casket
## is stacked for (a chest's "rows"; upgrades are a later package).
const ROWS := 2
const MAX_ROWS := 6
## Grid: the compartments drawn in a row segment (panel units): the first
## one's centre, the step to the next, a compartment's size.
const COLUMNS := 6
const GRID_FIRST := 46.8
const GRID_STEP := 30.6
const CELL := Vector2(28,26)
## Where a compartment's disc and the baseline of its amount sit in its row.
const DISC_Y := 14.0
const AMOUNT_Y := 29.0
## Strip: the player's matter in the front wall's two grooves: the first
## centre of each half, the step, a compartment's size, the centre's and the
## amount's height in the front segment.
const STRIP_PER_HALF := 3
const STRIP_FIRST := [40.2,153.4]
const STRIP_STEP := 26.5
const STRIP_CELL := Vector2(25,26)
const STRIP_Y := 27.0
const STRIP_AMOUNT_Y := 42.0
## The scroll arrows stand right of the last compartment.
const ARROW_GAP := 4.0
const MOVE_RATE := 5.0
## Quick-store: what stays in the memory, the socket centres on the lid's
## top board (panel units), their half size, and the caption baseline: just
## above the lid.
const QUICK_KEEP := 20
const STORE_KEEP := Vector2(81,14)
const STORE_NEAR := Vector2(165.5,14)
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
static var _parts: Dictionary = {}
## Rows -> [casket, casket with its glow].
static var _caskets: Dictionary = {}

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

# --- The stacked casket ---------------------------------------------------------------

## Segment `name` of the casket, or null (a missing one fails closed).
static func part(name: String) -> Texture2D:
	if not _parts.has(name):
		var path := FOLDER+name+".png"
		_parts[name] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _parts[name]

## The rows of compartments chest `chest` shows.
static func rows_of(chest: Dictionary) -> int:
	var data: Dictionary = chest.get("data",{})
	return clampi(int(data.get("rows",ROWS)),1,MAX_ROWS)

## The open casket with `rows` rows of compartments, stacked once from its
## segments: [casket, casket with its glow]; empty when a segment is missing.
static func casket(rows: int) -> Array:
	if _caskets.has(rows): return _caskets[rows]
	var images: Array[Image] = []
	for name: String in [LID,ROW,FRONT]:
		var texture := part(name)
		var image := texture.get_image() if texture!=null else null
		if image==null:
			_caskets[rows] = []
			return []
		if image.is_compressed(): image.decompress()
		image.convert(Image.FORMAT_RGBA8)
		images.append(image)
	var width := images[0].get_width()
	var result := Image.create(width,images[0].get_height()+rows*images[1].get_height()+images[2].get_height(),false,Image.FORMAT_RGBA8)
	var y := 0
	for index in range(rows+2):
		var segment := images[0 if index==0 else (2 if index==rows+1 else 1)]
		result.blit_rect(segment,Rect2i(Vector2i.ZERO,segment.get_size()),Vector2i(0,y))
		y += segment.get_height()
	var whole := ImageTexture.create_from_image(result)
	_caskets[rows] = [whole,RiftUiArt.glowing(whole)]
	return _caskets[rows]

func _rows() -> int:
	return rows_of(_chest())

func _panel_size() -> Vector2:
	var built := casket(_rows())
	return Vector2((built[0] as Texture2D).get_size()) if not built.is_empty() else Vector2(247,185)

func _segment_height(name: String) -> float:
	var texture := part(name)
	return float(texture.get_height()) if texture!=null else 0.0

## Top of the first row of compartments, and of the front wall.
func _grid_top() -> float:
	return _segment_height(LID)

func _front_top() -> float:
	return _grid_top()+_rows()*_segment_height(ROW)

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
	var built := casket(_rows())
	if chest.is_empty() or built.is_empty(): return
	var extent := _panel_size()
	# The lid: closed for the first transition frames, then open.
	if _frame<2 and not _closing and part(CLOSED)!=null:
		var closed := part(CLOSED)
		draw_texture(closed,Vector2(floorf((extent.x-closed.get_width())*0.5),extent.y-closed.get_height()))
		return
	draw_texture(built[1],-Vector2.ONE*RiftUiArt.GLOW_PAD)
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
	var rows := _rows()
	var pitch := _segment_height(ROW)
	var start := _scroll_grid*COLUMNS
	for slot in range(COLUMNS*rows):
		var index := start+slot
		if index>=ids.size(): break
		@warning_ignore("integer_division")
		var top := _grid_top()+(slot/COLUMNS)*pitch
		var centre := Vector2(GRID_FIRST+(slot%COLUMNS)*GRID_STEP,top+DISC_Y)
		var id := ids[index]
		var entry := target("take",Rect2(centre-CELL*0.5,CELL),{"id":id})
		icon("mat_"+id,centre,11.0,hovered(entry))
		text(Vector2(centre.x-CELL.x*0.5,top+AMOUNT_Y),_short(counted("take"+id,amount.call(id))),HORIZONTAL_ALIGNMENT_CENTER,CELL.x,6.5,ACCENT if hovered(entry) else IDLE)
	var side := GRID_FIRST+(COLUMNS-1)*GRID_STEP+CELL.x*0.5+ARROW_GAP
	if ids.size()>start+COLUMNS*rows: arrow(Vector2(side,_front_top()-6),Vector2.DOWN)
	if _scroll_grid>0: arrow(Vector2(side,_grid_top()+6),Vector2.UP)

func _draw_strip(ids: Array[String], amount: Callable) -> void:
	var front := _front_top()
	var start := _scroll_strip*STRIP_PER_HALF
	for half in range(2):
		for slot in range(STRIP_PER_HALF):
			var index := start+half*STRIP_PER_HALF+slot
			if index>=ids.size(): continue
			var centre := Vector2(float(STRIP_FIRST[half])+slot*STRIP_STEP,front+STRIP_Y)
			var id := ids[index]
			var entry := target("store",Rect2(centre-STRIP_CELL*0.5,STRIP_CELL),{"id":id})
			icon("mat_"+id,centre,9.0,hovered(entry))
			text(Vector2(centre.x-STRIP_CELL.x*0.5,front+STRIP_AMOUNT_Y),_short(counted("store"+id,amount.call(id))),HORIZONTAL_ALIGNMENT_CENTER,STRIP_CELL.x,6.5,ACCENT if hovered(entry) else IDLE)
	var edge := STRIP_CELL.x*0.5+ARROW_GAP
	if ids.size()>start+STRIP_PER_HALF*2: arrow(Vector2(float(STRIP_FIRST[1])+(STRIP_PER_HALF-1)*STRIP_STEP+edge,front+STRIP_Y),Vector2.RIGHT)
	if _scroll_strip>0: arrow(Vector2(float(STRIP_FIRST[0])-edge,front+STRIP_Y),Vector2.LEFT)

static func _short(value: int) -> String:
	return DuskrootLocale.short_count(value)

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
		var chests := (result.chests as Array).size()
		_note = DuskrootLocale.t("CHEST_STORED_ONE") % total if chests==1 else DuskrootLocale.t("CHEST_STORED") % [total,chests]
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
	if mouse.y<_front_top():
		_scroll_grid = clampi(_scroll_grid+direction,0,maxi(0,ceili(_chest_ids(_chest()).size()/float(COLUMNS))-_rows()))
	else:
		_scroll_strip = clampi(_scroll_strip+direction,0,maxi(0,ceili(_memory_ids().size()/float(STRIP_PER_HALF))-2))
