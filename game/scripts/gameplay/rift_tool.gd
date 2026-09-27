class_name RiftTool
extends Node3D
## The rift tool (A2, alpha-plan §4.1, revised with the user 2026-09-25): one
## tool with five modes. In Shape and Dissolve the focus crystal hangs at the
## cursor, snapped to the 0.5 m column grid. Holding the use button draws a
## lasso on that grid; on release the drawn cells (a closed loop also fills its
## inside) are brought to a flat target level: the ground height where the
## stroke started plus N steps of 0.25 m (Shape only fills up to it, Dissolve
## only cuts down to it). Templates from the radial change what the stroke
## makes: free, stairs, ramp, level (both directions), wall, pillar. Fight
## swings a stepped element slash that replaces the punch. Element (A6) and
## Bind (A7) are locked. Every change is a TerrainEditAuthority intent;
## Dissolve and Fight cost rift energy; building costs material (A3).
## Matter memory (A3, alpha-plan §5.1): dissolving credits the materials of
## the removed steps, props and remnants (click or lasso) to the player's
## MatterMemory; Shape builds the selected material (outer radial ring) and
## builds as much as there is. Wall, Pillar, Stairs and Ramp are discovered
## by drawing them freehand (or from a rift remnant).
## Mouse: LMB use, RMB radial, 1-5 mode, [ ] (and the wheel while drawing)
## height, H soft/hard, F fusion. Controller: RT use, LT radial, d-pad
## left/right mode, up/down height, right stick aims, Back fusion. A started
## stroke is cancelled with RMB, Esc or pad B (A4).

signal changed

const MODES := ["shape","dissolve","fight","element","bind"]
const LIVE := ["shape","dissolve","fight"]
const LOCKED_PHASE := {"element":"A6","bind":"A7"}
## Radial templates; later they also carry a material (A3) and buildings (A4).
const TEMPLATES := ["free","stairs","ramp","level","wall","pillar"]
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
const SLASHES_PER_POOL := 80.0
const FIGHT_COOLDOWN := 0.35
const FIGHT_REACH := 2.4
const FIGHT_ARC_COS := 0.34
const FIGHT_DAMAGE := 22.0
const MESSAGE_SECONDS := 1.6
## Height (m) the crystal floats above the ground point under the cursor.
const FOCUS_HOVER := 0.9
## Metres a terrain hit is pushed into the ground to pick its column.
const AIM_INSET := 0.06

var app: Node
var world: GeneratedWorld
var mode := 0
var template := 0
var style := "hard"
## Selected building material (outer radial ring).
var material := "earth"
## Preview: material steps the current stroke needs vs has (A3).
var need := 0
var have := 0
## Recent free builds for stairs/ramp discovery: {cells, top, centre}.
var _builds: Array[Dictionary] = []
## Ancient lore card (A3 teaser): {ancient, line, time}; empty = hidden.
var lore_card := {}
const LORE_SECONDS := 7.0
## Props/remnants the last accepted intent dissolved (for their effects).
var _fx_props: Array = []
var steps := 2
var using := false
var radial_open := false
var target_point := Vector3.ZERO
var target_column: Variant = null
## The stroke: grid cells in drawing order and the ground level it started at.
var path: Array[Vector2i] = []
var base_level := 0
var element := ""
var message := ""
var last_result: Dictionary = {}
var _message_time := 0.0
var _cooldown := 0.0
var _serial := 0
var _pad := false
var focus: Node3D
var beam: MeshInstance3D
var preview: MeshInstance3D
var _ghost: StandardMaterial3D
var _ghost_through: StandardMaterial3D
var _preview_key := ""

func configure(owner_app: Node) -> void:
	app = owner_app
	world = app.world_root
	top_level = true
	world.authority.cost_check = _charge
	element = str(app.player.element)
	focus = RiftFx.make_focus(element)
	focus.top_level = true
	add_child(focus)
	beam = RiftFx.make_beam(element)
	beam.top_level = true
	beam.hide()
	add_child(beam)
	preview = MeshInstance3D.new()
	preview.name = "StrokePreview"
	preview.top_level = true
	# The ghost body is depth-tested (terrain in front hides it); cut previews
	# lie inside the ground and draw through it.
	_ghost = StandardMaterial3D.new()
	_ghost.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost.vertex_color_use_as_albedo = true
	_ghost.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ghost_through = _ghost.duplicate()
	_ghost_through.no_depth_test = true
	preview.material_override = _ghost
	preview.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(preview)

func current_mode() -> String:
	return MODES[mode]

func current_template() -> String:
	return TEMPLATES[template]

func terrain_mode() -> bool:
	return current_mode()=="shape" or current_mode()=="dissolve"

func _active() -> bool:
	return app!=null and app.started and not app.menu_open and app.player!=null and is_instance_valid(app.player) \
		and world!=null and world.status=="READY" and (app.fusion==null or not app.fusion.is_open())

func _input(event: InputEvent) -> void:
	if not _active(): return
	if event is InputEventMouseMotion: _pad = false
	elif event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value)>0.3: _pad = true
	var handled := true
	if using and (event.is_action_pressed("tool_radial") or event.is_action_pressed("menu") or event.is_action_pressed("tool_cancel")):
		# A started stroke is dropped (user 2026-09-27): RMB, Esc or pad B;
		# nothing is built, the radial and the pause menu stay closed.
		_cancel()
		_say(DuskrootLocale.t("TOOL_CANCELLED"))
	elif event.is_action_pressed("tool_radial"):
		radial_open = true
	elif event.is_action_released("tool_radial"):
		radial_open = false
		if app.tool_hud!=null: apply_radial(app.tool_hud.radial_choice())
	elif event.is_action_pressed("tool_use"):
		_begin()
	elif event.is_action_released("tool_use"):
		_end()
	elif event.is_action_pressed("tool_mode_next"):
		set_mode(posmod(mode+1,MODES.size()))
	elif event.is_action_pressed("tool_mode_prev"):
		set_mode(posmod(mode-1,MODES.size()))
	elif event.is_action_pressed("tool_size_up"):
		adjust_steps(1)
	elif event.is_action_pressed("tool_size_down"):
		adjust_steps(-1)
	elif event.is_action_pressed("tool_style"):
		toggle_style()
	elif using and event is InputEventMouseButton and event.pressed \
			and (event.button_index==MOUSE_BUTTON_WHEEL_UP or event.button_index==MOUSE_BUTTON_WHEEL_DOWN):
		# While a stroke is drawn the wheel picks its height instead of zooming.
		adjust_steps(1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1)
	else:
		handled = false
		for index in range(MODES.size()):
			if event.is_action_pressed("tool_mode_%d" % (index+1)):
				set_mode(index)
				handled = true
	if handled: get_viewport().set_input_as_handled()

func set_mode(index: int) -> void:
	_cancel()
	mode = clampi(index,0,MODES.size()-1)
	changed.emit()

func set_template(index: int) -> void:
	var memory := matter()
	var next: String = TEMPLATES[clampi(index,0,TEMPLATES.size()-1)]
	if memory!=null and not memory.has_shape(next): return
	template = TEMPLATES.find(next)
	changed.emit()

func set_material(id: String) -> void:
	var memory := matter()
	if not MaterialRegistry.buildable(id) or (memory!=null and not memory.knows(id)): return
	material = id
	changed.emit()

func matter() -> MatterMemory:
	return app.session.world.player_matter("local") if app!=null and app.session!=null and app.session.world!=null else null

func toggle_style() -> void:
	style = "hard" if style=="soft" else "soft"
	changed.emit()

func adjust_steps(amount: int) -> void:
	steps = clampi(steps+amount,MIN_STEPS,MAX_STEPS)
	changed.emit()

## Radial choice: a template name (inner ring) or "mat:<id>" (outer ring).
func apply_radial(choice: String) -> void:
	if choice.begins_with("mat:"):
		set_material(choice.trim_prefix("mat:"))
		return
	var index := TEMPLATES.find(choice)
	if index>=0: set_template(index)

func _cancel() -> void:
	using = false
	path.clear()

func _begin() -> void:
	match current_mode():
		"fight":
			_slash()
		"shape","dissolve":
			if target_column==null: return
			using = true
			path.clear()
			path.append(target_column)
			base_level = world.authority.height(target_column)
		_:
			_say(DuskrootLocale.t("TOOL_LOCKED") % LOCKED_PHASE.get(current_mode(),""))

func _end() -> void:
	if using and not path.is_empty():
		var targets := plan()
		if not targets.is_empty():
			var fit := "level" if current_template()=="level" else ("fill" if current_mode()=="shape" else "cut")
			var look := style
			if current_template()=="ramp": look = "soft"
			elif current_template() in ["stairs","wall","pillar"]: look = "hard"
			var cells := stroke_cells()
			var keys: Array[String] = []
			if current_mode()=="dissolve": keys = world.props_on(cells)
			_submit(targets,fit,look,keys)
			if last_result.get("ok",false) and current_mode()=="shape" and current_template()=="free": _discover(cells)
	_cancel()

## Extends the stroke to `column` along a grid line (no gaps between cells).
func _extend(column: Vector2i) -> void:
	if path.is_empty() or path[-1]==column or path.size()>=MAX_CELLS: return
	var from: Vector2i = path[-1]
	var delta := column-from
	var count := maxi(absi(delta.x),absi(delta.y))
	for i in range(1,count+1):
		var cell := from+Vector2i(roundi(float(delta.x)*i/count),roundi(float(delta.y)*i/count))
		if cell!=path[-1]: path.append(cell)

## A stroke is closed when it ends next to where it started.
func closed() -> bool:
	if path.size()<6: return false
	var gap: Vector2i = path[-1]-path[0]
	return maxi(absi(gap.x),absi(gap.y))<=1

## Cells the stroke covers: the line, plus its inside when it is closed.
func stroke_cells() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if path.is_empty(): return result
	if current_template()=="pillar":
		result.append(path[0])
		return result
	var seen := {}
	for cell: Vector2i in path:
		if not seen.has(cell):
			seen[cell] = true
			result.append(cell)
	if current_template()=="wall" or not closed(): return result
	var low := path[0]
	var high := path[0]
	for cell: Vector2i in path:
		low = Vector2i(mini(low.x,cell.x),mini(low.y,cell.y))
		high = Vector2i(maxi(high.x,cell.x),maxi(high.y,cell.y))
	for y in range(low.y,high.y+1):
		for x in range(low.x,high.x+1):
			var cell := Vector2i(x,y)
			if not seen.has(cell) and _inside(Vector2(x,y)):
				seen[cell] = true
				result.append(cell)
				if result.size()>=MAX_CELLS: return result
	return result

## Even-odd test of a cell against the stroke polygon.
func _inside(point: Vector2) -> bool:
	var inside := false
	var count := path.size()
	for i in range(count):
		var a := Vector2(path[i])
		var b := Vector2(path[(i+1)%count])
		if (a.y>point.y)!=(b.y>point.y) and point.x<(b.x-a.x)*(point.y-a.y)/(b.y-a.y)+a.x:
			inside = not inside
	return inside

## Target heights of the stroke: [[x, z, height], ...].
func plan() -> Array:
	var cells := stroke_cells()
	var sign := 1 if current_mode()=="shape" else -1
	var targets := []
	if current_template() in ["stairs","ramp"]:
		# Rises from where the stroke started toward its farthest cell.
		var start := Vector2(path[0])
		var far := start
		for cell: Vector2i in cells:
			if Vector2(cell).distance_squared_to(start)>far.distance_squared_to(start): far = Vector2(cell)
		var axis := far-start
		var length := maxf(axis.length(),1.0)
		for cell: Vector2i in cells:
			var t := clampf((Vector2(cell)-start).dot(axis)/(length*length),0.0,1.0)
			var rise := roundi(t*steps) if current_template()=="ramp" else floori(t*(steps+0.999))
			targets.append([cell.x,cell.y,base_level+sign*clampi(rise,0,steps)])
		return targets
	var top := base_level+sign*steps
	for cell: Vector2i in cells: targets.append([cell.x,cell.y,top])
	return targets

func _submit(targets: Array, fit: String, look: String, keys: Array[String] = []) -> void:
	_serial += 1
	var first: Array = targets[0]
	var intent := {"intent_id":"local:tool:%d:%d" % [Time.get_ticks_msec(),_serial],"actor":"local","op":"set",
		"center":[int(first[0]),int(first[1])],"size":1,"style":look,"base_revision":world.authority.revision(),
		"targets":targets,"fit":fit}
	if fit!="cut": intent["material"] = material
	if not keys.is_empty(): intent["props"] = keys.slice(0,TerrainEditAuthority.MAX_PROPS)
	_fx_props = []
	last_result = world.submit_edit(intent)
	if not last_result.ok: _say(reason_text(str(last_result.reason)))
	else: _effects(last_result,fit)

static func reason_text(reason: String) -> String:
	var key: String = {"energy":"TOOL_NO_ENERGY","blocked_prop":"TOOL_BLOCKED_PROP","occupied":"TOOL_OCCUPIED","range":"TOOL_RANGE",
		"bounds":"TOOL_BOUNDS","area":"TOOL_AREA","material":"TOOL_NO_MATERIAL"}.get(reason,"")
	return DuskrootLocale.t(key) if not key.is_empty() else ""

## TerrainEditAuthority cost hook (atomic: checks everything, then charges).
## Removed steps, scooped water and dissolved props cost rift energy; built
## steps cost the intent's material 1:1 and are trimmed in stroke order to
## what the memory holds (partial build). Dissolved matter and remnant finds
## are credited to the actor's matter memory.
func _charge(intent: Dictionary, planned: Dictionary, summary: Dictionary) -> String:
	var authority: DuskrootWorld = app.session.world
	var actor: String = intent.actor
	var memory: MatterMemory = authority.player_matter(actor)
	var vitals: PlayerVitalsState = authority.player_vitals(actor)
	if memory==null or vitals==null: return "energy"
	var id: String = str(intent.get("material",""))
	if not id.is_empty() and int(summary.raised_steps)>0:
		var left := memory.amount(id)
		for column: Vector2i in planned.keys():
			var now := world.authority.height(column)
			var target: int = planned[column]
			if target<=now: continue
			var take := mini(target-now,left)
			left -= take
			if take==0: planned.erase(column)
			else: planned[column] = now+take
		summary = world.authority.matter_of(intent,planned,summary.props,int(summary.water))
		if planned.is_empty() and summary.props.is_empty() and int(summary.water)==0: return "material"
	var steps := int(summary.removed_steps)+int(summary.water)+PROP_ENERGY_STEPS*(summary.props as Array).size()
	var cost := float(steps)*vitals.rift_energy_max/DISSOLVE_STEPS_PER_POOL
	if cost>0.0 and vitals.rift_energy<cost: return "energy"
	if not authority.spend_matter(actor,summary.built): return "material"
	if cost>0.0: authority.spend_rift_energy(actor,cost)
	var gains: Dictionary = summary.dissolved.duplicate()
	var notes: Array[String] = []
	for info: Dictionary in summary.props:
		if not (info.find as Dictionary).is_empty(): notes.append(_take_find(actor,info.find,gains))
	var learned: Array = authority.credit_matter(actor,gains).learned
	for learned_id: String in learned:
		notes.append(DuskrootLocale.t("TOOL_LEARNED_MATERIAL") % DuskrootLocale.t("MAT_"+learned_id.to_upper()))
	if int(summary.raised_steps)>0 and planned.size()>0 and _short(intent,planned):
		notes.append(DuskrootLocale.t("TOOL_NO_MATERIAL"))
	if not notes.is_empty(): _say(" · ".join(notes.filter(func(n: String) -> bool: return not n.is_empty())))
	_fx_props = (summary.props as Array).duplicate()
	return ""

## Particle bursts for an accepted stroke (A3 feedback): dissolved columns
## throw pixel chunks and dust in the colours of what was removed, built
## columns puff in their material colour, props burst, remnants sparkle.
## At most FX_COLUMNS evenly spread columns per stroke.
const FX_COLUMNS := 28
func _effects(result: Dictionary, fit: String) -> void:
	var pool: PixelParticles = app.particles if app!=null else null
	if pool==null: return
	var matter: Dictionary = result.get("matter",{})
	var changed: Array = result.changed
	var own := changed.size()-int(result.get("flooded",0))
	var removed: Array = []
	for id: String in matter.get("dissolved",{}):
		if id!="water": removed.append(MaterialRegistry.COLOURS.get(id,Color.GRAY))
	var built: Array = []
	for id: String in matter.get("built",{}): built.append(MaterialRegistry.COLOURS.get(id,Color.GRAY))
	if own>0:
		var every := maxi(1,ceili(float(own)/FX_COLUMNS))
		var scale := clampf(6.0/sqrt(float(own)),0.35,1.0)
		for index in range(0,own,every):
			var column: Vector2i = changed[index]
			var top := Vector3((column.x+0.5)*TerrainEdits.COLUMN_METRES,float(world.authority.height(column))*TerrainEdits.STEP_METRES+0.05,
				(column.y+0.5)*TerrainEdits.COLUMN_METRES)
			if fit=="fill" or (fit=="level" and not built.is_empty() and removed.is_empty()):
				pool.emit("place",top,built if not built.is_empty() else [Color("c8b890")],scale)
			else:
				pool.emit("chunks",top,removed if not removed.is_empty() else [Color("8a7a5a")],scale)
				pool.emit("dust",top,removed if not removed.is_empty() else [Color("8a7a5a")],scale)
	if int(matter.get("water",0))>0 and target_column!=null:
		pool.emit("splash",target_point,[Color("4f8fd0"),Color("a8d4f0")],1.5)
	for info: Dictionary in _fx_props:
		var at: Vector3 = info.position
		if not (info.find as Dictionary).is_empty():
			var look: Dictionary = RiftFx.REMNANT_STYLES.get(info.find.kind,RiftFx.REMNANT_STYLES.cache)
			pool.emit("sparkle",at+Vector3.UP*0.3,[look.core,look.mid,look.edge],1.5)
			continue
		var colours: Array = []
		for id: String in info.yield: colours.append(MaterialRegistry.COLOURS.get(id,Color.GRAY))
		pool.emit("chunks",at+Vector3.UP*0.4,colours,1.6)
		pool.emit("dust",at+Vector3.UP*0.1,colours,1.2)

## True when the intent wanted more steps than were built (partial build).
func _short(intent: Dictionary, planned: Dictionary) -> bool:
	if intent.op!="set": return false
	for entry: Array in intent.targets:
		var column := Vector2i(int(entry[0]),int(entry[1]))
		if int(entry[2])>world.authority.height(column) and int(planned.get(column,world.authority.height(column)))<int(entry[2]): return true
	return false

## E at an Ancient trace (user 2026-09-26): the next tier-1 line of its
## Ancient, like a remnant's lore card (the last line again once all are
## known). Returns false for a trace without an Ancient.
func read_trace(actor: String, ancient: String) -> bool:
	if ancient.is_empty() or app==null or app.session==null: return false
	var line: int = app.session.world.learn_lore(actor,ancient)
	lore_card = {"ancient":ancient,"line":line if line>0 else MatterMemory.LORE_LINES,"time":LORE_SECONDS}
	return true

## A rift remnant's content (A3 world find): an unknown shape, an unknown
## recipe, else (or for a cache) matter added to `gains`. Returns the note.
func _take_find(actor: String, find: Dictionary, gains: Dictionary) -> String:
	var authority: DuskrootWorld = app.session.world
	var memory: MatterMemory = authority.player_matter(actor)
	authority.found_remnant(actor)
	# Every remnant also holds a little rift essence (A4).
	gains["essence"] = int(gains.get("essence",0))+MaterialRegistry.remnant_essence(int(find.get("seed",0)))
	var ancient := str(find.get("ancient",""))
	if not ancient.is_empty():
		# The newest unseen line, else the last one again (all three known).
		var line := authority.learn_lore(actor,ancient)
		lore_card = {"ancient":ancient,"line":line if line>0 else MatterMemory.LORE_LINES,"time":LORE_SECONDS}
	if find.kind=="shape":
		for shape: String in MaterialRegistry.DISCOVERABLE_SHAPES:
			if not memory.has_shape(shape) and authority.learn_shape(actor,shape):
				return DuskrootLocale.t("TOOL_LEARNED_SHAPE") % DuskrootLocale.t(RiftToolHud.OPTION_KEYS[shape])
	elif find.kind=="recipe":
		for recipe: String in MaterialRegistry.RECIPES:
			if not memory.has_recipe(recipe) and authority.learn_recipe(actor,recipe):
				return DuskrootLocale.t("TOOL_LEARNED_RECIPE") % DuskrootLocale.t("MAT_"+MaterialRegistry.result_of(recipe).to_upper())
	gains[find.material] = int(gains.get(find.material,0))+int(find.amount)
	return DuskrootLocale.t("TOOL_FOUND_CACHE") % [int(find.amount),DuskrootLocale.t("MAT_"+str(find.material).to_upper())]

## Shape discovery from a free Shape stroke (user rules 2026-09-26).
func _discover(cells: Array[Vector2i]) -> void:
	var top := base_level+steps
	var found: Array[String] = []
	var low := cells[0]
	var high := cells[0]
	var centre := Vector2.ZERO
	for cell: Vector2i in cells:
		low = Vector2i(mini(low.x,cell.x),mini(low.y,cell.y))
		high = Vector2i(maxi(high.x,cell.x),maxi(high.y,cell.y))
		centre += Vector2(cell)
	centre /= cells.size()
	if not closed() and cells.size()>=WALL_MIN_CELLS and cells.size()==path.size() and steps>=WALL_MIN_STEPS: found.append("wall")
	var span := high-low+Vector2i.ONE
	if span.x<=2 and span.y<=2 and steps>=PILLAR_MIN_STEPS: found.append("pillar")
	var own := {}
	for cell: Vector2i in cells: own[cell] = true
	var build := {"cells":own,"top":top,"centre":centre,"rises":[],"dir":Vector2i.ZERO}
	if not _builds.is_empty():
		var last: Dictionary = _builds[-1]
		var rise := top-int(last.top)
		var delta: Vector2 = centre-(last.centre as Vector2)
		var dir := Vector2i(signi(roundi(delta.x)),0) if absf(delta.x)>=absf(delta.y) else Vector2i(0,signi(roundi(delta.y)))
		if rise>=1 and rise<=2 and _touches(own,last.cells) and (last.dir==Vector2i.ZERO or last.dir==dir):
			build.rises = (last.rises as Array)+[rise]
			build.dir = dir
	_builds.append(build)
	if _builds.size()>8: _builds.pop_front()
	var rises: Array = build.rises
	if rises.size()+1>=STAIRS_BUILDS: found.append("stairs")
	if rises.size()+1>=RAMP_BUILDS and rises.all(func(r: int) -> bool: return r==1): found.append("ramp")
	var notes: Array[String] = []
	for shape: String in found:
		if app.session.world.learn_shape("local",shape):
			notes.append(DuskrootLocale.t("TOOL_LEARNED_SHAPE") % DuskrootLocale.t(RiftToolHud.OPTION_KEYS[shape]))
	if not notes.is_empty():
		_say(" · ".join(notes))
		changed.emit()

## True when two cell sets touch side by side without overlapping.
static func _touches(a: Dictionary, b: Dictionary) -> bool:
	var touching := false
	for cell: Vector2i in a:
		if b.has(cell): return false
		for step: Vector2i in TerrainEditAuthority.NEIGHBOURS:
			if b.has(cell+step): touching = true
	return touching

func _slash() -> void:
	if _cooldown>0.0: return
	var vitals: PlayerVitalsState = app.session.world.player_vitals("local")
	if vitals==null or not app.session.world.spend_rift_energy("local",vitals.rift_energy_max/SLASHES_PER_POOL):
		_say(DuskrootLocale.t("TOOL_NO_ENERGY"))
		return
	var feet: Vector3 = app.player.global_position
	var toward := target_point-feet
	toward.y = 0.0
	if toward.length_squared()<0.01: toward = Vector3(1,0,0)
	var slash := RiftFx.make_slash(element,feet+Vector3.UP*0.55,toward)
	slash.top_level = true
	world.add_child(slash)
	if app.mobs!=null: app.mobs.hit_arc(feet,toward,FIGHT_REACH,FIGHT_ARC_COS,FIGHT_DAMAGE)
	_cooldown = FIGHT_COOLDOWN

func _say(text: String) -> void:
	if text.is_empty(): return
	message = text
	_message_time = MESSAGE_SECONDS

func _process(delta: float) -> void:
	if app==null or world==null: return
	var active := _active()
	visible = active
	# The lore card also shows without the tool (Ancient traces, E).
	if not lore_card.is_empty():
		lore_card.time = float(lore_card.time)-delta
		if float(lore_card.time)<=0.0: lore_card = {}
	if not active:
		_cancel()
		return
	_cooldown = maxf(0.0,_cooldown-delta)
	_message_time = maxf(0.0,_message_time-delta)
	if _message_time<=0.0: message = ""
	if str(app.player.element)!=element:
		element = str(app.player.element)
		RiftFx.recolor_focus(focus,element)
		var fresh := RiftFx.make_beam(element)
		beam.material_override = fresh.material_override
		fresh.free()
	_aim()
	_follow_memory()
	if using and target_column!=null: _extend(target_column)
	var feet: Vector3 = app.player.global_position
	var right: Vector3 = app.camera.global_transform.basis.x
	right = Vector3(right.x,0.0,right.z).normalized()
	var time := Time.get_ticks_msec()/1000.0
	var hand := feet+right*0.75+Vector3.UP*(1.05+0.06*sin(time*2.2))
	if terrain_mode() and target_column!=null:
		# The crystal hangs exactly on the cursor: pulled from the ground hit
		# back along the camera ray, so it floats but projects onto the pointer.
		var toward_camera: Vector3 = app.camera.global_transform.basis.z
		var lift := FOCUS_HOVER+0.04*sin(time*2.2)
		focus.global_position = target_point+toward_camera*(lift/maxf(0.2,toward_camera.y))
	else:
		focus.global_position = hand
	(focus.get_node("Orbit") as Node3D).rotation.y = time*1.6
	(focus.get_node("Crystal") as Node3D).rotation.y = time*0.7
	beam.visible = using and terrain_mode()
	if beam.visible: RiftFx.update_beam(beam,hand,focus.global_position)
	_update_preview()

## Keeps the selections valid: a known building material (the first one
## learned is picked automatically) and a known template.
func _follow_memory() -> void:
	var memory := matter()
	if memory==null: return
	if not memory.knows(material):
		for id: String in MaterialRegistry.BUILDABLE:
			if memory.knows(id):
				material = id
				changed.emit()
				break
	if not memory.has_shape(current_template()):
		template = 0
		changed.emit()

## Target under the mouse, or the controller reticle around the player.
## Stable across levels (user feedback 2026-09-26: the selection flickered
## between two levels): a hit on a wall or edge is pushed a little into the
## ground, so it belongs to the column that owns that face; while a stroke is
## drawn the pointer is projected onto the horizontal plane of the stroke's
## start level instead of the terrain, so the drawn cells never jump.
func _aim() -> void:
	var feet: Vector3 = app.player.global_position
	var point := feet
	var inside := feet
	if _pad:
		var stick := Vector2(Input.get_joy_axis(0,JOY_AXIS_RIGHT_X),Input.get_joy_axis(0,JOY_AXIS_RIGHT_Y))
		var right: Vector3 = app.camera.global_transform.basis.x
		var down: Vector3 = -app.camera.global_transform.basis.z
		right = Vector3(right.x,0.0,right.z).normalized()
		down = Vector3(down.x,0.0,down.z).normalized()
		if stick.length()<PAD_DEADZONE:
			var facing: Vector3 = app.player.movement_vector(OctantFacing.screen_vector(app.player.facing),false)
			point = feet+facing.normalized()*2.0
		else:
			point = feet+(right*stick.x-down*stick.y)*PAD_REACH*minf(1.0,stick.length())
		var hit := world.terrain_ray(point.x,point.z,app.player.get_rid())
		if not hit.is_empty(): point = hit.position
		inside = point
	else:
		var mouse := get_viewport().get_mouse_position()
		var from: Vector3 = app.camera.project_ray_origin(mouse)
		var along: Vector3 = app.camera.project_ray_normal(mouse)
		if using and terrain_mode() and absf(along.y)>0.01:
			var level := float(base_level)*TerrainEdits.STEP_METRES
			var on_plane: Variant = Plane(Vector3.UP,level).intersects_ray(from,along)
			if on_plane!=null:
				target_point = on_plane
				target_column = TerrainEdits.column_at(target_point.x,target_point.z)
				return
		var query := PhysicsRayQueryParameters3D.create(from,from+along*200.0,PhysicsLayers.GROUND)
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty() or not (hit.collider as Node).has_meta("chunk_key"):
			target_column = null
			return
		point = hit.position
		inside = point-(hit.normal as Vector3)*AIM_INSET
	target_point = point
	target_column = TerrainEdits.column_at(inside.x,inside.z)

## Preview (user feedback 2026-09-26): while a stroke is drawn, a ghost body
## shows the result for the whole area at its target height: a translucent
## top in the material colour at the target level, outer walls down to the
## ground (Shape) or down into the cut (Dissolve), gold outline on top. One
## ImmediateMesh, rebuilt only when the plan changes. Without a stroke, the
## cursor cell is outlined at its own height.
func _update_preview() -> void:
	if not terrain_mode() or target_column==null:
		preview.hide()
		_preview_key = ""
		return
	var targets := []
	if using and not path.is_empty():
		targets = plan()
	else:
		var column: Vector2i = target_column
		targets = [[column.x,column.y,world.authority.height(column)]]
	var memory := matter()
	have = memory.amount(material) if memory!=null else 0
	var key := "%s|%d|%d|%d|%s|%s|%d|%s|%d" % [current_mode(),targets.size(),steps,base_level,str(targets[0]),str(targets[-1]),
		template,material,world.authority.revision()]
	if key==_preview_key and preview.visible: return
	_preview_key = key
	var heights := {}
	var goal := {}
	for entry: Array in targets:
		var column := Vector2i(entry[0],entry[1])
		heights[column] = world.authority.height(column)
		goal[column] = int(entry[2])
	need = 0
	if current_mode()=="shape" and using:
		for column: Vector2i in goal: need += maxi(0,int(goal[column])-int(heights[column]))
	var gold := Color(0.88,0.78,0.51,0.95)
	var tint: Color = MaterialRegistry.COLOURS.get(material,Color(0.88,0.78,0.51)) if current_mode()=="shape" else Color(0.55,0.85,0.95)
	if need>have:
		# Not enough material: the preview warns (red), release builds what it can.
		tint = Color(0.94,0.42,0.36)
		gold = Color(0.94,0.42,0.36,0.95)
	var top_fill := Color(tint,0.42)
	var wall_fill := Color(tint.darkened(0.25),0.3)
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 0.05
	var size := TerrainEdits.COLUMN_METRES
	var step := TerrainEdits.STEP_METRES
	var fills := current_mode()=="shape"
	if not fills:
		_cut_body(mesh,heights,goal,Color(tint,0.36),wall_fill,gold,w)
	for column: Vector2i in goal if fills else {}:
		var now: int = heights[column]
		var target: int = goal[column]
		# Shape only fills up and Dissolve only cuts down: unchanged cells
		# show at their own height.
		var result := maxi(now,target) if fills and current_template()!="level" else (mini(now,target) if not fills else target)
		var y := float(result)*step+0.03
		var low := Vector2(column)*size
		_quad(mesh,low,low+Vector2(size,size),y,top_fill if result!=now else Color(tint,0.18))
		for side: Array in SIDES:
			var next: Vector2i = column+side[0]
			var other := -2147483648
			if goal.has(next):
				var other_now: int = heights[next]
				var other_target: int = goal[next]
				other = maxi(other_now,other_target) if fills and current_template()!="level" else (mini(other_now,other_target) if not fills else other_target)
			if other<result:
				# Outline on the top edge, wall down to the lower neighbour
				# result or the current ground.
				_edge(mesh,low,side,size,w,y+0.005,gold)
				var bottom := float(maxi(other,mini(now,result)) if other!=-2147483648 else mini(now,result))*step
				if result!=now or other!=-2147483648: _wall(mesh,low,side,size,bottom+0.02,y,wall_fill)
	mesh.surface_end()
	preview.mesh = mesh
	preview.material_override = _ghost_through if not fills else _ghost
	preview.show()

## Dissolve ghost (user 2026-09-26: "the whole area like building"): the
## volume that will be removed, per column from the cut floor up to the
## current ground. Floor and rim are drawn for every cut column; a side wall
## only where the neighbour's removed span does not cover it, so the ghost
## reads as one hollow body, seen through the terrain.
func _cut_body(mesh: ImmediateMesh, heights: Dictionary, goal: Dictionary, floor_fill: Color, wall_fill: Color, gold: Color, w: float) -> void:
	var size := TerrainEdits.COLUMN_METRES
	var step := TerrainEdits.STEP_METRES
	for column: Vector2i in goal:
		var now: int = heights[column]
		var result := mini(now,int(goal[column]))
		var low := Vector2(column)*size
		var floor_y := float(result)*step+0.03
		var rim_y := float(now)*step+0.03
		_quad(mesh,low,low+Vector2(size,size),floor_y,floor_fill if result<now else Color(floor_fill,0.14))
		for side: Array in SIDES:
			var next: Vector2i = column+side[0]
			var other_low := now
			var other_high := now
			if goal.has(next):
				other_high = heights[next]
				other_low = mini(other_high,int(goal[next]))
			else:
				other_low = 2147483647
				other_high = 2147483647
			# Rim outline where the neighbour is not cut at all.
			if not goal.has(next) or other_low>=other_high: _edge(mesh,low,side,size,w,rim_y+0.005,gold)
			if result>=now: continue
			# Uncovered parts of [result, now] against [other_low, other_high].
			if other_low>result: _wall(mesh,low,side,size,floor_y,float(mini(now,other_low))*step+0.03,wall_fill)
			if other_high<now and other_high>result: _wall(mesh,low,side,size,float(other_high)*step+0.03,rim_y,wall_fill)

## Cell sides: neighbour offset, and the side's two corners (unit cell).
const SIDES := [[Vector2i(0,-1),Vector2(0,0),Vector2(1,0)],[Vector2i(1,0),Vector2(1,0),Vector2(1,1)],
	[Vector2i(0,1),Vector2(1,1),Vector2(0,1)],[Vector2i(-1,0),Vector2(0,1),Vector2(0,0)]]

## A thin gold strip along one top edge of a cell.
static func _edge(mesh: ImmediateMesh, low: Vector2, side: Array, size: float, w: float, y: float, colour: Color) -> void:
	var a: Vector2 = low+(side[1] as Vector2)*size
	var b: Vector2 = low+(side[2] as Vector2)*size
	var inward := Vector2(-(side[0] as Vector2i).x,-(side[0] as Vector2i).y)*w
	var points := [a,b,b+inward,a,b+inward,a+inward]
	for point: Vector2 in points:
		mesh.surface_set_color(colour)
		mesh.surface_add_vertex(Vector3(point.x,y,point.y))

## A vertical translucent wall on one cell side from `bottom` to `top` (m).
static func _wall(mesh: ImmediateMesh, low: Vector2, side: Array, size: float, bottom: float, top: float, colour: Color) -> void:
	if top-bottom<0.01: return
	var a: Vector2 = low+(side[1] as Vector2)*size
	var b: Vector2 = low+(side[2] as Vector2)*size
	for point: Vector3 in [Vector3(a.x,top,a.y),Vector3(b.x,top,b.y),Vector3(b.x,bottom,b.y),Vector3(a.x,top,a.y),Vector3(b.x,bottom,b.y),Vector3(a.x,bottom,a.y)]:
		mesh.surface_set_color(colour)
		mesh.surface_add_vertex(point)

static func _quad(mesh: ImmediateMesh, a: Vector2, b: Vector2, y: float, colour: Color) -> void:
	for point: Vector2 in [a,Vector2(b.x,a.y),b,a,b,Vector2(a.x,b.y)]:
		mesh.surface_set_color(colour)
		mesh.surface_add_vertex(Vector3(point.x,y,point.y))
