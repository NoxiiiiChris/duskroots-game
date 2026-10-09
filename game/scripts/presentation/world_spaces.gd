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
## `edits/`, written with every save like the overworld's. Until the next
## save a left cave's unsaved state is kept here, and "load last save" drops
## it with the overworld's unsaved edits.
##
## Local host only for now: the swap is the presentation of "this player is
## in that space". A5 replicates spaces server-side (the layout, the rifts
## and every edit are deterministic and serialisable).

signal arrived(space: String)

## Physics frames a re-entered overworld's colliders take to register before
## the player stands on them again.
const SETTLE_FRAMES := 3
enum {IDLE, LOADING, RETURNING}

var app: Node3D
## The rift whose cave is open; empty in the overworld.
var rift := {}
var gates: RiftGates
## The parked overworld: {world, mobs, base, tool, particles, gates}.
var _overworld := {}
var _return_position := Vector3.ZERO
## Left caves with unsaved state: rift id -> {edits, structures, folder}.
var _kept := {}
var _state := IDLE
var _settle := 0

static func create(owner_app: Node3D) -> WorldSpaces:
	var result := WorldSpaces.new()
	result.name = "WorldSpaces"
	result.app = owner_app
	return result

## A fresh world was opened (App.open_world): its overworld gets its gates.
func open() -> void:
	close()
	if app.world_root is GeneratedWorld: gates = _add_gates(app.world_root,[])

## Frees what the open world left behind here (App.close_world).
func close() -> void:
	for node: Variant in [_overworld.get("world"),_overworld.get("mobs"),_overworld.get("base")]:
		if node!=null and is_instance_valid(node):
			if node is GeneratedWorld: (node as GeneratedWorld).shut()
			(node as Node).free()
	_overworld = {}
	_kept.clear()
	rift = {}
	gates = null
	_state = IDLE

## True while the player is between two spaces.
func busy() -> bool:
	return _state!=IDLE

func in_cave() -> bool:
	return not rift.is_empty()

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
	var layout := CaveLayout.create(WorldSeed.create(overworld.seed_text),id,int(through.tier))
	if layout==null: return false
	_hold_player()
	_return_position = app.player.position
	overworld.parked = true
	_overworld = {"world":overworld,"mobs":app.mobs,"base":app.base,"tool":app.tool,"particles":app.particles,"gates":gates}
	for node: Variant in [app.base,app.mobs,overworld]:
		if node!=null: app.remove_child(node)
	var cave := GeneratedWorld.new()
	cave.seed_text = overworld.seed_text
	cave.space = id
	cave.cave = layout
	cave.edits_folder = cave_folder(id)
	if _kept.has(id):
		cave.edits = _kept[id].edits
		cave.structures = _kept[id].structures
		cave.keeps_edits = true
		_kept.erase(id)
	rift = through
	_mount(cave,null,[RiftGates.exit_gate(layout,through)])
	_state = LOADING
	return true

## Steps from the open cave back to the overworld, beside its rift.
func leave() -> bool:
	if busy() or not in_cave(): return false
	_hold_player()
	_drop_cave()
	var overworld: GeneratedWorld = _overworld.world
	app.world_root = overworld
	app.mobs = _overworld.mobs
	app.base = _overworld.base
	app.tool = _overworld.tool
	app.particles = _overworld.particles
	gates = _overworld.gates
	for node: Variant in [overworld,app.mobs,app.base]:
		if node!=null: app.add_child(node)
	overworld.parked = false
	app.tool_hud.configure(app.tool)
	_overworld = {}
	rift = {}
	_settle = SETTLE_FRAMES
	_state = RETURNING
	return true

## Writes every space's changed edits and structures (with every save).
func flush_all() -> Dictionary:
	var worlds: Array = [app.world_root]
	if _overworld.has("world"): worlds.append(_overworld.world)
	for world: Variant in worlds:
		if not world is GeneratedWorld: continue
		var flushed: Dictionary = (world as GeneratedWorld).flush_edits()
		if not flushed.ok: return flushed
	for id: String in _kept:
		var entry: Dictionary = _kept[id]
		if str(entry.folder).is_empty(): continue
		var flushed: Dictionary = (entry.edits as TerrainEdits).flush(entry.folder)
		if flushed.ok: flushed = (entry.structures as StructureLayer).flush(entry.folder)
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
	return {"ok":true,"message":""}

func _physics_process(_delta: float) -> void:
	if _state==IDLE or app.player==null: return
	var world := app.world_root as GeneratedWorld
	if _state==RETURNING:
		_settle -= 1
		if _settle<=0: _arrive(_return_position)
		return
	world.prepare_spawn_for(app.player)
	if world.status=="FAILED_FALLBACK":
		# The cave did not load: back to where the player came from.
		_state = IDLE
		leave()
	elif world.status=="READY":
		_arrive(world.ready_spawn)

func _process(_delta: float) -> void:
	if gates!=null and app.player!=null:
		gates.point_out(app.player.global_position,not busy() and app.started and not app.menu_open)

func _hold_player() -> void:
	app.player.set_physics_process(false)
	app.player.controls_enabled = false
	app.player.velocity = Vector3.ZERO

func _arrive(position: Vector3) -> void:
	_state = IDLE
	var player: CharacterBody3D = app.player
	player.position = position
	player.bounds = app.world_root.play_bounds()
	player.safe_spawn = position
	player.velocity = Vector3.ZERO
	player.fall_watch.forget()
	player.read_ground(app.world_root)
	app.last_safe_position = position
	app.focus = position+Vector3(0,0,-1)
	app.place_camera()
	app.world_root.set_focus(position)
	player.set_physics_process(true)
	player.controls_enabled = true
	arrived.emit(str(rift.get("id","")))

## Makes `world` the app's world with everything bound to it.
func _mount(world: GeneratedWorld, mobs: MobDirector, fixed_gates: Array[Dictionary]) -> void:
	app.world_root = world
	app.mobs = mobs
	app.near_trace = null
	app.add_child(world)
	app.player.position = world.spawn_point()
	app._configure_edit_authority()
	gates = _add_gates(world,fixed_gates)

func _add_gates(world: GeneratedWorld, fixed_gates: Array[Dictionary]) -> RiftGates:
	var result := RiftGates.create(world,fixed_gates)
	world.add_child(result)
	return result

## Frees the open cave's world; what it holds unsaved is kept.
func _drop_cave() -> void:
	var cave := app.world_root as GeneratedWorld
	_kept[cave.space] = {"edits":cave.edits,"structures":cave.structures,"folder":cave.edits_folder}
	for node: Variant in [app.base,app.mobs,cave]:
		if node!=null and is_instance_valid(node):
			app.remove_child(node)
			(node as Node).queue_free()
