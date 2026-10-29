class_name LiquidWake
extends Node
## What a body does to the liquid it moves through (user 2026-10-07, the
## player and every mob; "natural, by its speed, with the rings trailing
## behind"), drawn by the one particle engine (PixelParticles): in water
## rings left behind it every so far (closer and stronger the faster it
## goes), and from a wading pace on a V-shaped wake (two wave arms opening
## behind it at ARM_ANGLE: each step leaves one particle per arm moving out
## sideways at the body's speed times tan(ARM_ANGLE), so the trail of them is
## a line at that angle), a bow wave ahead of it and the water it displaces
## thrown aside, all growing with its speed; in lava a dark cooling crust
## furrow that closes again within two to three seconds. Sized by the body's weight (Footfalls: weight 1 is
## the Rifthollow). Creatures join with track() (Footfalls.follow), the
## player is watched through the app. The wake watches positions from
## outside and asks for the liquid only where a body has moved on a step.
## Reactive water (W0, user 2026-10-24): a body standing in water leaves a
## ring now and then (the player's FootstepDust idle ring before, now every
## body's) and is drawn its waterline; its rings, the wake's and every
## ripple and splash of Footfalls (wave()) start waves on the surface that
## run out, overlap and fade at the shore (the sources in LiquidRipples, read
## by the water's shaders through liquid_waves.gdshaderinc).
## Presentation only: it drives nothing.

const GROUP := "liquid_wake"
## Bodies in this group are watched; their weight is kept in WEIGHT_META.
const TRACKED := "liquid_wake_tracked"
const WEIGHT_META := &"liquid_wake_weight"
## Way (m) between two wake steps at weight 1 (grows with the square root of
## the weight); a jump farther than TELEPORT_M is a teleport. The body's
## speed is measured over a step, within SPEED (m/s).
const WAKE_STEP := 0.05
## At most this many wake steps from one tick's way (a run's way at 30 Hz
## is two; SPEED's top, four).
const STEPS_PER_TICK := 4
const TELEPORT_M := 2.0
const SPEED := Vector2(0.5,6.0)
## Half-angle of the V (rad; a ship's Kelvin wake is about 19.5 degrees).
const ARM_ANGLE := 0.36
## The pace (m/s) from which the wake starts to how fast it is at its
## fullest (a run through a stream, WorldGait 85 %); below PACE_ARMS of
## that range only rings are left.
const PACE := Vector2(0.3,3.3)
const PACE_ARMS := 0.15
## A ring is left every RING_EVERY metres (x slow, y at full pace), with
## its life and size scaled from RING_STRENGTH.x to .y; the wake's arms and
## bow wave from ARM_STRENGTH.x to .y.
const RING_EVERY := Vector2(0.7,0.4)
const RING_STRENGTH := Vector2(0.8,1.3)
const ARM_STRENGTH := Vector2(0.5,1.2)
## The arms start this far (m) beside the body's middle; the bow wave this
## far ahead of it, spreading out forward and sideways at BOW_SPREAD of the
## body's speed; displaced water is thrown aside at DISPLACE of it (all at
## weight 1, the distances growing with the square root of the weight).
const ARM_SIDE := 0.12
const BOW_AHEAD := 0.16
const BOW_SPREAD := Vector2(0.35,0.55)
const DISPLACE := 0.6
## Bow wave and displaced water every this many steps.
const BOW_EVERY := 2
## Weight range of the displaced water's particle counts (Footfalls).
const MIN_SCALE := 0.5
const MAX_SCALE := 3.0
## Particles lie this far (m) above the liquid's surface; lava within
## TerrainAsh.HEAT_HEIGHT of its surface counts as walked through.
const LIFT_M := 0.03
const WAKE_COLOURS := [Color("d8f4ee"),Color("e2f2ea")]
const BOW_COLOURS := [Color("e2f2ea"),Color("f4fbf8")]
const CRUST_COLOURS := [Color8(36,20,18),Color8(36,20,18),Color8(87,26,13)]
## Standing in water: a ring every STAND_RING_SECONDS at weight 1 (longer
## the heavier, by the square root of the weight) once the body has made no
## wake step for that long, its particles at STAND_RING_SCALE; the
## waterline's radius at weight 1 (m). A body's water is looked up again
## every WATER_CHECK_MS while it stands.
const STAND_RING_SECONDS := 1.1
const STAND_RING_SCALE := 0.6
const WATERLINE_RADIUS := 0.16
const WATER_CHECK_MS := 100
## A body whose last wake step lies no longer back than this (ms) moves: its
## waterline trails the wake's arms in a current, a body treading water
## shows its rim and pile-up alone (user 2026-10-26).
const MOVING_MS := 300
## A surface wave of scale 1 (Footfalls' particle scale, the Rifthollow's
## step): its amplitude and wavelength (m); the wavelength grows with the
## square root of the scale.
const WAVE_AMPLITUDE := 0.012
const WAVE_LENGTH := 0.32

var app: Node
var particles: PixelParticles
## The surface waves' sources (W0).
var ripples := LiquidRipples.new()
## Instance id -> [where and when (ms) the body's last step lay, steps so
## far, way (m) since its last ring].
var _last := {}
## Instance id -> [its water's level (NAN: not in water), when (ms) and where
## it was looked up, when (ms) it last left a ring standing].
var _water := {}

static func create(owner_app: Node, pool: PixelParticles) -> LiquidWake:
	var wake := LiquidWake.new()
	wake.app = owner_app
	wake.particles = pool
	wake.name = "LiquidWake"
	wake.add_to_group(GROUP)
	return wake

## Watches `body` (of `weight`) while it moves through liquid.
static func track(body: Node3D, weight: float) -> void:
	body.set_meta(WEIGHT_META,weight)
	body.add_to_group(TRACKED)

## The world's wake (null outside a running world).
static func of(tree: SceneTree) -> LiquidWake:
	return tree.get_first_node_in_group(GROUP) as LiquidWake if tree!=null else null

## The surface (m) of the water at `at`: the water model's and the courses'
## (WorldGait.water_level), else an open natural pond's (TerrainPools: a
## decal on flat ground; not in a hollow under it); NAN without water.
static func surface_at(world: GeneratedWorld, at: Vector3) -> float:
	var level := WorldGait.water_level(world,at)
	if not is_nan(level) or world.ground.roofed(at): return level
	return pond_surface(world.pool_at(at.x,at.z))

## The surface (m) of the water a body standing at `at` is in, NAN when it
## is not: below the surface by GroundSurface.DRY_MARGIN, or on an open
## pond's floor (pond_under).
static func water_under(world: GeneratedWorld, at: Vector3) -> float:
	var level := WorldGait.water_level(world,at)
	if not is_nan(level): return level if at.y<level-GroundSurface.DRY_MARGIN else NAN
	return pond_under(world.pool_at(at.x,at.z),at,world.ground.roofed(at))

## The surface (m) of `pool` (WorldGround.pool_at's) when it is open water
## (a pond, not frozen), else NAN.
static func pond_surface(pool: Dictionary) -> float:
	return TerrainPresenter.pool_surface(pool) if TerrainPools.open_water(pool) else NAN

## The surface (m) of the open pond `pool` a body with its feet at `at`
## stands in: on its floor under the decal's film, not on a plate built
## over it (feet at or above the surface) nor in a hollow under it
## (`roofed`); NAN otherwise.
static func pond_under(pool: Dictionary, at: Vector3, roofed: bool) -> float:
	var surface := pond_surface(pool)
	return surface if not roofed and at.y<surface else NAN

## A wave of `scale` (Footfalls' particle scale) starting at `at` on the
## water's surface.
func wave(at: Vector3, scale: float) -> void:
	ripples.ring(at,WAVE_AMPLITUDE*scale,WAVE_LENGTH*sqrt(maxf(scale,0.0)),LiquidRipples.clock())

func _physics_process(_delta: float) -> void:
	if app==null or particles==null: return
	var world := app.world_root as GeneratedWorld
	if world==null: return
	var seen := {}
	ripples.begin()
	# The player first: its waterline is never crowded out (LiquidRipples.BODIES).
	if app.started and app.player!=null and is_instance_valid(app.player):
		_follow(world,app.player,1.0,seen)
	for node: Node in get_tree().get_nodes_in_group(TRACKED):
		var body := node as Node3D
		if body!=null and not seen.has(body.get_instance_id()): _follow(world,body,float(body.get_meta(WEIGHT_META,1.0)),seen)
	# Bodies that left the tree are forgotten.
	for id: int in _last.keys():
		if not seen.has(id): _last.erase(id)
	for id: int in _water.keys():
		if not seen.has(id): _water.erase(id)
	ripples.publish(LiquidRipples.clock())

func _process(_delta: float) -> void:
	ripples.show_clock(LiquidRipples.clock())

## One body: a wake step wherever it has moved a step on since the last one.
func _follow(world: GeneratedWorld, body: Node3D, weight: float, seen: Dictionary) -> void:
	var id := body.get_instance_id()
	seen[id] = true
	var at := body.global_position
	var now := Time.get_ticks_msec()
	var size := sqrt(maxf(weight,0.0))
	var last: Variant = _last.get(id)
	if last==null:
		_last[id] = [at,now,0,0.0]
		return
	_stand(world,id,at,weight,size,now,int(last[1]))
	var from: Vector3 = last[0]
	var way := Vector3(at.x-from.x,0.0,at.z-from.z)
	if way.length()>TELEPORT_M:
		_last[id] = [at,now,0,0.0]
		return
	if way.length()<WAKE_STEP*size: return
	var seconds := maxf(float(now-int(last[1]))/1000.0,0.001)
	var speed := clampf(way.length()/seconds,SPEED.x,SPEED.y)
	var pace := smoothstep(PACE.x,PACE.y,speed)
	# A tick's way of several steps leaves each of them (30 Hz ticks: a run
	# makes two a tick), as many as a 60 Hz tick left (PhysicsRate).
	var count := clampi(int(way.length()/(WAKE_STEP*size)),1,STEPS_PER_TICK)
	var steps := int(last[2])
	var travel := float(last[3])
	for index in range(count):
		var point := from+way*(float(index+1)/float(count))
		steps += 1
		travel += way.length()/float(count)
		var ring := travel>=lerpf(RING_EVERY.x,RING_EVERY.y,pace)*size
		if ring: travel = 0.0
		_step(world,Vector3(point.x,at.y,point.z),way.normalized(),speed,pace,weight,size,steps%BOW_EVERY==0,ring)
	_last[id] = [at,now,steps,travel]

## One wake step at `at` of a body moving along `heading` at `speed`
## (`pace`: 0 slow to 1 at full pace); `bow` adds the bow wave and the
## displaced water, `ring` a ring left behind.
func _step(world: GeneratedWorld, at: Vector3, heading: Vector3, speed: float, pace: float, weight: float, size: float, bow: bool, ring: bool) -> void:
	var scale := clampf(weight,MIN_SCALE,MAX_SCALE)
	var lava := WorldGait.lava_level(world,at)
	if not is_nan(lava) and at.y<=lava+TerrainAsh.HEAT_HEIGHT:
		particles.emit("crust",Vector3(at.x,lava+LIFT_M,at.z),CRUST_COLOURS,scale)
		return
	var level := water_under(world,at)
	if is_nan(level): return
	var surface := Vector3(at.x,level+LIFT_M,at.z)
	if ring:
		var strength := lerpf(RING_STRENGTH.x,RING_STRENGTH.y,pace)
		particles.emit("trail_ring",surface,WAKE_COLOURS,scale,Vector3.ZERO,strength)
		wave(surface,scale*strength)
	if pace<PACE_ARMS: return
	var strength := lerpf(ARM_STRENGTH.x,ARM_STRENGTH.y,pace)
	var side := heading.cross(Vector3.UP)
	for out: float in [1.0,-1.0]:
		var arm := side*out
		particles.emit("wake",surface+arm*ARM_SIDE*size,WAKE_COLOURS,1.0,arm*speed*tan(ARM_ANGLE),strength)
		if not bow: continue
		particles.emit("bow",surface+heading*BOW_AHEAD*size+arm*ARM_SIDE*0.5*size,BOW_COLOURS,1.0,(heading*BOW_SPREAD.x+arm*BOW_SPREAD.y)*speed,strength)
		particles.emit("displace",surface+arm*ARM_SIDE*size,BOW_COLOURS,scale*pace,arm*speed*DISPLACE,strength)

## Looks up (now and then) whether a body stands in water, then standing().
func _stand(world: GeneratedWorld, id: int, at: Vector3, weight: float, size: float, now: int, stepped: int) -> void:
	var known: Array = _water.get(id,[NAN,-WATER_CHECK_MS,at,stepped])
	var looked: Vector3 = known[2]
	if now-int(known[1])>=WATER_CHECK_MS or Vector2(at.x-looked.x,at.z-looked.z).length()>=WAKE_STEP*size:
		known = [water_under(world,at),now,at,known[3]]
	_water[id] = known
	standing(id,at,known[0],weight,now,stepped)

## A body (`id`) at `at` in water whose surface lies at `level` (NAN: not in
## water) at `now` ms, its last wake step at `stepped` ms: its waterline this
## frame (moving within MOVING_MS of that step), and a ring once it has
## stood a beat (true when it left one).
func standing(id: int, at: Vector3, level: float, weight: float, now: int, stepped: int) -> bool:
	if is_nan(level): return false
	var size := sqrt(maxf(weight,0.0))
	var surface := Vector3(at.x,level+LIFT_M,at.z)
	ripples.body(surface,WATERLINE_RADIUS*size,now-stepped<MOVING_MS)
	var known: Array = _water.get(id,[level,now,at,stepped])
	if now-maxi(stepped,int(known[3]))<int(STAND_RING_SECONDS*size*1000.0): return false
	known[3] = now
	_water[id] = known
	var scale := clampf(weight,MIN_SCALE,MAX_SCALE)*STAND_RING_SCALE
	if particles!=null: particles.emit("ripple",surface,Footfalls.RIPPLE_COLOURS,scale)
	wave(surface,scale)
	return true
