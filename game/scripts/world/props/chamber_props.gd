class_name ChamberProps
extends RefCounted
## The pieces of a cave's warden chamber on the chunks they stand on (split
## out of WorldPropField, A4.8 boss rooms): a version 1 chamber's placeholder
## pillars (CavePillarLook) and a boss hall's room plan (BossRoom, shown by
## BossRoomLook until its props pass their art gates). Every piece is
## protected like a ruin: it blocks the columns under it for edits and never
## dissolves (user 2026-10-16 for the pillars; the room's small decoration
## breaks for the visit with its own package); none stands under a plate.
## Owned by WorldPropField, which hands itself in with every call (no
## reference back, so the two never hold each other).

## A room piece protects the columns of its whole footprint
## (BossRoomKit.reach) and this much round it (m), so a column a body's edge
## only touches is held too.
const CLAIM_SLACK := 0.05

## The cave's chamber, planned once per cave: {cave, of: CaveChamber.of}.
var _chamber := {}
## The state its seal and shrine show (BossRoomLook.READY, FIGHT, CALM), also
## on those built later, as their chunks come in.
var room_state := BossRoomLook.CALM

## Shows `state` on the boss room's seal and shrine (CaveResidents: its
## warden ready, fighting or calm; CALM without a warden).
func show(field: WorldPropField, state: String) -> void:
	room_state = state
	if field.world==null or not field.world.is_inside_tree(): return
	var tree := field.world.get_tree()
	for node: Node in tree.get_nodes_in_group(BossRoomLook.SEAL_GROUP)+tree.get_nodes_in_group(BossRoomLook.SHRINE_GROUP):
		if field.world.is_ancestor_of(node): BossRoomLook.show_state(node as Node3D,state)

## The chamber of `field`'s cave (CaveChamber.of, planned once per cave).
func chamber(field: WorldPropField) -> Dictionary:
	var world := field.world
	if _chamber.is_empty() or _chamber.get("cave")!=world.cave: _chamber = {"cave":world.cave,"of":CaveChamber.of(world.runtime.seed,world.finds)}
	return _chamber.of

## The chamber's pieces that stand on chunk `chunk` (its body and key), on
## the ground as it is, as jobs of that chunk.
func place(field: WorldPropField, body: StaticBody3D, key: String, chunk: Vector2i) -> void:
	if field.world.finds==null: return
	var of := chamber(field)
	if of.has("props"): _place_room(field,body,key,chunk,of,self)
	else: _place_pillars(field,body,key,chunk,of)

static func _place_pillars(field: WorldPropField, body: StaticBody3D, key: String, chunk: Vector2i, of: Dictionary) -> void:
	var world := field.world
	var pillars: Array = of.get("pillars",[])
	for index in range(pillars.size()):
		var spot: Vector2 = pillars[index]
		if CaveChamber.chunk_of(spot)!=chunk: continue
		world.queue_job("prop",key,func() -> void:
			var column := TerrainEdits.column_at(spot.x,spot.y)
			if field._plated(column): return
			var node := CavePillarLook.build(Vector3(spot.x,float(world.authority.height(column))*TerrainEdits.STEP_METRES,spot.y)-body.global_position,index)
			body.add_child(node)
			field._claim_disc(key,spot,CaveChamber.PILLAR_RADIUS))

## A boss room's pieces on this chunk; the seal and the shrine show the room's
## state as they come in (`props_of`: the ChamberProps that holds it).
static func _place_room(field: WorldPropField, body: StaticBody3D, key: String, chunk: Vector2i, of: Dictionary, props_of: ChamberProps) -> void:
	var world := field.world
	var props: Array = of.props
	var across: Vector2 = of.along
	var held: WeakRef = weakref(props_of)
	for index in range(props.size()):
		var prop: Dictionary = props[index]
		var spot := Vector2(prop.x,prop.z)
		if CaveChamber.chunk_of(spot)!=chunk: continue
		world.queue_job("prop",key,func() -> void:
			var column := TerrainEdits.column_at(spot.x,spot.y)
			if field._plated(column): return
			var foot := Vector3(spot.x,float(world.authority.height(column))*TerrainEdits.STEP_METRES,spot.y)
			var node := BossRoomLook.build(prop,foot-body.global_position,across,index)
			body.add_child(node)
			var holder := held.get_ref() as ChamberProps
			if holder!=null and node.has_meta(BossRoomLook.PROP_META): BossRoomLook.show_state(node,holder.room_state)
			field._claim_disc(key,spot,BossRoomKit.reach(str(prop.prop))+CLAIM_SLACK))
