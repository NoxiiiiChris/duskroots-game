class_name Eisschnepfe
extends FragmentMob
## Eisschnepfe (frost-crystal flier): frost fragment of Iskariel, hostile,
## lurking (user decisions 2026-09-29, fragment-mobs-brief.md, look = the
## reference raptor, values "haerter"). Perches motionless like an icicle or
## glides in wide silent circles over its ridge. A sprinting player nearby or
## smashed ice/crystal (hear_noise) wakes it: it climbs, dives at 45 deg
## (Sturzflug-Stoss) or beats its crystal wings up close (Frostfieder-Hieb:
## chilled), and after one or two attacks flies out of reach to strike again.
##
## Flight layer: the body stays on the ground (streaming, footing, shadow);
## `altitude` lifts the sprite. The flight clips carry their own frame lift
## (library.json height_px is its negative), so altitude alone is the height.

const DATA_ROOT := "res://assets/runtime/creatures/eisschnepfe/v1/"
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
const CRUISE_ALTITUDE := 3.2
const CLIMB_SPEED := 2.2
const GLIDE_SPEED := 3.0
const DIVE_SPEED := 10.0
const CIRCLE_RADIUS := 6.0
## Perched and circling alternate this long (s, min..max).
const PERCH_SECONDS := Vector2(6.0,14.0)
const CIRCLE_SECONDS := Vector2(8.0,16.0)
const SPRINT_ALERT_RADIUS := 10.0
const NOISE_RADIUS := 14.0
const LEASH_RADIUS := 22.0
## Dive: starts at this horizontal distance, strikes at STRIKE_ALTITUDE.
const DIVE_START := 3.5
const STRIKE_ALTITUDE := 0.4
const STRIKE_REACH := 0.4
const DIVE_DAMAGE := 29.0
## The dive sweeps low over the ground: how the world answers it (Footfalls weight).
const DIVE_WEIGHT := 1.0
## Frost wing beat: hovers this close and high, then beats.
const HOVER_DISTANCE := 1.3
const HOVER_ALTITUDE := 1.1
const WING_REACH := 0.9
const WING_DAMAGE := 13.0
const CHILL_SLOW := 0.35
const CHILL_SECONDS := 2.0
## Out of reach after 1..MAX_ATTACKS attacks, for RETREAT_SECONDS.
const MAX_ATTACKS := 2
const RETREAT_SECONDS := 4.0
const RETREAT_DISTANCE := 9.0
const FALL_SPEED := 4.0
## The land clip lasts this long (s); the altitude sinks to 0 within it.
const LAND_SECONDS := 0.7
## Instead of taking off after a perch it sometimes hops to a spot close by.
const HOP_CHANCE := 0.35
const HOP_DISTANCE := 1.2
const HOP_SPEED := 0.8
## A blocked hop gives up after this many times its planned duration.
const HOP_TIMEOUT := 2.0
## Arrivals (m): over the perch before landing, at the hop spot.
const HOME_ARRIVE := 0.5
const HOP_ARRIVE := 0.15
## Dives only from near cruise height, with this chance per decision.
const DIVE_HEIGHT_SHARE := 0.9
const DIVE_CHANCE := 0.6
## Starts the frost beat this much beyond HOVER_DISTANCE (m).
const HOVER_SLACK := 0.2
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
	ground_clips = {"hop":WALK_MAX_RATE}
	# The dive's air rush runs through the approach and ends in its icy strike
	# (user 2026-09-30), so it starts with the dive, beside the cry.
	voice = CreatureVoice.new({"circle":&"sfx_cr_snipe_glide","dive":[&"sfx_cr_snipe_shriek",&"sfx_cr_snipe_dive"]},
		&"",0.0,&"sfx_cr_snipe_perch",PackedStringArray(["perch"]),PERCH_SECONDS.x,PERCH_SECONDS.y)
	impact_sounds = {"frostfieder":&"sfx_cr_snipe_wing"}
	hurt_sound = &"sfx_cr_snipe_hurt"
	death_sound = &"sfx_cr_snipe_death"
	flinch_resume = {"dive":"stalk","frostfieder":"stalk"}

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
	if alive() and state in ["perch","circle"] and Vector2(at.x-global_position.x,at.z-global_position.z).length()<=NOISE_RADIUS:
		_alert()

func _alert() -> void:
	attacks_left = 1+int(roll()*MAX_ATTACKS)
	hunting = true
	set_state("takeoff" if altitude<FLIGHT_CLEARANCE else "stalk")

func _sprint_alert() -> bool:
	return player_distance()<=SPRINT_ALERT_RADIUS and is_instance_valid(player) and player.has_method("sprinting") and player.sprinting() \
		and not player_guarded()

func _climb(target: float, delta: float) -> void:
	altitude = move_toward(altitude,target,CLIMB_SPEED*delta)

## --- resting and circling ---

func _enter_perch() -> void:
	altitude = 0.0
	hunting = false
	dwell = lerpf(PERCH_SECONDS.x,PERCH_SECONDS.y,roll())
	play_loop("perch")

func _tick_perch(delta: float) -> void:
	drive(Vector3.ZERO,0.0,delta)
	if _sprint_alert(): _alert()
	elif state_time>dwell: set_state("hop" if roll()<HOP_CHANCE else "takeoff")

## A few hops to a spot close by, then perched again.
func _enter_hop() -> void:
	var angle := roll()*TAU
	hop_to = global_position+Vector3(cos(angle),0.0,sin(angle))*HOP_DISTANCE

func _tick_hop(delta: float) -> void:
	if _sprint_alert():
		_alert()
		return
	var to := hop_to-global_position
	to.y = 0.0
	var speed := drive(to,HOP_SPEED,delta)
	play_loop("hop",speed)
	if to.length()<=HOP_ARRIVE or state_time>HOP_DISTANCE/HOP_SPEED*HOP_TIMEOUT: set_state("perch")

func _enter_takeoff() -> void:
	play_once("takeoff")

func _tick_takeoff(delta: float) -> void:
	_climb(CRUISE_ALTITUDE,delta)
	drive(Vector3.ZERO,0.0,delta)
	if clip_done("takeoff"): set_state("stalk" if hunting and player_distance()<LEASH_RADIUS else "circle")

func _enter_circle() -> void:
	hunting = false
	dwell = lerpf(CIRCLE_SECONDS.x,CIRCLE_SECONDS.y,roll())
	circle_angle = atan2(global_position.z-home.z,global_position.x-home.x)

func _tick_circle(delta: float) -> void:
	if _sprint_alert():
		_alert()
		return
	_climb(CRUISE_ALTITUDE,delta)
	circle_angle += GLIDE_SPEED/CIRCLE_RADIUS*delta
	var target := home+Vector3(cos(circle_angle),0.0,sin(circle_angle))*CIRCLE_RADIUS
	drive(target-global_position,GLIDE_SPEED,delta)
	play_loop("glide")
	if state_time>dwell: set_state("home")

## Glides back over its perch, then lands.
func _tick_home(delta: float) -> void:
	if _sprint_alert():
		_alert()
		return
	var to := home-global_position
	to.y = 0.0
	if to.length()<=HOME_ARRIVE:
		set_state("land")
		return
	drive(to,GLIDE_SPEED,delta)
	play_loop("glide")

func _enter_land() -> void:
	play_once("land")

func _tick_land(delta: float) -> void:
	altitude = move_toward(altitude,0.0,CRUISE_ALTITUDE/LAND_SECONDS*delta)
	drive(Vector3.ZERO,0.0,delta)
	if clip_done("land") and altitude<=0.0: set_state("perch")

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
	# Alternate: a dive from cruise height or a close frost beat.
	if to.length()<=DIVE_START and altitude>=CRUISE_ALTITUDE*DIVE_HEIGHT_SHARE and roll()<DIVE_CHANCE:
		set_state("dive")
		return
	_climb(CRUISE_ALTITUDE if to.length()>DIVE_START else HOVER_ALTITUDE,delta)
	if to.length()<=HOVER_DISTANCE+HOVER_SLACK:
		if strike_clear(WING_REACH,-1.0,delta):
			set_state("frostfieder")
			return
		# It holds its wing beat while another creature stands in it (hovering
		# where it is), then circles the player.
		if circle_player(GLIDE_SPEED,delta,"flap"): return
		drive(Vector3.ZERO,0.0,delta)
		face(to)
	else: drive(to,GLIDE_SPEED,delta)
	play_loop("flap")

func _enter_dive() -> void:
	face(to_player())
	play_once("dive")

func _tick_dive(delta: float) -> void:
	var push := clip_weight()
	drive(to_player() if push>0.0 else Vector3.ZERO,DIVE_SPEED*push,delta,ACCELERATION*3.0)
	# Sinks from cruise height to the strike height until the impact event.
	var impact := maxf(event_ms("impact_ms"),1.0)
	altitude = STRIKE_ALTITUDE+(CRUISE_ALTITUDE-STRIKE_ALTITUDE)*clampf(1.0-clip_ms/impact,0.0,1.0) if clip_ms<=impact else move_toward(altitude,HOVER_ALTITUDE,CLIMB_SPEED*delta)
	# The dive strikes the ground whether it meets the player or not.
	if event_now("impact_ms"):
		strike(DIVE_DAMAGE,[],STRIKE_REACH,-1.0,{"ground":true,"weight":DIVE_WEIGHT,"spare_player":not player_in_reach(STRIKE_REACH)})
	if clip_done("dive"):
		attacks_left -= 1
		set_state("stalk")

func _enter_frostfieder() -> void:
	face(to_player())
	play_once("frostfieder")

func _tick_frostfieder(delta: float) -> void:
	_climb(HOVER_ALTITUDE,delta)
	drive(Vector3.ZERO,0.0,delta)
	face(to_player())
	if event_now("impact_ms") and player_in_reach(WING_REACH):
		strike(WING_DAMAGE,[{"id":"chilled","duration":CHILL_SECONDS,"magnitude":CHILL_SLOW}],WING_REACH)
	if clip_done("frostfieder"):
		attacks_left -= 1
		set_state("stalk")

func _enter_retreat() -> void:
	var away := -to_player()
	var angle := roll()*TAU
	retreat_dir = away.normalized() if not away.is_zero_approx() else Vector3(cos(angle),0.0,sin(angle))

func _tick_retreat(delta: float) -> void:
	_climb(CRUISE_ALTITUDE,delta)
	var speed := GLIDE_SPEED if player_distance()<RETREAT_DISTANCE else RETREAT_DRIFT
	drive(retreat_dir,speed,delta)
	play_loop("flap")
	if state_time>=RETREAT_SECONDS:
		attacks_left = 1+int(roll()*MAX_ATTACKS)
		set_state("stalk")

## A bird shot down falls to the ground while the death clip plays.
func _tick_dead(delta: float) -> void:
	altitude = move_toward(altitude,0.0,FALL_SPEED*delta)
	super._tick_dead(delta)
