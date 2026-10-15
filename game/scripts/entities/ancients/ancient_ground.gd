class_name AncientGround
extends RefCounted
## The ground sets an Ancient wears and keeps (the user, 2026-10-15: only the
## sets of the biomes round the figure, loaded ahead on threads, released by
## owner counting). Its base (body, layers, the default set) is the figure's
## while it exists; a further set is a part of its own (AncientLook.set_key),
## asked for when the ground under the figure wants it, and owned while its
## biome lies within RADIUS_M of the figure. One beyond RADIUS_M +
## HYSTERESIS_M is let go (CreatureLibraries releases it after its grace).
## A set another figure loaded is owned all the same (Codex, read m): it stays
## while either figure needs it. The figure wears the set it has until a
## wanted one is held; the change is AncientLook.present's, frames, pose and
## textures at once.
##
## MEASURED (2026-10-15, the release template, a window, one warm run):
## Gaiathyr's stone set, 128 strips, loaded on threads in 178 ms and built on
## a worker in 17 ms; READ: its fastest gait, the charge, is 4.2 m/s.

## The sets of the biomes within this distance of the figure are owned (m).
const RADIUS_M := 16.0
## Owned sets are let go beyond RADIUS_M + this (m): no change at a border.
const HYSTERESIS_M := 8.0
## The ground round the figure is read again when the figure enters another
## square of this side (m), or when a chunk within reach comes in. Every
## terrain cell within reach is read (TerrainPresenter.CELL_METRES).
const LOOK_M := 4.0
## The role under which the figure owns a set: ROLE + the set's name.
const ROLE := "ground:"
const NO_SQUARE := Vector2i(2147483647,2147483647)

var actor: Node3D
var look: AncientLook
var loader: CreatureFrameLoader
var schema := 0
var _square := NO_SQUARE
var _owned := {}
## The world whose chunk arrivals make the figure look round again.
var _world: Node

func _init(owner_actor: Node3D, figure_look: AncientLook, figure_loader: CreatureFrameLoader, library_schema: int) -> void:
	actor = owner_actor
	look = figure_look
	loader = figure_loader
	schema = library_schema

## The ground under the figure at a pose: its set worn from the next present
## on where it is held, asked for (and owned) in any case.
func pick(world: Node) -> void:
	var at := actor.global_position
	var cell: Dictionary = world.cell_at(at.x,at.z) if world!=null and world.has_method("cell_at") else {}
	look.wear_ground(str(cell.get("biome","")))
	ask(look.wanted_set)

## Owns a further set and loads it (the app's loader) where it is not held.
## The default set is the base's. A run without loader threads builds it at
## once, as every library there is (noted: CreatureFrameLoader.built_on_use).
func ask(ground: String) -> void:
	if ground.is_empty() or ground==look.default_set() or _owned.has(ground): return
	_owned[ground] = true
	var key := AncientLook.set_key(look.root,ground)
	if look.held_set(ground):
		CreatureLibraries.own(key,actor,ROLE+ground)
	elif loader==null or not is_instance_valid(loader) or not loader.threaded:
		CreatureLibraries.own(key,actor,ROLE+ground)
		look._fx_frames(ground)
	else:
		AncientLook.announce_set(loader,look.root,schema,ground)
		loader.request([key] as Array[String],func() -> void: pass,actor,ROLE+ground)

## The sets round the figure, when it entered another square or a chunk came
## in: those within RADIUS_M owned and asked for, those beyond RADIUS_M +
## HYSTERESIS_M let go (never the one worn or wanted).
func look_round(world: Node) -> void:
	if world==null or not world.has_method("cell_at"): return
	_listen(world)
	var at := actor.global_position
	var square := Vector2i(floori(at.x/LOOK_M),floori(at.z/LOOK_M))
	if square==_square: return
	_square = square
	var near := {}
	var kept := {look.ground_set:true,look.wanted_set:true}
	var reach := RADIUS_M+HYSTERESIS_M
	var cell_m := TerrainPresenter.CELL_METRES
	var steps := ceili(reach/cell_m)+1
	var centre := Vector2(at.x,at.z)
	var under := Vector2(floorf(at.x/cell_m),floorf(at.z/cell_m))
	for dx in range(-steps,steps+1):
		for dz in range(-steps,steps+1):
			# The middle of each terrain cell round the one under the figure.
			var middle := (under+Vector2(dx+0.5,dz+0.5))*cell_m
			var distance := middle.distance_to(centre)
			if distance>reach: continue
			var cell: Dictionary = world.cell_at(middle.x,middle.y)
			if cell.is_empty(): continue
			var ground := look.set_of(str(cell.get("biome","")))
			kept[ground] = true
			if distance<=RADIUS_M: near[ground] = true
	for ground: String in near: ask(ground)
	for ground: String in _owned.keys():
		if kept.has(ground): continue
		_owned.erase(ground)
		CreatureLibraries.disown(AncientLook.set_key(look.root,ground),actor,ROLE+ground)

## Follows the chunk arrivals of `world` (one world at a time).
func _listen(world: Node) -> void:
	if world==_world or not world.has_signal("chunk_resident"): return
	if _world!=null and is_instance_valid(_world) and _world.is_connected("chunk_resident",_on_resident): _world.disconnect("chunk_resident",_on_resident)
	_world = world
	world.connect("chunk_resident",_on_resident)

## A chunk within reach came in: its cells are read at the next look round
## (a figure that stands still sees new ground too, Codex read m).
func _on_resident(_key: String, coord: ChunkCoord) -> void:
	if coord==null or not actor.is_inside_tree(): return
	var size := ChunkRuntimeCoordinator.CHUNK_METRES
	var middle := Vector2((coord.x+0.5)*size,(coord.y+0.5)*size)
	if middle.distance_to(Vector2(actor.global_position.x,actor.global_position.z))<=RADIUS_M+HYSTERESIS_M+size: _square = NO_SQUARE

## The sets this figure owns now (tests).
func owned() -> Array:
	return _owned.keys()

## The further ground set of the biome at `at` on `world`'s resident ground,
## for a figure of the held library `library_root` about to come out there;
## "" for its default set, or where nothing is known.
static func spawn_set(world: Node, library_root: String, at: Vector3) -> String:
	var held: Dictionary = AncientLook._libraries.get(library_root,{})
	if not at.is_finite() or held.is_empty() or world==null or not world.has_method("cell_at"): return ""
	var fx: Dictionary = held.data.get("fx",{})
	var biome := str((world.cell_at(at.x,at.z) as Dictionary).get("biome",""))
	var wanted: String = AncientLook.GROUND_SETS.get(biome,str(fx.get("default_ground","")))
	return wanted if wanted in fx.get("grounds",[]) and wanted!=str(fx.get("default_ground","")) else ""
