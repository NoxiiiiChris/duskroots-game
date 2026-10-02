class_name Glutkaefer
extends FragmentMob
## Glutkaefer (ash runner): flame fragment of Pyrathos, hostile and territorial
## (user decisions 2026-09-29, fragment-mobs-brief.md, values "haerter").
## Zigzags over its ash field and scratches the ground; sees the player at
## SIGHT_RADIUS or hears mining nearby (hear_noise), hisses, chases and bites
## (Glutsporn: damage + burn). Below half health it telegraphs for a second
## and spits a burning slag puddle (the spawner places it). Immune to flame,
## +25 % from water and frost.

## A slag puddle should land here (world position, the spawner owns it).
signal spat(mob: Glutkaefer, at: Vector3)

const DATA_ROOT := "res://assets/runtime/creatures/glutkaefer/v1/"
const PIXEL_SIZE := 0.0079
const BODY_RADIUS := 0.3
const BODY_HEIGHT := 0.5
const CONTACT_SHADOW_SIZE := Vector2(0.95,0.5)
const PUSH_RADIUS := 0.45
## character.json bands.glow: the magma cracks and eyes.
const GLOW_COLOUR := Vector3(255.0,148.0,52.0)
const GLOW_STRENGTH := 1.6
const MAX_HEALTH := 104.0
## Walk pace (user 2026-09-29): the walk clip carries both with planted feet,
## the chase at about its 12 fps cap.
const PATROL_SPEED := 0.3
const CHASE_SPEED := 0.43
## A skitter sound per this many metres walked (A8).
const SKITTER_STRIDE := 0.5
## Zigzag patrol inside the territory: leg length and turn (deg) per leg.
const TERRITORY_RADIUS := 6.0
const ZIGZAG_LEG := 2.5
const ZIGZAG_TURN := 50.0
const SCRATCH_CHANCE := 0.3
const SIGHT_RADIUS := 8.0
const NOISE_RADIUS := 12.0
## Gives up and walks home beyond this distance from its territory.
const LEASH_RADIUS := 16.0
const BITE_REACH := 0.35
const BITE_ARC_COS := 0.3
const BITE_COOLDOWN := 1.2
const GLUTSPORN_DAMAGE := 18.0
const BURN_DPS := 4.0
const BURN_SECONDS := 3.0
## Magma spit below this health share, at a player this far away.
const SPIT_HEALTH := 0.5
const SPIT_RANGE := Vector2(1.5,6.0)
const SPIT_COOLDOWN := 7.0
const SPIT_AHEAD := 0.35
const ELEMENT_FACTORS := {"flame":0.0,"water":1.25,"frost":1.25}
## A patrol leg ends this close to its point or after this many times its
## planned duration (blocked by a rock).
const ARRIVE_DISTANCE := 0.3
const LEG_TIMEOUT := 2.0
## Below this ground speed the chase shows the idle clip (m/s).
const MOVING_SPEED := 0.1
const HOME_RADIUS := 1.0

var heading := 0.0
var zig := 1.0
var patrol_to := Vector3.ZERO
var cooldown := 0.0
var spit_cooldown := 0.0
var spit_at := Vector3.ZERO

func _init() -> void:
	data_root = DATA_ROOT
	pixel_size = PIXEL_SIZE
	body_radius = BODY_RADIUS
	body_height = BODY_HEIGHT
	contact_shadow_size = CONTACT_SHADOW_SIZE
	push_radius = PUSH_RADIUS
	glow_colour = GLOW_COLOUR
	glow_strength = GLOW_STRENGTH
	ground_clips = {"walk":WALK_MAX_RATE}
	voice = CreatureVoice.new({"scratch":&"sfx_cr_glut_scratch","hiss":&"sfx_cr_glut_aggro","spit":&"sfx_cr_glut_spit"},
		&"sfx_cr_glut_skitter",SKITTER_STRIDE,&"",PackedStringArray(),0.0,0.0)
	step_states = PackedStringArray(["patrol","chase","home"])
	impact_sounds = {"bite":&"sfx_cr_glut_stab"}
	hurt_sound = &"sfx_cr_glut_hurt"
	death_sound = &"sfx_cr_glut_death"
	flinch_resume = {"hiss":"chase","bite":"chase","spit":"chase"}

func _first_state() -> String:
	heading = roll()*TAU
	return "patrol"

func damage_factor(element: String) -> float:
	return float(ELEMENT_FACTORS.get(element,1.0))

## After a hit it chases (the attacker is known).
func _after_recoil() -> String:
	return "chase"

## Mining noise (dissolving) at `at`: an alert beetle turns on it, unless the
## noise comes from ground it keeps out of (a plot, a light).
func hear_noise(at: Vector3) -> void:
	if alive() and state in ["patrol","scratch"] and Vector2(at.x-global_position.x,at.z-global_position.z).length()<=NOISE_RADIUS \
			and not (avoid.is_valid() and avoid.call(at)):
		set_state("hiss")

func _physics_process(delta: float) -> void:
	cooldown = maxf(0.0,cooldown-delta)
	spit_cooldown = maxf(0.0,spit_cooldown-delta)
	super._physics_process(delta)

func _sees_player() -> bool:
	return player_distance()<=SIGHT_RADIUS and not player_guarded()

func _enter_patrol() -> void:
	_next_leg()

func _next_leg() -> void:
	zig = -zig
	heading += deg_to_rad(ZIGZAG_TURN)*zig
	var target := global_position+Vector3(cos(heading),0.0,sin(heading))*ZIGZAG_LEG
	if Vector2(target.x-home.x,target.z-home.z).length()>TERRITORY_RADIUS:
		var back := home-global_position
		heading = atan2(back.z,back.x)
		target = global_position+Vector3(cos(heading),0.0,sin(heading))*ZIGZAG_LEG
	patrol_to = target

func _tick_patrol(delta: float) -> void:
	if _sees_player():
		set_state("hiss")
		return
	var to := patrol_to-global_position
	to.y = 0.0
	if to.length()<ARRIVE_DISTANCE or state_time>ZIGZAG_LEG/PATROL_SPEED*LEG_TIMEOUT:
		if roll()<SCRATCH_CHANCE:
			set_state("scratch")
			return
		state_time = 0.0
		_next_leg()
	var speed := drive(to,PATROL_SPEED,delta)
	play_loop("walk",speed)

func _enter_scratch() -> void:
	play_once("scratch")

func _tick_scratch(delta: float) -> void:
	drive(Vector3.ZERO,0.0,delta)
	if _sees_player(): set_state("hiss")
	elif clip_done("scratch"): set_state("patrol")

func _enter_hiss() -> void:
	face(to_player())
	play_once("hiss")

func _tick_hiss(delta: float) -> void:
	drive(Vector3.ZERO,0.0,delta)
	face(to_player())
	if clip_done("hiss"): set_state("chase")

func _tick_chase(delta: float) -> void:
	var to := to_player()
	if Vector2(global_position.x-home.x,global_position.z-home.z).length()>LEASH_RADIUS or player_distance()>LEASH_RADIUS \
			or player_guarded():
		set_state("home")
		return
	var distance := to.length()
	if entity.health<entity.health_max*SPIT_HEALTH and spit_cooldown<=0.0 and distance>=SPIT_RANGE.x and distance<=SPIT_RANGE.y:
		set_state("spit")
		return
	if player_in_reach(BITE_REACH,BITE_ARC_COS) and cooldown<=0.0:
		if strike_clear(BITE_REACH,BITE_ARC_COS,delta):
			set_state("bite")
			return
		# It holds its bite while another creature stands in it, then circles.
		if circle_player(CHASE_SPEED,delta,"walk"): return
	var speed := drive(to,CHASE_SPEED if not player_in_reach(BITE_REACH) else 0.0,delta)
	if speed>MOVING_SPEED: play_loop("walk",speed)
	else:
		face(to)
		play_loop("idle")

func _enter_bite() -> void:
	face(to_player())
	play_once("glutsporn")

func _tick_bite(delta: float) -> void:
	var lunge := clip_weight()
	drive(to_player() if lunge>0.0 else Vector3.ZERO,CHASE_SPEED*lunge,delta,ACCELERATION,false)
	if event_now("impact_ms") and player_in_reach(BITE_REACH,BITE_ARC_COS):
		strike(GLUTSPORN_DAMAGE,[{"id":"burn","duration":BURN_SECONDS,"magnitude":BURN_DPS}],BITE_REACH,BITE_ARC_COS)
	if clip_done("glutsporn"):
		cooldown = BITE_COOLDOWN
		set_state("chase")

func _enter_spit() -> void:
	var to := to_player()
	face(to)
	# The puddle lands where the player stood when the telegraph began, a
	# little ahead (the telegraph is the chance to step away).
	spit_at = player.global_position+to.normalized()*SPIT_AHEAD if is_instance_valid(player) else global_position
	play_once("magma_spit")

func _tick_spit(delta: float) -> void:
	drive(Vector3.ZERO,0.0,delta)
	if event_now("impact_ms"): spat.emit(self,spit_at)
	if clip_done("magma_spit"):
		spit_cooldown = SPIT_COOLDOWN
		set_state("chase")

func _tick_home(delta: float) -> void:
	var to := home-global_position
	to.y = 0.0
	if _sees_player() and Vector2(global_position.x-home.x,global_position.z-home.z).length()<TERRITORY_RADIUS:
		set_state("chase")
		return
	if to.length()<HOME_RADIUS:
		set_state("patrol")
		return
	play_loop("walk",drive(to,PATROL_SPEED,delta))
