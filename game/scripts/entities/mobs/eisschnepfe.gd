class_name Eisschnepfe
extends FragmentMob
## Eisschnepfe (frost-crystal flier): frost fragment of Iskariel, hostile,
## lurking (user decisions 2026-09-29, fragment-mobs-brief.md, look = the
## reference raptor, values "haerter"). Perches motionless like an icicle or
## glides in wide silent circles over its ridge. A sprinting player nearby or
## smashed ice/crystal (hear_noise) wakes it: it climbs, dives at 45 deg
## (Sturzflug-Stoss), beats its crystal wings up close (Frostfieder-Hieb:
## chilled) or flings crystal feathers from a distance (Eissplitter-Salve,
## user 2026-10-08), and after one or two attacks flies out of reach to
## strike again.
##
## Locomotion (user 2026-10-08, the locomotion quality rule read for a bird):
## on the ground it hops by planned gaits (FragmentStride: both feet stand
## while it lands and pushes, it turns with a hop); in the air its body flies
## on smoothly and its wing poses change at the 100 ms beat (FragmentFlight:
## flap, glide, hover, climb, sink, banked curves, an octant per beat). Its
## feet leave the ground on the takeoff's spring pose and meet it on the
## landing's touch pose; an attack starts on a beat, facing its prey. An
## individual's pace follows its size, on the ground and in the air.
##
## Flight layer: the body stays on the ground (streaming, footing, shadow);
## `altitude` lifts the sprite. The flight clips carry their own frame lift
## (library.json height_px is its negative), so altitude alone is the height.

## It flings its Eissplitter-Salve: the shards fly from `from` to each of
## Its salvo's shards are the projectile spec `ice_shard` (Creature.fling;
## the spawner sets them flying).
const SHARD_SPEC := "ice_shard"

const DATA_ROOT := "res://assets/runtime/creatures/eisschnepfe/v2/"
const PIXEL_SIZE := 0.0079
const BODY_RADIUS := 0.2
const BODY_HEIGHT := 0.55
const CONTACT_SHADOW_SIZE := Vector2(0.6,0.3)
const PUSH_RADIUS := 0.35
## character.json bands.glow: eyes, chest crystal, rime on the wing tips.
const GLOW_COLOUR := Vector3(150.0,236.0,255.0)
const GLOW_STRENGTH := 1.3
## A light bird: its footfall weight (Footfalls: 1 is the Rifthollow).
const FOOTFALL_WEIGHT := 0.3
const MAX_HEALTH := 72.0
## Its hop on the ground (a gait of library.json runtime.gaits).
const GAIT_HOP := "hop"
## Ways of flying (library.json runtime.flight.modes).
const FLAP := "flap"
const GLIDE := "glide"
const HOVER := "hover"
const CLIMB := "climb"
const SINK := "sink"
const CRUISE_ALTITUDE := 3.2
const CLIMB_SPEED := 2.2
## Speeds at size 1 (m/s); an individual's follow its size.
const GLIDE_SPEED := 3.0
const DIVE_SPEED := 10.0
## It drifts forward this fast while it climbs out of the takeoff.
const CLIMB_DRIFT := 1.0
const CIRCLE_RADIUS := 6.0
## Perched and circling alternate this long (s, min..max).
const PERCH_SECONDS := Vector2(6.0,14.0)
const CIRCLE_SECONDS := Vector2(8.0,16.0)
## Perched, it shows one of its variants every so often (s, min..max).
const PERCH_VARIANTS: Array[String] = ["perch_preen","perch_shake","perch_stretch","perch_listen"]
const PERCH_VARIANT_GAP := Vector2(3.0,6.0)
## Circling, it shows a flight variant or beats its wings for a while every
## so often (s, min..max; the share of the beats; their length).
const FLIGHT_VARIANTS: Array[String] = ["fly_dip","fly_cry","fly_shake"]
const CIRCLE_VARIANT_GAP := Vector2(3.0,6.0)
const CIRCLE_BEAT_SHARE := 0.4
const CIRCLE_BEAT_SECONDS := 1.2
## Sounds of its own clips (A8, user 2026-10-09): the perch and flight
## variants, the wing beat where a beat of these ways of flying begins, the
## takeoff, the landing, the startled hop turn and the salvo's telegraph.
const CLIP_SOUNDS := {"perch_preen":&"sfx_cr_snipe_preen","perch_shake":&"sfx_cr_snipe_shake","perch_stretch":&"sfx_cr_snipe_stretch",
	"perch_listen":&"sfx_cr_snipe_listen","fly_cry":&"sfx_cr_snipe_call","fly_shake":&"sfx_cr_snipe_shiver","fly_dip":&"sfx_cr_snipe_flap",
	"takeoff":&"sfx_cr_snipe_takeoff","land":&"sfx_cr_snipe_land","turn_hop":&"sfx_cr_snipe_turn","eissplitter":&"sfx_cr_snipe_salvo_charge"}
const BEAT_SOUND := &"sfx_cr_snipe_flap"
const BEAT_MODES: Array[String] = [FLAP,CLIMB,HOVER]
const SPRINT_ALERT_RADIUS := 10.0
const NOISE_RADIUS := 14.0
const LEASH_RADIUS := 22.0
## Dive: starts at this horizontal distance, strikes at STRIKE_ALTITUDE.
const DIVE_START := 3.5
const STRIKE_ALTITUDE := 0.4
const STRIKE_REACH := 0.4
const DIVE_DAMAGE := 29.0
const DIVE_CLIPS: Array[String] = ["dive","dive_spiral"]
## The dive sweeps low over the ground: how the world answers it (Footfalls weight).
const DIVE_WEIGHT := 1.0
## Frost wing beat: hovers this close and high, then beats.
const HOVER_DISTANCE := 1.3
const HOVER_ALTITUDE := 1.1
const WING_REACH := 0.9
const WING_DAMAGE := 13.0
const WING_CLIPS: Array[String] = ["frostfieder","frostfieder_left","frostfieder_right"]
const CHILL_SLOW := 0.35
const CHILL_SECONDS := 2.0
## Eissplitter-Salve (test values, user 2026-10-08): hovering this far from
## its prey (m, min..max) it flings SALVO_SHARDS crystal feathers in a fan
## (deg between two), each SHARD_DAMAGE and a short chill; not again for
## SALVO_COOLDOWN s, and with this chance per beat of its wings in range.
## They leave the bird this far ahead of and above its middle (m at size 1).
const SALVO_RANGE := Vector2(4.0,8.0)
const SALVO_SHARDS := 3
const SALVO_FAN_DEG := 12.0
const SALVO_COOLDOWN := 6.0
const SALVO_CHANCE := 0.5
const SHARD_DAMAGE := 8.0
const SHARD_CHILL_SECONDS := 1.0
const SHARD_ORIGIN := Vector2(0.3,0.45)
## Out of reach after 1..MAX_ATTACKS attacks, for RETREAT_SECONDS.
const MAX_ATTACKS := 2
const RETREAT_SECONDS := 4.0
const RETREAT_DISTANCE := 9.0
const FALL_SPEED := 4.0
## It sinks to this height over its perch (m/s, m), then the land clip
## brings it down: its touch pose meets the ground.
const SINK_SPEED := 2.2
const FLARE_ALTITUDE := 0.5
const LAND_TOUCH := "touch"
## Startled, it turns to its prey for this long at most (s), then takes off
## as it stands (a prey that keeps circling it).
const ALERT_SECONDS := 1.5
## Instead of taking off after a perch it sometimes hops to a spot close by.
const HOP_CHANCE := 0.35
const HOP_DISTANCE := 1.2
## A hop's way ends this close to its spot (m), after this many times its
## planned duration or when this much of it was blocked in a row (m at size 1).
const HOP_ARRIVE := 0.2
const HOP_TIMEOUT := 2.0
const HOP_BLOCKED_M := 0.1
## Arrival over the perch before it sinks (m).
const HOME_ARRIVE := 0.5
## Dives only from near cruise height; the chance is rolled in every step in
## reach (as before the rework), so arriving high it nearly always dives.
const DIVE_HEIGHT_SHARE := 0.9
const DIVE_CHANCE := 0.6
## A dive it has chosen is given up when its prey gets this many times
## DIVE_START away before the beat it starts on.
const DIVE_GIVE_UP := 1.5
## Starts the frost beat this much beyond HOVER_DISTANCE (m).
const HOVER_SLACK := 0.2
## It hovers at least this long before a frost beat (s: one beat of the hover).
const HOVER_BEAT := 0.4
## Drift speed once the retreat is far enough from the player (m/s).
const RETREAT_DRIFT := 0.5

var attacks_left := 1
var circle_angle := 0.0
var retreat_dir := Vector3.ZERO
## True while it hunts the player (stalk after the takeoff), false when idle.
var hunting := false
## How long the current perch or circle lasts (rolled on entering it).
var dwell := 0.0
var hop_to := Vector3.ZERO
var hop_done := false
## It has arrived over its perch (home) and waits for the beat to sink on.
var over_home := false
## The height its dive started at.
var dive_from := 0.0
## Its wing beat in the air (null without a flight table: it fails closed).
var flight: FragmentFlight
## When the next perch or flight variant is due and how long it beats its
## wings in the circle (state_time, s).
var variant_at := 0.0
var beat_until := 0.0
## It has chosen to dive, or to fling its shards, and waits for the beat to
## start on (stalk); seconds until it may fling them again.
var dive_chosen := false
var salvo_chosen := false
var salvo_cooldown := 0.0
## The attack clip picked for the blow under way.
var attack_clip := ""
var _land_touch_ms := 0.0
var _sounded_clip := ""

## Hunting it has the player as its aim, on the ground and in the air (MobBars).
func fights_player() -> bool:
	return hunting or state=="recoil"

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
	# The dive's air rush runs through the approach and ends in its icy strike
	# (user 2026-09-30), so it starts with the dive, beside the cry.
	voice = CreatureVoice.new({"circle":&"sfx_cr_snipe_glide","dive":[&"sfx_cr_snipe_shriek",&"sfx_cr_snipe_dive"]},
		&"",0.0,&"sfx_cr_snipe_perch",PackedStringArray(["perch"]),PERCH_SECONDS.x,PERCH_SECONDS.y)
	impact_sounds = {"frostfieder":&"sfx_cr_snipe_wing","eissplitter":&"sfx_cr_snipe_salvo"}
	hurt_sound = &"sfx_cr_snipe_hurt"
	death_sound = &"sfx_cr_snipe_death"
	flinch_resume = {"dive":"stalk","frostfieder":"stalk","eissplitter":"stalk","alert":"alert","hop":"perch","land":"","takeoff":""}
	reactions = {"alert":"alert","circle":"question","dive":"anger","eissplitter":"anger","frostfieder":"anger","retreat":"sweat"}

## It hops and flies only by its planned clips: without them in its export it fails closed.
func _ready() -> void:
	super._ready()
	if data.is_empty(): return
	if stride==null or not walker.runtime.gaits.has(GAIT_HOP) or not FragmentFlight.planned(data):
		push_warning("Eisschnepfe: no gait and flight tables in %s" % data_root)
		set_physics_process(false)
		return
	flight = FragmentFlight.new(self)
	var touch := (data.frame_semantics.land as Array).find(LAND_TOUCH)
	for ms: float in (data.timing_ms.land as Array).slice(0,maxi(touch,0)): _land_touch_ms += ms

func _first_state() -> String:
	return "perch"

func _after_recoil() -> String:
	return "retreat" if altitude>=FLIGHT_CLEARANCE else "takeoff"

## A hit wakes it for good: it hunts after the takeoff, not circles.
func _on_hurt(from: Vector3) -> void:
	if not hunting:
		attacks_left = 1+int(roll()*MAX_ATTACKS)
		hunting = true
	super._on_hurt(from)

## Smashed ice or crystal nearby.
func hear_noise(at: Vector3) -> void:
	if alive() and state in ["perch","hop","circle","home","descend"] and Vector2(at.x-global_position.x,at.z-global_position.z).length()<=NOISE_RADIUS:
		_alert()

## Woken: on the ground it turns to its prey and takes off (a hop under way
## ends first), in the air it hunts at once.
func _alert() -> void:
	attacks_left = 1+int(roll()*MAX_ATTACKS)
	hunting = true
	if state=="hop": hop_done = true
	elif altitude<=0.0: set_state("alert")
	else: set_state("stalk")

func _sprint_alert() -> bool:
	return player_distance()<=SPRINT_ALERT_RADIUS and is_instance_valid(player) and player.has_method("sprinting") and player.sprinting() \
		and not player_guarded()

func _climb(target: float, delta: float) -> void:
	altitude = move_toward(altitude,target,CLIMB_SPEED*delta)

## A speed at size 1 for this individual (m/s).
func _pace(speed: float) -> float:
	return speed*size_factor

## Whether it faces `to` (its octant).
func _faces(to: Vector3) -> bool:
	return to.is_zero_approx() or OctantFacing.from_world(to,facing)==facing

## One step in the air: the body flies on along `way` at `speed` (zero: it
## stays), the wings beat in `mode`, it turns to look along `look` (zero:
## along its way).
func _fly(delta: float, mode: String, way: Vector3, speed: float, look: Vector3 = Vector3.ZERO) -> void:
	drive(way,speed if not way.is_zero_approx() else 0.0,delta,ACCELERATION,true,false)
	flight.fly(delta,mode,look if not look.is_zero_approx() else way)
	if flight.beat and flight.mode in BEAT_MODES: _sound(BEAT_SOUND)

func _roll_between(span: Vector2) -> float:
	return lerpf(span.x,span.y,roll())

func _pick(clips: Array[String]) -> String:
	return clips[mini(int(roll()*clips.size()),clips.size()-1)]

## --- resting and hopping ---

func _enter_perch() -> void:
	altitude = 0.0
	hunting = false
	dwell = _roll_between(PERCH_SECONDS)
	variant_at = _roll_between(PERCH_VARIANT_GAP)
	attack_clip = ""

## Perched it stands on its stance: the icicle loop, now and then a variant.
func _tick_perch(delta: float) -> void:
	if walk(Vector3.ZERO,GAIT_HOP,delta): return
	if _sprint_alert():
		_alert()
		return
	if not attack_clip.is_empty():
		# attack_clip holds the variant shown (no blow is under way on the ground)
		if not clip_done(attack_clip): return
		attack_clip = ""
		variant_at = state_time+_roll_between(PERCH_VARIANT_GAP)
	if state_time>dwell: set_state("hop" if roll()<HOP_CHANCE else "takeoff")
	elif state_time>=variant_at:
		attack_clip = _pick(PERCH_VARIANTS)
		play_once(attack_clip)
	else: play_loop("perch")

## A few hops to a spot close by, then perched again.
func _enter_hop() -> void:
	var angle := roll()*TAU
	hop_to = global_position+Vector3(cos(angle),0.0,sin(angle))*HOP_DISTANCE*size_factor
	hop_done = false
	stride.blocked_m = 0.0

func _tick_hop(delta: float) -> void:
	if not hop_done and _sprint_alert(): _alert()
	var to := hop_to-global_position
	to.y = 0.0
	if not hop_done:
		var passed := walker.looping() and to.dot(walker.heading())<=0.0
		hop_done = to.length()<=HOP_ARRIVE*size_factor or passed or stride.blocked_m>=HOP_BLOCKED_M \
			or state_time>HOP_DISTANCE/walker.speed_of(GAIT_HOP)*HOP_TIMEOUT
	if walk(Vector3.ZERO if hop_done else to,GAIT_HOP,delta): return
	if hop_done: set_state("alert" if hunting else "perch")
	else: play_loop("perch")

## Startled on the ground: it turns to its prey with one hop, then takes off.
func _tick_alert(delta: float) -> void:
	if walk(Vector3.ZERO,GAIT_HOP,delta,to_player() if state_time<ALERT_SECONDS else Vector3.ZERO,true): return
	set_state("takeoff")

## --- takeoff, circling, landing ---

## The takeoff clip lifts it off the ground by its own frame lift.
func _enter_takeoff() -> void:
	play_once("takeoff")

func _tick_takeoff(delta: float) -> void:
	# Struck low over the ground (a landing), it comes down first.
	altitude = move_toward(altitude,0.0,SINK_SPEED*delta)
	drive(Vector3.ZERO,0.0,delta)
	if clip_done("takeoff"): set_state("climb")

## It climbs out of the takeoff with deep beats, drifting forward, until it
## is clear of the ground; a hunter turns to its prey meanwhile.
func _tick_climb(delta: float) -> void:
	_climb(CRUISE_ALTITUDE,delta)
	_fly(delta,CLIMB,GaitMotion.ground_offset(facing,0.0,1.0,stride.depth_share),_pace(CLIMB_DRIFT),to_player() if hunting else Vector3.ZERO)
	if altitude>=FLIGHT_CLEARANCE and flight.beat: set_state("stalk" if hunting and player_distance()<LEASH_RADIUS else "circle")

func _enter_circle() -> void:
	hunting = false
	dwell = _roll_between(CIRCLE_SECONDS)
	circle_angle = atan2(global_position.z-home.z,global_position.x-home.x)
	variant_at = _roll_between(CIRCLE_VARIANT_GAP)
	beat_until = 0.0

## It glides its circle; now and then a variant, or a few beats of its wings.
func _tick_circle(delta: float) -> void:
	if _sprint_alert():
		_alert()
		return
	_climb(CRUISE_ALTITUDE,delta)
	circle_angle += _pace(GLIDE_SPEED)/CIRCLE_RADIUS*delta
	var target := home+Vector3(cos(circle_angle),0.0,sin(circle_angle))*CIRCLE_RADIUS
	if state_time>=variant_at:
		variant_at = state_time+_roll_between(CIRCLE_VARIANT_GAP)
		if roll()<CIRCLE_BEAT_SHARE: beat_until = state_time+CIRCLE_BEAT_SECONDS
		else: flight.show_variant(_pick(FLIGHT_VARIANTS))
	_fly(delta,FLAP if state_time<beat_until or altitude<CRUISE_ALTITUDE*DIVE_HEIGHT_SHARE else GLIDE,target-global_position,_pace(GLIDE_SPEED))
	if state_time>dwell: set_state("home")

func _enter_home() -> void:
	over_home = false

## Glides back over its perch, then sinks.
func _tick_home(delta: float) -> void:
	if _sprint_alert():
		_alert()
		return
	var to := home-global_position
	to.y = 0.0
	# Over its perch it stops in the air and sinks from the next beat of its wings.
	if to.length()<=HOME_ARRIVE: over_home = true
	if over_home and flight.beat:
		set_state("descend")
		return
	_fly(delta,GLIDE,Vector3.ZERO if over_home else to,_pace(GLIDE_SPEED))

## Down over its perch with the wings held high, to the height its landing starts at.
func _tick_descend(delta: float) -> void:
	if _sprint_alert():
		_alert()
		return
	altitude = move_toward(altitude,FLARE_ALTITUDE,SINK_SPEED*delta)
	_fly(delta,SINK,Vector3.ZERO,0.0)
	if altitude<=FLARE_ALTITUDE and flight.beat: set_state("land")

func _enter_land() -> void:
	flight.halt()
	play_once("land")

## The land clip brings it down: the height left is gone on its touch pose.
func _tick_land(delta: float) -> void:
	# (one step ahead of the clip's clock: the sprite may show the pose before the next step)
	altitude = FLARE_ALTITUDE*clampf(1.0-(clip_ms+delta*1000.0)/maxf(_land_touch_ms,1.0),0.0,1.0)
	drive(Vector3.ZERO,0.0,delta)
	if clip_done("land"): set_state("perch")

## --- hunting ---

func _tick_stalk(delta: float) -> void:
	var to := to_player()
	if player_distance()>LEASH_RADIUS or Vector2(global_position.x-home.x,global_position.z-home.z).length()>LEASH_RADIUS \
			or player_guarded():
		set_state("circle")
		return
	if attacks_left<=0:
		set_state("retreat")
		return
	# An attack starts on a beat of its wings, facing its prey. Alternate: a
	# dive from cruise height or a close frost beat. Once it has chosen the
	# dive it holds its height until that beat.
	var ready := flight.beat and _faces(to)
	if not dive_chosen and to.length()<=DIVE_START and altitude>=CRUISE_ALTITUDE*DIVE_HEIGHT_SHARE and roll()<DIVE_CHANCE: dive_chosen = true
	if dive_chosen and to.length()>DIVE_START*DIVE_GIVE_UP: dive_chosen = false
	if dive_chosen:
		if ready: set_state("dive")
		else: _fly(delta,FLAP,Vector3.ZERO,0.0,to)
		return
	# From a distance it stops in the air and flings its shards.
	var in_range := to.length()>=SALVO_RANGE.x and to.length()<=SALVO_RANGE.y
	if not salvo_chosen and in_range and salvo_cooldown<=0.0 and flight.beat and ProjectileSpec.of(SHARD_SPEC)!=null and ProjectileSpec.of(SHARD_SPEC).available() and roll()<SALVO_CHANCE: salvo_chosen = true
	if salvo_chosen and not in_range: salvo_chosen = false
	if salvo_chosen:
		if ready and flight.mode==HOVER: set_state("eissplitter")
		else: _fly(delta,HOVER,Vector3.ZERO,0.0,to)
		return
	_climb(CRUISE_ALTITUDE if to.length()>DIVE_START else HOVER_ALTITUDE,delta)
	if to.length()>HOVER_DISTANCE+HOVER_SLACK:
		_fly(delta,FLAP,to,_pace(GLIDE_SPEED))
		return
	if strike_clear(WING_REACH,-1.0,delta):
		# Between two blows it stands in the air for a beat of its hover.
		if ready and flight.mode==HOVER and state_time>=HOVER_BEAT:
			set_state("frostfieder")
			return
		_fly(delta,HOVER,Vector3.ZERO,0.0,to)
		return
	# It holds its wing beat while another creature stands in it (hovering
	# where it is), then moves round the player to a free side.
	_fly(delta,HOVER,hold.sidestep(to),_pace(GLIDE_SPEED),to)

func _enter_stalk() -> void:
	dive_chosen = false
	salvo_chosen = false

func _enter_dive() -> void:
	dive_from = altitude
	flight.halt()
	attack_clip = _pick(DIVE_CLIPS)
	play_once(attack_clip)

func _tick_dive(delta: float) -> void:
	var push := clip_weight()
	drive(to_player() if push>0.0 else Vector3.ZERO,_pace(DIVE_SPEED)*push,delta,ACCELERATION*3.0,true,false)
	# Sinks from the height it started at to the strike height until the impact event.
	var impact := maxf(event_ms("impact_ms"),1.0)
	altitude = STRIKE_ALTITUDE+(dive_from-STRIKE_ALTITUDE)*clampf(1.0-clip_ms/impact,0.0,1.0) if clip_ms<=impact else move_toward(altitude,HOVER_ALTITUDE,CLIMB_SPEED*delta)
	# The dive strikes the ground whether it meets the player or not.
	if event_now("impact_ms"):
		strike(DIVE_DAMAGE,[],STRIKE_REACH,-1.0,{"ground":true,"weight":DIVE_WEIGHT,"spare_player":not player_in_reach(STRIKE_REACH)})
	if clip_done(attack_clip):
		attacks_left -= 1
		set_state("stalk")

func _enter_frostfieder() -> void:
	flight.halt()
	attack_clip = _pick(WING_CLIPS)
	play_once(attack_clip)

func _tick_frostfieder(delta: float) -> void:
	_climb(HOVER_ALTITUDE,delta)
	drive(Vector3.ZERO,0.0,delta)
	if event_now("impact_ms") and player_in_reach(WING_REACH):
		strike(WING_DAMAGE,[{"id":"chilled","duration":CHILL_SECONDS,"magnitude":CHILL_SLOW}],WING_REACH)
	if clip_done(attack_clip):
		attacks_left -= 1
		set_state("stalk")

func _enter_eissplitter() -> void:
	flight.halt()
	attack_clip = "eissplitter"
	play_once(attack_clip)

## It stands in the air through the telegraph; on the clip's impact event
## the shards leave it in a fan toward where its prey stands then.
func _tick_eissplitter(delta: float) -> void:
	drive(Vector3.ZERO,0.0,delta)
	if event_now("impact_ms"):
		var to := to_player()
		var from := global_position+Vector3.UP*(altitude+SHARD_ORIGIN.y*size_factor)+to.normalized()*SHARD_ORIGIN.x*size_factor
		var targets: Array[Vector3] = []
		for i in range(SALVO_SHARDS):
			var angle := deg_to_rad(SALVO_FAN_DEG)*(float(i)-float(SALVO_SHARDS-1)*0.5)
			targets.append(global_position+to.rotated(Vector3.UP,angle))
		fling(ProjectileLaunch.make(SHARD_SPEC,self,from,targets,SHARD_DAMAGE*size_factor,
			[{"id":"chilled","duration":SHARD_CHILL_SECONDS,"magnitude":CHILL_SLOW}],str(entity.archetype_id),size_factor))
	if clip_done(attack_clip):
		attacks_left -= 1
		salvo_cooldown = SALVO_COOLDOWN
		set_state("stalk")

func _enter_retreat() -> void:
	var away := -to_player()
	var angle := roll()*TAU
	retreat_dir = away.normalized() if not away.is_zero_approx() else Vector3(cos(angle),0.0,sin(angle))

func _tick_retreat(delta: float) -> void:
	_climb(CRUISE_ALTITUDE,delta)
	_fly(delta,FLAP,retreat_dir,_pace(GLIDE_SPEED) if player_distance()<RETREAT_DISTANCE else RETREAT_DRIFT)
	if state_time>=RETREAT_SECONDS:
		attacks_left = 1+int(roll()*MAX_ATTACKS)
		set_state("stalk")

func _physics_process(delta: float) -> void:
	salvo_cooldown = maxf(0.0,salvo_cooldown-delta)
	super._physics_process(delta)
	# Each of its own clips sounds once as it begins.
	var shown := shown_clip()
	if shown!=_sounded_clip:
		_sounded_clip = shown
		_sound(CLIP_SOUNDS.get(shown,&""))

## A bird shot down falls to the ground while the death clip plays.
func _tick_dead(delta: float) -> void:
	altitude = move_toward(altitude,0.0,FALL_SPEED*delta)
	super._tick_dead(delta)
