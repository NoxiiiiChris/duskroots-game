class_name LiquidWake
extends Node
## What a body does to the liquid it moves through (user 2026-10-07, the
## player and every mob), drawn by the one particle engine (PixelParticles):
## in water a V-shaped wake (two straight wave arms opening behind it at
## ARM_ANGLE: each step leaves one particle per arm moving straight out
## sideways at the body's speed times tan(ARM_ANGLE), so the trail of them is
## a line at that angle), a bow wave ahead of it and the water it displaces
## thrown aside (every BOW_EVERY steps; the rings round a wading step are
## Footfalls'); in lava a dark cooling crust furrow that closes again within
## two to three seconds. Sized by the body's weight (Footfalls: weight 1 is
## the Rifthollow). Creatures join with track() (Footfalls.follow), the
## player is watched through the app. The wake watches positions from
## outside and asks for the liquid only where a body has moved on a step.
## Presentation only: it drives nothing.

const GROUP := "liquid_wake"
## Bodies in this group are watched; their weight is kept in WEIGHT_META.
const TRACKED := "liquid_wake_tracked"
const WEIGHT_META := &"liquid_wake_weight"
## Way (m) between two wake steps at weight 1 (grows with the square root of
## the weight); a jump farther than TELEPORT_M is a teleport. The body's
## speed is measured over a step, within SPEED (m/s).
const WAKE_STEP := 0.05
const TELEPORT_M := 2.0
const SPEED := Vector2(0.5,6.0)
## Half-angle of the V (rad; a ship's Kelvin wake is about 19.5 degrees).
const ARM_ANGLE := 0.36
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

var app: Node
var particles: PixelParticles
## Instance id -> [where and when (ms) the body's last step lay, steps so far].
var _last := {}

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

func _physics_process(_delta: float) -> void:
	if app==null or particles==null: return
	var world := app.world_root as GeneratedWorld
	if world==null: return
	var seen := {}
	for node: Node in get_tree().get_nodes_in_group(TRACKED):
		var body := node as Node3D
		if body!=null: _follow(world,body,float(body.get_meta(WEIGHT_META,1.0)),seen)
	if app.started and app.player!=null and is_instance_valid(app.player) and not seen.has(app.player.get_instance_id()):
		_follow(world,app.player,1.0,seen)
	# Bodies that left the tree are forgotten.
	for id: int in _last.keys():
		if not seen.has(id): _last.erase(id)

## One body: a wake step wherever it has moved a step on since the last one.
func _follow(world: GeneratedWorld, body: Node3D, weight: float, seen: Dictionary) -> void:
	var id := body.get_instance_id()
	seen[id] = true
	var at := body.global_position
	var now := Time.get_ticks_msec()
	var last: Variant = _last.get(id)
	if last==null:
		_last[id] = [at,now,0]
		return
	var from: Vector3 = last[0]
	var way := Vector3(at.x-from.x,0.0,at.z-from.z)
	var size := sqrt(maxf(weight,0.0))
	if way.length()>TELEPORT_M:
		_last[id] = [at,now,0]
		return
	if way.length()<WAKE_STEP*size: return
	var seconds := maxf(float(now-int(last[1]))/1000.0,0.001)
	var steps := int(last[2])+1
	_last[id] = [at,now,steps]
	_step(world,at,way.normalized(),clampf(way.length()/seconds,SPEED.x,SPEED.y),weight,size,steps%BOW_EVERY==0)

## One wake step at `at` of a body moving along `heading` at `speed`.
func _step(world: GeneratedWorld, at: Vector3, heading: Vector3, speed: float, weight: float, size: float, bow: bool) -> void:
	var scale := clampf(weight,MIN_SCALE,MAX_SCALE)
	var lava := WorldGait.lava_level(world,at)
	if not is_nan(lava) and at.y<=lava+TerrainAsh.HEAT_HEIGHT:
		particles.emit("crust",Vector3(at.x,lava+LIFT_M,at.z),CRUST_COLOURS,scale)
		return
	var level := WorldGait.water_level(world,at)
	if is_nan(level) or at.y>=level-GroundSurface.DRY_MARGIN: return
	var surface := Vector3(at.x,level+LIFT_M,at.z)
	var side := heading.cross(Vector3.UP)
	for out: float in [1.0,-1.0]:
		var arm := side*out
		particles.emit("wake",surface+arm*ARM_SIDE*size,WAKE_COLOURS,1.0,arm*speed*tan(ARM_ANGLE))
		if not bow: continue
		particles.emit("bow",surface+heading*BOW_AHEAD*size+arm*ARM_SIDE*0.5*size,BOW_COLOURS,1.0,(heading*BOW_SPREAD.x+arm*BOW_SPREAD.y)*speed)
		particles.emit("displace",surface+arm*ARM_SIDE*size,BOW_COLOURS,scale,arm*speed*DISPLACE)
