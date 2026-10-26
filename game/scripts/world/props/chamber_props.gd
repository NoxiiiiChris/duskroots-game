class_name ChamberProps
extends RefCounted
## The pieces of a cave's warden chamber on the chunks they stand on (split
## out of WorldPropField, A4.8 boss rooms): a version 1 chamber's placeholder
## pillars (CavePillarLook) and a boss hall's room plan (BossRoom, shown by
## BossRoomLook until its props pass their art gates). Every piece is
## protected like a ruin: it blocks the columns under it for edits and never
## dissolves (user 2026-10-16 for the pillars); none stands under a plate.
## What breaks (BossRoomKit.BREAKS) breaks when a blow reaches it
## (WorldImpacts.landed, on the host; user 2026-10-25): gone for the visit,
## its columns given back, back on the next visit (the cave's world, and with
## it this, is built anew each visit: no save data).
## Owned by WorldPropField, which hands itself in with every call (no
## reference back, so the two never hold each other).

## A room piece protects the columns of its whole footprint
## (BossRoomKit.reach) and this much round it (m), so a column a body's edge
## only touches is held too.
const CLAIM_SLACK := 0.05
## A blow breaks a piece its area reaches (WorldImpacts.reaches: its arc, its
## line, its level); the break throws up dust like a footfall of
## BREAK_WEIGHT (Footfalls).
const BREAK_WEIGHT := 1.5

## The cave's chamber, planned once per cave: {cave, of: CaveChamber.of}.
var _chamber := {}
## The state its seal and shrine show (BossRoomLook.READY, FIGHT, CALM), also
## on those built later, as their chunks come in.
var room_state := BossRoomLook.CALM
## The room's pieces broken on this visit (BossRoom keys), and the standing
## ones that may break: key -> {node (weak), reach (m), chunk_key, columns}.
var broken := {}
var _breakables := {}
var _watching := false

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
	if of.has("props"):
		_watch(field)
		_place_room(field,body,key,chunk,of,self)
	else: _place_pillars(field,body,key,chunk,of)

## Listens to the blows of the world (once): what breaks breaks.
func _watch(field: WorldPropField) -> void:
	if _watching or field.world==null or not field.world.is_inside_tree(): return
	var impacts := WorldImpacts.of(field.world)
	if impacts==null: return
	_watching = true
	impacts.landed.connect(_on_blow.bind(weakref(field),impacts))

## A blow landed (`impacts` sent it): every piece that breaks and that its
## area reaches breaks.
func _on_blow(blow: Dictionary, _report: Dictionary, held: WeakRef, impacts: WorldImpacts) -> void:
	var field := held.get_ref() as WorldPropField
	if field==null or not blow.get("at") is Vector3: return
	for key: String in _breakables.keys():
		var piece: Dictionary = _breakables[key]
		var node := (piece.node as WeakRef).get_ref() as Node3D
		if node==null or not node.is_inside_tree():
			_breakables.erase(key)
			continue
		if impacts.reaches(blow,node,float(piece.reach)): break_piece(field,key)

## Breaks the standing piece `key` for the visit: its columns given back, a
## puff of dust where it stood.
func break_piece(field: WorldPropField, key: String) -> void:
	var piece: Dictionary = _breakables.get(key,{})
	if piece.is_empty(): return
	_breakables.erase(key)
	broken[key] = true
	var node := (piece.node as WeakRef).get_ref() as Node3D
	if node==null: return
	field._unclaim(str(piece.chunk_key),piece.columns)
	var footfalls := Footfalls.of(node)
	if footfalls!=null: footfalls.land(node.global_position,BREAK_WEIGHT,float(piece.reach),Vector3.ZERO,0.0,1.0,null,true)
	node.queue_free()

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
		if CaveChamber.chunk_of(spot)!=chunk or props_of.broken.has(str(prop.key)): continue
		world.queue_job("prop",key,func() -> void:
			var column := TerrainEdits.column_at(spot.x,spot.y)
			var holder := held.get_ref() as ChamberProps
			if field._plated(column) or (holder!=null and holder.broken.has(str(prop.key))): return
			var foot := Vector3(spot.x,float(world.authority.height(column))*TerrainEdits.STEP_METRES,spot.y)
			var node := BossRoomLook.build(prop,foot-body.global_position,across,index,world.props)
			body.add_child(node)
			# Its sprite rocks when a body touches it (PropTouches; the gate's
			# posts stand apart from its origin and stay still).
			if node.has_meta(BossRoomLook.ART_META): field._note_touch(key,node,node.get_meta(BossRoomLook.ART_META))
			if holder!=null and node.has_meta(BossRoomLook.PROP_META): BossRoomLook.show_state(node,holder.room_state)
			var reach := BossRoomKit.reach(str(prop.prop))
			var claimed := field._claim_disc(key,spot,reach+CLAIM_SLACK)
			if holder!=null and BossRoomKit.BREAKS.has(str(prop.prop)):
				holder._breakables[str(prop.key)] = {"node":weakref(node),"reach":reach,"chunk_key":key,"columns":claimed})
