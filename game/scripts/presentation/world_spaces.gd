class_name WorldSpaces
extends Node
## The spaces of the open world (A4.8 caves, user 2026-10-09): the overworld
## and, behind each rift, a cave of its own. A space is one GeneratedWorld
## with everything bound to it (rift tool, base controller, mobs, world
## sounds); the player, the session and the HUD stay. Stepping through a rift
## swaps the app's world: the overworld is parked out of the scene tree as it
## stands (so the way back is at once), a cave is built from its layout and
## freed again on leaving.
##
## A cave stays as it was left (natural caves are persistent): its edits and
## structures live in its own folder `caves/<rift id>/` beside the world's
## `edits/`, written with every save like the overworld's, and with them
## what the player has seen of it (CaveMemory). Until the next
## save a left cave's unsaved state is kept here, and "load last save" drops
## it with the overworld's unsaved edits.
##
## The way through is the Riss-Sog (user 2026-10-09): a pixel raster spreads
## from the rift over the world until nothing of it is left, the spaces are
## swapped in the dark, and the raster uncovers the other side from its rift
## (the shader global rift_sog of cutaway.gdshaderinc, drawn in the world,
## never an overlay), in steps of the world's 100 ms beat. The player is
## held meanwhile. One after the other (user 2026-10-09): first the rift
## draws the figure in, then the raster closes; on the other side the raster
## opens, then the rift throws the figure out (RiftPassage). Without the
## figure's clips the raster alone is the way through. The cave's plan
## (CavePlan) is made on a worker from the key on (user 2026-10-20): the
## pull and the closing raster cover it, and a raster that has closed before
## the plan stands stays closed until it does.
##
## Local host only for now: the swap is the presentation of "this player is
## in that space". A5 replicates spaces server-side (the layout, the rifts
## and every edit are deterministic and serialisable).

signal arrived(space: String)

## Physics frames a re-entered overworld's colliders take to register before
## the player stands on them again.
const SETTLE_FRAMES := 3
## The role under which a passage keeps its cave's creature libraries
## (CreatureLibraries), from the way in until the cave is left.
const CAVE_ROLE := "cave"
## The Riss-Sog: how far it reaches when the world is whole (m, past the
## screen's corners), its raster band (m), and how long it closes and opens.
const SOG_REACH := 34.0
const SOG_BAND := 5.0
const SOG_CLOSE_SECONDS := 0.9
const SOG_OPEN_SECONDS := 1.1
const BEAT_SECONDS := 0.1
enum {IDLE, PULLING, CLOSING, LOADING, RETURNING, OPENING, THROWING}

var app: Node3D
## The rift whose cave is open; empty in the overworld.
var rift := {}
var gates: RiftGates
## What the player has seen of the open cave; null in the overworld.
var memory: CaveMemory
## The parked overworld: {world, mobs, base, tool, particles, gates}.
var _overworld := {}
var _return_position := Vector3.ZERO
## The gate the player comes out of on the other side.
var _gate := Vector3.ZERO
## The figure's part of the way (drawn in, thrown out).
var _passage := RiftPassage.new()
## Left caves with unsaved state: rift id -> {edits, structures, folder,
## memory}.
var _kept := {}
var _state := IDLE
var _settle := 0
## The running Riss-Sog: its ground centre, its time (s) and what follows
## its closing (a Callable).
var _sog_centre := Vector2.ZERO
var _sog_time := 0.0
var _after_close := Callable()
## Where the figure lands on the other side.
var _landing := Vector3.ZERO
## The plan of the cave being entered while a worker makes it (null once it
## is taken), and the plan taken, kept until the cave is swapped in.
var _planning: CavePlan.Job
var _plan: CavePlan

static func create(owner_app: Node3D) -> WorldSpaces:
	var result := WorldSpaces.new()
	result.name = "WorldSpaces"
	result.app = owner_app
	return result

## A fresh world was opened (App.open_world): its overworld gets its gates.
func open() -> void:
	close()
	if app.world_root is GeneratedWorld: gates = _furnish(app.world_root,[])

## Frees what the open world left behind here (App.close_world).
func close() -> void:
	# The parked nodes leave through the scene tree like every other world,
	# so what they hold is released the usual way.
	for node: Variant in [_overworld.get("world"),_overworld.get("mobs"),_overworld.get("base")]:
		if node!=null and is_instance_valid(node):
			if node is GeneratedWorld: (node as GeneratedWorld).parked = false
			app.add_child(node)
			app.remove_child(node)
			(node as Node).queue_free()
	_overworld = {}
	_kept.clear()
	rift = {}
	gates = null
	_drop_plan()
	# A cave closed with its world keeps no creature library either.
	CreatureLibraries.disown_role(self,CAVE_ROLE)
	_forget()
	_passage.release(app.player,app.player.position if app.player!=null else Vector3.ZERO)
	_state = IDLE
	_sog_off()

## How far the cave's dark has taken the place of the sky (0 .. 1): the
## atmosphere follows it (App.apply_atmosphere).
func darkness() -> float:
	var closed := 1.0
	if _state==CLOSING: closed = clampf(_sog_time/SOG_CLOSE_SECONDS,0.0,1.0)
	elif _state==OPENING: closed = 1.0-clampf(_sog_time/SOG_OPEN_SECONDS,0.0,1.0)
	elif _state==IDLE or _state==PULLING or _state==THROWING: closed = 0.0
	return 1.0 if in_cave() else closed

## True while the player is between two spaces.
func busy() -> bool:
	return _state!=IDLE

func in_cave() -> bool:
	return not rift.is_empty()

## The open cave's way out (its exit gate), null outside a cave.
func way_out() -> Variant:
	if not in_cave() or gates==null or gates.fixed.is_empty(): return null
	return gates.fixed[0].origin

## The folder of a cave's edits and structures ("" in an unsaved world).
func cave_folder(id: String) -> String:
	if app.descriptor==null: return ""
	return app.catalogue.folder_for(app.descriptor.world_id)+"/"+WorldCatalogue.CAVES_FOLDER+"/"+id

## E at a gate: steps through it. True when the key was a gate's.
func interact() -> bool:
	if busy() or gates==null or app.player==null: return false
	var gate := gates.gate_at(app.player.global_position)
	if gate.is_empty(): return false
	if in_cave(): leave()
	else: enter(gate)
	return true

## Steps from the overworld into the cave behind `through` (a TerrainRifts
## site). False when no cave can be made of it.
func enter(through: Dictionary) -> bool:
	var overworld := app.world_root as GeneratedWorld
	if busy() or in_cave() or overworld==null or overworld.status!="READY" or overworld.is_stage(): return false
	var id := str(through.get("id",""))
	if TerrainRifts.region_from_id(id)==null: return false
	var seed := WorldSeed.create(overworld.seed_text)
	var tier := int(through.tier)
	# A cave is built at the layout version saved with it (CaveVersion); one
	# this game does not know is refused (CaveVersion.UNKNOWN fails can_create).
	var version := CaveVersion.of(cave_folder(id))
	if not CaveLayout.can_create(seed,id,tier,version): return false
	var origin: Vector3 = through.get("origin",Vector3.ZERO)
	# On the main thread the plan held this frame for 42 ms (2026-10-20).
	_planning = CavePlan.Job.start(seed,id,tier,str(through.get("element","")),Vector2(origin.x,origin.z),version)
	_return_position = app.player.position
	_hold_player()
	_depart(through.origin,_swap_in.bind(through))
	return true

## Takes the worker's plan over once it is done. The cave's creatures load
## from then on, during the pull: asked for at the mounting, the arrival
## waited 0.9 s for them after the cave was ready (2026-10-14). The passage
## keeps them until the cave is left (CreatureLibraries).
func _take_plan() -> void:
	if not _planning.done(): return
	_plan = _planning.take()
	_planning = null
	if _plan!=null: MobDirector.ask_cave_libraries(app,_plan,self,CAVE_ROLE)

## Ends a plan still being made (waiting for its worker) and drops one taken.
func _drop_plan() -> void:
	if _planning!=null: _planning.shut()
	_planning = null
	_plan = null

func _swap_in(through: Dictionary) -> void:
	var plan := _plan
	_plan = null
	if plan==null:
		# No cave could be made of the rift: the overworld, never left, opens
		# again round it.
		_gate = through.get("origin",_return_position)
		_settle = SETTLE_FRAMES
		_state = RETURNING
		return
	var layout := plan.layout
	var overworld := app.world_root as GeneratedWorld
	var id := str(through.id)
	_leave_screen(overworld)
	overworld.parked = true
	_overworld = {"world":overworld,"mobs":app.mobs,"base":app.base,"tool":app.tool,"particles":app.particles,"gates":gates}
	for node: Variant in [app.base,app.mobs,overworld]:
		if node!=null: app.remove_child(node)
	var cave := GeneratedWorld.new()
	cave.seed_text = overworld.seed_text
	cave.space = id
	cave.cave = layout
	cave.edits_folder = cave_folder(id)
	# One chunk cache for the overworld and its caves (plan item 3a): one
	# budget, and a cave entered again finds its chunks.
	cave.chunk_cache = overworld.chunk_cache
	memory = CaveMemory.create(layout)
	memory.load_folder(cave.edits_folder)
	if _kept.has(id):
		cave.edits = _kept[id].edits
		cave.structures = _kept[id].structures
		cave.hollows = _kept[id].hollows
		cave.keeps_edits = true
		memory = _kept[id].memory
		_kept.erase(id)
	CaveMemory.show(memory)
	rift = through
	_mount(cave,[RiftGates.exit_gate(layout,through)])
	_gate = gates.fixed[0].origin
	app.tool.take_over(_overworld.tool)
	_state = LOADING

## Steps from the open cave back to the overworld, beside its rift.
func leave() -> bool:
	if busy() or not in_cave(): return false
	_hold_player()
	var gate: Dictionary = gates.fixed[0] if gates!=null and not gates.fixed.is_empty() else {}
	_depart(gate.get("origin",app.player.position),_swap_out)
	return true

func _swap_out() -> void:
	_leave_screen(app.world_root as GeneratedWorld)
	_drop_cave()
	var overworld: GeneratedWorld = _overworld.world
	app.world_root = overworld
	app.mobs = _overworld.mobs
	app.base = _overworld.base
	(_overworld.tool as RiftTool).take_over(app.tool)
	app.tool = _overworld.tool
	app.particles = _overworld.particles
	gates = _overworld.gates
	for node: Variant in [overworld,app.mobs,app.base]:
		if node!=null: app.add_child(node)
	overworld.parked = false
	app.tool_hud.configure(app.tool)
	app.wheel_hud.configure(app.tool)
	_overworld = {}
	_sog_centre = rift.get("centre",Vector2(_return_position.x,_return_position.z))
	_gate = rift.get("origin",_return_position)
	rift = {}
	_settle = SETTLE_FRAMES
	_state = RETURNING

## Writes every space's changed edits and structures (with every save).
func flush_all() -> Dictionary:
	var worlds: Array = [app.world_root]
	if _overworld.has("world"): worlds.append(_overworld.world)
	for world: Variant in worlds:
		if not world is GeneratedWorld: continue
		# A cave's layout version goes first: nothing of it is saved without it.
		var cave := world as GeneratedWorld
		if cave.cave!=null:
			var versioned := CaveVersion.write(cave.edits_folder,cave.cave.version)
			if not versioned.ok: return versioned
		var flushed: Dictionary = cave.flush_edits()
		if not flushed.ok: return flushed
	if memory!=null:
		var remembered := memory.flush((app.world_root as GeneratedWorld).edits_folder)
		if not remembered.ok: return remembered
	for id: String in _kept:
		var entry: Dictionary = _kept[id]
		if str(entry.folder).is_empty(): continue
		var versioned := CaveVersion.write(entry.folder,int(entry.version))
		if not versioned.ok: return versioned
		var flushed := RegionCommit.save(entry.folder,[entry.edits,entry.structures,entry.hollows])
		if flushed.ok: flushed = (entry.memory as CaveMemory).flush(entry.folder)
		if not flushed.ok: return flushed
	return {"ok":true,"message":""}

## Drops every space's unsaved edits and re-reads the saved ones ("load last
## save").
func reload_all() -> Dictionary:
	# A left cave reads its folder again when it is entered next.
	_kept.clear()
	var worlds: Array = [app.world_root]
	if _overworld.has("world"): worlds.append(_overworld.world)
	for world: Variant in worlds:
		if not world is GeneratedWorld: continue
		var reloaded: Dictionary = (world as GeneratedWorld).reload_edits()
		if not reloaded.ok: return reloaded
	if memory!=null:
		var cave := app.world_root as GeneratedWorld
		memory = CaveMemory.create(cave.cave)
		memory.load_folder(cave.edits_folder)
		CaveMemory.show(memory)
	return {"ok":true,"message":""}

func _physics_process(_delta: float) -> void:
	if (_state!=LOADING and _state!=RETURNING) or app.player==null: return
	var world := app.world_root as GeneratedWorld
	if _state==RETURNING:
		_settle -= 1
		if _settle<=0: _arrive(_return_position)
		return
	world.prepare_spawn_for(app.player)
	if world.status=="FAILED_FALLBACK":
		# The cave did not load: back to where the player came from.
		_swap_out()
	# The cave's creatures spawn with their chunks: their libraries are
	# loaded while the passage is dark (MobDirector.creatures_loaded).
	elif world.status=="READY" and (app.mobs==null or app.mobs.creatures_loaded()):
		_arrive(world.ready_spawn)

func _process(delta: float) -> void:
	if _planning!=null: _take_plan()
	if _state==CLOSING or _state==OPENING: _run_sog(delta)
	elif _state==PULLING or _state==THROWING: _run_passage()
	# The tool's crystal floats at the figure's hand: gone with it in a rift.
	if busy() and app.tool!=null and app.player!=null: app.tool.visible = app.player.visible
	# The figure's glow leaves its mark on the cave's memory.
	if memory!=null and app.player!=null and (_state==IDLE or _state==OPENING or _state==THROWING):
		if memory.visit(Vector2(app.player.global_position.x,app.player.global_position.z)): memory.texture()
	if gates!=null and app.player!=null:
		gates.point_out(app.player.global_position,not busy() and app.started and not app.menu_open)

func _hold_player() -> void:
	app.player.stillness.hold_physics(PlayerStillness.TRAVEL)
	app.player.stillness.block_input(PlayerStillness.TRAVEL)
	app.player.velocity = Vector3.ZERO

## The way out of this space through the gate at `gate`: the rift draws the
## figure in, then the Riss-Sog closes on it; `then` runs once nothing is left.
func _depart(gate: Vector3, then: Callable) -> void:
	_sog_centre = Vector2(gate.x,gate.z)
	_after_close = then
	if _passage.pull(app.player,gate): _state = PULLING
	else: _close()

func _run_passage() -> void:
	if not _passage.update(): return
	if _state==PULLING: _close()
	else: _land()

## Starts the Riss-Sog closing on its centre.
func _close() -> void:
	_sog_time = 0.0
	_state = CLOSING
	_set_sog(SOG_REACH)

func _run_sog(delta: float) -> void:
	_sog_time += delta
	# The raster moves on the world's beat.
	var beat := floorf(_sog_time/BEAT_SECONDS)*BEAT_SECONDS
	if _state==CLOSING:
		var left := 1.0-clampf(beat/SOG_CLOSE_SECONDS,0.0,1.0)
		_set_sog(lerpf(-SOG_BAND,SOG_REACH,left))
		# Closed, it waits in the dark for a cave's plan still being made.
		if _sog_time>=SOG_CLOSE_SECONDS and _planning==null:
			var then := _after_close
			_after_close = Callable()
			then.call()
	else:
		var open := clampf(beat/SOG_OPEN_SECONDS,0.0,1.0)
		_set_sog(lerpf(-SOG_BAND,SOG_REACH,open))
		if _sog_time>=SOG_OPEN_SECONDS:
			_sog_off()
			# The other side is whole: its rift throws the figure out.
			if _passage.throw(app.player,_gate,_landing): _state = THROWING
			else: _land()

## The player is on the other side and moves again.
func _land() -> void:
	_state = IDLE
	if app.tool!=null: app.tool.visible = true
	app.player.fall_watch.forget()
	app.player.stillness.unblock_input(PlayerStillness.TRAVEL)
	arrived.emit(str(rift.get("id","")))

## The raster's reach from its centre (m; at -SOG_BAND nothing is left).
func _set_sog(reach: float) -> void:
	CutawayGlobals.put(CutawayGlobals.RIFT_SOG,Vector4(_sog_centre.x,_sog_centre.y,reach,SOG_BAND))

func _sog_off() -> void:
	CutawayGlobals.put(CutawayGlobals.RIFT_SOG,Vector4.ZERO)

## `world` is about to leave the screen: its views let go of the shaders.
func _leave_screen(world: GeneratedWorld) -> void:
	if world==null or world.structure_view==null: return
	world.structure_view.cutaway.set_room({},true)
	world.structure_view.depth_view.forget()

func _arrive(position: Vector3) -> void:
	var player: CharacterBody3D = app.player
	# A figure the rift drew in stays in it until the raster has opened; one
	# no clip throws out stands there as the raster opens.
	_landing = position
	if RiftPassage.throws(player): player.visible = false
	else: _passage.release(player,position)
	player.position = position
	player.reset_physics_interpolation()
	player.bounds = app.world_root.play_bounds()
	player.safe_spawn = position
	player.velocity = Vector3.ZERO
	player.fall_watch.forget()
	player.read_ground(app.world_root)
	app.last_safe_position = position
	app.focus = position+Vector3(0,0,-1)
	app.place_camera()
	app.world_root.set_focus(position)
	player.stillness.release_physics(PlayerStillness.TRAVEL)
	# The other side opens from its gate.
	if in_cave(): _sog_centre = (app.world_root as GeneratedWorld).cave.exit_centre
	_sog_time = 0.0
	_state = OPENING
	_set_sog(-SOG_BAND)

## Makes the cave `world` the app's world with everything bound to it: its
## own mobs (CaveSpawns), its gates and glows.
func _mount(world: GeneratedWorld, fixed_gates: Array[Dictionary]) -> void:
	app.world_root = world
	app.near_trace = null
	app.add_child(world)
	app.mobs = MobDirector.new()
	app.mobs.name = "CaveMobs"
	app.add_child(app.mobs)
	app.mobs.configure(world,app.player,app.session.world)
	app.player.position = world.spawn_point()
	app.player.reset_physics_interpolation()
	app.world_load.configure_edit_authority()
	gates = _furnish(world,fixed_gates)

## Gives a world its gates and its glows.
func _furnish(world: GeneratedWorld, fixed_gates: Array[Dictionary]) -> RiftGates:
	var result := RiftGates.create(world,fixed_gates)
	world.add_child(result)
	world.add_child(WorldGlows.create(app,world))
	return result

func _exit_tree() -> void:
	# Every pool task is waited for.
	_drop_plan()

## Frees the open cave's world; what it holds unsaved is kept.
func _drop_cave() -> void:
	var cave := app.world_root as GeneratedWorld
	_kept[cave.space] = {"edits":cave.edits,"structures":cave.structures,"hollows":cave.hollows,"folder":cave.edits_folder,"memory":memory,"version":cave.cave.version}
	_forget()
	for node: Variant in [app.base,app.mobs,cave]:
		if node!=null and is_instance_valid(node):
			app.remove_child(node)
			(node as Node).queue_free()
	# The cave's creature libraries are no longer kept for the passage.
	CreatureLibraries.disown_role(self,CAVE_ROLE)

## The open cave's memory leaves the screen.
func _forget() -> void:
	memory = null
	CaveMemory.show(null)
