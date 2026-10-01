class_name FootstepDust
extends Node
## The player's strides (A3 feedback 2026-09-26): watches the player from
## outside (position, velocity, floor contact; the character's scripts and
## sprites stay untouched) and reports a footfall every stride, alternating
## left/right, and each landing to Footfalls (the surface's step sound, the
## puff in the ground's colours, the print); wading into water gets its own
## sound. The player's body sounds (sitting down, rising, skidding,
## stretch/shiver/yawn voice; user 2026-09-30) arrive through
## Player.body_sound and are played here by surface.

const STRIDE := 0.62
const SPRINT_STRIDE := 0.9
const MIN_SPEED := 0.6
const SIDE_OFFSET := 0.09
const SPRINT_SPEED := 4.5
const SPRINT_STEP_DB := 2.0
## A sprinting stride kicks up more (Footfalls weight).
const SPRINT_WEIGHT := 1.4
## A landing after this much air time plays a (louder) step.
const LAND_MIN_AIR_S := 0.25
const LAND_STEP_DB := 4.0
## A jump in position larger than this is a teleport (spawn, respawn), not a fall.
const TELEPORT_M := 2.0
const SPLASH_COOLDOWN_S := 1.0
var app: Node
var footfalls: Footfalls
var _travel := 0.0
var _left := false
var _last := Vector3.INF
var _air_time := 0.0
var _in_water := false
var _splash_wait := 0.0

## Voice sounds of Player.body_sound kinds (the rest are surface foley).
const BODY_VOICES := {&"stretch":&"sfx_vox_stretch",&"shiver":&"sfx_vox_shiver",&"yawn":&"sfx_vox_yawn"}

func configure(owner_app: Node, falls: Footfalls) -> void:
	app = owner_app
	footfalls = falls
	name = "FootstepDust"
	if app.player!=null: app.player.body_sound.connect(_on_body_sound)

func _on_body_sound(kind: StringName) -> void:
	if app.audio==null or not is_instance_valid(app.player): return
	var feet: Vector3 = app.player.global_position
	if BODY_VOICES.has(kind): app.audio.play(BODY_VOICES[kind],feet)
	else: app.audio.play(GroundSurface.body_id(kind,GroundSurface.at(app.world_root as GeneratedWorld,feet)),feet)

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
	if _air_time>=LAND_MIN_AIR_S and app.audio!=null: app.audio.play(GroundSurface.step_id(GroundSurface.at(app.world_root as GeneratedWorld,feet)),feet,LAND_STEP_DB)
	_air_time = 0.0
	_watch_water(feet)
	var flat := Vector2(feet.x-_last.x,feet.z-_last.z)
	_last = feet
	var speed := Vector2(player.velocity.x,player.velocity.z).length()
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
	footfalls.land(feet+side,SPRINT_WEIGHT if sprinting else 1.0,0.0,along,SPRINT_STEP_DB if sprinting else 0.0)

## Wading from dry ground into water splashes once.
func _watch_water(feet: Vector3) -> void:
	var wet := GroundSurface.is_water(app.world_root as GeneratedWorld,feet)
	if wet and not _in_water and _splash_wait<=0.0 and app.audio!=null:
		app.audio.play(Footfalls.SPLASH_ENTER,feet)
		_splash_wait = SPLASH_COOLDOWN_S
	_in_water = wet
