extends SceneTree
## FishMover (fish-manager.md, package 3, point 3) against the node it replaces:
## every run drives a twin pair through the same scripted velocities, a
## CharacterBody3D configured as a fish is (floating, layer 0, mask
## FishSwim.WALL_MASK, one sphere, the engine's defaults otherwise) sliding as
## Creature.slide does, and a FishMover of the same radius, in the same physics
## frame with the same delta. After every tick the twins' places, velocities and
## "touched a wall" must agree (places and velocities within TOLERANCE; the
## summary reports how many ticks differed in a single bit).
##   * a flat wall: head-on and at angles to its normal on both sides of the
##     engine's stop angle (15 degrees + 0.01 rad), diving and rising, other
##     radii, span 3 (a middle fish), grazing along it, resting against it with
##     zero velocity (recovery), starting inside it, a wall on a layer outside
##     the mask (not touched);
##   * a 90 degree corner, a 60 degree wedge, a leaning wall (overhanging and a
##     ramp), a thin box pillar and a cylinder post at several offsets;
##   * random velocity sequences (fixed seeds) in closed rooms, with a pillar,
##     in a prism, near a corner, far from the origin;
##   * a released mover stays inert, an invalid space or radius gives none.
## Run with `--fixed-fps 30` (one physics tick per frame).

const MoverScript := preload("res://scripts/entities/fish/fish_mover.gd")

## Places and velocities of the twins agree within this (m, m/s).
const TOLERANCE := 1e-6
## Ticks of a scripted run, of its rest before a push, of a random one.
const TICKS := 120
const REST_TICKS := 60
const RANDOM_TICKS := 400
const PACE := 3.0
## Radii (m) of the fish: small, middle, big.
const R_SMALL := 0.15
const R_MID := 0.25
const R_BIG := 0.45
## A fish starts this far from the wall's face (m) beyond its radius.
const APPROACH := 1.0
## The arenas: the plates' thickness and extent (m), the cells they are laid out
## in (m apart, per row), the far origin of the runs far from the world's.
const THICKNESS := 1.0
const EXTENT := 30.0
const SPACING := 50.0
const COLUMNS := 10
const FAR_ORIGIN := Vector3(1500.0,0.0,1500.0)
## Plates meet this far past their corner (m).
const PLATE_OVERLAP := 0.5
## A plate facing up or down (a normal this close to the y axis) is laid out against the x axis.
const UPRIGHT_DOT := 0.99
const WEDGE_HALF_DEGREES := 30.0
const WEDGE_LENGTH := 20.0
const SLOPE_DEGREES := 35.0
const ROOM_HALF := Vector3(4.0,2.0,4.0)
const ROOM_EXTENT := 14.0
const PILLAR_WIDTH := 0.3
const PILLAR_HEIGHT := 12.0
const POST_RADIUS := 0.15
## Angles (degrees) from a wall's normal the fish heads in; the engine stops a
## fish within 15 degrees + 0.01 rad (15.57) of the normal.
const OBLIQUE_DEGREES: Array[float] = [0.0,5.0,10.0,14.0,15.5,15.6,16.0,30.0,45.0,60.0,80.0]
const SPAN_DEGREES: Array[float] = [0.0,10.0,16.0,45.0]
const MIDDLE_SPAN := 3
const TILTS: Array[float] = [-0.4,0.4]
const TILT_DEGREES: Array[float] = [0.0,20.0,60.0]
## Offsets (m) of the pillar's line from the fish's; a fish of R_MID touches a
## pillar of PILLAR_WIDTH within PILLAR_REACH of its line.
const PILLAR_OFFSETS: Array[float] = [0.0,0.1,0.2,0.35,0.5,0.8]
const PILLAR_REACH := 0.4
## Gaps (m) between a fish and the wall it grazes or rests at, beyond its
## radius (negative: inside the wall).
const ALONG_GAPS: Array[float] = [0.0,0.0005,-0.02]
const REST_GAPS: Array[float] = [0.0005,0.1,-0.02,-0.1]
const GRAZE_GAP := 0.01
const GRAZE_DEGREES: Array[float] = [89.5,89.9,90.5]
## Random sequences: a velocity is held this many ticks (at most), up to this
## speed (m/s), one in ZERO_ONE_IN of them still.
const HOLD_TICKS := 10
const RANDOM_PACE := 4.0
const ZERO_ONE_IN := 6
const RADII: Array[float] = [R_SMALL,R_MID,R_BIG]
const SEEDS: Array[int] = [11,23,37,41,59,67,71,83]
## Where the random runs and the wedge runs stand in their arenas.
const ROOM_START := Vector3(0.0,0.0,1.5)
const PRISM_START := Vector3(6.0,0.0,0.0)
const CORNER_START := Vector3(-2.0,0.0,-2.0)
const WEDGE_START := Vector3(8.0,0.0,1.2)
const POST_START := Vector3(-3.0,0.0,0.0)
## The sanity bounds of two flat-wall runs' ends on the wall (m): a fish within
## the stop angle stays near where it met the wall, a steeper one slides on.
const STOPPED_Z_MAX := 1.0
const SLID_Z_MIN := 3.0

enum Arena { FLAT, CORNER, WEDGE, PRISM, OVERHANG, RAMP, PILLAR, POST, ROOM, MOB_LAYER }
## What a run must see of walls: no demand, a touch at least once, none.
enum Hits { ANY, SOME, NONE }

## One twin pair and what it saw.
class Run extends RefCounted:
	var label := ""
	var node: CharacterBody3D
	var mover: MoverScript
	var span := 1
	var expect := Hits.SOME
	var velocities: Array[Vector3] = []
	var place := Vector3.ZERO
	var hits := 0
	var worst_place := 0.0
	var worst_velocity := 0.0
	var bits_place := 0
	var bits_velocity := 0
	var touch_mismatches := 0

var checks := 0
var failures := 0
var runs: Array[Run] = []
var delta := 0.0
var walls: Array[Node] = []

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	_build_runs()
	await physics_frame
	await physics_frame
	delta = runs[0].node.get_physics_process_delta_time()
	var ticks := 0
	for one in runs: ticks = maxi(ticks,one.velocities.size())
	for tick in range(ticks):
		await physics_frame
		if tick==0: check(Engine.is_in_physics_frame(),"the twins slide inside a physics frame (the node's delta is the physics one)")
		for one in runs: _step(one,tick)
	_report()
	_check_released()
	_free_all()
	print("FISH MOVER TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

# --- the runs ---------------------------------------------------------------------

func _build_runs() -> void:
	var start := Vector3(-(APPROACH+R_MID),0.0,0.0)
	for degrees in OBLIQUE_DEGREES:
		_add("flat %.1f deg" % degrees,Arena.FLAT,start,R_MID,1,_hold(_heading(degrees,0.0),TICKS))
	for degrees in SPAN_DEGREES:
		_add("flat %.1f deg span 3" % degrees,Arena.FLAT,start,R_MID,MIDDLE_SPAN,_hold(_heading(degrees,0.0),TICKS))
	for tilt in TILTS:
		for degrees in TILT_DEGREES:
			_add("flat %.0f deg tilt %.1f" % [degrees,tilt],Arena.FLAT,start,R_MID,1,_hold(_heading(degrees,tilt),TICKS))
	for radius in [R_SMALL,R_BIG]:
		_add("flat 30 deg radius %.2f" % radius,Arena.FLAT,Vector3(-(APPROACH+radius),0.0,0.0),radius,1,_hold(_heading(30.0,0.0),TICKS))
	# Along the wall: touching it, inside it, leaning slightly in or out.
	for gap in ALONG_GAPS:
		_add("along the wall, gap %.4f" % gap,Arena.FLAT,Vector3(-(R_MID+gap),0.0,-5.0),R_MID,1,_hold(Vector3(0.0,0.0,PACE),TICKS),Hits.SOME if gap<0.0 else Hits.ANY)
	for degrees in GRAZE_DEGREES:
		_add("along the wall at %.1f deg" % degrees,Arena.FLAT,Vector3(-(R_MID+GRAZE_GAP),0.0,-5.0),R_MID,1,_hold(_heading(degrees,0.0),TICKS),Hits.SOME if degrees<90.0 else Hits.ANY)
	# Resting against it with zero velocity, then pushing into it; starting by it
	# and going away.
	for gap in REST_GAPS:
		var rest := _hold(Vector3.ZERO,REST_TICKS)
		rest.append_array(_hold(_heading(30.0,0.0),TICKS))
		_add("rest then push, gap %.4f" % gap,Arena.FLAT,Vector3(-(R_MID+gap),0.0,0.0),R_MID,1,rest)
		_add("rest only, gap %.4f" % gap,Arena.FLAT,Vector3(-(R_MID+gap),0.0,0.0),R_MID,1,_hold(Vector3.ZERO,REST_TICKS),Hits.NONE if gap>GRAZE_GAP else (Hits.SOME if gap<0.0 else Hits.ANY))
		_add("away, gap %.4f" % gap,Arena.FLAT,Vector3(-(R_MID+gap),0.0,0.0),R_MID,1,_hold(Vector3(-PACE,0.0,0.0),TICKS),Hits.ANY)
	_add("a wall on a layer outside the mask",Arena.MOB_LAYER,start,R_MID,1,_hold(_heading(0.0,0.0),TICKS),Hits.NONE)
	# A negative zero in the velocity: move_and_slide adds a zero platform velocity
	# when it touches nothing, which makes it a positive zero.
	var negative := _negative_zero()
	_add("negative zero velocity",Arena.FLAT,start,R_MID,1,_hold(negative,REST_TICKS),Hits.NONE)
	negative.z = PACE
	_add("negative zero components, span 3",Arena.FLAT,start,R_MID,MIDDLE_SPAN,_hold(negative,REST_TICKS),Hits.NONE)
	# Corner, wedge, leaning walls.
	for heading in [Vector3(1,0,1),Vector3(1,0,0.3),Vector3(0.3,0,1),Vector3(1,0.5,1),Vector3(1,-0.5,0.2)]:
		_add("corner %s" % heading,Arena.CORNER,CORNER_START,R_MID,1,_hold(heading.normalized()*PACE,TICKS))
	_add("corner span 3",Arena.CORNER,CORNER_START,R_MID,MIDDLE_SPAN,_hold(Vector3(1,0,1).normalized()*PACE,TICKS))
	for heading in [Vector3(-1,0,0),Vector3(-1,0,0.1),Vector3(-1,0.3,0),Vector3(-1,-0.2,-0.15)]:
		for radius in [R_SMALL,R_MID]:
			_add("wedge %s radius %.2f" % [heading,radius],Arena.WEDGE,WEDGE_START,radius,1,_hold(heading.normalized()*PACE,TICKS))
	_add("wedge span 3",Arena.WEDGE,PRISM_START,R_MID,MIDDLE_SPAN,_hold(Vector3(-PACE,0.0,0.0),TICKS))
	for arena in [Arena.OVERHANG,Arena.RAMP]:
		# The last heading mostly runs along the wall, climbing into an overhang, diving into a ramp.
		for heading in [Vector3(1,0,0),Vector3(1,0.5,0.3),Vector3(1,-0.5,0.0),Vector3(0.2,0.3 if arena==Arena.OVERHANG else -0.3,1)]:
			_add("%s %s" % [Arena.find_key(arena),heading],arena,start,R_MID,1,_hold(heading.normalized()*PACE,TICKS))
		_add("%s span 3" % Arena.find_key(arena),arena,start,R_MID,MIDDLE_SPAN,_hold(Vector3(PACE,0.2,0.0),TICKS))
	# A thin pillar and a post at several lines.
	for arena in [Arena.PILLAR,Arena.POST]:
		for offset in PILLAR_OFFSETS:
			_add("%s offset %.2f" % [Arena.find_key(arena),offset],arena,POST_START+Vector3(0.0,0.0,offset),R_MID,1,_hold(Vector3(PACE,0.0,0.0),TICKS),Hits.SOME if offset<PILLAR_REACH else Hits.NONE)
		_add("%s span 3" % Arena.find_key(arena),arena,POST_START+Vector3(0.0,0.0,0.2),R_MID,MIDDLE_SPAN,_hold(Vector3(PACE,0.0,0.0),TICKS))
	# Random velocities.
	var random_arenas := [Arena.ROOM,Arena.ROOM,Arena.ROOM,Arena.PRISM,Arena.PRISM,Arena.PRISM,Arena.CORNER,Arena.FLAT]
	for index in range(random_arenas.size()):
		var arena: Arena = random_arenas[index]
		var seed_value := SEEDS[index]
		var radius := RADII[seed_value%RADII.size()]
		var from := start
		match arena:
			Arena.ROOM: from = ROOM_START
			Arena.PRISM: from = PRISM_START
			Arena.CORNER: from = CORNER_START
		_add("random %s seed %d radius %.2f" % [Arena.find_key(arena),seed_value,radius],arena,from,radius,MIDDLE_SPAN if index%2==0 else 1,_random(seed_value),Hits.ANY)
	_add("random room far from the origin",Arena.ROOM,ROOM_START,R_MID,1,_random(SEEDS[0]),Hits.SOME,FAR_ORIGIN)
	_add("flat wall far from the origin",Arena.FLAT,start,R_MID,1,_hold(_heading(30.0,0.0),TICKS),Hits.SOME,FAR_ORIGIN)

## A run in the next free cell (or at `origin`): its arena's walls, the twin
## node and the mover, both at `origin+from`.
func _add(label: String, arena: Arena, from: Vector3, radius: float, span: int, velocities: Array[Vector3], expect := Hits.SOME, origin := Vector3.INF) -> void:
	var cell := origin
	if origin==Vector3.INF:
		cell = Vector3(float(runs.size()%COLUMNS)*SPACING,0.0,floorf(float(runs.size())/float(COLUMNS))*SPACING)
	_build_arena(arena,cell)
	var one := Run.new()
	one.label = label
	one.span = span
	one.expect = expect
	one.velocities = velocities
	one.place = cell+from
	one.node = CharacterBody3D.new()
	one.node.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	one.node.collision_layer = 0
	one.node.collision_mask = FishSwim.WALL_MASK
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	shape.shape = sphere
	one.node.add_child(shape)
	one.node.position = one.place
	root.add_child(one.node)
	one.mover = MoverScript.create(root.get_world_3d().space,radius)
	check(one.mover!=null,"%s: a mover was made" % label)
	runs.append(one)

## The velocity of PACE `degrees` off the +x axis in the x-z plane and
## `tilt` up in y (a ratio to the horizontal heading).
func _heading(degrees: float, tilt: float) -> Vector3:
	return Vector3(cos(deg_to_rad(degrees)),tilt,sin(deg_to_rad(degrees))).normalized()*PACE

## Three negative zeros, made at run time (the compiler folds a constant one into
## a positive zero it already holds).
func _negative_zero() -> Vector3:
	var zero := 0.0
	return Vector3(-zero,-zero,-zero)

func _hold(velocity: Vector3, ticks: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	out.resize(ticks)
	out.fill(velocity)
	return out

## RANDOM_TICKS of random velocities held for a few ticks each.
func _random(seed_value: int) -> Array[Vector3]:
	var random := RandomNumberGenerator.new()
	random.seed = seed_value
	var out: Array[Vector3] = []
	while out.size()<RANDOM_TICKS:
		var direction := Vector3(random.randf_range(-1.0,1.0),random.randf_range(-1.0,1.0),random.randf_range(-1.0,1.0)).normalized()
		var velocity := Vector3.ZERO if random.randi()%ZERO_ONE_IN==0 else direction*random.randf_range(0.0,RANDOM_PACE)
		for hold in range(random.randi_range(1,HOLD_TICKS)): out.append(velocity)
	out.resize(RANDOM_TICKS)
	return out

# --- the arenas -------------------------------------------------------------------

func _build_arena(arena: Arena, origin: Vector3) -> void:
	match arena:
		Arena.FLAT:
			_plate(origin,Vector3.ZERO,Vector3.RIGHT,EXTENT)
		Arena.MOB_LAYER:
			_plate(origin,Vector3.ZERO,Vector3.RIGHT,EXTENT,PhysicsLayers.MOBS)
		Arena.CORNER:
			_plate(origin,Vector3(0.0,0.0,-EXTENT*0.5+PLATE_OVERLAP),Vector3.RIGHT,EXTENT)
			_plate(origin,Vector3(-EXTENT*0.5+PLATE_OVERLAP,0.0,0.0),Vector3.BACK,EXTENT)
		Arena.WEDGE, Arena.PRISM:
			var half := deg_to_rad(WEDGE_HALF_DEGREES)
			for side in [1.0,-1.0]:
				var along := Vector3(cos(half),0.0,sin(half)*float(side))
				var solid := Vector3(-sin(half),0.0,cos(half)*float(side))
				_plate(origin,along*(WEDGE_LENGTH*0.5-PLATE_OVERLAP),solid,WEDGE_LENGTH)
			if arena==Arena.PRISM:
				var back := Vector3(WEDGE_LENGTH*0.5,0.0,0.0)
				_plate(origin,back,Vector3.RIGHT,WEDGE_LENGTH)
				_plate(origin,back+Vector3(0.0,-ROOM_HALF.y,0.0),Vector3.DOWN,WEDGE_LENGTH)
				_plate(origin,back+Vector3(0.0,ROOM_HALF.y,0.0),Vector3.UP,WEDGE_LENGTH)
		Arena.OVERHANG, Arena.RAMP:
			var lean := deg_to_rad(SLOPE_DEGREES if arena==Arena.OVERHANG else -SLOPE_DEGREES)
			_plate(origin,Vector3.ZERO,Vector3(cos(lean),sin(lean),0.0),EXTENT)
		Arena.PILLAR:
			_pillar(origin,BoxShape3D.new())
		Arena.POST:
			_pillar(origin,CylinderShape3D.new())
		Arena.ROOM:
			for axis in [Vector3.RIGHT,Vector3.UP,Vector3.BACK]:
				for side in [1.0,-1.0]:
					var normal: Vector3 = axis*float(side)
					_plate(origin,normal*(ROOM_HALF*(axis as Vector3)).length(),normal,ROOM_EXTENT)
			_pillar(origin,BoxShape3D.new(),ROOM_HALF.y*2.0)

## A static box plate of `extent` squared (m, THICKNESS thick) whose face passes
## through `anchor` (relative to `origin`), its solid side along `solid`.
func _plate(origin: Vector3, anchor: Vector3, solid: Vector3, extent: float, layer := PhysicsLayers.CLIFFS) -> void:
	var back := solid.normalized()
	var across := (Vector3.UP if absf(back.dot(Vector3.UP))<UPRIGHT_DOT else Vector3.RIGHT).cross(back).normalized()
	var box := BoxShape3D.new()
	box.size = Vector3(extent,extent,THICKNESS)
	_body(Transform3D(Basis(across,back.cross(across),back),origin+anchor+back*THICKNESS*0.5),box,layer)

## A thin upright pillar (a box PILLAR_WIDTH across, a cylinder POST_RADIUS wide)
## `height` tall at `origin`.
func _pillar(origin: Vector3, shape: Shape3D, height := PILLAR_HEIGHT) -> void:
	if shape is BoxShape3D: (shape as BoxShape3D).size = Vector3(PILLAR_WIDTH,height,PILLAR_WIDTH)
	elif shape is CylinderShape3D:
		(shape as CylinderShape3D).radius = POST_RADIUS
		(shape as CylinderShape3D).height = height
	_body(Transform3D(Basis(),origin),shape,PhysicsLayers.CLIFFS)

func _body(placed: Transform3D, shape: Shape3D, layer: int) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	var holder := CollisionShape3D.new()
	holder.shape = shape
	body.add_child(holder)
	body.transform = placed
	root.add_child(body)
	walls.append(body)

# --- one tick ---------------------------------------------------------------------

## Creature.slide on the node (the mover copies it).
func _node_slide(node: CharacterBody3D, span: int) -> bool:
	if span==1: return node.move_and_slide()
	node.velocity *= float(span)
	var collided := node.move_and_slide()
	node.velocity /= float(span)
	return collided

func _step(one: Run, tick: int) -> void:
	if tick>=one.velocities.size(): return
	var wish := one.velocities[tick]
	one.node.velocity = wish
	var touched := _node_slide(one.node,one.span)
	var touched_mover := one.mover.slide(one.place,wish,one.span,delta)
	one.place = one.mover.position
	if touched: one.hits += 1
	if touched!=touched_mover: one.touch_mismatches += 1
	one.worst_place = maxf(one.worst_place,(one.node.global_position-one.mover.position).length())
	one.worst_velocity = maxf(one.worst_velocity,(one.node.velocity-one.mover.velocity).length())
	if var_to_bytes(one.node.global_position)!=var_to_bytes(one.mover.position): one.bits_place += 1
	if var_to_bytes(one.node.velocity)!=var_to_bytes(one.mover.velocity): one.bits_velocity += 1

# --- the checks -------------------------------------------------------------------

func _report() -> void:
	var worst := 0.0
	var worst_velocity := 0.0
	var hit_runs := 0
	var ticks := 0
	var bits_place := 0
	var bits_velocity := 0
	var by_label := {}
	for one in runs:
		worst = maxf(worst,one.worst_place)
		worst_velocity = maxf(worst_velocity,one.worst_velocity)
		hit_runs += 1 if one.hits>0 else 0
		ticks += one.velocities.size()
		bits_place += one.bits_place
		bits_velocity += one.bits_velocity
		by_label[one.label] = one
		check(one.worst_place<=TOLERANCE,"%s: places agree (worst %s m)" % [one.label,String.num_scientific(one.worst_place)])
		check(one.worst_velocity<=TOLERANCE,"%s: velocities agree (worst %s m/s)" % [one.label,String.num_scientific(one.worst_velocity)])
		check(one.touch_mismatches==0,"%s: the same ticks touched a wall (%d differ)" % [one.label,one.touch_mismatches])
		match one.expect:
			Hits.SOME: check(one.hits>0,"%s: touched a wall (never did)" % one.label)
			Hits.NONE: check(one.hits==0,"%s: touched no wall (did %d times)" % [one.label,one.hits])
	var exact := worst==0.0 and worst_velocity==0.0 and bits_place==0 and bits_velocity==0
	print("FISH MOVER PARITY: %d runs (%d touched a wall), %d ticks compared; worst position difference %s m, worst velocity difference %s m/s; ticks differing in a bit: %d positions, %d velocities (%s)" % [runs.size(),hit_runs,ticks,String.num_scientific(worst),String.num_scientific(worst_velocity),bits_place,bits_velocity,"exact" if exact else "NOT exact"])
	for label in ["negative zero velocity","negative zero components, span 3"]:
		var zeroed := by_label[label] as Run
		check(zeroed.bits_velocity==0,"%s: the velocity is the node's to the bit (%d ticks differ)" % [label,zeroed.bits_velocity])
	# The angle runs reach both sides of the stop angle: the one within it stays
	# where it met the wall, the one beyond slides on along it.
	var stopped := (by_label["flat 10.0 deg"] as Run).node.global_position
	var slid := (by_label["flat 45.0 deg"] as Run).node.global_position
	check(absf(stopped.z)<STOPPED_Z_MAX,"a fish 10 degrees off the normal stops at the wall (ends at z %.2f)" % stopped.z)
	check(slid.z>SLID_Z_MIN,"a fish 45 degrees off the normal slides along the wall (ends at z %.2f)" % slid.z)

func _check_released() -> void:
	check(MoverScript.create(RID(),R_MID)==null,"no mover for a space that is not valid")
	check(MoverScript.create(root.get_world_3d().space,0.0)==null,"no mover for a radius that is not positive")
	var mover := MoverScript.create(root.get_world_3d().space,R_MID) as MoverScript
	mover.release()
	mover.release()
	var place := Vector3(1.0,2.0,3.0)
	var touched := mover.slide(place,Vector3(PACE,0.0,0.0),1,delta)
	check(not touched and mover.position==place,"a released mover stays where it is and touches nothing")

func _free_all() -> void:
	for one in runs:
		one.mover.release()
		one.node.free()
	for wall in walls: wall.free()
	runs.clear()
	walls.clear()
