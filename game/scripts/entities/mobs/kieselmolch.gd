class_name Kieselmolch
extends FragmentMob
## Kiesel-Molch (granite runner): earth fragment of Gaiathyr, neutral and
## reactive-defensive (user decisions 2026-09-29, fragment-mobs-brief.md,
## values "haerter"). Creeps over the rocks, grazes moss or lies still as an
## ordinary rock and ignores everyone. Only direct damage turns it: it
## scrapes and rams with its stone skull (Granit-Rammstoss: damage +
## knockback), stomps a player close by (Bodenerdbeben: stagger), and below
## 40 % health curls into a boulder for a while (Kiesel-Panzer: -80 % damage).
## It walks by its gaits (locomotion quality rule, user 2026-10-01/02;
## FragmentStride): the creep of its wander and the ram sprint, with starts,
## stops, curves and turns on the spot (in steps when it is calm, with a
## heavy hop in a fight), all at the world's 100 ms beat; its feet stay
## planted and each has its own ground contact. The gaits' paces come with
## the clips (library.json runtime.gaits) and follow the individual's size
## (user 2026-10-06).

const DATA_ROOT := "res://assets/runtime/creatures/kieselmolch/v2/"
const PIXEL_SIZE := 0.0079
const BODY_RADIUS := 0.26
const BODY_HEIGHT := 0.4
const CONTACT_SHADOW_SIZE := Vector2(1.2,0.5)
const PUSH_RADIUS := 0.5
## character.json bands.glow: the amber eyes, subtle (user 2026-09-29).
const GLOW_COLOUR := Vector3(236.0,176.0,84.0)
const GLOW_STRENGTH := 0.6
## A body of stone: its footfall weight (Footfalls: 1 is the Rifthollow).
const FOOTFALL_WEIGHT := 0.8
const MAX_HEALTH := 156.0
## Its gaits (library.json runtime.gaits): the creep of its wander and of its
## circling in a fight (0.5 m/s at size 1), the ram sprint (2 m/s).
const GAIT_WALK := "walk"
const GAIT_RAM := "ram"
## Its creep sound every this many metres of its way, on the foot set down
## there (user 2026-10-06; print, dust and splash fall with every foot).
const CREEP_STRIDE := 0.6
const WANDER_RADIUS := 5.0
## A charge ends this far before ground it keeps out of (m, beyond its body).
const SHELTER_LEAD_M := 1.5
## Calm spells (s, min..max) and the chance of the rock pose.
const CALM_SECONDS := Vector2(4.0,10.0)
const STILL_CHANCE := 0.25
const STILL_SECONDS := Vector2(12.0,30.0)
## Aggro ends after the player stayed this far away for CALM_DOWN seconds.
const CALM_DISTANCE := 12.0
const CALM_DOWN := 8.0
const RAM_REACH := 0.3
const RAM_DAMAGE := 26.0
## Knockback: 3 m in 0.4 s (a push decaying linearly from 15 m/s).
const KNOCKBACK_SPEED := 15.0
const KNOCKBACK_SECONDS := 0.4
## A ram runs at most this long or this far past where the player stood.
const RAM_SECONDS := 1.6
const RAM_OVERSHOOT := 1.5
const RAM_COOLDOWN := 3.0
const STOMP_RADIUS := 2.0
const STOMP_DAMAGE := 10.0
## How the world answers the stomp and a ram that ends at something solid
## (Footfalls weights; from 3 the ground shakes) and how far props rock (m).
const STOMP_WEIGHT := 3.0
const STOMP_SHAKE := 4.0
const RAM_CRASH_WEIGHT := 2.0
const RAM_CRASH_REACH := 0.6
const RAM_CRASH_SHAKE := 2.5
const STAGGER_SECONDS := 0.8
const STOMP_COOLDOWN := 2.5
## Kiesel-Panzer below this health share, once per fight, for CURL_SECONDS.
const CURL_HEALTH := 0.4
const CURL_SECONDS := 5.0
const CURLED_FACTOR := 0.2
## A wander ends this close to its point (m: wider than the curve it walks,
## so it never circles a point it cannot step on), or when this much of its
## way was blocked in a row (a rock; m at size 1), or when it could not set out for
## WANDER_WAIT_SECONDS (the lava edge).
const ARRIVE_DISTANCE := 0.4
const WANDER_BLOCKED_M := 0.15
const WANDER_WAIT_SECONDS := 1.0
## The ram hits inside this frontal arc (cosine) and ends in a crash when
## this much of its way was blocked in a row (m at size 1: most of one pose
## of the sprint).
const RAM_ARC_COS := 0.3
const RAM_BLOCKED_M := 0.15
## The ram aims this far beyond where it may end (m), so its walk never
## brakes before the ram is over.
const RAM_AIM_BEYOND := 2.0

var calm_timer := 0.0
var ram_cooldown := 0.0
var stomp_cooldown := 0.0
var curl_used := false
var ram_dir := Vector3.ZERO
var ram_target := Vector3.ZERO
var wander_to := Vector3.ZERO
var dwell := 0.0

func _init() -> void:
	fight_states = ["fight","stomp","windup","ram","ram_out","curl","curled","uncurl"]
	data_root = DATA_ROOT
	pixel_size = PIXEL_SIZE
	body_radius = BODY_RADIUS
	body_height = BODY_HEIGHT
	contact_shadow_size = CONTACT_SHADOW_SIZE
	push_radius = PUSH_RADIUS
	glow_colour = GLOW_COLOUR
	glow_strength = GLOW_STRENGTH
	footfall_weight = FOOTFALL_WEIGHT
	# Its creep sound falls with its feet (FragmentStride), not by the way of its body.
	step_gap_m = CREEP_STRIDE
	voice = CreatureVoice.new({"graze":&"sfx_cr_newt_graze","curl":&"sfx_cr_newt_curl","uncurl":&"sfx_cr_newt_uncurl",
		"windup":&"sfx_cr_newt_charge"},&"sfx_cr_newt_creep",0.0,&"",PackedStringArray(),0.0,0.0)
	impact_sounds = {"stomp":&"sfx_cr_newt_stomp"}
	strike_sounds = {"ram":&"sfx_cr_newt_ram"}
	hurt_sound = &"sfx_cr_newt_hurt"
	death_sound = &"sfx_cr_newt_death"
	# Curled up it does not flinch (and only the player's blows make it curl).
	flinch_resume = {"windup":"fight","ram":"fight","ram_out":"fight","stomp":"fight","curl":"","curled":"","uncurl":""}
	reactions = {"stomp":"anger","windup":"anger"}

## It walks only by its gaits: without them in its export it fails closed.
func _ready() -> void:
	super._ready()
	if not data.is_empty() and stride==null:
		push_warning("Kieselmolch: no gait table in %s" % data_root)
		set_physics_process(false)

func _first_state() -> String:
	return "calm"

func damage_factor(_element: String) -> float:
	return CURLED_FACTOR if state in ["curl","curled"] else 1.0

## Direct damage is the only thing that turns it hostile.
func _on_hurt(from: Vector3) -> void:
	calm_timer = 0.0
	if state in ["curl","curled","uncurl"]: return
	if not curl_used and entity.health<entity.health_max*CURL_HEALTH:
		curl_used = true
		set_state("curl")
		return
	super._on_hurt(from)

func _after_recoil() -> String:
	return "fight"

func _physics_process(delta: float) -> void:
	ram_cooldown = maxf(0.0,ram_cooldown-delta)
	stomp_cooldown = maxf(0.0,stomp_cooldown-delta)
	super._physics_process(delta)

## --- calm ---

func _enter_calm() -> void:
	dwell = lerpf(CALM_SECONDS.x,CALM_SECONDS.y,roll())
	var angle := roll()*TAU
	wander_to = home+Vector3(cos(angle),0.0,sin(angle))*WANDER_RADIUS*roll()
	# It never wanders into ground it keeps out of (a cave's arrival hall).
	if avoid.is_valid() and bool(avoid.call(wander_to)): wander_to = home

func _tick_calm(delta: float) -> void:
	var to := wander_to-global_position
	to.y = 0.0
	var going := to.length()>ARRIVE_DISTANCE and state_time<dwell
	if walk(to if going else Vector3.ZERO,GAIT_WALK,delta):
		# Something solid in its way: it gives the point up and stops.
		if stride.blocked_m>=WANDER_BLOCKED_M: wander_to = global_position
		return
	# At rest though it wants to go (the lava edge ahead): it gives up after a while.
	if going:
		if state_time>WANDER_WAIT_SECONDS: wander_to = global_position
		play_loop("idle")
		return
	if state_time<dwell:
		play_loop("idle")
	elif roll()<STILL_CHANCE:
		set_state("still")
	else:
		set_state("graze")

func _enter_graze() -> void:
	dwell = lerpf(CALM_SECONDS.x,CALM_SECONDS.y,roll())
	play_loop("graze")

func _tick_graze(delta: float) -> void:
	drive(Vector3.ZERO,0.0,delta)
	if state_time>dwell: set_state("calm")

func _enter_still() -> void:
	dwell = lerpf(STILL_SECONDS.x,STILL_SECONDS.y,roll())
	play_loop("still")

func _tick_still(delta: float) -> void:
	drive(Vector3.ZERO,0.0,delta)
	if state_time>dwell: set_state("calm")

## --- fight ---

func _tick_fight(delta: float) -> void:
	var distance := player_distance()
	calm_timer = calm_timer+delta if distance>CALM_DISTANCE else 0.0
	# A player in ground it keeps out of (a cave's arrival hall, the shelter;
	# user 2026-10-16) is let go at once.
	if calm_timer>=CALM_DOWN or player_guarded():
		react("question")
		set_state("calm")
		return
	var stomping := player_near(STOMP_RADIUS) and stomp_cooldown<=0.0
	var clear := stomping and strike_clear(STOMP_RADIUS,-1.0,delta)
	# It holds its stomp while another creature stands in it, then circles.
	if stomping and not clear and circle_player(stride.speed_of(GAIT_WALK),delta,GAIT_WALK): return
	# It turns to the player (in a fight a wide turn is the hop) and lets a
	# walk run out; it strikes only standing and turned.
	if walk(Vector3.ZERO,GAIT_WALK,delta,to_player(),true): return
	play_loop("idle")
	if clear:
		set_state("stomp")
	elif distance>STOMP_RADIUS*size_factor and distance<CALM_DISTANCE and ram_cooldown<=0.0:
		set_state("windup")

## It scrapes the ground where it stands, facing as it turned in the fight
## (no foot turns on the ground: the ram is aimed when it sets out).
func _enter_windup() -> void:
	play_once("ram_windup")

func _tick_windup(delta: float) -> void:
	drive(Vector3.ZERO,0.0,delta)
	if player_guarded(): set_state("fight")
	elif clip_done("ram_windup"): set_state("ram")

func _enter_ram() -> void:
	var to := to_player()
	ram_dir = to.normalized() if to.length_squared()>0.01 else CardinalFacing.screen_to_world(OctantFacing.screen_vector(facing)).normalized()
	ram_target = global_position+to
	stride.blocked_m = 0.0

## The sprint runs along its facing toward where the player stood and
## corrects its way an octant at a time, on a foot's strike (user 2026-10-06).
func _tick_ram(delta: float) -> void:
	var aim := ram_target+ram_dir*(RAM_OVERSHOOT+RAM_AIM_BEYOND)-global_position
	aim.y = 0.0
	# Its charge never runs on into ground it keeps out of (the shelter).
	if avoid.is_valid() and bool(avoid.call(global_position+ram_dir*(body_radius*2.0+SHELTER_LEAD_M))):
		_end_ram()
		return
	walk(aim,GAIT_RAM,delta,Vector3.ZERO,false,false)
	if player_in_reach(RAM_REACH,RAM_ARC_COS):
		var push := Vector2(ram_dir.x,ram_dir.z)
		strike(RAM_DAMAGE,[{"id":"knockback","duration":KNOCKBACK_SECONDS,"magnitude":KNOCKBACK_SPEED,"dir":[push.x,push.y]}],RAM_REACH,RAM_ARC_COS,{"push":KNOCKBACK_SPEED})
		_end_ram()
		return
	var past := (global_position-ram_target).dot(ram_dir)
	# Stopped by something solid: the skull crashes into it (a tree rocks) and it stands.
	if stride.blocked_m>=RAM_BLOCKED_M:
		strike(0.0,[],RAM_CRASH_REACH,RAM_ARC_COS,{"spare_player":true,"ground":true,"weight":RAM_CRASH_WEIGHT,"shake":RAM_CRASH_SHAKE,"push":0.0})
		stride.halt()
		_end_ram()
	elif state_time>=RAM_SECONDS or past>=RAM_OVERSHOOT:
		_end_ram()

func _end_ram() -> void:
	ram_cooldown = RAM_COOLDOWN
	set_state("ram_out")

## The sprint runs out into the stance (its stop clip), then it fights on.
func _tick_ram_out(delta: float) -> void:
	if not walk(Vector3.ZERO,GAIT_RAM,delta,Vector3.ZERO,false,false): set_state("fight")

func _enter_stomp() -> void:
	play_once("stomp")

func _tick_stomp(delta: float) -> void:
	drive(Vector3.ZERO,0.0,delta)
	# The stomp strikes the ground whether it meets the player or not.
	if event_now("impact_ms"):
		strike(STOMP_DAMAGE,[{"id":"stagger","duration":STAGGER_SECONDS,"magnitude":1.0}],STOMP_RADIUS,-1.0,
			{"ground":true,"weight":STOMP_WEIGHT,"shake":STOMP_SHAKE,"spare_player":not player_near(STOMP_RADIUS)})
	if clip_done("stomp"):
		stomp_cooldown = STOMP_COOLDOWN
		set_state("fight")

## --- Kiesel-Panzer ---

func _enter_curl() -> void:
	play_once("curl")

func _tick_curl(delta: float) -> void:
	drive(Vector3.ZERO,0.0,delta)
	if clip_done("curl"): set_state("curled")

func _enter_curled() -> void:
	play_loop("curled")

func _tick_curled(delta: float) -> void:
	drive(Vector3.ZERO,0.0,delta)
	if state_time>=CURL_SECONDS: set_state("uncurl")

func _enter_uncurl() -> void:
	play_once("curl",true)

func _tick_uncurl(delta: float) -> void:
	drive(Vector3.ZERO,0.0,delta)
	if clip_done("curl"): set_state("fight")
