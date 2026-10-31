class_name FishBodies
extends Node
## The data path inside a FishSpawner (fish-manager.md package 3, 2c; the default,
## FishSpawner.data_path): the spawner's fish are FishBody objects, not nodes.
## It makes a body as Fish._ready and spawn_group make a node (configure, the
## export's library, data, traits and spec, the swim, the sphere, the look, the
## place, the tiers, the flock, the settle), and it ticks the bodies in the
## order they came as Fish._physics_process ticks a node: SimTiers.step, the
## mind's think, the swim's step. It is the spawner's last child, so it ticks
## where the fish nodes tick today, after the player and the actors in the
## tree's order (Codex 2026-10-29), at the default physics priority 0 (SimTiers
## places before, at -1000; the flock feeds after, at 1000).
## Besides the bodies it keeps what they share or are asked for: each export's
## template (FishExport: the look the flock makes its herd's passes from) and
## the anchors (FishBody.anchor: a FishAnchor moved with the fish, made at the
## first ask). It answers the scans of blows, aims and flights for its bodies
## (WorldImpacts.QUARRY_KEEPER_GROUP). A body retires through FishBody.retire; it hears of it (`retiring`) and
## lets go: the ticker's list, its flock, the tiers, its look's sounds.
## A body is drawn by the flock only (it has no sprite): in a world with no
## flock (FishFlock.of is null: the switch off, or none made) it swims, lights
## and sounds, and nothing is drawn.

const NODE_NAME := "FishBodies"

var spawner: FishSpawner
## The bodies it ticks, in the order they came.
var bodies: Array[FishBody] = []
var _exports: Dictionary = {}     # SpriteFrames -> FishExport
var _ticking := false
var _retired := false

static func create(owner_spawner: FishSpawner) -> FishBodies:
	var keeper := FishBodies.new()
	keeper.name = NODE_NAME
	keeper.spawner = owner_spawner
	keeper.add_to_group(WorldImpacts.QUARRY_KEEPER_GROUP)
	return keeper

## Adds to `found` every body a blow can hurt: its anchor once it has one (what
## was hit before keeps one identity in a blow's spare and sure, an aim's keep),
## else the body itself (WorldImpacts.found).
func quarry_into(found: Array) -> void:
	for body: FishBody in bodies:
		if body.alive and body.vitals!=null: found.append(body.stand_in if is_instance_valid(body.stand_in) else body)

## The body of a group's member `member` at `at` (world), settled in its band
## (`settled`; a test's stays where it is put) and in the tiers, flock and
## ticker; null, nothing of it left, when its export or tables are missing (it
## fails closed as a node does) or the water there does not take it.
func make(group: Dictionary, member: Dictionary, at: Vector3, settled: bool = true) -> FishBody:
	var body := FishBody.new()
	body.kind = str(group.kind)
	body.form = str(group.form)
	body.player = spawner.player
	body.size = float(member.size)
	# The spawner stands in for a node (any node of the world finds it); the
	# place is the world's: where ActorContact.enter would put a node.
	body.node = spawner
	body.global_position = at
	body.retiring.connect(_on_retiring)
	var tiers := SimTiers.of(spawner)
	if tiers!=null: tiers.join_data(body)
	# Fails closed: without its export, its kind's traits or its body's row it is none.
	var library := Creature.library_of(Fish.root_of(body.kind,body.form))
	body.data = library.get("data",{})
	body.traits = Fish.traits_of(body.kind)
	body.spec = CreatureSpec.of(body.kind)
	if body.data.is_empty() or not body.data.get("runtime",{}).has("swim") or body.traits.is_empty() or body.spec==null:
		push_warning("Fish: %s (%s) cannot swim: export, kinds.json or fish.json row missing" % [body.kind,body.form])
		return _discard(body)
	body.swim = FishNative.swim_for(body)
	body.swim.size = body.size
	var radius := maxf(body.swim.back(),body.swim.belly())
	body.mover = FishMover.create(spawner.get_world_3d().space,radius)
	var shared := _shared_by(library,radius)
	if body.mover==null or shared==null: return _discard(body)
	body.slider = body.slide_with_mover
	body.anchoring = _anchor_for
	body.creature_look = shared.look
	FishPicture.attach(body,shared,float(body.data.pixel_size)*body.size,radius)
	body.look = FishLook.new(body)
	# Drawn with every fish of its export by its world's flock.
	var drawn_by := FishFlock.of(spawner)
	if drawn_by!=null and drawn_by.add(body): body.flock = drawn_by
	if settled and not body.swim.settle(): return _discard(body)
	bodies.append(body)
	return body

## Retires every body and lets go of the exports' templates (the spawner clears
## or leaves the world).
func clear() -> void:
	for body: FishBody in bodies.duplicate(): body.retire()
	bodies.clear()
	for shared: FishExport in _exports.values(): shared.release()
	_exports.clear()

func _exit_tree() -> void:
	clear()

func _physics_process(delta: float) -> void:
	_ticking = true
	var index := 0
	while index<bodies.size():
		var body := bodies[index]
		index += 1
		if not body.alive or body.swim==null: continue
		var step := SimTiers.step(body,delta)
		if step>0.0:
			if body.mind!=null: body.mind.think(step)
			if not body.alive: continue
			body.swim.step(step)
			body.follow()
		# The flock presents the looks of the fish it draws each tick; one it does
		# not draw (no flock in the world) has its light and its sounds here.
		if body.flock==null and body.look!=null: body.look.present(delta)
	_ticking = false
	if not _retired: return
	_retired = false
	for at in range(bodies.size()-1,-1,-1):
		if not bodies[at].alive: bodies.remove_at(at)

## A body that never came into the water is retired and none.
func _discard(body: FishBody) -> FishBody:
	body.retire()
	return null

## The export's shared look (made once, its template a hidden child of the
## spawner), null when its library cannot be shown.
func _shared_by(library: Dictionary, radius: float) -> FishExport:
	var frames := library.get("frames") as SpriteFrames
	if frames!=null and _exports.has(frames): return _exports[frames]
	var shared := FishExport.create(spawner,library,float(library.get("data",{}).get("pixel_size",0.0)),radius)
	if shared!=null: _exports[frames] = shared
	# Last again: the template is a child added after this one.
	spawner.move_child(self,-1)
	return shared

## The node for what moves with `body` and what stands for it, placed where it is.
func _anchor_for(body: FishBody) -> Node3D:
	var anchor := FishAnchor.create(body)
	PhysicsRate.actor(anchor)
	spawner.add_child(anchor)
	spawner.move_child(self,-1)
	anchor.global_position = body.global_position
	anchor.reset_physics_interpolation()
	return anchor

## A body retires: out of the flock, the tiers and the ticker's list (kept to
## the end of a tick that is under way), its look quiet.
func _on_retiring(body: FishBody) -> void:
	if body.flock!=null: body.flock.remove(body)
	var tiers := SimTiers.of(spawner)
	if tiers!=null: tiers.leave_data(body)
	if body.look!=null: body.look.quiet()
	if _ticking: _retired = true
	else: bodies.erase(body)
