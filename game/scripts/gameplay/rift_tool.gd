class_name RiftTool
extends Node3D
## The rift tool (A2, alpha-plan §4.1, revised with the user 2026-09-25): one
## tool whose mode and entry are chosen on the mode wheel (A4.8 part 6, §4.2:
## `wheel`, ModeWheel). Since the build rework (A4.8 part 8, rift-tool.md
## §4.3, build-rework.md §2) Bauen holds one band (BuildCatalogue): left
## places the entry on the face aimed at the press (FaceAnchor; a held drag
## paints a row at that start band), right breaks the aimed face
## (RiftToolBreak); the focus crystal floats over the aimed cell (A4.5, user
## 2026-09-28: not on the pointer). Blocks and shapes are plates of the
## StructureAuthority, pieces and furniture its records; breaking natural
## ground goes to the TerrainEditAuthority. The entry Graben digs corridors
## and chambers (RiftToolDig; the size keys set its width, the mouse wheel its
## slope while dragging). Fight swings a stepped element slash, Magie casts
## (RiftToolMagic), Bind (A7) is locked. Dissolving and Fight cost rift
## energy, building costs material (A3); broken matter is credited to the
## player's MatterMemory (RiftToolMatter).
## Mouse: LMB use, RMB the second button (RiftToolInput), F fusion; the
## wheel's own keys are listed in RiftToolWheel. Controller: RT use, right
## stick aims, Back fusion (held: the A4.5 grid). A started stroke is
## dropped with Esc or pad B (A4).
## A4.5 QOL (alpha-plan §15): every tool action is one undo step (WorldUndo):
## Ctrl+Z / Ctrl+Y (macOS also Cmd), pad LB held + d-pad left/right. Pad LB
## alone rotates a piece on release, unless it was held for a chord.
## Pipette: middle click / pad LB held + Y takes over what the cursor shows.
## N / pad Back held shows a 0.5 m grid around the cursor; out of reach the
## focus crystal turns grey and a ring shows the reach (RiftToolPreview).

signal changed

## The band's pieces placed with a click (the fence is drawn as a row).
const PIECES := ["core","door","window","chest","stairs","ladder"]
## Stairs and ladders find their own height (A4.5); the ladder waits for
## the Rifthollow climb clip (fails closed until the user approves it).
const RISING := ["stairs","ladder"]
## A4.5 furnishing (the band's furniture, own plot only).
const FURNISH := StructureLayer.FURNITURE
const CLIMB_READY := true
const MAX_CELLS := TerrainEditAuthority.MAX_AREA
## Controller reticle radius (metres) around the player.
const PAD_REACH := 7.0
const PAD_DEADZONE := 0.2
## A full rift-energy pool dissolves about 150 column steps or lands about
## 80 slashes; it refills in 60 s (PlayerVitalsState).
const DISSOLVE_STEPS_PER_POOL := MaterialRegistry.DISSOLVE_STEPS_PER_POOL
## A dissolved prop or remnant costs the energy of this many column steps.
const PROP_ENERGY_STEPS := 4
const MESSAGE_SECONDS := 1.6
## Height (m) the crystal floats above the surface of the selected cell.
const FOCUS_HOVER := 0.9
## How far (m) the crystal floats before a side face's plane in Bauen: past
## the block a ghost shows on it and the crystal's own reach (user
## 2026-10-27: no crystal cutting the ghost).
const FOCUS_SIDE_OFF := TerrainEdits.COLUMN_METRES+RiftFx.FOCUS_EXTENT
## Metres a terrain hit is pushed into the ground to pick its column.
const AIM_INSET := 0.06

var app: Node
var world: GeneratedWorld
## The band's entry (a BuildCatalogue id) and the building material: the
## last block chosen, which the shapes take (A4.8 part 8).
var entry := ""
var material := "earth"
## Ancient lore card (A3 teaser): {ancient, line, time}; empty = hidden.
var lore_card := {}
const LORE_SECONDS := 7.0
var using := false
var target_point := Vector3.ZERO
var target_column: Variant = null
## The face aimed at now (FaceAnchor, null for none), the one the press
## aimed at (a row's start band), and the face a held right click breaks
## now (RiftToolHold).
var anchor: FaceAnchor = null
var start: FaceAnchor = null
var breaking: FaceAnchor = null
## The stroke: grid cells in drawing order and the step its cells start on;
## the direction its stair steps and slopes rise (a StructureLayer.DIRS
## index, away from the figure at the press).
var path: Array[Vector2i] = []
var base_level := 0
var shape_dir := 0
var element := ""
var message := ""
## Counts the messages said, so the presentation sends each one once to the
## player's speech bubble (transient); whether the current one goes there
## (a discovery stays in the HUD, user 2026-10-25).
var message_serial := 0
var message_to_bubble := true
var last_result: Dictionary = {}
var _message_time := 0.0
var _serial := 0
## The stroke, aim, matter and fight parts of the tool (split in A4.5).
var strokes := RiftToolStroke.new()
var breaker := RiftToolBreak.new()
var hold := RiftToolHold.new()
var aimer := RiftToolAim.new()
var ledger := RiftToolMatter.new()
var fight := RiftToolFight.new()
var magic := RiftToolMagic.new()
var digger := RiftToolDig.new()
var pipette := RiftToolPick.new()
## The mode wheel: its input and facts (`dial`) and its selection (`wheel`).
var dial := RiftToolWheel.new()
var wheel: ModeWheel = dial.state
## Its input events (RiftToolInput, split in A4.8 part 8), wired at once
## (tests read events of a tool that was never configured).
var keys := RiftToolInput.new(self)
var pad := false
var focus: Node3D
var beam: MeshInstance3D
## Block, row and break ghosts, grid and reach ring (RiftToolPreview).
var ghosts: RiftToolPreview
## A4: the piece or furniture the band's entry places ("" for a block, a
## shape or Graben), its rotation, the step the aimed cell starts on, and
## the cost of what the cursor or row would build.
var build := ""
var build_rot := 0
var target_level := 0
var cost_preview := {}
## A4.5 QOL: the 0.5 m grid is shown (N / pad Back held
## RiftToolInput.GRID_HOLD s; a short Back opens the fusion panel), the
## cursor is out of reach.
var grid_on := false
var _far := false
## The pad reticle drops onto the highest surface below this height (m)
## over the player's feet: the floor or roof they stand on, not the one above.
const PAD_HEAD := 1.9
## Game-time clock of the crystal's bob and spin (frame-exact under a fixed
## frame rate, e.g. promo captures; wall-clock time would stutter there).
var _clock := 0.0

func configure(owner_app: Node) -> void:
	app = owner_app
	strokes.tool = self
	breaker.tool = self
	hold.tool = self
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

## What the use button does: "build", "dig", "fight", "magic" or "bind".
func current_mode() -> String:
	return wheel.action()

## True in Bauen (placing, breaking or Graben): the tool aims at the world.
func terrain_mode() -> bool:
	return current_mode() in [ModeWheel.BUILD,ModeWheel.DIG]

## True while Bauen places the band's entry (not Graben).
func building() -> bool:
	return current_mode()==ModeWheel.BUILD

## True while the work Graben is chosen (RiftToolDig).
func digging() -> bool:
	return current_mode()==ModeWheel.DIG

func _active() -> bool:
	return app!=null and app.started and not app.menu_open and app.player!=null and is_instance_valid(app.player) \
		and world!=null and world.status=="READY" and not app.panel_open()

func _input(event: InputEvent) -> void:
	if _active() and handle(event): get_viewport().set_input_as_handled()

## Reads one input event of the active tool; true when the tool used it
## (RiftToolInput).
func handle(event: InputEvent) -> bool:
	return keys.handle(event)

## N / pad Back held: shows or hides the 0.5 m grid around the cursor.
func toggle_grid() -> void:
	grid_on = not grid_on
	say(DuskrootLocale.t("TOOL_GRID_ON" if grid_on else "TOOL_GRID_OFF"))
	changed.emit()

## True while the column acted on lies beyond the tool's reach (the
## authorities refuse it with "range"): the aimed solid column while
## breaking, else the cursor column (a placement's air cell).
func out_of_reach() -> bool:
	if target_column==null or not terrain_mode(): return false
	var acted: Vector2i = anchor.column if breaking!=null and anchor!=null else target_column
	var feet: Vector3 = app.player.global_position
	var middle := (Vector2(acted)+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES
	return Vector2(feet.x,feet.z).distance_to(middle)>TerrainEditAuthority.REACH_METRES

## R / pad LB: turns the piece being placed.
func rotate_build() -> void:
	if build=="" or not building(): return
	build_rot = (build_rot+1)%4
	changed.emit()

## Ctrl+Z / Ctrl+Y, pad LB + d-pad left/right: undoes (`back`) or redoes the
## player's newest tool step (WorldUndo intent).
func step_back(back: bool) -> void:
	if using or world.undo==null: return
	# A hold breaking cell after cell ends first, so its step is whole.
	end_break()
	if _body_refused(): return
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

## Display name of a piece or furniture kind.
static func build_name(id: String) -> String:
	return DuskrootLocale.t(("FURN_" if id in FURNISH else "BUILD_")+id.to_upper())

## Pipette (A4.5 QOL): takes over what the cursor shows (RiftToolPick).
func pick() -> void:
	pipette.pick()

## Puts the wheel on `action`: "dig" (Graben), "build" (the band, leaving
## Graben for the building material's block) or a mode id (captures, tests).
func set_action(action: String) -> void:
	_cancel()
	if action==ModeWheel.DIG: dial.choose(ModeWheel.BAND,BuildCatalogue.DIG)
	elif action in ModeWheel.MODES:
		wheel.set_mode(ModeWheel.MODES.find(action))
		if action==ModeWheel.BUILD and wheel.selected(ModeWheel.BAND)==BuildCatalogue.DIG:
			var block := BuildCatalogue.id(BuildCatalogue.BLOCK,material)
			var entries := wheel.entries(ModeWheel.BAND)
			dial.choose(ModeWheel.BAND,block if block in entries else str(entries[0]))
	changed.emit()

## Drops a started stroke without a word (a mode switch).
func drop_stroke() -> void:
	_cancel()

## True while the player stands on a plot they own (furnishing).
func on_own_plot() -> bool:
	if app==null or app.player==null or world==null or world.builds==null: return false
	var feet: Vector3 = app.player.global_position
	var core := world.builds.plot_at(TerrainEdits.column_at(feet.x,feet.z))
	return not core.is_empty() and core.owner==actor()

## A4: picks the band's entry of a piece or furniture kind.
func set_build(id: String) -> void:
	var picked := BuildCatalogue.of_build(id)
	if picked.is_empty(): return
	var why := dial.blocked(ModeWheel.BAND,picked)
	if not why.is_empty():
		say(why)
		return
	dial.choose(ModeWheel.BAND,picked)

## Picks the block of material `id` (known and buildable) into the band.
func set_material(id: String) -> void:
	var memory := matter()
	if not MaterialRegistry.buildable(id) or (memory!=null and not memory.knows(id)): return
	material = id
	dial.sync()
	dial.choose(ModeWheel.BAND,BuildCatalogue.id(BuildCatalogue.BLOCK,id))

## Picks a shape of the band (half, stair, slope) in the building material.
func set_shape(id: String) -> void:
	if id in BuildCatalogue.SHAPES: dial.choose(ModeWheel.BAND,BuildCatalogue.id(BuildCatalogue.SHAPE,id))

func matter() -> MatterMemory:
	return app.session.world.player_matter(actor()) if app!=null and app.session!=null and app.session.world!=null else null

func _cancel() -> void:
	using = false
	path.clear()
	start = null
	end_break()
	if app!=null and app.audio!=null: app.audio.stop_loop(&"rift_lasso")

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
	if _body_refused(): return
	match current_mode():
		"fight":
			fight.slash()
		"magic":
			magic.press()
		ModeWheel.BUILD,ModeWheel.DIG:
			# No row is drawn while a hold breaks.
			if hold.active(): return
			if target_column==null or (building() and anchor==null):
				# Nothing aimed at in reach is said, not swallowed (2026-10-27).
				if building(): say(reason_text("no_target"))
				return
			using = true
			# Standing, the body turns to the focus and channels (user 2026-09-30).
			app.player.face_toward(target_point-app.player.global_position)
			path.clear()
			path.append(target_column)
			# The row starts on the aimed face's cell (FaceAnchor); its stair
			# steps and slopes rise away from the figure.
			base_level = target_level
			start = anchor
			if building(): shape_dir = FaceAnchor.away(app.player.global_position,target_column)
			if digging(): digger.begin()
			if app.audio!=null: app.audio.start_loop(&"rift_lasso",&"sfx_rift_lasso_loop")

func _end() -> void:
	magic.let_go()
	# A stroke begun ashore and let go while swimming or climbing is no stroke.
	if using and _body_refused():
		_cancel()
		return
	if using:
		last_result = {}
		world.undo.begin(actor())
		strokes.finish()
		world.undo.end()
		result_sound()
	_cancel()

## Right click in Bauen pressed: the hold begins and breaks the aimed cell
## at once, then on and on while held (RiftToolHold; A4.8 part 8 package 8,
## user 2026-10-27: it replaces the row a drag broke). Not while a row is
## drawn; nothing aimed at is said.
func begin_break() -> void:
	if using or not building() or _body_refused(): return
	if anchor==null:
		say(reason_text("no_target"))
		return
	breaking = anchor
	hold.begin()

## Shift + right click in Bauen (pad: LB held + LT; user 2026-10-27): the
## water standing at the aimed cell is gathered (TerrainScoop: the open water
## over a top or before a wall, a tunnel's liquid); nothing is edited and no
## undo step is kept.
func scoop() -> void:
	if using or hold.active() or not building() or _body_refused(): return
	if anchor==null:
		say(reason_text("no_target"))
		return
	var at := anchor.air_column
	var intent := {"intent_id":intent_id("tool"),"actor":actor(),"center":[at.x,at.y],"size":1,"style":"hard","base_revision":world.authority.revision()}
	intent.merge(RiftToolBreak.scoop_plan(anchor))
	last_result = world.submit_edit(intent)
	if last_result.ok: ledger.effects(last_result,"cut")
	else: say(reason_text(str(last_result.reason)))
	result_sound()

## Right click let go, or any other way out of the hold: what broke stays
## broken, the water held back is solved once.
func end_break() -> void:
	breaking = null
	hold.finish()

## True (and said) while the body's hands are taken and the tool rests: in
## deep water until the tread-water clips come (user 2026-10-23,
## PlayerSwim.TOOL_IN_WATER), while it climbs a ledge (user 2026-10-24;
## a glide keeps the tool as a jump does) and while it flies on the rift
## wings (PlayerFlight, user 2026-10-29).
func _body_refused() -> bool:
	var busy := _body_busy()
	if busy.is_empty(): return false
	say(DuskrootLocale.t(busy))
	return true

## Why the body's hands are taken (its text key), "" when they are free.
func _body_busy() -> String:
	if app==null or app.player==null: return ""
	if app.player.ledge.active(): return "TOOL_CLIMBING"
	if app.player.flight.active: return "TOOL_FLYING"
	if PlayerSwim.TOOL_IN_WATER or not app.player.swim.active: return ""
	return "TOOL_SWIMMING"

## Confirm chime for an accepted stroke, a refusal knock otherwise (the
## edit itself sounds through WorldSounds).
func result_sound() -> void:
	if app==null or app.audio==null or last_result.is_empty(): return
	if last_result.get("ok",false): app.audio.play(&"sfx_rift_lasso_close")
	elif str(last_result.get("reason",""))=="energy": app.audio.play(&"sfx_rift_energy_empty")
	else: app.audio.play(&"sfx_bld_invalid")

## Takes over what `other`, the tool of the space the player comes from, had
## chosen (WorldSpaces: every space has its own tool).
func take_over(other: RiftTool) -> void:
	wheel.from_dict(other.wheel.to_dict())
	# The shapes take the last block's material, which no band entry names
	# while a shape is chosen (Codex 2026-10-25).
	material = other.material
	build_rot = other.build_rot
	grid_on = other.grid_on
	digger.width = other.digger.width
	digger.slope = other.digger.slope
	dial.sync()

static func reason_text(reason: String) -> String:
	var key: String = {"energy":"TOOL_NO_ENERGY","blocked_prop":"TOOL_BLOCKED_PROP","occupied":"TOOL_OCCUPIED","range":"TOOL_RANGE",
		"bounds":"TOOL_BOUNDS","area":"TOOL_AREA","material":"TOOL_NO_MATERIAL","protected":"TOOL_PROTECTED",
		"occupied_structure":"TOOL_OCCUPIED_STRUCTURE","unsupported":"TOOL_UNSUPPORTED","one_core":"TOOL_ONE_CORE","underground":"TOOL_UNDERGROUND",
		"plot_overlap":"TOOL_PLOT_OVERLAP","uneven":"TOOL_UNEVEN","level":"TOOL_LEVEL","tree":"TOOL_TREE","max_stage":"TOOL_MAX_STAGE",
		"stale":"TOOL_STALE","no_landing":"TOOL_NO_LANDING",
		"own_plot":"TOOL_OWN_PLOT","unknown_piece":"TOOL_UNKNOWN_PIECE","no_wall":"TOOL_NO_WALL",TerrainHollowOps.NOTHING:"TOOL_DIG_NOTHING",
		"no_target":"TOOL_NO_TARGET","rate":"TOOL_RATE",TerrainScoop.NO_WATER:"TOOL_NO_WATER"}.get(reason,"")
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

## Shows `text` for MESSAGE_SECONDS: in the speech bubble over the player,
## or with `to_bubble` false in the HUD (discoveries: new material, shape,
## piece, recipe, a find).
func say(text: String, to_bubble: bool = true) -> void:
	if text.is_empty(): return
	message = text
	message_to_bubble = to_bubble
	_message_time = MESSAGE_SECONDS
	message_serial += 1

## Seconds the current message still stands.
func message_left() -> float:
	return _message_time if not message.is_empty() else 0.0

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
		keys.back_time = -1.0
		keys.second_held = false
		return
	keys.hold(delta)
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
	if using and target_column!=null: strokes.extend(target_column)
	if hold.active():
		# The hold ends where breaking ends: another mode, the hands taken.
		if not building() or not _body_busy().is_empty(): end_break()
		else:
			if anchor!=null: breaking = anchor
			hold.tick(delta)
	# The ghosts first: the crystal floats over the ghost drawn this frame.
	ghosts.update()
	var feet: Vector3 = app.player.global_position
	var right: Vector3 = app.camera.global_transform.basis.x
	right = Vector3(right.x,0.0,right.z).normalized()
	_clock += delta
	var time := _clock
	var hand := feet+right*0.75+Vector3.UP*(1.05+0.06*sin(time*2.2))
	if digging() and target_column!=null:
		# Graben: the crystal floats before the aimed wall (RiftToolDig).
		digger.place_focus(focus,0.04*sin(time*2.2))
	elif building() and anchor!=null:
		# Bauen (user 2026-10-27): the crystal goes with the pointer on the
		# aimed face, over a floor, under a ceiling, before a side face on its
		# normal past the block a ghost shows there, upright; its projection
		# marks the cell.
		var at := anchor.point
		var normal := anchor.normal
		var hover := FOCUS_HOVER
		if anchor.face==FaceAnchor.Face.SIDE:
			normal = BuildProjection.face_normal(anchor)
			at[0 if normal.x!=0.0 else 2] = BuildProjection.plane(anchor)
		elif anchor.face==FaceAnchor.Face.UP: hover = maxf(hover,ghosts.ghost_top-at.y+RiftFx.FOCUS_EXTENT)
		RiftFx.place_focus(focus,at,normal,hover,FOCUS_SIDE_OFF,0.04*sin(time*2.2))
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
