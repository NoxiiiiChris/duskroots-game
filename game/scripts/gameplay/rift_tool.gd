class_name RiftTool
extends Node3D
## The rift tool (A2, alpha-plan §4.1, revised with the user 2026-09-25): one
## tool whose mode, work, template, material and piece are chosen on the mode
## wheel (A4.8 part 6, §4.2: `wheel`, ModeWheel). In Shape and Dissolve the focus crystal floats
## centred over the selected 0.5 m cell (A4.5, user 2026-09-28: not on the
## pointer). Holding the use button draws a
## lasso on that grid; on release the drawn cells (a closed loop also fills its
## inside) are brought to a flat target level: the ground height where the
## stroke started plus N steps of 0.25 m (Shape only fills up to it, Dissolve
## only cuts down to it). Templates from the wheel change what the stroke
## makes: free, stairs, ramp, level (both directions), wall, pillar, swap
## (A4.5). Fight
## swings a stepped element slash that replaces the punch. Magic (A6) and
## Bind (A7) are locked. Every change is a TerrainEditAuthority intent;
## Dissolve and Fight cost rift energy; building costs material (A3).
## Matter memory (A3, alpha-plan §5.1): dissolving credits the materials of
## the removed steps, props and remnants (click or lasso) to the player's
## MatterMemory; Shape builds the selected material (the wheel's layer) and
## builds as much as there is. Wall, Pillar, Stairs and Ramp are discovered
## by drawing them freehand (or from a rift remnant).
## Mouse: LMB use, [ ] (and the wheel while drawing) height, H soft/hard,
## F fusion; the wheel's own keys are listed in RiftToolWheel. Controller:
## RT use, LB held + d-pad up/down height, right stick aims, Back fusion
## (held: the A4.5 grid). A started
## stroke is cancelled with RMB, Esc or pad B (A4).
## A4 layer "Bauten" (Shape): the rift core, door, window and
## chest are placed with a click (a ghost at the cursor; R / pad LB rotates),
## fences are drawn as a line, plates and roofs as a lasso lid on the level
## where the stroke starts (flat, stepped gable, stepped hip). Dissolve
## removes a clicked piece, a clicked plate's whole group, or an echo. All
## of it goes through the StructureAuthority (world.submit_structure).
## A4.5 higher levels (alpha-plan §7.2): the cursor ray meets terrain and
## plates (what the housing cutaway hides is passed through); a stroke starts
## on the surface it hit and every column is routed to what stands there:
## terrain columns go to the TerrainEditAuthority, plate columns build new
## plates on top ("plates") or dissolve plate steps ("cut"). Pieces stand on
## the aimed surface. Q / pad R3 locks the current level (a gold plane): the
## cursor stays on it, strokes continue over gaps as plates in the air, and
## ending a stroke keeps the lock. Dissolve takes plate steps like terrain;
## Shift / pad LB held takes a plate's whole group.
## A4.5 QOL (alpha-plan §15): every tool action is one undo step (WorldUndo):
## Ctrl+Z / Ctrl+Y (macOS also Cmd), pad LB held + d-pad left/right. Pad LB
## alone rotates a piece on release, unless it was held for a chord.
## Pipette: middle click / pad LB held + Y takes over what the cursor shows.
## N / pad Back held shows a 0.5 m grid around the cursor; out of reach the
## focus crystal turns grey and a ring shows the reach (RiftToolPreview).
## A4.8 tunnels: the third work Graben digs corridors and chambers into the
## ground (RiftToolDig); the size keys set its width, the mouse wheel its
## slope while dragging.

signal changed

## Stroke templates (the wheel's layer Vorlage).
## "swap" (A4.5 QOL, Shape only): the stroke turns the top N steps of the
## columns and plates under it into the chosen material in place.
const TEMPLATES := ["free","stairs","ramp","level","wall","pillar","swap"]
## A4 Bauten (the wheel's layer, Shape) and how each one is drawn.
const BUILDS := ["core","door","window","fence","chest","plate","roof_gable","roof_hip","stairs","ladder"]
const PIECES := ["core","door","window","chest","stairs","ladder"]
## Stairs and ladders find their own height (A4.5); the ladder waits for
## the Rifthollow climb clip (fails closed until the user approves it).
const RISING := ["stairs","ladder"]
## A4.5 furnishing (the wheel's layer Einrichten, own plot only).
const FURNISH := StructureLayer.FURNITURE
const CLIMB_READY := true
const LIDS := ["plate","roof_gable","roof_hip"]
## Roof forms: not built underground (user 2026-10-09; a flat plate is).
const ROOFS := ["roof_gable","roof_hip"]
const MIN_STEPS := 1
const MAX_STEPS := 16
const MAX_CELLS := TerrainEditAuthority.MAX_AREA
## Controller reticle radius (metres) around the player.
const PAD_REACH := 7.0
const PAD_DEADZONE := 0.2
## A full rift-energy pool dissolves about 150 column steps or lands about
## 80 slashes; it refills in 60 s (PlayerVitalsState).
const DISSOLVE_STEPS_PER_POOL := MaterialRegistry.DISSOLVE_STEPS_PER_POOL
## A dissolved prop or remnant costs the energy of this many column steps.
const PROP_ENERGY_STEPS := 4
## Shape discovery rules (user decision 2026-09-26).
const WALL_MIN_CELLS := 6
const WALL_MIN_STEPS := 4
const PILLAR_MIN_STEPS := 8
const STAIRS_BUILDS := 3
const RAMP_BUILDS := 4
const MESSAGE_SECONDS := 1.6
## Height (m) the crystal floats above the surface of the selected cell.
const FOCUS_HOVER := 0.9
## Metres a terrain hit is pushed into the ground to pick its column.
const AIM_INSET := 0.06

var app: Node
var world: GeneratedWorld
var template := 0
var style := "hard"
## Selected building material.
var material := "earth"
## Preview: material steps the current stroke needs vs has (A3).
var need := 0
var have := 0
## Ancient lore card (A3 teaser): {ancient, line, time}; empty = hidden.
var lore_card := {}
const LORE_SECONDS := 7.0
var steps := 2
var using := false
var target_point := Vector3.ZERO
var target_column: Variant = null
## The stroke: grid cells in drawing order and the ground level it started at.
var path: Array[Vector2i] = []
var base_level := 0
var element := ""
var message := ""
var last_result: Dictionary = {}
var _message_time := 0.0
var _serial := 0
## The stroke, aim, matter and fight parts of the tool (split in A4.5).
var strokes := RiftToolStroke.new()
var aimer := RiftToolAim.new()
var ledger := RiftToolMatter.new()
var fight := RiftToolFight.new()
var magic := RiftToolMagic.new()
var digger := RiftToolDig.new()
var pipette := RiftToolPick.new()
## The mode wheel: its input and facts (`dial`) and its selection (`wheel`).
var dial := RiftToolWheel.new()
var wheel: ModeWheel = dial.state
var pad := false
var focus: Node3D
var beam: MeshInstance3D
## Stroke ghosts, level lock plane, grid and reach ring (RiftToolPreview).
var ghosts: RiftToolPreview
## A4: the chosen Bauten entry ("" = terrain templates), its rotation, the
## structure under the cursor ({piece: id} / {plate: key, group}), the
## surface level there, and the cost of what the cursor or stroke would build.
var build := ""
var build_rot := 0
var target_structure := {}
## The piece or plate under the cursor in any mode ({piece} / {plate, group}; pipette).
var pointed := {}
var target_level := 0
var cost_preview := {}
var removing := {}
## A4.5 level lock: on, and the locked surface step.
var level_lock := false
var lock_level := 0
## A4.5 QOL: the 0.5 m grid is shown (N / pad Back held GRID_HOLD s; a
## short Back opens the fusion panel), the cursor is out of reach.
var grid_on := false
const GRID_HOLD := 0.5
## Pad Back held this long opens the Rissgeflecht (user 2026-10-15).
const RIFTWEAVE_HOLD := 1.2
var _back_time := -1.0
var _back_fired := false
var _far := false
## The pad reticle drops onto the highest surface below this height (m)
## over the player's feet: the floor or roof they stand on, not the one above.
const PAD_HEAD := 1.9
## Pad LB was held for a chord (undo/redo, a stroke): no rotation on release.
var _chorded := false
## Game-time clock of the crystal's bob and spin (frame-exact under a fixed
## frame rate, e.g. promo captures; wall-clock time would stutter there).
var _clock := 0.0

func configure(owner_app: Node) -> void:
	app = owner_app
	strokes.tool = self
	aimer.tool = self
	ledger.tool = self
	fight.tool = self
	magic.tool = self
	digger.tool = self
	_veto_sprint()
	pipette.tool = self
	dial.tool = self
	world = app.world_root
	top_level = true
	world.authority.cost_check = ledger.charge
	world.undo.matter_of = func(actor: String) -> Dictionary:
		var memory: MatterMemory = app.session.world.player_matter(actor)
		return memory.amounts if memory!=null else {}
	world.undo.energy_of = func(actor: String) -> float:
		var vitals: PlayerVitalsState = app.session.world.player_vitals(actor)
		return vitals.rift_energy if vitals!=null else 0.0
	world.undo.settle = func(actor: String, matter: Dictionary, energy: float) -> String:
		return app.session.world.settle_undo(actor,matter,energy)
	element = str(app.player.element)
	focus = RiftFx.make_focus(element)
	focus.top_level = true
	add_child(focus)
	beam = RiftFx.make_beam(element)
	beam.top_level = true
	beam.hide()
	add_child(beam)
	ghosts = RiftToolPreview.new()
	ghosts.name = "Ghosts"
	add_child(ghosts)
	ghosts.configure(self)
	dial.sync()

## A fresh local intent id of `kind` (tool, build, swap, undo).
func intent_id(kind: String) -> String:
	_serial += 1
	return "%s:%s:%d:%d" % [actor(),kind,Time.get_ticks_msec(),_serial]

## The actor this tool acts for: this machine's (a tool without an app, in
## tests, is the single player's).
func actor() -> String:
	return app.session.actor_id if app!=null and app.session!=null else DuskrootSession.SOLO_ACTOR

## What the use button does: "shape", "dissolve", "fight", or a locked mode.
func current_mode() -> String:
	return wheel.action()

func current_template() -> String:
	return TEMPLATES[template]

## True while a Shape stroke swaps materials instead of building.
func swapping() -> bool:
	return current_mode()=="shape" and build=="" and current_template()=="swap"

func terrain_mode() -> bool:
	return current_mode() in [ModeWheel.SHAPE,ModeWheel.DISSOLVE,ModeWheel.DIG]

## True while the work Graben is chosen (RiftToolDig).
func digging() -> bool:
	return current_mode()==ModeWheel.DIG

func _active() -> bool:
	return app!=null and app.started and not app.menu_open and app.player!=null and is_instance_valid(app.player) \
		and world!=null and world.status=="READY" and not app.panel_open()

func _input(event: InputEvent) -> void:
	if _active() and handle(event): get_viewport().set_input_as_handled()

## Reads one input event of the active tool; true when the tool used it.
func handle(event: InputEvent) -> bool:
	if event is InputEventMouseMotion: pad = false
	elif event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value)>0.3: pad = true
	var handled := true
	if using and (_right_click(event) or event.is_action_pressed("menu") or event.is_action_pressed("tool_cancel")):
		# A started stroke is dropped (user 2026-09-27): RMB, Esc or pad B;
		# nothing is built, the layer and the pause menu stay as they are.
		_cancel()
		say(DuskrootLocale.t("TOOL_CANCELLED"))
	elif event.is_action_pressed("tool_use"):
		_chorded = _chorded or Input.is_action_pressed("tool_chord")
		_begin()
	elif event.is_action_released("tool_use"):
		_end()
	elif event.is_action_pressed("tool_ult") or _ult_chord(event):
		# The ult key (user 2026-10-18: X, on the pad LB held with RB): the
		# equipped ult in Kampf and Magie (ults, Documentation/plan/ults.md).
		if event is InputEventJoypadButton: _chorded = true
		magic.ult()
	elif event.is_action_pressed("tool_undo") or (_chord(event) and event.is_action_pressed("wheel_entry_prev")):
		_chorded = true
		step_back(true)
	elif event.is_action_pressed("tool_redo") or (_chord(event) and event.is_action_pressed("wheel_entry_next")):
		_chorded = true
		step_back(false)
	elif event.is_action_pressed("tool_pick") or (event.is_action_pressed("sit") and Input.is_action_pressed("tool_chord")):
		_chorded = true
		pick()
	elif event.is_action_pressed("tool_grid"):
		toggle_grid()
	elif event.is_action_pressed("tool_back"):
		_back_time = 0.0
		_back_fired = false
	elif event.is_action_released("tool_back"):
		# A short press opens the fusion panel (held: the grid, see _process).
		if _back_time>=0.0 and not _back_fired and app.fusion!=null: app.fusion.toggle()
		_back_time = -1.0
	elif event.is_action_pressed("tool_size_up") or (_chord(event) and event.is_action_pressed("wheel_layer_prev")):
		_chorded = _chorded or _chord(event)
		_size(1)
	elif event.is_action_pressed("tool_size_down") or (_chord(event) and event.is_action_pressed("wheel_layer_next")):
		_chorded = _chorded or _chord(event)
		_size(-1)
	elif event.is_action_pressed("tool_style"):
		toggle_style()
	elif event.is_action_pressed("tool_level_lock"):
		toggle_lock()
	elif event is InputEventJoypadButton and event.is_action_pressed("tool_chord"):
		_chorded = false
		handled = false
	elif event is InputEventJoypadButton and event.is_action_released("tool_rotate"):
		if not _chorded: rotate_build()
		_chorded = false
	elif event.is_action_pressed("tool_rotate") and not event is InputEventJoypadButton:
		rotate_build()
	elif using and InputBindings.is_wheel(event) and event.pressed and not InputBindings.is_wheel_zoom(event):
		# While a stroke is drawn the wheel picks its height (Graben: its
		# slope) instead of an entry.
		var dir := 1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1
		if digging(): digger.adjust_slope(dir)
		else: adjust_steps(dir)
	else:
		handled = dial.handle(event)
	return handled

## The size keys: the height, or Graben's width before the drag and its
## slope while it is dragged (the pad's chord sends them too).
func _size(dir: int) -> void:
	if not digging(): adjust_steps(dir)
	elif using: digger.adjust_slope(dir)
	else: digger.adjust_width(dir)

func _right_click(event: InputEvent) -> bool:
	return event is InputEventMouseButton and event.is_action_pressed("wheel_layer_next")

## True for a pad button pressed while the chord key (LB) is held.
func _chord(event: InputEvent) -> bool:
	return event is InputEventJoypadButton and Input.is_action_pressed("tool_chord")

## N / pad Back held: shows or hides the 0.5 m grid around the cursor.
func toggle_grid() -> void:
	grid_on = not grid_on
	say(DuskrootLocale.t("TOOL_GRID_ON" if grid_on else "TOOL_GRID_OFF"))
	changed.emit()

## True while the cursor column lies beyond the tool's reach (the
## authorities refuse it with "range").
func out_of_reach() -> bool:
	if target_column==null or not terrain_mode(): return false
	var feet: Vector3 = app.player.global_position
	var middle := (Vector2(target_column)+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES
	return Vector2(feet.x,feet.z).distance_to(middle)>TerrainEditAuthority.REACH_METRES

## R / pad LB: turns the piece being placed.
func rotate_build() -> void:
	if build=="" or current_mode()!="shape": return
	build_rot = (build_rot+1)%4
	changed.emit()

## Ctrl+Z / Ctrl+Y, pad LB + d-pad left/right: undoes (`back`) or redoes the
## player's newest tool step (WorldUndo intent).
func step_back(back: bool) -> void:
	if using or world.undo==null: return
	var result := world.submit_undo({"intent_id":intent_id("undo"),"actor":actor(),
		"op":"undo" if back else "redo"})
	if app.audio!=null:
		var id: StringName = (&"sfx_ui_back" if back else &"sfx_ui_click") if result.ok else &"sfx_ui_error"
		app.audio.play(id)
	if result.ok:
		say(DuskrootLocale.t("TOOL_UNDONE" if back else "TOOL_REDONE"))
		return
	var reason := str(result.reason)
	if reason=="nothing": say(DuskrootLocale.t("TOOL_UNDO_NOTHING" if back else "TOOL_REDO_NOTHING"))
	elif reason=="changed": say(DuskrootLocale.t("TOOL_UNDO_CHANGED"))
	elif reason=="find": say(DuskrootLocale.t("TOOL_UNDO_FIND"))
	else: say(reason_text(reason))

## Display name of a Bauten or furnishing entry.
static func build_name(id: String) -> String:
	return DuskrootLocale.t(("FURN_" if id in FURNISH else "BUILD_")+id.to_upper())

## Pipette (A4.5 QOL): takes over what the cursor shows (RiftToolPick).
func pick() -> void:
	pipette.pick()

## Puts the wheel on `action`: "shape", "dissolve" or a mode id (captures, tests).
func set_action(action: String) -> void:
	_cancel()
	if action in ModeWheel.WORKS: dial.choose(ModeWheel.WORK,action)
	elif action in ModeWheel.MODES: wheel.set_mode(ModeWheel.MODES.find(action))
	changed.emit()

## Drops a started stroke without a word (a mode switch).
func drop_stroke() -> void:
	_cancel()

func set_template(index: int) -> void:
	var memory := matter()
	var next: String = TEMPLATES[clampi(index,0,TEMPLATES.size()-1)]
	if memory!=null and not memory.has_shape(next): return
	dial.choose(ModeWheel.TEMPLATE,next)

## True while the player stands on a plot they own (furnishing).
func on_own_plot() -> bool:
	if app==null or app.player==null or world==null or world.builds==null: return false
	var feet: Vector3 = app.player.global_position
	var core := world.builds.plot_at(TerrainEdits.column_at(feet.x,feet.z))
	return not core.is_empty() and core.owner==actor()

## A4: picks a Bauten or furnishing entry (Shape).
func set_build(id: String) -> void:
	var list := ModeWheel.FURNISH if id in FURNISH else ModeWheel.BUILDS
	if not id in FURNISH and not id in BUILDS: return
	var why := dial.blocked(list,id)
	if not why.is_empty():
		say(why)
		return
	dial.choose(ModeWheel.WORK,ModeWheel.SHAPE)
	dial.choose(list,id)

func set_material(id: String) -> void:
	var memory := matter()
	if not MaterialRegistry.buildable(id) or (memory!=null and not memory.knows(id)): return
	material = id
	dial.sync()
	dial.choose(ModeWheel.MATERIAL,id)

func matter() -> MatterMemory:
	return app.session.world.player_matter(actor()) if app!=null and app.session!=null and app.session.world!=null else null

## Q / pad R3: locks the level under the cursor, or frees it again.
func toggle_lock() -> void:
	if level_lock:
		level_lock = false
		say(DuskrootLocale.t("TOOL_LEVEL_FREE"))
	elif target_column!=null:
		level_lock = true
		lock_level = target_level
		say(DuskrootLocale.t("TOOL_LEVEL_LOCKED") % DuskrootLocale.decimal(float(lock_level)*TerrainEdits.STEP_METRES,2,true))
	changed.emit()

func toggle_style() -> void:
	style = "hard" if style=="soft" else "soft"
	changed.emit()

func adjust_steps(amount: int) -> void:
	steps = clampi(steps+amount,MIN_STEPS,MAX_STEPS)
	changed.emit()

func _cancel() -> void:
	using = false
	path.clear()
	removing = {}
	if app!=null and app.audio!=null: app.audio.stop_loop(&"rift_lasso")

## Whether `event` is the pad's ult chord: RB (sprint) pressed while LB
## (the tool's chord key) is held, in a mode an ult is cast in.
func _ult_chord(event: InputEvent) -> bool:
	return event is InputEventJoypadButton and event.is_action_pressed("sprint") and Input.is_action_pressed("tool_chord") and ult_mode()

## Whether the tool is in a mode the ult key casts in (Kampf, Magie): there
## the pad's LB with RB is the ult, not a sprint (LocalPlayerInput's veto).
func ult_mode() -> bool:
	return current_mode() in [ModeWheel.FIGHT,ModeWheel.MAGIC]

## The body's input hears no sprint while the pad's ult chord holds RB (LB
## held in Kampf or Magie): there RB is the ult's, not the sprint's.
func _veto_sprint() -> void:
	var player: Variant = app.get("player") if app!=null else null
	var input := (player as Node).get_node_or_null(LocalPlayerInput.NODE_NAME) as LocalPlayerInput if player is Node and is_instance_valid(player) else null
	# The tool at work claims it (a cave's tool from the parked overworld's).
	if input!=null and input.sprint_veto.get_object()!=self: input.sprint_veto = _sprint_vetoed

## Whether the pad's ult chord holds the sprint back (LB+RB in Fight and Magic).
func _sprint_vetoed() -> bool:
	return is_inside_tree() and Input.is_action_pressed("tool_chord") and ult_mode()

func _begin() -> void:
	var why := dial.refusal()
	if not why.is_empty():
		say(why)
		return
	match current_mode():
		"fight":
			fight.slash()
		"magic":
			magic.press()
		"shape","dissolve","dig":
			if target_column==null: return
			using = true
			# Standing, the body turns to the focus and channels (user 2026-09-30).
			app.player.face_toward(target_point-app.player.global_position)
			path.clear()
			path.append(target_column)
			# The stroke starts on the aimed surface (terrain, a plate top or
			# the locked level, A4.5).
			base_level = target_level
			if digging(): digger.begin()
			if current_mode()=="dissolve" and not target_structure.is_empty(): removing = target_structure.duplicate()
			if app.audio!=null: app.audio.start_loop(&"rift_lasso",&"sfx_rift_lasso_loop")

func _end() -> void:
	magic.let_go()
	if using:
		last_result = {}
		world.undo.begin(actor())
		_finish()
		world.undo.end()
		_result_sound()
	_cancel()

## Confirm chime for an accepted stroke, a refusal knock otherwise (the
## edit itself sounds through WorldSounds).
func _result_sound() -> void:
	if app.audio==null or last_result.is_empty(): return
	if last_result.get("ok",false): app.audio.play(&"sfx_rift_lasso_close")
	elif str(last_result.get("reason",""))=="energy": app.audio.play(&"sfx_rift_energy_empty")
	else: app.audio.play(&"sfx_bld_invalid")

## Submits the drawn stroke, placement or removal (one undo step).
func _finish() -> void:
	if digging():
		digger.submit()
		return
	if current_mode()=="shape" and build!="" and not path.is_empty():
		strokes.submit_build()
		return
	if current_mode()=="dissolve" and not removing.is_empty():
		if removing==target_structure: strokes.submit_removal(removing)
		return
	if swapping() and not path.is_empty():
		strokes.submit_swap(strokes.stroke_cells())
		return
	if not path.is_empty():
		var targets := strokes.plan()
		if not targets.is_empty():
			var fit := "level" if current_template()=="level" else ("fill" if current_mode()=="shape" else "cut")
			var look := style
			if current_template()=="ramp": look = "soft"
			elif current_template() in ["stairs","wall","pillar"]: look = "hard"
			var cells := strokes.stroke_cells()
			var keys: Array[String] = []
			if current_mode()=="dissolve": keys = world.prop_field.props_on(cells)
			strokes.submit_stroke(targets,fit,look,keys)
			if last_result.get("ok",false) and current_mode()=="shape" and current_template()=="free": ledger.discover(cells)

## Takes over what `other`, the tool of the space the player comes from, had
## chosen (WorldSpaces: every space has its own tool).
func take_over(other: RiftTool) -> void:
	wheel.from_dict(other.wheel.to_dict())
	steps = other.steps
	style = other.style
	build_rot = other.build_rot
	grid_on = other.grid_on
	digger.width = other.digger.width
	digger.slope = other.digger.slope
	dial.sync()

## Extends the stroke to `column` along a grid line (no gaps between cells).
func _extend(column: Vector2i) -> void:
	if path.is_empty() or path[-1]==column or path.size()>=MAX_CELLS: return
	var from: Vector2i = path[-1]
	var delta := column-from
	var count := maxi(absi(delta.x),absi(delta.y))
	for i in range(1,count+1):
		var cell := from+Vector2i(roundi(float(delta.x)*i/count),roundi(float(delta.y)*i/count))
		if cell!=path[-1]: path.append(cell)

static func reason_text(reason: String) -> String:
	var key: String = {"energy":"TOOL_NO_ENERGY","blocked_prop":"TOOL_BLOCKED_PROP","occupied":"TOOL_OCCUPIED","range":"TOOL_RANGE",
		"bounds":"TOOL_BOUNDS","area":"TOOL_AREA","material":"TOOL_NO_MATERIAL","protected":"TOOL_PROTECTED",
		"occupied_structure":"TOOL_OCCUPIED_STRUCTURE","unsupported":"TOOL_UNSUPPORTED","one_core":"TOOL_ONE_CORE","underground":"TOOL_UNDERGROUND",
		"plot_overlap":"TOOL_PLOT_OVERLAP","uneven":"TOOL_UNEVEN","level":"TOOL_LEVEL","tree":"TOOL_TREE","max_stage":"TOOL_MAX_STAGE",
		"stale":"TOOL_STALE","no_landing":"TOOL_NO_LANDING",
		"own_plot":"TOOL_OWN_PLOT","unknown_piece":"TOOL_UNKNOWN_PIECE","no_wall":"TOOL_NO_WALL",TerrainHollowOps.NOTHING:"TOOL_DIG_NOTHING"}.get(reason,"")
	return DuskrootLocale.t(key) if not key.is_empty() else ""

## E at an Ancient trace (user 2026-09-26): the next tier-1 line of its
## Ancient, like a remnant's lore card (the last line again once all are
## known). Returns false for a trace without an Ancient.
func read_trace(actor: String, ancient: String) -> bool:
	if ancient.is_empty() or app==null or app.session==null: return false
	var line: int = app.session.world.learn_lore(actor,ancient)
	lore_card = {"ancient":ancient,"line":line if line>0 else MatterMemory.LORE_LINES,"time":LORE_SECONDS}
	if app.audio!=null: app.audio.play(&"sfx_note_ancient_teaser")
	return true

func say(text: String) -> void:
	if text.is_empty(): return
	message = text
	_message_time = MESSAGE_SECONDS

func _process(delta: float) -> void:
	if app==null or world==null: return
	var active := _active()
	visible = active
	if app.player!=null: app.player.clips.set_channeling(active and using)
	# The lore card also shows without the tool (Ancient traces, E).
	if not lore_card.is_empty():
		lore_card.time = float(lore_card.time)-delta
		if float(lore_card.time)<=0.0: lore_card = {}
	if not active:
		_cancel()
		# A held spell ends, what it showed goes (a menu, a panel, the world closing).
		magic.drop()
		_back_time = -1.0
		return
	if _back_time>=0.0:
		_back_time += delta
		if _back_time>=GRID_HOLD and not _back_fired:
			_back_fired = true
			toggle_grid()
		var riftweave: Variant = app.get("riftweave")   # the app wires its screen in with the world
		if _back_time>=RIFTWEAVE_HOLD and _back_fired and riftweave is RiftweaveScreen and not riftweave.is_open():
			_back_time = -1.0
			if riftweave.open(): toggle_grid()   # the grid of the first stage goes back
	fight.tick(delta)
	_veto_sprint()
	magic.tick(delta,current_mode())
	dial.tick(delta)
	_message_time = maxf(0.0,_message_time-delta)
	if _message_time<=0.0: message = ""
	if str(app.player.element)!=element:
		element = str(app.player.element)
		RiftFx.recolor_focus(focus,RiftFx.OUT_OF_REACH if _far else element)
		var fresh := RiftFx.make_beam(element)
		beam.material_override = fresh.material_override
		fresh.free()
	aimer.update()
	if out_of_reach()!=_far:
		_far = not _far
		RiftFx.recolor_focus(focus,RiftFx.OUT_OF_REACH if _far else element)
	if using and target_column!=null: _extend(target_column)
	var feet: Vector3 = app.player.global_position
	var right: Vector3 = app.camera.global_transform.basis.x
	right = Vector3(right.x,0.0,right.z).normalized()
	_clock += delta
	var time := _clock
	var hand := feet+right*0.75+Vector3.UP*(1.05+0.06*sin(time*2.2))
	if digging() and target_column!=null:
		# Graben: the crystal sits on the aimed wall, turned to it (RiftToolDig).
		digger.place_focus(focus,0.04*sin(time*2.2))
	elif terrain_mode() and target_column!=null:
		# The crystal floats centred over the selected cell (user 2026-09-28:
		# not on the pointer, which may be hidden later), on its surface.
		focus.basis = Basis.from_scale(Vector3.ONE*RiftFx.FOCUS_SCALE)
		var cell: Vector2i = target_column
		var lift := FOCUS_HOVER+0.04*sin(time*2.2)
		focus.global_position = Vector3((cell.x+0.5)*TerrainEdits.COLUMN_METRES,float(target_level)*TerrainEdits.STEP_METRES+lift,
			(cell.y+0.5)*TerrainEdits.COLUMN_METRES)
	elif magic.aim_point is Vector3:
		# A spell aimed in Magie: the crystal floats over where it lands, its
		# rune ring under it (user 2026-10-18; RiftToolMagic._preview_frame).
		focus.basis = Basis.from_scale(Vector3.ONE*RiftFx.FOCUS_SCALE)
		focus.global_position = (magic.aim_point as Vector3)+Vector3.UP*(FOCUS_HOVER+0.04*sin(time*2.2))
	else:
		focus.basis = Basis.from_scale(Vector3.ONE*RiftFx.FOCUS_SCALE)
		focus.global_position = hand
	# It goes with a spell's impact until the next aim.
	focus.visible = not magic.aim_hidden
	(focus.get_node("Orbit") as Node3D).rotation.y = time*1.6
	(focus.get_node("Crystal") as Node3D).rotation.y = time*0.7
	beam.visible = using and terrain_mode()
	if beam.visible: RiftFx.update_beam(beam,hand,focus.global_position)
	ghosts.update()
