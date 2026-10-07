class_name LiquidWake
extends Node
## The trail a body leaves while it moves through liquid (user 2026-10-07,
## the player and every mob): in water a V of bow waves drifting out from
## its way and churned foam right behind it, in lava a dark cooling crust
## furrow that closes again within two to three seconds; both sized by the
## body's weight (Footfalls: weight 1 is the Rifthollow). Creatures join
## with track() (Footfalls.follow), the player is watched through the app.
## The wake watches positions from outside and asks for the liquid only
## where a body has moved on a step. Presentation only: it drives nothing.

const GROUP := "liquid_wake"
## Bodies in this group are watched; their weight is kept in WEIGHT_META.
const TRACKED := "liquid_wake_tracked"
const WEIGHT_META := &"liquid_wake_weight"
## Way (m) between two wake bursts at weight 1 (grows with the square root of
## the weight); a jump farther than TELEPORT_M is a teleport.
const WAKE_STEP := 0.2
const TELEPORT_M := 2.0
## A bow wave starts this far (m) beside the way, churn this far behind the
## body (both at weight 1, growing with the square root of the weight).
const BOW_SIDE := 0.1
const CHURN_BACK := 0.14
## Weight range of the bursts' particle counts (Footfalls).
const MIN_SCALE := 0.5
const MAX_SCALE := 3.0
## Particles lie this far (m) above the liquid's surface; lava within
## TerrainAsh.HEAT_HEIGHT of its surface counts as walked through.
const LIFT_M := 0.03
const WAKE_COLOURS := [Color("d8f4ee"),Color("e2f2ea")]
const CHURN_COLOURS := [Color("e2f2ea"),Color("f4fbf8")]
const CRUST_COLOURS := [Color8(36,20,18),Color8(36,20,18),Color8(87,26,13)]

var app: Node
var particles: PixelParticles
## Instance id -> where the body's last wake burst lay.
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
	var bodies := get_tree().get_nodes_in_group(TRACKED)
	var seen := {}
	for node: Node in bodies:
		var body := node as Node3D
		if body!=null: _follow(world,body,float(body.get_meta(WEIGHT_META,1.0)),seen)
	if app.started and app.player!=null and is_instance_valid(app.player) and not seen.has(app.player.get_instance_id()):
		_follow(world,app.player,1.0,seen)
	# Bodies that left the tree are forgotten.
	for id: int in _last.keys():
		if not seen.has(id): _last.erase(id)

## One body: a burst wherever it has moved a step on since the last one.
func _follow(world: GeneratedWorld, body: Node3D, weight: float, seen: Dictionary) -> void:
	var id := body.get_instance_id()
	seen[id] = true
	var at := body.global_position
	var last: Variant = _last.get(id)
	if last==null:
		_last[id] = at
		return
	var way := Vector3(at.x-(last as Vector3).x,0.0,at.z-(last as Vector3).z)
	var size := sqrt(maxf(weight,0.0))
	if way.length()>TELEPORT_M:
		_last[id] = at
		return
	if way.length()<WAKE_STEP*size: return
	_last[id] = at
	_burst(world,at,way.normalized(),weight,size)

## A wake burst at `at` for a body moving along `heading`.
func _burst(world: GeneratedWorld, at: Vector3, heading: Vector3, weight: float, size: float) -> void:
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
		particles.emit("wake",surface+side*out*BOW_SIDE*size,WAKE_COLOURS,scale,side*out)
	particles.emit("churn",surface-heading*CHURN_BACK*size,CHURN_COLOURS,scale)
