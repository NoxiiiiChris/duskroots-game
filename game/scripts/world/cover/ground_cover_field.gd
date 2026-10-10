class_name GroundCoverField
extends Node3D
## Drives the standing ground cover (GroundCover) for everything that walks
## through it (user 2026-09-28): the nearest actors push the tufts aside and
## flatten them, their steps leave a trail that stands up again over a few
## seconds, and moving actors on covered ground kick up the odd blade bit
## (the existing CPU particle system, like the tree leaves). Actors register
## themselves in ACTOR_GROUP (player, slime, fox, moosling).
##
## It also owns the build queue: one GroundCover build per chunk quadrant,
## queued after a chunk's props (and after every edit swap), merged (a
## quadrant queued again before it is built is built once) and run by
## GeneratedWorld once the world is READY, only in frames without other jobs,
## nearest quadrant to the focus first (the grass grows in right after the
## start, user 2026-09-29). Each new cover replaces
## the quadrant's old one in the same job, so the grass never blinks out
## (user 2026-09-28: no visible reloading).

const ACTOR_GROUP := "ground_cover_actors"
## An actor's sprite depth radius (dr_sprite_depth.gdshaderinc: its sprite
## sorts on a plane this far in front of its feet); the shader default when
## an actor sets none. Grass rooted between the feet and that plane is drawn
## in front of it, so the feet stand in the grass.
const DEPTH_RADIUS_META := "sprite_depth_radius"
const DEFAULT_DEPTH_RADIUS := 0.35
## Creatures keep their body on the ground and lift only their sprite
## (`visual`) to hop or fly (slime, fox, moosling, fragment mobs; binding
## for every new mob, user 2026-09-30: all mobs leave prints): above
## LIFT_METRES they are in the air, falling as fast as the sprite sinks. The
## player moves by physics (is_on_floor, velocity).
const LIFT_METRES := 0.01
## Share of its body height (collision capsule) an actor sinks into a layer
## at most (user 2026-09-30: small mobs never vanish in deep snow); SINK_META
## overrides it in metres, 0 = as deep as the layer (the player: only its
## feet sink anyway).
const SINK_SHARE := 0.25
const SINK_META := "cover_sink_metres"
const MAX_ACTORS := 16
const MAX_TRAIL := 48
const ACTIVE_METRES := 30.0
## An actor's push radius round its feet (bends and flattens the grass; also
## the sideways reach of its depth window); actors without it push
## PUSH_METRES, the player's; the depth window scales with it.
## Creatures scale theirs with their body (user 2026-09-29); their trail
## scales alike.
const PUSH_RADIUS_META := "cover_push_radius"
## A sprite's half width over the larger of its push radius and footprint
## (contact shadow): the depth window's half width.
const SPRITE_WIDTH_SHARE := 1.5
## An actor whose feet are known pose by pose (ActorFeet: an Ancient) sets
## its sprite's half width itself (m) and reports each footfall (footfall());
## the field then leaves no prints and trail by distance for it.
const DEPTH_WIDTH_META := "sprite_depth_half_width"
const OWN_FOOTFALLS_META := "cover_own_footfalls"
## A small creature with known feet (ActorFeet without slots of its own)
## presses its own step prints (footfall()); the field keeps its body's
## trail through the standing cover and the crater of a hard landing.
const OWN_PRINTS_META := "cover_own_prints"
## A footfall's print in a layer: its oval's half axes as shares of the foot
## radius (across and along the way walked).
const FOOT_ACROSS := 0.8
const FOOT_ALONG := 1.2
## Scars: where a blow struck the ground the standing cover lies flat and
## stands up again over SCAR_SECONDS (user 2026-10-01: what abilities leave
## regenerates with time); the newest MAX_SCARS are kept.
const MAX_SCARS := 12
const SCAR_SECONDS := 40.0
## Default push radius round a foot, trail stamp spacing and radius.
const PUSH_METRES := 0.5
const TRAIL_STEP := 0.35
const TRAIL_METRES := 0.4
const TRAIL_SECONDS := 5.0
## Prints in a layer (snow, desert; user 2026-09-29): a foot every PRINT_STEP
## metres, alternating PRINT_OFFSET left and right of the way, an oval of
## PRINT_ACROSS x PRINT_ALONG half axes; a landing faster than LAND_SPEED
## (m/s) presses a round crater of LAND_RADIUS and throws a burst. All
## scale with the actor's push radius.
const PRINT_STEP := 0.4
const PRINT_OFFSET := 0.1
const PRINT_ACROSS := 0.1
const PRINT_ALONG := 0.16
const LAND_SPEED := 2.0
const LAND_RADIUS := 0.4
## Particles: only above this speed, for at most this many actors.
const PARTICLE_SPEED := 0.6
const MAX_EMITTERS := 6
## Emitters sit this high over the feet and spray from a sphere of this
## radius, within this cone (degrees) round up.
const EMIT_LIFT := 0.08
const EMIT_RADIUS := 0.2
const EMIT_SPREAD := 55.0
## Particle kinds, each fed by the GroundCover.STYLES key of its name (its
## tones): per emitter amount, lifetime (s), launch speed range, gravity
## (m/s², negative rises), spin (degrees/s), texel size and whether it
## glows (unshaded).
## - bits: blade (snow: flake) bits that spin up and away;
## - drops: low splashes that fall fast (wet sets, user 2026-09-29 swamp);
## - sparks: slowly rising glowing motes (magic, user 2026-09-29);
## - grains: low sand grains that fall back at once (desert);
## - burst: one shot of snow or sand thrown aside on landing (snow, user
##   2026-09-29), never emitted while walking.
const PARTICLES := {
	"bits":{"amount":3,"seconds":0.8,"speed":Vector2(0.6,1.3),"gravity":3.2,"spin":180.0,"px":Vector2(1,2),"glow":false},
	"drops":{"amount":2,"seconds":0.5,"speed":Vector2(0.4,0.9),"gravity":6.0,"spin":0.0,"px":Vector2(1,2),"glow":false},
	"sparks":{"amount":2,"seconds":1.2,"speed":Vector2(0.3,0.6),"gravity":-0.4,"spin":0.0,"px":Vector2(1,1),"glow":true},
	"grains":{"amount":4,"seconds":0.45,"speed":Vector2(0.4,0.9),"gravity":5.0,"spin":0.0,"px":Vector2(1,1),"glow":false},
	"burst":{"amount":16,"seconds":0.7,"speed":Vector2(1.2,2.4),"gravity":6.0,"spin":90.0,"px":Vector2(2,2),"glow":false,"one_shot":true},
}
## A burst sprays wider than the walking particles (degrees round up).
const BURST_SPREAD := 75.0
## Cover is built per chunk quadrant.
const QUADRANT_METRES := 8.0
## Chunk body meta (+ quadrant): GroundCoverInputs.signature of its built cover.
const SIGNATURE_META := "cover_signature"

var world: GeneratedWorld
var _trail: Array[Vector4] = []
var _next_trail := 0
var _scars: Array[Vector4] = []
var _next_scar := 0
var _last_stamp: Dictionary = {}     # instance id -> Vector2 (last trail stamp)
var _last_print: Dictionary = {}     # instance id -> Vector2 (last print in a layer)
var _airborne: Dictionary = {}       # instance id -> fastest fall (m/s) while in the air
var _lifts: Dictionary = {}          # instance id -> sprite lift last frame (m)
var _print_side: Dictionary = {}     # instance id -> 0 left foot next, 1 right
var _emitters: Dictionary = {}       # instance id -> {PARTICLES kind -> CPUParticles3D}
var _queued: Dictionary = {}         # "chunk key|quadrant" -> [body, origin, quadrant, only when changed]
var _centres: Dictionary = {}        # "chunk key|quadrant" -> quadrant centre (x, z)
## The quadrant whose tufts grow on a worker, one at a time: {task, plan,
## out, body, quadrant, signature, centre}; empty when none.
var _growing: Dictionary = {}
static var _particle_meshes: Dictionary = {}   # "set|kind" -> QuadMesh

func configure(owner_world: GeneratedWorld) -> void:
	world = owner_world
	world.structures_changed.connect(_on_structures_changed)
	GroundCover.tuft_materials()
	GroundCover.layer_materials()
	_trail.resize(MAX_TRAIL)
	_trail.fill(Vector4.ZERO)
	_scars.resize(MAX_SCARS)
	_scars.fill(Vector4.ZERO)

func _process(delta: float) -> void:
	if world==null: return
	var now := Time.get_ticks_msec()/1000.0
	var focus: Vector3 = world.focus
	var actors: Array = []
	for node: Node in get_tree().get_nodes_in_group(ACTOR_GROUP):
		var actor := node as Node3D
		if actor==null or not actor.is_inside_tree() or not actor.visible: continue
		if Vector2(actor.global_position.x-focus.x,actor.global_position.z-focus.z).length()>ACTIVE_METRES: continue
		actors.append(actor)
	actors.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_squared_to(focus)<b.global_position.distance_squared_to(focus))
	var slots := PackedVector4Array()
	slots.resize(MAX_ACTORS)
	var shadows := PackedVector4Array()
	shadows.resize(MAX_ACTORS)
	var radii := PackedFloat32Array()
	radii.resize(MAX_ACTORS)
	var widths := PackedFloat32Array()
	widths.resize(MAX_ACTORS)
	var sinks := PackedFloat32Array()
	sinks.resize(MAX_ACTORS)
	var seen := {}
	for index in range(mini(actors.size(),MAX_ACTORS)):
		var actor: Node3D = actors[index]
		var feet := actor.global_position
		var push := float(actor.get_meta(PUSH_RADIUS_META,PUSH_METRES))
		var id := actor.get_instance_id()
		seen[id] = true
		# In the air by physics (the player) or by its lifted sprite (creatures).
		var body := actor as CharacterBody3D
		var standing := body!=null and body.is_on_floor()
		var physical := body!=null and not standing and body.velocity.y!=0.0
		var lift := 0.0 if physical else _sprite_lift(actor)
		var falling := -body.velocity.y if physical else 0.0
		if not physical and delta>0.0: falling = maxf(0.0,(float(_lifts.get(id,lift))-lift)/delta)
		_lifts[id] = lift
		var in_air := physical or lift>LIFT_METRES
		# A flying creature pushes no grass far below it.
		slots[index] = Vector4(feet.x,feet.y+lift,feet.z,push)
		radii[index] = float(actor.get_meta(DEPTH_RADIUS_META,DEFAULT_DEPTH_RADIUS))
		widths[index] = push*SPRITE_WIDTH_SHARE
		sinks[index] = float(actor.get_meta(SINK_META)) if actor.has_meta(SINK_META) else _body_height(actor)*SINK_SHARE
		# Its contact shadow (shrinks while airborne) falls on the grass.
		var shadow := actor.get("contact_shadow") as Node3D
		if shadow!=null and shadow.is_inside_tree() and shadow.visible:
			var at := shadow.global_position
			var scale := shadow.global_transform.basis.get_scale()
			shadows[index] = Vector4(at.x,at.z,scale.x*0.5,scale.z*0.5)
			widths[index] = maxf(push,scale.x*0.5)*SPRITE_WIDTH_SHARE
		if actor.has_meta(DEPTH_WIDTH_META): widths[index] = float(actor.get_meta(DEPTH_WIDTH_META))
		var sets := ground_sets(feet)
		var covered := not sets[1].is_empty()
		# The player's see-through silhouette starts above the cover.
		if actor.has_method("set_cover_height"): actor.call("set_cover_height",GroundCover.cover_height(sets[1]) if covered else 0.0)
		# Its own footfalls press the prints and the trail (footfall()).
		if actor.has_meta(OWN_FOOTFALLS_META):
			_particles(actor,id,sets[0],sets[1])
			continue
		var here := Vector2(feet.x,feet.z)
		# Stamps scale with the push, so a small creature's trail stays closed.
		var ratio := push/PUSH_METRES
		if covered and GroundCover.has_layer(sets[1]): _press(actor,id,sets[1],ratio,now,in_air,falling)
		else:
			# A fall only counts while it ends in a layer.
			_airborne.erase(id)
			_last_print.erase(id)
		if covered and not in_air and GroundCover.has_tufts(sets[1]) and (not _last_stamp.has(id) or (_last_stamp[id] as Vector2).distance_to(here)>=TRAIL_STEP*ratio):
			_last_stamp[id] = here
			_flatten(feet,TRAIL_METRES*ratio,now)
		_particles(actor,id,sets[0],sets[1])
	for id: int in _emitters.keys():
		if not seen.has(id):
			for emitter: Node in (_emitters[id] as Dictionary).values(): emitter.queue_free()
			_emitters.erase(id)
	for per_actor: Dictionary in [_last_stamp,_last_print,_airborne,_print_side,_lifts]:
		for id: int in per_actor.keys():
			if not seen.has(id): per_actor.erase(id)
	GroundCover.trail().flush(now,GroundCover.slowest_drift())
	var ticks := GroundCoverTrail.now_ticks(now)
	var trail := PackedVector4Array(_trail)
	var used := mini(actors.size(),MAX_ACTORS)
	var tufts := GroundCover.tuft_materials()
	var layers := GroundCover.layer_materials()
	for list: Array[ShaderMaterial] in [tufts,layers]:
		for material: ShaderMaterial in list:
			material.set_shader_parameter("actor_count",used)
			material.set_shader_parameter("actors",slots)
			material.set_shader_parameter("actor_shadows",shadows)
			material.set_shader_parameter("actor_depth_radius",radii)
			material.set_shader_parameter("actor_depth_width",widths)
	for material: ShaderMaterial in layers: material.set_shader_parameter("actor_sink",sinks)
	for material: ShaderMaterial in layers: material.set_shader_parameter("now_ticks",ticks)
	var scars := PackedVector4Array(_scars)
	for material: ShaderMaterial in tufts:
		material.set_shader_parameter("trail",trail)
		material.set_shader_parameter("scars",scars)
		material.set_shader_parameter("now",now)
		material.set_shader_parameter("trail_seconds",TRAIL_SECONDS)
		material.set_shader_parameter("scar_seconds",SCAR_SECONDS)

## Built or removed structures reshape the cover (user 2026-09-29: never
## through pieces or floors): only the quadrants whose padded build area
## (GroundCover.GRID_PAD) holds a touched column regrow; an undo regrows
## its whole chunks and their borders. Data-only changes (a door swung, a
## chest filled) leave the cover alone.
func _on_structures_changed(result: Dictionary) -> void:
	var quadrants := {}   # quadrant grid coordinate -> true
	var pad := Vector2.ONE*GroundCover.GRID_PAD
	for column: Vector2i in world.structures.touched_columns(result,false):
		var low := Vector2(column)*TerrainEdits.COLUMN_METRES-pad
		var high := low+Vector2.ONE*TerrainEdits.COLUMN_METRES+pad*2.0
		for qy in range(floori(low.y/QUADRANT_METRES),floori(high.y/QUADRANT_METRES)+1):
			for qx in range(floori(low.x/QUADRANT_METRES),floori(high.x/QUADRANT_METRES)+1): quadrants[Vector2i(qx,qy)] = true
	for chunk: Vector2i in result.get("chunks",[]):
		for qy in range(chunk.y*2-1,chunk.y*2+3):
			for qx in range(chunk.x*2-1,chunk.x*2+3): quadrants[Vector2i(qx,qy)] = true
	var per_chunk := {}   # chunk -> [quadrant index]
	for grid: Vector2i in quadrants:
		var chunk := Vector2i(floori(grid.x/2.0),floori(grid.y/2.0))
		if not per_chunk.has(chunk): per_chunk[chunk] = []
		(per_chunk[chunk] as Array).append(grid.x-chunk.x*2+(grid.y-chunk.y*2)*2)
	for chunk: Vector2i in per_chunk:
		var coord := ChunkCoord.create(chunk.x,chunk.y)
		var body := _resident_body(coord)
		if body!=null: queue(body,coord,per_chunk[chunk])

## A resident, attached chunk body, null otherwise.
func _resident_body(coord: ChunkCoord) -> StaticBody3D:
	var key := ChunkRuntimeCoordinator.key_for(coord)
	if not world.terrain.has(key): return null
	var body: StaticBody3D = world.terrain[key]
	return null if body.get_meta("staging",true) else body

## Queues the cover of a chunk's quadrants (all four by default). With
## `when_changed` a quadrant is rebuilt only if what a neighbour can change
## about it did (GroundCoverInputs.signature); a queued plain build stays one.
func queue(body: StaticBody3D, coord: ChunkCoord, quadrants: Array = [0,1,2,3], when_changed: bool = false) -> void:
	var key: String = body.get_meta("chunk_key")
	for quadrant: int in quadrants:
		var origin := Vector2((coord.x*2+quadrant%2)*QUADRANT_METRES,(coord.y*2+quadrant/2)*QUADRANT_METRES)
		var id := _id(key,quadrant)
		_queued[id] = [body,origin,quadrant,when_changed and (not _queued.has(id) or bool(_queued[id][3]))]
		_centres[id] = origin+Vector2.ONE*QUADRANT_METRES*0.5

## Drops the queued builds of an evicted chunk (its body is freed, so a
## queued job could no longer be called).
func forget(key: String) -> void:
	for quadrant in range(4):
		_queued.erase(_id(key,quadrant))
		_centres.erase(_id(key,quadrant))

static func _id(key: String, quadrant: int) -> String:
	return "%s|%d" % [key,quadrant]

## A chunk's new props shape the cover next door too (stands cross chunk
## borders): the resident neighbours' quadrants along the shared border are
## rebuilt after this chunk's props.
func queue_neighbours(coord: ChunkCoord) -> void:
	for dy in range(-1,2):
		for dx in range(-1,2):
			if dx==0 and dy==0: continue
			var neighbour := ChunkCoord.create(coord.x+dx,coord.y+dy)
			var body := _resident_body(neighbour)
			if body==null: continue
			# Quadrant (qx, qy) of the neighbour borders this chunk when it
			# lies on the side facing it.
			var quadrants: Array = []
			for quadrant in range(4):
				var qx := quadrant%2
				var qy := quadrant/2
				if (dx==0 or qx==(0 if dx>0 else 1)) and (dy==0 or qy==(0 if dy>0 else 1)): quadrants.append(quadrant)
			queue(body,neighbour,quadrants,true)

## Whether cover is still to come: queued, or growing on its worker.
func has_queued() -> bool:
	return not _queued.is_empty() or not _growing.is_empty()

## Whether next_build has work for this frame: a grown quadrant to finish,
## or a queued one while the worker is free.
func has_work() -> bool:
	if _growing.is_empty(): return not _queued.is_empty()
	return WorkerThreadPool.is_task_completed(_growing.task)

## Unbuilt quadrants whose centre lies within `metres` of `centre`.
func queued_within(centre: Vector2, metres: float) -> int:
	var count := 0
	for id: String in _centres:
		if (_centres[id] as Vector2).distance_squared_to(centre)<=metres*metres: count += 1
	if not _growing.is_empty() and (_growing.centre as Vector2).distance_squared_to(centre)<=metres*metres: count += 1
	return count

## The next step of the cover as a job: the grown quadrant's nodes, else the
## queued build nearest to the world focus (removed from the queue).
func next_build() -> Callable:
	if not _growing.is_empty(): return _finish
	var focus := Vector2(world.focus.x,world.focus.z)
	var id: String = _queued.keys()[0]
	var best := INF
	for key: String in _queued:
		var distance := (_centres[key] as Vector2).distance_squared_to(focus)
		if distance<best:
			best = distance
			id = key
	var job := _build.bindv(_queued[id])
	_queued.erase(id)
	_centres.erase(id)
	return job

func clear_queue() -> void:
	_queued.clear()
	_centres.clear()
	# A started task is always waited for; its cover is dropped.
	if not _growing.is_empty(): WorkerThreadPool.wait_for_task_completion(_growing.task)
	_growing = {}

## Plans a quadrant's cover and lets its tufts grow on a worker (_finish
## takes them); with structures or paving in reach it is built at once.
func _build(body: StaticBody3D, origin: Vector2, quadrant: int, when_changed: bool) -> void:
	if not is_instance_valid(body) or world.terrain.get(str(body.get_meta("chunk_key")))!=body: return
	var read := GroundCoverInputs.read(world,body,origin,QUADRANT_METRES)
	var signature := GroundCoverInputs.signature(world,origin,QUADRANT_METRES,read)
	if when_changed and body.has_meta(SIGNATURE_META+str(quadrant)) and int(body.get_meta(SIGNATURE_META+str(quadrant)))==signature: return
	var plan := GroundCoverBuild.plan(world,body,origin,QUADRANT_METRES,read)
	if not plan.threaded:
		_place(body,quadrant,signature,GroundCoverBuild.finish(plan,GroundCoverBuild.grow(plan)))
		return
	var out := {}
	_growing = {"task":WorkerThreadPool.add_task(_grow.bind(plan,out)),"plan":plan,"out":out,"body":body,"quadrant":quadrant,
		"signature":signature,"centre":origin+Vector2.ONE*QUADRANT_METRES*0.5}

## Worker: fills only its own `out`.
static func _grow(plan: Dictionary, out: Dictionary) -> void:
	out["grown"] = GroundCoverBuild.grow(plan)

## The grown quadrant's nodes, unless its chunk left meanwhile. A quadrant
## queued again while it grew (an edit) is simply built once more.
func _finish() -> void:
	var job := _growing
	_growing = {}
	WorkerThreadPool.wait_for_task_completion(job.task)
	if not is_instance_valid(job.body) or world.terrain.get(str(job.body.get_meta("chunk_key")))!=job.body: return
	_place(job.body,job.quadrant,job.signature,GroundCoverBuild.finish(job.plan,job.out.grown))

## Swaps a quadrant's cover for `node` (null: nothing grows there).
func _place(body: StaticBody3D, quadrant: int, signature: int, node: Node3D) -> void:
	body.set_meta(SIGNATURE_META+str(quadrant),signature)
	var old := body.get_node_or_null(GroundCover.NAME+str(quadrant))
	if old!=null:
		body.remove_child(old)
		old.queue_free()
	if node!=null:
		node.name = GroundCover.NAME+str(quadrant)
		body.add_child(node)

## The covered texture set under a position, "" without standing cover
## (a pond or puddle carries none: GroundCover.POOL_MARGIN).
func cover_set(position: Vector3) -> String:
	return ground_sets(position)[1]

## [the covered set of the cell under a position (pools included), the set
## whose cover stands there ("" in a pond, a puddle or the water model's
## water)]; "" without cover, on or in a structure (a floor, a rug, a
## platform above the cover) and on a prop's paving
## (GroundCoverProps.PAVED_GROUP).
func ground_sets(position: Vector3) -> PackedStringArray:
	var cover: Variant = GroundCover.cover_of(world.cell_at(position.x,position.z))
	if cover==null or _on_structure(position,str(cover[0])) or GroundCoverProps.on_paving(get_tree(),position): return PackedStringArray(["",""])
	var ground := str(cover[0])
	var in_water := not world.pool_at(position.x,position.z,GroundCover.POOL_MARGIN).is_empty() or world.ground.liquid_at(TerrainEdits.column_at(position.x,position.z))!=null
	return PackedStringArray([ground,"" if in_water else ground])

## True when a position stands on a structure (its top flush with the
## feet) or a structure lies within the reach of `texture_set`'s cover above
## the feet (GroundCover.built_over, from the feet as the ground).
func _on_structure(position: Vector3, texture_set: String) -> bool:
	return GroundCover.built_over(world.structures,position.x,position.z,position.y,GroundCover.cover_height(texture_set))

## Particles at the feet of a moving actor: blade bits (and a style's
## sparks) of the cover it walks in (`covered` set) and, on a wet set
## (`ground` set, wading through its pools too), the odd water or mud drop.
func _particles(actor: Node3D, id: int, ground: String, covered: String) -> void:
	var pair: Dictionary = _emitters.get(id,{})
	var speed := 0.0
	if actor is CharacterBody3D: speed = Vector2((actor as CharacterBody3D).velocity.x,(actor as CharacterBody3D).velocity.z).length()
	var moving := speed>=PARTICLE_SPEED
	if not moving and pair.is_empty(): return
	var wanted := {}
	for kind: String in PARTICLES:
		if bool(PARTICLES[kind].get("one_shot",false)): continue
		var from_set := ground if kind=="drops" else covered
		wanted[kind] = from_set if moving and not from_set.is_empty() and GroundCover.style_of(from_set).has(kind) else ""
	if pair.is_empty():
		if wanted.values().all(func(value: String) -> bool: return value.is_empty()): return
		if _emitters.size()>=MAX_EMITTERS: return
		_emitters[id] = pair
	for kind: String in wanted:
		var emitter: CPUParticles3D = pair.get(kind)
		var from_set: String = wanted[kind]
		if emitter==null:
			if from_set.is_empty(): continue
			emitter = _make_emitter(kind)
			add_child(emitter)
			pair[kind] = emitter
		if not from_set.is_empty():
			var mesh := _particle_mesh(from_set,kind)
			if emitter.mesh!=mesh: emitter.mesh = mesh
		if not from_set.is_empty(): emitter.global_position = actor.global_position+Vector3(0.0,_lift(from_set),0.0)
		emitter.emitting = not from_set.is_empty()

## One foot set down at `at` (a foot of `radius` m, walking along `heading`
## on the ground plane): flattens the standing cover there for a while and
## presses its print into a layer; `burst` throws the layer's snow or sand
## aside (a heavy step).
func footfall(at: Vector3, radius: float, heading: Vector2, burst: bool) -> void:
	if world==null: return
	var covered := ground_sets(at)[1]
	if covered.is_empty(): return
	var now := Time.get_ticks_msec()/1000.0
	if GroundCover.has_tufts(covered): _flatten(at,radius,now)
	if not GroundCover.has_layer(covered): return
	var style := GroundCover.style_of(covered)
	GroundCover.trail().stamp(at.x,at.z,radius*FOOT_ACROSS,radius*FOOT_ALONG,heading,float(style.print_depth),now,float(style.drift_seconds))
	if burst and style.has("burst"): _burst(at,covered)

## The standing cover within `radius` m of `at` lies flat from `now` (s) for
## TRAIL_SECONDS: one stamp of the trail.
func _flatten(at: Vector3, radius: float, now: float) -> void:
	_trail[_next_trail] = Vector4(at.x,at.z,now,radius)
	_next_trail = (_next_trail+1)%MAX_TRAIL

## Something swept low over the ground round `at` (a slash, a gust): the
## standing cover within `radius` m lies flat for a moment, like a trail.
func sweep(at: Vector3, radius: float) -> void:
	if world==null: return
	var covered := ground_sets(at)[1]
	if not covered.is_empty() and GroundCover.has_tufts(covered): _flatten(at,radius,Time.get_ticks_msec()/1000.0)

## A blow struck the ground round `at` over `radius` m: the standing cover
## there lies flat for a while (a scar), a layer takes its round print and
## throws its snow or sand aside.
func scar(at: Vector3, radius: float) -> void:
	if world==null: return
	var covered := ground_sets(at)[1]
	if covered.is_empty(): return
	var now := Time.get_ticks_msec()/1000.0
	if GroundCover.has_tufts(covered):
		_scars[_next_scar] = Vector4(at.x,at.z,now,radius)
		_next_scar = (_next_scar+1)%MAX_SCARS
	if not GroundCover.has_layer(covered): return
	var style := GroundCover.style_of(covered)
	GroundCover.trail().stamp(at.x,at.z,radius,radius,Vector2.ZERO,float(style.print_depth),now,float(style.drift_seconds))
	if style.has("burst"): _burst(at,covered)

## Presses an actor's prints into a layer set (see PRINT_*) and, when it
## lands hard, a crater and a burst.
func _press(actor: Node3D, id: int, texture_set: String, ratio: float, now: float, in_air: bool, falling: float) -> void:
	var style := GroundCover.style_of(texture_set)
	var trail := GroundCover.trail()
	var drift := float(style.drift_seconds)
	var feet := actor.global_position
	var here := Vector2(feet.x,feet.z)
	if in_air:
		_airborne[id] = maxf(float(_airborne.get(id,0.0)),falling)
		return
	if float(_airborne.get(id,0.0))>LAND_SPEED:
		trail.stamp(feet.x,feet.z,LAND_RADIUS*ratio,LAND_RADIUS*ratio,Vector2.ZERO,1.0,now,drift)
		_burst(feet,texture_set)
		_last_print[id] = here
	_airborne.erase(id)
	if actor.has_meta(OWN_PRINTS_META): return
	if not _last_print.has(id):
		_last_print[id] = here
		return
	var step := here-(_last_print[id] as Vector2)
	if step.length()<PRINT_STEP*ratio: return
	var side := 1.0 if int(_print_side.get(id,0))==0 else -1.0
	_print_side[id] = 1-int(_print_side.get(id,0))
	var aside := Vector2(-step.y,step.x).normalized()*PRINT_OFFSET*ratio*side
	trail.stamp(feet.x+aside.x,feet.z+aside.y,PRINT_ACROSS*ratio,PRINT_ALONG*ratio,step,float(style.print_depth),now,drift)
	_last_print[id] = here

## An actor's body height: its collision capsule's (every actor stands in
## one), 0 without.
static func _body_height(actor: Node3D) -> float:
	for child: Node in actor.get_children():
		var shape := child as CollisionShape3D
		if shape!=null and shape.shape is CapsuleShape3D: return (shape.shape as CapsuleShape3D).height
	return 0.0

## How high a creature lifts its sprite above its feet (m).
static func _sprite_lift(actor: Node3D) -> float:
	var visual := actor.get("visual") as Node3D
	return visual.position.y if visual!=null else 0.0

## One burst of a set's "burst" tones thrown aside
## at `at`; the emitter frees itself when done.
func _burst(at: Vector3, texture_set: String) -> void:
	var emitter := _make_emitter("burst")
	emitter.mesh = _particle_mesh(texture_set,"burst")
	emitter.one_shot = true
	emitter.explosiveness = 1.0
	emitter.spread = BURST_SPREAD
	add_child(emitter)
	emitter.global_position = at+Vector3(0.0,_lift(texture_set),0.0)
	emitter.finished.connect(emitter.queue_free)
	emitter.emitting = true

## How high over the feet a set's particles start: EMIT_LIFT, or the
## style's "particle_lift" (above a layer's surface: snow, sand).
static func _lift(texture_set: String) -> float:
	return float(GroundCover.style_of(texture_set).get("particle_lift",EMIT_LIFT))

## An emitter of one PARTICLES kind.
func _make_emitter(kind: String) -> CPUParticles3D:
	var spec: Dictionary = PARTICLES[kind]
	var emitter := CPUParticles3D.new()
	emitter.name = kind.capitalize()
	emitter.amount = spec.amount
	emitter.lifetime = spec.seconds
	emitter.randomness = 1.0
	emitter.local_coords = false
	emitter.emitting = false
	emitter.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	emitter.emission_sphere_radius = EMIT_RADIUS
	emitter.direction = Vector3.UP
	emitter.spread = EMIT_SPREAD
	emitter.initial_velocity_min = (spec.speed as Vector2).x
	emitter.initial_velocity_max = (spec.speed as Vector2).y
	emitter.gravity = Vector3(0.0,-float(spec.gravity),0.0)
	emitter.angular_velocity_min = -float(spec.spin)
	emitter.angular_velocity_max = float(spec.spin)
	emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return emitter

## A particle quad of one PARTICLES kind in a covered set's tones
## (GroundCover.STYLES entry of the kind's name; one tone per texel row, the
## props' pixel grid); glowing kinds are unshaded.
static func _particle_mesh(texture_set: String, kind: String) -> QuadMesh:
	var key := texture_set+"|"+kind
	if _particle_meshes.has(key): return _particle_meshes[key]
	var spec: Dictionary = PARTICLES[kind]
	var px: Vector2 = spec.px
	var tones: Array = GroundCover.style_of(texture_set)[kind]
	var image := Image.create(int(px.x),int(px.y),false,Image.FORMAT_RGBA8)
	for row in range(int(px.y)):
		for column in range(int(px.x)): image.set_pixel(column,row,Color.html(str(tones[mini(row,tones.size()-1)])))
	var bit := QuadMesh.new()
	bit.size = px/GroundCover.PX_PER_METRE
	var material := StandardMaterial3D.new()
	material.albedo_texture = ImageTexture.create_from_image(image)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	material.alpha_scissor_threshold = 0.5
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Glowing kinds ignore the light: full brightness day and night.
	if bool(spec.glow): material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bit.material = material
	_particle_meshes[key] = bit
	return bit
