class_name Glutkaefer
extends FragmentMob
## Glutkaefer (ash runner): flame fragment of Pyrathos, hostile and territorial
## (user decisions 2026-09-29, fragment-mobs-brief.md, values "haerter").
## Zigzags over its ash field, scratches the ground and now and then pauses
## (its idle and the idle variants); sees the player at SIGHT_RADIUS or hears
## mining nearby (hear_noise), turns, hisses, chases and bites (Glutsporn:
## damage + burn). Below half health it telegraphs for a second and spits a
## burning slag puddle (the spawner places it). Immune to flame, +25 % from
## water and frost.
## It walks by its gaits (locomotion quality rule, user 2026-10-01/02;
## FragmentStride): the tripod walk of its patrol and the scuttle of its
## chase, with starts, stops, curves, changes and turns on the spot (in steps
## when it is calm, in quick steps in a fight), all at the world's 100 ms
## beat; its six feet stay planted and each has its own ground contact. The
## gaits' paces come with the clips (library.json runtime.gaits) and follow
## the individual's size; it strikes only standing and turned (user
## 2026-10-06).

## A slag puddle should land here (world position, the spawner owns it).
signal spat(mob: Glutkaefer, at: Vector3)

const DATA_ROOT := "res://assets/runtime/creatures/glutkaefer/v2/"
const PIXEL_SIZE := 0.0079
const BODY_RADIUS := 0.3
const BODY_HEIGHT := 0.5
const CONTACT_SHADOW_SIZE := Vector2(0.95,0.5)
const PUSH_RADIUS := 0.45
## character.json bands.glow: the magma cracks and eyes.
const GLOW_COLOUR := Vector3(255.0,148.0,52.0)
const GLOW_STRENGTH := 1.6
const MAX_HEALTH := 104.0
## Its gaits (library.json runtime.gaits): the patrol's tripod walk (0.3 m/s
## at size 1) and the chase's scuttle (0.43 m/s).
const GAIT_WALK := "walk"
const GAIT_SCUTTLE := "scuttle"
## Its skitter sound every this many metres of its way, on the foot set down
## there (user 2026-10-06; print, dust and splash fall with every foot).
const SKITTER_STRIDE := 0.5
## Zigzag patrol inside the territory: leg length and turn (deg) per leg.
const TERRITORY_RADIUS := 6.0
const ZIGZAG_LEG := 2.5
const ZIGZAG_TURN := 50.0
const SCRATCH_CHANCE := 0.3
## At a leg's end it may also pause: its idle for one or two breaths, then one
## of the idle variants.
const PAUSE_CHANCE := 0.3
const PAUSE_BREATHS := 2
const IDLE_VARIANTS: Array[String] = ["idle_sense","idle_groom","idle_vent","idle_fidget"]
## The sound of each idle variant and of a turn in quick steps (one per turn,
## however many octants it takes).
const IDLE_SOUNDS := {"idle_sense":&"sfx_cr_glut_sense","idle_groom":&"sfx_cr_glut_groom","idle_vent":&"sfx_cr_glut_vent",
	"idle_fidget":&"sfx_cr_glut_fidget"}
const QUICK_TURN_SOUND := &"sfx_cr_glut_turn"
const QUICK_TURN_CLIPS: Array[String] = ["turn_fast_left","turn_fast_right"]
const SIGHT_RADIUS := 8.0
const NOISE_RADIUS := 12.0
## Gives up and walks home beyond this distance from its territory.
const LEASH_RADIUS := 16.0
## It bites standing (user 2026-10-06: no lunge glide; the reach grew by the
## lunge's 9 cm).
const BITE_REACH := 0.44
const BITE_ARC_COS := 0.3
const BITE_COOLDOWN := 1.2
## Standing at the player it sets out again only when the player is this far
## beyond its bite (m at size 1).
const CHASE_RESUME := 0.2
const GLUTSPORN_DAMAGE := 18.0
const BURN_DPS := 4.0
const BURN_SECONDS := 3.0
## Magma spit below this health share, at a player this far away.
const SPIT_HEALTH := 0.5
const SPIT_RANGE := Vector2(1.5,6.0)
const SPIT_COOLDOWN := 7.0
const SPIT_AHEAD := 0.35
const ELEMENT_FACTORS := {"flame":0.0,"water":1.25,"frost":1.25}
## A patrol leg ends this close to its point (m: wider than the curve it
## walks), when the point lies behind it, after this many times its planned
## duration or when this much of its way was blocked in a row (a rock; m at
## size 1).
const ARRIVE_DISTANCE := 0.5
const LEG_TIMEOUT := 2.0
const LEG_BLOCKED_M := 0.12
const HOME_RADIUS := 1.0

var heading := 0.0
var zig := 1.0
var patrol_to := Vector3.ZERO
var cooldown := 0.0
var spit_cooldown := 0.0
var spit_at := Vector3.ZERO
var leg_done := false
var pause_clip := ""
var pause_until := 0.0
var waiting := false
var _walk_clip := ""

func _init() -> void:
	fight_states = ["alert","hiss","chase","spit","bite"]
	data_root = DATA_ROOT
	pixel_size = PIXEL_SIZE
	body_radius = BODY_RADIUS
	body_height = BODY_HEIGHT
	contact_shadow_size = CONTACT_SHADOW_SIZE
	push_radius = PUSH_RADIUS
	glow_colour = GLOW_COLOUR
	glow_strength = GLOW_STRENGTH
	# Its skitter sound falls with its feet (FragmentStride), not by the way of its body.
	step_gap_m = SKITTER_STRIDE
	voice = CreatureVoice.new({"scratch":&"sfx_cr_glut_scratch","hiss":&"sfx_cr_glut_aggro","spit":&"sfx_cr_glut_spit"},
		&"sfx_cr_glut_skitter",0.0,&"",PackedStringArray(),0.0,0.0)
	impact_sounds = {"bite":&"sfx_cr_glut_stab"}
	hurt_sound = &"sfx_cr_glut_hurt"
	death_sound = &"sfx_cr_glut_death"
	flinch_resume = {"alert":"chase","hiss":"chase","bite":"chase","spit":"chase","pause":"patrol"}
	reactions = {"alert":"alert","home":"question","bite":"anger","spit":"anger"}

## It walks only by its gaits: without them in its export it fails closed.
func _ready() -> void:
	super._ready()
	if not data.is_empty() and (stride==null or not walker.runtime.gaits.has(GAIT_WALK) or not walker.runtime.gaits.has(GAIT_SCUTTLE)):
		push_warning("Glutkaefer: no gait table with its gaits in %s" % data_root)
		set_physics_process(false)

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
	if alive() and state in ["patrol","scratch","pause"] and Vector2(at.x-global_position.x,at.z-global_position.z).length()<=NOISE_RADIUS \
			and not (avoid.is_valid() and avoid.call(at)):
		set_state("alert")

func _physics_process(delta: float) -> void:
	cooldown = maxf(0.0,cooldown-delta)
	spit_cooldown = maxf(0.0,spit_cooldown-delta)
	super._physics_process(delta)
	if walker!=null and walker.clip!=_walk_clip:
		_walk_clip = walker.clip
		if _walk_clip in QUICK_TURN_CLIPS: _sound(QUICK_TURN_SOUND)

func _sees_player() -> bool:
	return player_distance()<=SIGHT_RADIUS and not player_guarded()

func _home_distance() -> float:
	return Vector2(global_position.x-home.x,global_position.z-home.z).length()

## --- patrol ---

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
	leg_done = false
	state_time = 0.0
	if stride!=null: stride.blocked_m = 0.0

## It walks along its eight directions toward the leg's point and curves an
## octant at a time, on a tripod's strike; at the leg's end it stops, then
## scratches, pauses or sets out on the next leg.
func _tick_patrol(delta: float) -> void:
	if _sees_player():
		set_state("alert")
		return
	var to := patrol_to-global_position
	to.y = 0.0
	if not leg_done:
		var passed := walker.looping() and to.dot(walker.heading())<=0.0
		leg_done = to.length()<ARRIVE_DISTANCE or passed or stride.blocked_m>=LEG_BLOCKED_M \
			or state_time>ZIGZAG_LEG/stride.speed_of(GAIT_WALK)*LEG_TIMEOUT
	if walk(Vector3.ZERO if leg_done else to,GAIT_WALK,delta): return
	play_loop("idle")
	if not leg_done: return
	var pick := roll()
	if pick<SCRATCH_CHANCE: set_state("scratch")
	elif pick<SCRATCH_CHANCE+PAUSE_CHANCE: set_state("pause")
	else: _next_leg()

func _enter_scratch() -> void:
	play_once("scratch")

func _tick_scratch(delta: float) -> void:
	drive(Vector3.ZERO,0.0,delta)
	if _sees_player(): set_state("alert")
	elif clip_done("scratch"): set_state("patrol")

## A pause: one or two breaths of its idle, then one idle variant.
func _enter_pause() -> void:
	pause_clip = ""
	var breath := float(Creature.library_of(data_root).cycle_seconds.get("idle",1.0))
	pause_until = breath*float(1+int(roll()*float(PAUSE_BREATHS)))
	play_loop("idle")

func _tick_pause(delta: float) -> void:
	drive(Vector3.ZERO,0.0,delta)
	if _sees_player():
		set_state("alert")
	elif pause_clip.is_empty():
		if state_time>=pause_until:
			pause_clip = IDLE_VARIANTS[int(roll()*float(IDLE_VARIANTS.size()))%IDLE_VARIANTS.size()]
			play_once(pause_clip)
			_sound(IDLE_SOUNDS.get(pause_clip,&""))
	elif clip_done(pause_clip):
		set_state("patrol")

## --- fight ---

## It noticed the player: its walk runs out and it turns to the player (a
## turn of 90 degrees or more in quick steps), then it hisses.
func _tick_alert(delta: float) -> void:
	if not walk(Vector3.ZERO,GAIT_SCUTTLE,delta,to_player(),true): set_state("hiss")

func _enter_hiss() -> void:
	play_once("hiss")

func _tick_hiss(delta: float) -> void:
	drive(Vector3.ZERO,0.0,delta)
	if clip_done("hiss"): set_state("chase")

## It scuttles after the player along its eight directions; to bite or spit
## it stops, turns to the player (a wide turn in quick steps) and strikes
## standing. While its bite cools down it waits at the player and sets out
## again only when the player is CHASE_RESUME beyond its bite.
func _tick_chase(delta: float) -> void:
	var to := to_player()
	if _home_distance()>LEASH_RADIUS or player_distance()>LEASH_RADIUS or player_guarded():
		set_state("home")
		return
	var distance := to.length()
	var spitting := entity.health<entity.health_max*SPIT_HEALTH and spit_cooldown<=0.0 and distance>=SPIT_RANGE.x and distance<=SPIT_RANGE.y
	var close := player_in_reach(BITE_REACH+(CHASE_RESUME if waiting and cooldown>0.0 else 0.0))
	waiting = close
	if not spitting and not close:
		walk(to,GAIT_SCUTTLE,delta)
		return
	var biting := close and cooldown<=0.0 and player_in_reach(BITE_REACH,BITE_ARC_COS)
	var clear := biting and strike_clear(BITE_REACH,BITE_ARC_COS,delta)
	# It holds its bite while another creature stands in it, then circles.
	if biting and not clear and circle_player(stride.speed_of(GAIT_WALK),delta,GAIT_WALK): return
	if walk(Vector3.ZERO,GAIT_SCUTTLE,delta,to,true): return
	play_loop("idle")
	if spitting: set_state("spit")
	elif clear: set_state("bite")

func _enter_bite() -> void:
	play_once("glutsporn")

func _tick_bite(delta: float) -> void:
	drive(Vector3.ZERO,0.0,delta)
	if event_now("impact_ms") and player_in_reach(BITE_REACH,BITE_ARC_COS):
		strike(GLUTSPORN_DAMAGE,[{"id":"burn","duration":BURN_SECONDS,"magnitude":BURN_DPS}],BITE_REACH,BITE_ARC_COS)
	if clip_done("glutsporn"):
		cooldown = BITE_COOLDOWN
		set_state("chase")

func _enter_spit() -> void:
	var to := to_player()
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
	if _sees_player() and _home_distance()<TERRITORY_RADIUS:
		set_state("chase")
		return
	# Home, or something solid squarely in its way: it patrols from where it is
	# (a leg that would leave its territory leads back).
	if to.length()<HOME_RADIUS or stride.blocked_m>=LEG_BLOCKED_M:
		set_state("patrol")
		return
	if not walk(to,GAIT_WALK,delta): play_loop("idle")
