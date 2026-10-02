class_name FootstepDust
extends Node
## The player's strides (A3 feedback 2026-09-26): watches the player from
## outside (position, velocity, floor contact, gait; the character's scripts
## and sprites stay untouched) and reports a footfall every stride,
## alternating left/right, and each landing to Footfalls (the step sound of
## the surface or the gait, the puff in the ground's colours, splashes and
## water rings while wading, snow or mud kicked up while trudging; user
## 2026-09-30). Standing in water it sends out a ring now and then; wading
## from dry ground into water gets its own sound. Gaits come from Player.gait.

const STRIDE := 0.62
const SPRINT_STRIDE := 0.9
const MIN_SPEED := 0.6
const SIDE_OFFSET := 0.09
const SPRINT_SPEED := 4.5
const SPRINT_STEP_DB := 2.0
## A sprinting stride kicks up this much more on dry ground.
const SPRINT_PUFF := 1.4
## A landing after this much air time plays a (louder) step.
const LAND_MIN_AIR_S := 0.25
const LAND_STEP_DB := 4.0
## A jump in position larger than this is a teleport (spawn, respawn), not a fall.
const TELEPORT_M := 2.0
const SPLASH_COOLDOWN_S := 1.0
## Rings now and then while standing in water, and the sound of staying on
## the spot in a gait.
const RIPPLE_IDLE_SECONDS := 1.1
const RIPPLE_IDLE_SCALE := 0.6
const GAIT_IDLE_SOUNDS := {"swim":&"sfx_step_tread"}

var app: Node
var footfalls: Footfalls
var _travel := 0.0
var _left := false
var _last := Vector3.INF
var _air_time := 0.0
var _in_water := false
var _splash_wait := 0.0
var _ripple_wait := 0.0

static func create(owner_app: Node, falls: Footfalls) -> FootstepDust:
	var dust := FootstepDust.new()
	dust.app = owner_app
	dust.footfalls = falls
	dust.name = "FootstepDust"
	return dust

func _physics_process(delta: float) -> void:
	if app==null or footfalls==null or not app.started or app.player==null or not is_instance_valid(app.player): return
	var player: CharacterBody3D = app.player
	var feet := player.global_position
	_splash_wait = maxf(0.0,_splash_wait-delta)
	if _last==Vector3.INF or feet.distance_to(_last)>TELEPORT_M: _air_time = 0.0
	elif not player.is_on_floor(): _air_time += delta
	if _last==Vector3.INF or not player.is_on_floor():
		_last = feet
		return
	var gait: String = app.player.gait
	if _air_time>=LAND_MIN_AIR_S: footfalls.step_sound(gait,feet,LAND_STEP_DB)
	_air_time = 0.0
	_watch_water(feet)
	var flat := Vector2(feet.x-_last.x,feet.z-_last.z)
	_last = feet
	var speed := Vector2(player.velocity.x,player.velocity.z).length()
	if gait in Footfalls.WATER_GAITS and speed<MIN_SPEED: _idle_ripples(gait,feet,delta)
	if speed<MIN_SPEED or flat.length()>1.0: return
	_travel += flat.length()
	var stride := SPRINT_STRIDE if speed>SPRINT_SPEED else STRIDE
	if _travel<stride: return
	_travel = 0.0
	_left = not _left
	var along := Vector3(player.velocity.x,0.0,player.velocity.z).normalized()
	var side := along.cross(Vector3.UP)*(SIDE_OFFSET if _left else -SIDE_OFFSET)
	var sprinting := speed>SPRINT_SPEED
	# Radius 0: the cover field presses the player's prints by distance.
	footfalls.land(feet+side,1.0,0.0,along,SPRINT_STEP_DB if sprinting else 0.0,SPRINT_PUFF if sprinting else 1.0,gait)

func _idle_ripples(gait: String, feet: Vector3, delta: float) -> void:
	_ripple_wait -= delta
	if _ripple_wait>0.0: return
	_ripple_wait = RIPPLE_IDLE_SECONDS
	footfalls.ripple(feet,RIPPLE_IDLE_SCALE)
	if GAIT_IDLE_SOUNDS.has(gait) and app.audio!=null: app.audio.play(GAIT_IDLE_SOUNDS[gait],feet)

## Wading from dry ground into water splashes once.
func _watch_water(feet: Vector3) -> void:
	var wet := GroundSurface.is_water(app.world_root as GeneratedWorld,feet)
	if wet and not _in_water and _splash_wait<=0.0 and app.audio!=null:
		app.audio.play(Footfalls.SPLASH_ENTER,feet)
		_splash_wait = SPLASH_COOLDOWN_S
	_in_water = wet
