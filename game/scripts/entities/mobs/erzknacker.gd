class_name Erzknacker
extends FragmentMob
## Erzknacker (cave creature, user decisions 2026-10-09/10,
## Documentation/domains/entities/cave-creatures-brief.md): an armoured beetle
## that lives at an ore vein and carries that vein's ore on its back (the key
## ramp `ore`, KeyRamp). Neutral while the player only passes: it feeds on its
## vein (sparks at its mandibles), rests and strolls. Mining its vein or
## striking it makes it threaten, then it fights: the mandible strike, the ram
## (windup, the planned charge, its own end `charge_hit` or the stop on a
## miss) and the ground slam that throws rock splinters. Hit, it may pull its
## head in. Left alone it calms and goes home.
## It walks by its gaits (FragmentStride): the tripod walk and the charge.
## All values are test values (user 2026-10-10).

## Its slam's splinters are the projectile spec `rock_splinter` (Creature.fling;
## the spawner sets them flying).
const SPLINTER_SPEC := "rock_splinter"

const DATA_ROOT := "res://assets/runtime/creatures/erzknacker/v1/"
const KIND := "erzknacker"
const PIXEL_SIZE := 0.0079
const BODY_RADIUS := 0.4
const BODY_HEIGHT := 0.6
const CONTACT_SHADOW_SIZE := Vector2(1.2,0.6)
const PUSH_RADIUS := 0.55
## character.json bands.glow: the amber eyes.
const GLOW_COLOUR := Vector3(255.0,190.0,90.0)
const GLOW_STRENGTH := 0.8
const FOOTFALL_WEIGHT := 0.9
const MAX_HEALTH := 180.0
const ELEMENT := "earth"
const GAIT_WALK := "walk"
const GAIT_CHARGE := "charge"
## The exit of the charge's loop that is its hit (runtime.gaits.charge.exits).
const EXIT_HIT := "hit"
const HIT_CLIP_PREFIX := "charge_hit"
## The ore of a vein (CaveFinds ids) -> its variant in the key ramp table;
## how strongly a glowing ore shines.
const ORE_VARIANTS := {CaveFinds.COPPER:"copper",CaveFinds.IRON:"iron",CaveFinds.SILVER:"silver",CaveFinds.DUSK_ORE:"daemmererz"}
const ORE_GLOW := 1.2
## Calm: it feeds this long (s, min..max), rests a breath or two with now and
## then a variant, strolls within STROLL_RADIUS of its home and comes back.
const FEED_SECONDS := Vector2(4.0,9.0)
const REST_SECONDS := Vector2(2.0,5.0)
const VARIANT_CHANCE := 0.5
const IDLE_VARIANTS := ["idle_scent","idle_whet"]
const STROLL_CHANCE := 0.4
const STROLL_RADIUS := 2.5
## A charge ends this far before ground it keeps out of (m, beyond its body).
const SHELTER_LEAD_M := 1.5
## A stroll leads at least this share of STROLL_RADIUS away.
const STROLL_NEAR := 0.4
const ARRIVE_DISTANCE := 0.35
const BLOCKED_M := 0.15
const STROLL_TIMEOUT := 12.0
## Sparks at its mandibles as it feeds (PixelParticles preset and colours).
const SPARKS := "sparks"
const SPARK_COLOURS: Array[Color] = [Color8(255,236,170),Color8(255,190,90),Color8(255,255,255)]
const MARKER_JAWS := "jaws"
## Mining this close to its vein angers it (m).
const VEIN_GUARD := 6.0
## It calms after the player stayed this far away for CALM_DOWN seconds.
const CALM_DISTANCE := 10.0
const CALM_DOWN := 6.0
const STRIKE_REACH := 0.5
const STRIKE_ARC_COS := 0.3
const STRIKE_DAMAGE := 20.0
const STRIKE_COOLDOWN := 1.8
## The ram: from RAM_RANGE (m) away, a hard blow that throws back.
const RAM_RANGE := Vector2(3.0,9.0)
const RAM_REACH := 0.35
const RAM_ARC_COS := 0.3
const RAM_DAMAGE := 28.0
const RAM_PUSH := 12.0
const RAM_PUSH_SECONDS := 0.35
const RAM_COOLDOWN := 5.0
const RAM_SECONDS := 4.5
const RAM_OVERSHOOT := 1.5
const RAM_AIM_BEYOND := 2.0
const RAM_CRASH_WEIGHT := 2.0
const RAM_CRASH_REACH := 0.6
const RAM_CRASH_SHAKE := 2.5
## The blow of charge_hit still meets a player this much beyond the ram's reach (m).
const RAM_HIT_SLACK := 0.25
## The hit begins on the charge's next strike; without one in this time it gives the ram up (s).
const RAM_HIT_WAIT := 1.0
## The ground slam: a stagger round it and splinters thrown out.
const SLAM_RADIUS := 2.2
const SLAM_DAMAGE := 14.0
const SLAM_STAGGER := 0.6
const SLAM_COOLDOWN := 7.0
const SLAM_WEIGHT := 3.0
const SLAM_SHAKE := 4.0
const SPLINTERS := 5
const SPLINTER_DAMAGE := 6.0
const SPLINTER_RANGE := Vector2(2.5,4.0)
const SPLINTER_LIFT := 0.25
## Each splinter's direction strays this share of the even spacing.
const SPLINTER_STRAY := 0.6
## The shell: after a hit it may pull its head in.
const SHELL_CHANCE := 0.35
const SHELL_COOLDOWN := 6.0
const SHELL_SECONDS := 1.6
const SHELLED_FACTOR := 0.25
const SHELL_STATES := ["shell_in","shell_hold","shell_out"]

## Its vein (CaveFinds key, "" without one), where it is and its ore; set by
## the spawner before it enters the tree.
var vein := ""
var vein_at := Vector3.ZERO
var ore := ""
var angered := false
var calm_timer := 0.0
var strike_cooldown := 0.0
var ram_cooldown := 0.0
var slam_cooldown := 0.0
var shell_cooldown := 0.0
var dwell := 0.0
var rest_clip := ""
var stroll_to := Vector3.ZERO
var ram_dir := Vector3.ZERO
var ram_target := Vector3.ZERO
var _hit_dealt := false
var _homing := false

## Angered it has the player as its aim, whatever it does (MobBars).
func fights_player() -> bool:
	return angered

func _init() -> void:
	data_root = DATA_ROOT
	pixel_size = PIXEL_SIZE
	body_radius = BODY_RADIUS
	body_height = BODY_HEIGHT
	contact_shadow_size = CONTACT_SHADOW_SIZE
	push_radius = PUSH_RADIUS
	glow_colour = GLOW_COLOUR
	glow_strength = GLOW_STRENGTH
	footfall_weight = FOOTFALL_WEIGHT
	# Its head pulled in it does not flinch; an attack it was in resumes in the fight.
	flinch_resume = {"threaten":"fight","strike":"fight","windup":"fight","ram":"fight","ram_hit":"fight","ram_out":"fight","slam":"fight",
		"shell_in":"","shell_hold":"","shell_out":"","rest":"feed","stroll":"feed"}
	reactions = {"threaten":"alert","slam":"anger","strike":"anger","windup":"anger"}

## It walks only by its gaits: without them in its export it fails closed.
func _ready() -> void:
	super._ready()
	if data.is_empty(): return
	if stride==null or not walker.runtime.gaits.has(GAIT_WALK) or not walker.runtime.gaits.has(GAIT_CHARGE):
		push_warning("Erzknacker: no gait table with its gaits in %s" % data_root)
		set_physics_process(false)
		return
	# Its tread is heard by distance (library.json runtime.step_gap_m).
	stride.feet.step_gap_m = float(data.runtime.get("step_gap_m",0.0))*size_factor
	dress_key(KIND,str(ORE_VARIANTS.get(ore,"")),ORE_GLOW)

func _first_state() -> String:
	return "feed"

func damage_factor(_element: String) -> float:
	return SHELLED_FACTOR if state in SHELL_STATES else 1.0

## The player's blow: it may pull its head in; else it flinches and, not yet
## angry, threatens first.
func _on_hurt(from: Vector3) -> void:
	calm_timer = 0.0
	if state in SHELL_STATES: return
	if shell_cooldown<=0.0 and roll()<SHELL_CHANCE:
		shell_cooldown = SHELL_COOLDOWN
		angered = true
		set_state("shell_in")
		return
	super._on_hurt(from)

func _after_recoil() -> String:
	if angered: return "fight"
	return "threaten"

## Its vein was mined, or someone mines at `at` close to it: it turns on the player.
func disturb(at: Vector3) -> void:
	if not alive() or angered or state in ["recoil","threaten"]: return
	if has_vein() and Vector2(at.x-vein_at.x,at.z-vein_at.z).length()>VEIN_GUARD: return
	if not has_vein() and Vector2(at.x-global_position.x,at.z-global_position.z).length()>VEIN_GUARD: return
	set_state("threaten")

## Its vein is gone for good (mined out).
func lose_vein() -> void:
	vein = ""

func has_vein() -> bool:
	return not vein.is_empty()

func _physics_process(delta: float) -> void:
	strike_cooldown = maxf(0.0,strike_cooldown-delta)
	ram_cooldown = maxf(0.0,ram_cooldown-delta)
	slam_cooldown = maxf(0.0,slam_cooldown-delta)
	shell_cooldown = maxf(0.0,shell_cooldown-delta)
	super._physics_process(delta)

## Times (ms) of a looping clip's event crossed in this step.
func _loop_event(key: String) -> bool:
	var times: Variant = data.get("events",{}).get(shown_clip(),{}).get(key)
	if times==null: return false
	var cycle := float(Creature.library_of(data_root).cycle_seconds.get(shown_clip(),0.0))*1000.0
	if cycle<=0.0: return false
	var before := fmod(_clip_ms_before,cycle)
	var now := fmod(clip_ms,cycle)
	for time: Variant in (times if times is Array else [times]):
		var ms := float(time)
		if (before<ms and now>=ms) or (now<before and (ms>before or ms<=now)): return true
	return false

## --- calm: feed, rest, stroll ---

## It turns to its vein and feeds; without a vein it only rests and strolls.
func _enter_feed() -> void:
	dwell = lerpf(FEED_SECONDS.x,FEED_SECONDS.y,roll())
	_homing = true
	if stride!=null: stride.blocked_m = 0.0

func _tick_feed(delta: float) -> void:
	if not has_vein():
		set_state("rest")
		return
	# Back at its place before the vein, then turned to it.
	var home_way := way_to(home)
	if _homing and (home_way.length()<=ARRIVE_DISTANCE or stride.blocked_m>=BLOCKED_M or state_time>=STROLL_TIMEOUT): _homing = false
	if _homing and walk(home_way,GAIT_WALK,delta): return
	if walk(Vector3.ZERO,GAIT_WALK,delta,way_to(vein_at)): return
	play_loop("feed")
	if _loop_event("spark_ms"): _sparks()
	dwell -= delta
	if dwell<=0.0: set_state("rest")

func _sparks() -> void:
	var footfalls := Footfalls.of(self)
	if footfalls==null or footfalls.particles==null: return
	footfalls.particles.emit(SPARKS,stride.marker(MARKER_JAWS),SPARK_COLOURS,1.0,Vector3.UP)

func _enter_rest() -> void:
	dwell = lerpf(REST_SECONDS.x,REST_SECONDS.y,roll())
	rest_clip = ""

func _tick_rest(delta: float) -> void:
	if walk(Vector3.ZERO,GAIT_WALK,delta): return
	if rest_clip.is_empty():
		play_loop("idle")
		if state_time<dwell: return
		if roll()<VARIANT_CHANCE:
			rest_clip = IDLE_VARIANTS[int(roll()*float(IDLE_VARIANTS.size()))%IDLE_VARIANTS.size()]
			play_once(rest_clip)
			return
	elif not clip_done(rest_clip): return
	set_state("stroll" if roll()<STROLL_CHANCE or not has_vein() else "feed")

func _enter_stroll() -> void:
	var angle := roll()*TAU
	stroll_to = home+Vector3(cos(angle),0.0,sin(angle))*STROLL_RADIUS*lerpf(STROLL_NEAR,1.0,roll())
	# It never strolls into ground it keeps out of (the shelter).
	if avoid.is_valid() and bool(avoid.call(stroll_to)): stroll_to = home
	stride.blocked_m = 0.0

func _tick_stroll(delta: float) -> void:
	var to := way_to(stroll_to)
	var going := to.length()>ARRIVE_DISTANCE and stride.blocked_m<BLOCKED_M and state_time<STROLL_TIMEOUT
	if walk(to if going else Vector3.ZERO,GAIT_WALK,delta): return
	set_state("feed" if has_vein() else "rest")

## --- anger ---

## Its walk runs out, it turns to the player and clacks its mandibles.
func _enter_threaten() -> void:
	angered = true
	calm_timer = 0.0
	rest_clip = ""

func _tick_threaten(delta: float) -> void:
	if rest_clip.is_empty():
		if walk(Vector3.ZERO,GAIT_WALK,delta,to_player(),true): return
		rest_clip = "threaten"
		play_once(rest_clip)
		return
	drive(Vector3.ZERO,0.0,delta)
	if clip_done(rest_clip): set_state("fight")

func _tick_fight(delta: float) -> void:
	var distance := player_distance()
	# Out of its reach for good (far away, or on another level) the player is left alone.
	var level := _player_level()
	calm_timer = calm_timer+delta if distance>CALM_DISTANCE or not level else 0.0
	# A player in ground it keeps out of (a cave's arrival hall, the shelter;
	# user 2026-10-16) is let go at once.
	if calm_timer>=CALM_DOWN or not is_instance_valid(player) or player_guarded():
		angered = false
		react("question")
		set_state("feed" if has_vein() else "stroll")
		return
	var to := to_player()
	var slamming := player_near(SLAM_RADIUS) and slam_cooldown<=0.0
	var striking := not slamming and strike_cooldown<=0.0 and player_in_reach(STRIKE_REACH)
	var ramming := level and not slamming and not striking and ram_cooldown<=0.0 and distance>=RAM_RANGE.x and distance<=RAM_RANGE.y
	if not slamming and not striking and not ramming:
		# It closes in at its walk, or waits turned to the player while its blows cool down.
		if level and not player_in_reach(STRIKE_REACH) and distance<=CALM_DISTANCE:
			walk(to,GAIT_WALK,delta)
			return
		if not walk(Vector3.ZERO,GAIT_WALK,delta,to,true): play_loop("idle")
		return
	var reach := SLAM_RADIUS if slamming else STRIKE_REACH
	var arc := -1.0 if slamming else STRIKE_ARC_COS
	var clear := ramming or strike_clear(reach,arc,delta)
	# It holds a blow while another creature stands in it, then circles.
	if not clear and circle_player(stride.speed_of(GAIT_WALK),delta,GAIT_WALK): return
	# It strikes only standing and turned (a wide turn in quick steps).
	if walk(Vector3.ZERO,GAIT_WALK,delta,to,true): return
	play_loop("idle")
	if not clear: return
	if slamming: set_state("slam")
	elif striking and player_in_reach(STRIKE_REACH,STRIKE_ARC_COS): set_state("strike")
	elif ramming: set_state("windup")

func _enter_strike() -> void:
	play_once("strike")

func _tick_strike(delta: float) -> void:
	drive(Vector3.ZERO,0.0,delta)
	if event_now("impact_ms") and player_in_reach(STRIKE_REACH,STRIKE_ARC_COS): strike(STRIKE_DAMAGE,[],STRIKE_REACH,STRIKE_ARC_COS)
	if clip_done("strike"):
		strike_cooldown = STRIKE_COOLDOWN
		set_state("fight")

## --- the ram ---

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
	_hit_dealt = false

func _ram_aim() -> Vector3:
	return way_to(ram_target+ram_dir*(RAM_OVERSHOOT+RAM_AIM_BEYOND))

## The charge runs along its facing toward where the player stood and
## corrects its way an octant at a time, on a tripod's strike.
func _tick_ram(delta: float) -> void:
	# Its charge never runs on into ground it keeps out of (the shelter).
	if avoid.is_valid() and bool(avoid.call(global_position+ram_dir*(body_radius*2.0+SHELTER_LEAD_M))):
		_end_ram("ram_out")
		return
	walk(_ram_aim(),GAIT_CHARGE,delta,Vector3.ZERO,false,false)
	if player_in_reach(RAM_REACH,RAM_ARC_COS):
		# On the next tripod's strike the charge ends in its hit.
		walker.exit_by = EXIT_HIT
		set_state("ram_hit")
		return
	# Stopped by something solid: it crashes into it and stands.
	if stride.blocked_m>=BLOCKED_M:
		strike(0.0,[],RAM_CRASH_REACH,RAM_ARC_COS,{"spare_player":true,"ground":true,"weight":RAM_CRASH_WEIGHT,"shake":RAM_CRASH_SHAKE,"push":0.0})
		stride.halt()
		_end_ram("fight")
	elif state_time>=RAM_SECONDS or (global_position-ram_target).dot(ram_dir)>=RAM_OVERSHOOT:
		_end_ram("ram_out")

func _end_ram(next: String) -> void:
	ram_cooldown = RAM_COOLDOWN
	walker.exit_by = ""
	set_state(next)

## The charge's own end: its stop with the blow laid over it (charge_hit, the
## blow at the clip's start).
func _tick_ram_hit(delta: float) -> void:
	# A player who reached the shelter meanwhile is let go, unhit.
	if not _hit_dealt and (player_guarded() or (avoid.is_valid() and bool(avoid.call(global_position+ram_dir*(body_radius*2.0+SHELTER_LEAD_M))))):
		_end_ram("fight")
		return
	# It runs on to the strike its hit starts on; the hit itself ends standing.
	var walking := walk(Vector3.ZERO if _hit_dealt else _ram_aim(),GAIT_CHARGE,delta,Vector3.ZERO,false,false)
	if not _hit_dealt and walker.clip.begins_with(HIT_CLIP_PREFIX):
		_hit_dealt = true
		var push := Vector2(ram_dir.x,ram_dir.z)
		strike(RAM_DAMAGE,[{"id":"knockback","duration":RAM_PUSH_SECONDS,"magnitude":RAM_PUSH,"dir":[push.x,push.y]}],RAM_REACH+RAM_HIT_SLACK,RAM_ARC_COS,
			{"push":RAM_PUSH,"spare_player":not player_in_reach(RAM_REACH+RAM_HIT_SLACK,RAM_ARC_COS)})
	if not walking or (not _hit_dealt and state_time>=RAM_HIT_WAIT): _end_ram("fight")

## A miss: the charge runs out by its stop clip.
func _tick_ram_out(delta: float) -> void:
	if not walk(Vector3.ZERO,GAIT_CHARGE,delta,Vector3.ZERO,false,false): set_state("fight")

## --- the ground slam ---

func _enter_slam() -> void:
	play_once("slam")

func _tick_slam(delta: float) -> void:
	drive(Vector3.ZERO,0.0,delta)
	# The slam strikes the ground whether it meets the player or not.
	if event_now("impact_ms"):
		strike(SLAM_DAMAGE,[{"id":"stagger","duration":SLAM_STAGGER,"magnitude":1.0}],SLAM_RADIUS,-1.0,
			{"ground":true,"weight":SLAM_WEIGHT,"shake":SLAM_SHAKE,"spare_player":not player_near(SLAM_RADIUS)})
		_fling()
	if clip_done("slam"):
		slam_cooldown = SLAM_COOLDOWN
		set_state("fight")

## The splinters fly out round it, evenly spread with a roll each.
func _fling() -> void:
	var targets: Array[Vector3] = []
	var turn := roll()*TAU
	for index in range(SPLINTERS):
		var angle := turn+TAU*(float(index)+roll()*SPLINTER_STRAY)/float(SPLINTERS)
		targets.append(global_position+Vector3(cos(angle),0.0,sin(angle))*lerpf(SPLINTER_RANGE.x,SPLINTER_RANGE.y,roll())*size_factor)
	fling(ProjectileLaunch.make(SPLINTER_SPEC,self,global_position+Vector3.UP*SPLINTER_LIFT*size_factor,targets,SPLINTER_DAMAGE*size_factor,[],
		str(entity.archetype_id),size_factor))

## --- the shell ---

func _enter_shell_in() -> void:
	play_once("shell_in")

func _tick_shell_in(delta: float) -> void:
	drive(Vector3.ZERO,0.0,delta)
	if clip_done("shell_in"): set_state("shell_hold")

func _enter_shell_hold() -> void:
	play_loop("shell_hold")

func _tick_shell_hold(delta: float) -> void:
	drive(Vector3.ZERO,0.0,delta)
	if state_time>=SHELL_SECONDS: set_state("shell_out")

func _enter_shell_out() -> void:
	play_once("shell_out")

func _tick_shell_out(delta: float) -> void:
	drive(Vector3.ZERO,0.0,delta)
	if clip_done("shell_out"): set_state("fight")
