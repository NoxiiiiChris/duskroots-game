class_name PlayerFlight
extends RefCounted
## The rift wings' flight (movement package III, user 2026-10-29,
## plan/flight.md): a short powered flight. In the air a fresh press of the
## jump key held for OPEN_HOLD opens the wings (user 2026-10-29 after the play
## test: a quick double tap was too touchy); every further press is a wing beat that lifts
## the body (BEAT_LIFT, at most MAX_HEIGHT over the ground right under it);
## the held key keeps the wings spread and the body sinks (SINK_SPEED); the
## key let go for FOLD_AFTER folds them and the body dives with gravity
## until the next press beats them open again. It flies at about SPEED over
## the ground and turns at TURN_DEG_PER_S. A beat costs BEAT_COST rift
## energy and the flight drains ENERGY_PER_SECOND while it lasts. An empty
## pool, the ground, water, a staggering blow and coming under ground end
## it; under ground the wings never open (refused, UNDERGROUND). The wings
## always catch a fall the flight ends in (user 2026-10-29 after the play
## test): a folded dive opens them by itself once the ground is within their
## braking reach, and a flight ended in the air (an empty pool, a blow) is
## caught there at no cost (`catching`); neither leaves fall damage. Locked
## until the story unlocks it
## (MovementUnlocks.flight; until then the test switch).
## Reads the body's intent, place, velocity, status and unlocks and the
## physics space; writes, while it flies, the body's horizontal and
## vertical speed, its facing and the fall's top. Transient movement state:
## sent with the body's motion, never saved.

## A press that opens nothing says why (the session shows a note).
signal refused(reason: StringName)

const UNDERGROUND := &"underground"
const NO_ENERGY := PlayerLedge.NO_ENERGY
## Start values (plan/flight.md §3; the user tunes them on the dev test).
## A beat sets at least this climb (m/s); spread wings brake a climb toward
## the sink at WING_DRAG (m/s^2, about 1.5 m a beat) and a faster fall to it
## at SINK_BRAKE; presses closer than BEAT_INTERVAL (s) are no beat.
const BEAT_LIFT := 5.0
const WING_DRAG := 8.0
const SINK_SPEED := 1.0
const SINK_BRAKE := 40.0
const BEAT_INTERVAL := 0.25
## The ground speed (m/s; user: about 6, 1.5 times the run), reached or
## lost within EASE_SECONDS, and the turn toward the input (degrees a second).
const SPEED := 6.0
const EASE_SECONDS := 0.5
const TURN_DEG_PER_S := 180.0
## Rift energy a beat and a second of flight take (user: 8 and 3).
const BEAT_COST := 8.0
const ENERGY_PER_SECOND := 3.0
## The highest the wings lift over the ground right under the body (m; user:
## 12); ground is looked for down to GROUND_REACH (none: over the limit).
const MAX_HEIGHT := 12.0
const GROUND_REACH := 40.0
## The key let go this long (s) folds the wings: a quick release between
## two beats keeps them spread.
const FOLD_AFTER := 0.3
## The flight's clips (user pose approval 2026-10-29, Rifthollow runtime v8):
## the glide's wings opening opens them, a beat each paid beat, the hold while
## the key is held, the dive folded, the landing's flare near the ground and
## its touch-down. The look the wings show is GlideLightning's "wings".
const OPEN_CLIP := "glide_wings_in"
const BEAT_CLIP := "fly_beat"
const HOLD_CLIP := "fly_hold"
const DIVE_CLIP := "fly_dive"
const LAND_CLIP := "fly_land"
const CLIPS: Array[String] = [OPEN_CLIP,BEAT_CLIP,HOLD_CLIP,DIVE_CLIP,LAND_CLIP]
const LOOK := "wings"
## The second press must be held this long (s) to open the wings; a tap
## opens nothing (user 2026-10-29 after the play test).
const OPEN_HOLD := 0.25
## The wings catch a fall this far (m) above the ground their braking needs
## (SINK_BRAKE from the fall's speed down to SINK_SPEED).
const CATCH_MARGIN := 0.5
## Slower than this (m/s) the flight has no heading of its own.
const STILL_SPEED := 0.05

## The owning player (player.gd has no class_name, so it stays untyped).
var player
## The wings' clips must exist (a missing clip fails closed); a test of the
## mechanics alone clears it.
var needs_clips := true
## Whether the body is under ground: func() -> bool, set by the session
## (below_ground); unset: never.
var underground: Callable
## The look the figure shows (GlideLightning reads it like the glide's).
var look := LOOK
## In flight, wings spread or folded.
var active := false
## The key was let go long enough: the wings are folded and the body dives
## until a beat opens them.
var folded := false
## Seconds since the wings last opened (the opening clip reads it).
var elapsed := 0.0
## Seconds since the last beat.
var since_beat := INF
## Seconds the opening press has been held (OPEN_HOLD opens); negative: none.
var arming := -1.0
## The flight ended in the air: the wings catch the fall near the ground, at
## no cost and without fall damage.
var catching := false
## Seconds into the landing shown after the flight met the ground (its
## touch-down poses, PlayerAirPoses.flight_land); negative: none.
var landing := -1.0
## Flights opened and beats beaten (tests read them).
var opened := 0
var beats := 0
## The body's height over the ground right under it (m; INF without ground
## in reach) and that ground's height (NAN without), read each step in flight.
var height := INF
var ground_y := NAN
# Seconds the jump key has been let go in this flight, and the wings folded.
var _released := 0.0
var _folded_time := 0.0
# The wings opened by themselves to catch a dive (no fold until a press), and
# the brake of a caught fall has begun.
var _caught := false
var _braking := false

func _init(owner: CharacterBody3D) -> void:
	player = owner

## A jump press (the body's receive_intent asks before the jump): in flight
## a beat, or the folded wings beaten open (only by a beat that was had: too
## little energy keeps them folded, Codex 2026-10-29); in the air the wings
## opened. True when the press was the flight's (a beat dropped or refused too).
func press() -> bool:
	if active:
		if _beat():
			_caught = false
			if folded: _spread()
		return true
	if not _may(): return false
	# Held for OPEN_HOLD it opens the wings (update, _arm).
	if arming<0.0: arming = 0.0
	return true

## The opening press held long enough: the wings open unless refused.
func _open() -> void:
	if underground.is_valid() and bool(underground.call()):
		refused.emit(UNDERGROUND)
		return
	if player.rift_energy()<=0.0:
		refused.emit(NO_ENERGY)
		return
	catching = false
	_braking = false
	active = true
	opened += 1
	_spread()
	# The flight owns the body from here: the jump's arc and pose end, the
	# umbrella of a glide in the same tick closes.
	player.jump_phase = PlayerPhases.Jump.NONE
	player.jump_motion = Vector3.ZERO
	player.glide.stop()
	# The rift tool rests in flight (user 2026-10-29): a strike or a spell held
	# from the ground ends as a stagger ends it (the tool drops its hold).
	player.strike.reset()
	player.cast.reset()
	_read_ground()
	player.fall_watch.hold_top()

## At the tick's start: an opening press held, a fall being caught, whether
## the body flies on, and the wings' state.
func update(delta: float) -> void:
	since_beat += delta
	if arming>=0.0: _arm(delta)
	if catching:
		_catch()
		return
	if not active: return
	if _ends() or not player.spend_rift(ENERGY_PER_SECOND*delta):
		var landed: bool = player.grounded()
		var caught: bool = not landed and _may_catch()
		stop()
		# Met the ground: the landing's touch-down shows (wings spread or not);
		# ended in the air: the wings catch the fall near the ground.
		if landed: landing = 0.0
		elif caught: catching = true
		return
	elapsed += delta
	_read_ground()
	_released = 0.0 if player.intent.jump_held else _released+delta
	# Let go long enough, the wings fold; only a beat opens them again (press),
	# the key held after a refused one does not (Codex 2026-10-29).
	if folded: _folded_time += delta
	elif _released>=FOLD_AFTER and not _caught:
		folded = true
		_folded_time = 0.0
	# A dive near the ground: the wings open by themselves and brake it.
	if folded and height<=_brake_reach(player.velocity.y):
		_spread()
		_caught = true
	# The fall counts from here while the wings hold the body.
	if not folded: player.fall_watch.hold_top()

## Ends the flight; the body falls on as from a ledge.
func stop() -> void:
	active = false
	folded = false
	landing = -1.0
	arming = -1.0
	catching = false
	_caught = false
	_braking = false
	elapsed = 0.0
	_released = 0.0
	_folded_time = 0.0
	height = INF
	ground_y = NAN

## The wings are out (spread, not folded; or braking a caught fall, at no
## cost): the look reads it.
func spread() -> bool:
	return (active and not folded) or (catching and _braking)

## Seconds the wings have been folded (the dive's poses read it; the key held
## after a refused beat does not restart them, Codex 2026-10-29).
func folded_for() -> float:
	return _folded_time if folded else 0.0

## Step 2 in flight: the ground speed. Its heading turns toward the held
## input (`direction`, screen axes) at TURN_DEG_PER_S; its speed comes to
## SPEED with input, to none without, within EASE_SECONDS.
func steer(direction: Vector2, delta: float) -> void:
	var current := Vector2(player.velocity.x,player.velocity.z)
	var speed := current.length()
	var wanted := CardinalFacing.screen_to_world(direction.limit_length(1.0))
	var want := Vector2(wanted.x,wanted.z)
	var heading := current/speed if speed>STILL_SPEED else (want.normalized() if want.length_squared()>0.0 else Vector2.ZERO)
	if want.length_squared()>0.0 and heading!=Vector2.ZERO:
		var turn := deg_to_rad(TURN_DEG_PER_S)*delta
		heading = heading.rotated(clampf(heading.angle_to(want),-turn,turn))
	speed = move_toward(speed,SPEED*want.length(),maxf(speed,SPEED)/EASE_SECONDS*delta)
	var motion := heading*speed
	player.velocity.x = motion.x
	player.velocity.z = motion.y
	if speed>STILL_SPEED: player.facing = player.facing_for_world_direction(Vector3(heading.x,0.0,heading.y))

## Step 3 in flight: the vertical speed. Folded, the body falls; spread, a
## climb is braked toward the sink and a faster fall braked to it; at the
## height limit it climbs no more.
func vertical(delta: float) -> float:
	var rising: float = player.velocity.y
	if folded or (catching and not flaring()): return rising-player.GRAVITY*delta
	if height>=MAX_HEIGHT: rising = minf(rising,0.0)
	if rising>-SINK_SPEED: return maxf(rising-WING_DRAG*delta,-SINK_SPEED)
	return move_toward(rising,-SINK_SPEED,SINK_BRAKE*delta)

## A caught fall's brake has begun (the flare shows, the body sinks softly).
func flaring() -> bool:
	if catching and not _braking and height<=_brake_reach(player.velocity.y): _braking = true
	return catching and _braking

## The opening press held: on for OPEN_HOLD it opens the wings; let go, or a
## body that may not open them any more, ends it.
func _arm(delta: float) -> void:
	if not player.intent.jump_held or not _may():
		arming = -1.0
		return
	arming += delta
	if arming<OPEN_HOLD: return
	arming = -1.0
	_open()

## A fall the flight ended in, caught near the ground: the ground ends it with
## the landing's touch-down, water or a death without; the fall never counts.
func _catch() -> void:
	if player.grounded():
		catching = false
		_braking = false
		landing = 0.0
		return
	if player.swim.active or _in_water() or player.fate.active():
		catching = false
		_braking = false
		return
	_read_ground()
	player.fall_watch.hold_top()

## Whether a flight ended in the air may be caught (not in water, not dying).
func _may_catch() -> bool:
	return not (player.swim.active or _in_water() or player.fate.active())

## The height over the ground (m) the wings need to brake a fall at `rising`
## (m/s, negative falling) to the sink, with CATCH_MARGIN; 0 not falling faster.
func _brake_reach(rising: float) -> float:
	if rising>=-SINK_SPEED: return 0.0
	return (rising*rising-SINK_SPEED*SINK_SPEED)/(2.0*SINK_BRAKE)+CATCH_MARGIN

## Whether a body with its feet at `at` is under ground (user 2026-10-29:
## the wings stay shut there): in a cave's space (`in_cave`, WorldSpaces) or
## under a tunnel's roof dug into `world` (A4.8 hollows, WorldGround.roofed;
## Codex 2026-10-29). A structure's roof is no ground: it only stops the
## body. The underworld (A4.82) joins here when it is built.
static func below_ground(in_cave: bool, world: WorldRoot, at: Vector3) -> bool:
	if in_cave: return true
	var generated := world as GeneratedWorld
	return generated!=null and generated.ground!=null and generated.ground.roofed(at)

## The wings' held clip and their opening (without the facing; GlideLightning
## and the poses read them as they read the glide's).
func clip() -> String:
	return HOLD_CLIP

func opening() -> String:
	return OPEN_CLIP

## The wings open (anew after a dive): the opening clip starts.
func _spread() -> void:
	folded = false
	_released = 0.0
	_folded_time = 0.0
	elapsed = 0.0

## A beat: it lifts the body under the height limit for its energy; at the
## limit it beats without lift or cost; too soon after the last or without
## its energy it is none (false).
func _beat() -> bool:
	if since_beat<BEAT_INTERVAL: return false
	_read_ground()
	if height<MAX_HEIGHT:
		if not player.spend_rift(BEAT_COST):
			refused.emit(NO_ENERGY)
			return false
		player.velocity.y = maxf(player.velocity.y,BEAT_LIFT)
	since_beat = 0.0
	beats += 1
	return true

## Whether the wings may open now: unlocked, in the air, a free body.
func _may() -> bool:
	var unlocks: MovementUnlocks = player.unlocks
	if unlocks==null or not unlocks.flight: return false
	if player.grounded() or player.jump_windup or not player.controls_enabled: return false
	if player.action_locked or player.sitting or player.scripted or player.status.staggered: return false
	if player.ledge.active() or player.unstuck.hopping() or player.swim.active or player.fate.active(): return false
	if not needs_clips: return true
	for name: String in CLIPS:
		if not player.has_directional_clip(name): return false
	return true

## What ends a running flight: the ground, water, a staggering blow, coming
## under ground, a body taken by something else, or the unlock gone.
func _ends() -> bool:
	var unlocks: MovementUnlocks = player.unlocks
	if unlocks==null or not unlocks.flight or not player.controls_enabled: return true
	if player.grounded() or player.swim.active or _in_water() or player.status.staggered: return true
	if player.action_locked or player.sitting or player.scripted: return true
	if player.ledge.active() or player.unstuck.hopping() or player.fate.active(): return true
	return underground.is_valid() and bool(underground.call())

## The feet touch a water surface (the ground read of this tick).
func _in_water() -> bool:
	var level: float = player.water_level
	return not is_nan(level) and player.global_position.y<=level

## The ground right under the body: its height over it and that ground's.
func _read_ground() -> void:
	var feet: Vector3 = player.global_position
	var query := PhysicsRayQueryParameters3D.create(feet,feet+Vector3.DOWN*GROUND_REACH,PlayerGlide.GROUND_MASK,[player.get_rid()])
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(query)
	ground_y = NAN if hit.is_empty() else (hit.position as Vector3).y
	height = INF if hit.is_empty() else feet.y-ground_y
