class_name Glimmfalter
extends FragmentMob
## Glimmfalter (cave creature, user decisions 2026-10-09/10,
## Documentation/domains/entities/cave-creatures-brief.md): a dark moth whose
## wing patches, antenna tips and eyes glow in the element of its cave's rift
## (the creature glow shader tints its glow band). One moth of a swarm
## (GlimmfalterSwarm says where the swarm is and what it does): it sits with a
## slow wing beat while the swarm rests, takes off, flutters at its place in
## the swarm, lands, and scatters fast when the swarm is startled. Peaceful,
## and vulnerable: struck it falls and leaves a little glow dust.
## It flies like the Eisschnepfe (FragmentFlight): the body flies on smoothly,
## the wing poses change at the 100 ms beat. All values are test values.

const DATA_ROOT := "res://assets/runtime/creatures/glimmfalter/v1/"
const KIND := "glimmfalter"
const PIXEL_SIZE := 0.0079
const BODY_RADIUS := 0.1
const BODY_HEIGHT := 0.25
const CONTACT_SHADOW_SIZE := Vector2(0.28,0.14)
const PUSH_RADIUS := 0.12
## character.json bands.glow.
const GLOW_COLOUR := Vector3(250.0,236.0,190.0)
const GLOW_STRENGTH := 1.4
const FOOTFALL_WEIGHT := 0.05
const MAX_HEALTH := 8.0
## Its ways of flying (library.json runtime.flight.modes).
const FLUTTER := "flutter"
const GLIDE := "glide"
const SCATTER := "scatter"
## It flies this high (m; below FragmentMob.FLIGHT_CLEARANCE, so a blow
## reaches it), bobbing by BOB (m) every BOB_SECONDS, and climbs and sinks at
## CLIMB_SPEED (m/s). Sinking more than GLIDE_DROP (m) it glides.
const CRUISE_ALTITUDE := 0.7
const BOB := 0.12
const BOB_SECONDS := 2.4
## Each moth bobs this share of a cycle after the one before it.
const BOB_OFFSET := 0.37
const CLIMB_SPEED := 0.9
const GLIDE_DROP := 0.06
## At its place it hovers within this distance (m); it lands this close to it.
const HOLD_DISTANCE := 0.12
const LAND_DISTANCE := 0.2
## Scattered it flees this long (s), then mills about at its wandering pace.
const FLEE_SECONDS := 2.0
## Fleeing, each moth strays up to this angle to either side of the way off (rad).
const FLEE_STRAY := PI*0.4
const FALL_SPEED := 2.5
## Once the swarm sets out, a sitting moth rises with this chance per physics step.
const RISE_CHANCE := 0.12
## The glow dust a fallen moth leaves (PixelParticles preset and scale).
const DUST := "sparkle"
const DUST_SCALE := 0.6

## Its swarm and its number in it, set by the spawner before it enters the tree.
var swarm: GlimmfalterSwarm
var index := 0
var flight: FragmentFlight
var flee_way := Vector3.ZERO
var _dusted := false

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
	flinch_resume = {"sit":"takeoff","land":"takeoff","takeoff":"flee","fly":"flee"}
	reactions = {"flee":"sweat"}

## It flies only by its flight table: without it in its export it fails closed.
func _ready() -> void:
	super._ready()
	if data.is_empty(): return
	var runtime: Dictionary = data.get("runtime",{})
	if not FragmentFlight.planned(data) or swarm==null or not runtime.has("rest_clip") or not runtime.get("pace_mps") is Dictionary:
		push_warning("Glimmfalter: no flight table, rest clip or paces in %s, or no swarm" % data_root)
		set_physics_process(false)
		return
	flight = FragmentFlight.new(self)

func _first_state() -> String:
	return "sit"

func _after_recoil() -> String:
	return "flee"

## Struck by anyone, its swarm scatters.
func take_hit(amount: float, from: Vector3, element: String = "", push: float = 0.0, attacker: Node = null) -> float:
	var dealt := super.take_hit(amount,from,element,push,attacker)
	if dealt>0.0 and swarm!=null: swarm.startle(from)
	return dealt

## Its swarm keeps in step (SimTiers: one tier and slot for every moth).
func sim_group() -> Object:
	return swarm

## The swarm steps only in a tick its tier gives, by that tick's delta:
## frozen it stands still with its moths (Codex 2026-10-26); the base asks
## the tiers again and gets the same answer in this physics frame.
func _physics_process(delta: float) -> void:
	var tick := SimTiers.step(self,delta)
	if tick>0.0 and swarm!=null and alive(): swarm.tick(tick,Engine.get_physics_frames(),player)
	super._physics_process(delta)

## Its pace in a way of flying (library.json runtime.pace_mps; m/s).
func _pace(mode: String) -> float:
	return float(data.runtime.pace_mps.get(mode,0.0))*size_factor

func _place() -> Vector3:
	return swarm.place(index,swarm.moths.size())

## One step in the air: the body flies on along `way` at `speed`, the wings
## beat in `mode`, the height eases to `height`.
func _fly(delta: float, mode: String, way: Vector3, speed: float, height: float) -> void:
	altitude = move_toward(altitude,height,CLIMB_SPEED*delta)
	drive(way,speed if not way.is_zero_approx() else 0.0,delta,ACCELERATION,false,false)
	flight.fly(delta,mode,way)

## --- at rest ---

func _enter_sit() -> void:
	altitude = 0.0
	if flight!=null: flight.halt()
	play_loop(str(data.runtime.rest_clip))

func _tick_sit(delta: float) -> void:
	drive(Vector3.ZERO,0.0,delta,ACCELERATION,false,false)
	# The swarm sets out or scatters: the moths rise one after another.
	if not swarm.resting() and roll()<RISE_CHANCE: set_state("takeoff")

func _enter_takeoff() -> void:
	play_once("takeoff")

func _tick_takeoff(delta: float) -> void:
	drive(Vector3.ZERO,0.0,delta,ACCELERATION,false,false)
	altitude = move_toward(altitude,CRUISE_ALTITUDE,CLIMB_SPEED*delta)
	if clip_done("takeoff"): set_state("flee" if swarm.scattered() else "fly")

## --- in the swarm ---

func _tick_fly(delta: float) -> void:
	if swarm.scattered():
		set_state("flee")
		return
	var to := way_to(_place())
	if swarm.resting() and to.length()<=LAND_DISTANCE:
		set_state("land")
		return
	var height := CRUISE_ALTITUDE+sin((state_time/BOB_SECONDS+float(index)*BOB_OFFSET)*TAU)*BOB
	var sinking := altitude-height>GLIDE_DROP
	_fly(delta,GLIDE if sinking else FLUTTER,to if to.length()>HOLD_DISTANCE else Vector3.ZERO,_pace(FLUTTER),height)

func _enter_land() -> void:
	flight.halt()
	play_once("land")

func _tick_land(delta: float) -> void:
	drive(Vector3.ZERO,0.0,delta,ACCELERATION,false,false)
	var touch := event_ms("touch_ms")
	altitude = move_toward(altitude,0.0,CRUISE_ALTITUDE/maxf(0.05,touch/1000.0)*delta)
	if clip_done("land"): set_state("sit")

## --- scattered ---

## It flees from the scare, each moth a little to its own side.
func _enter_flee() -> void:
	var from := way_to(swarm.scare)
	var turn := lerpf(-FLEE_STRAY,FLEE_STRAY,roll())
	flee_way = (-from.normalized() if from.length_squared()>0.0001 else Vector3.FORWARD).rotated(Vector3.UP,turn)

func _tick_flee(delta: float) -> void:
	if not swarm.scattered():
		set_state("fly")
		return
	if state_time<FLEE_SECONDS: _fly(delta,SCATTER,flee_way,_pace(SCATTER),CRUISE_ALTITUDE)
	else: _fly(delta,FLUTTER,Vector3.ZERO,0.0,CRUISE_ALTITUDE)

## --- struck down ---

## It falls while the death clip plays and leaves its glow dust where it lies.
func _tick_dead(delta: float) -> void:
	altitude = move_toward(altitude,0.0,FALL_SPEED*delta)
	if not _dusted and clip_ms>=float(data.get("events",{}).get("death",{}).get("dust_ms",0.0)):
		_dusted = true
		var footfalls := Footfalls.of(self)
		var tint: Color = Entity.ELEMENT_TINTS.get(entity.primary_element,Color.WHITE)
		if footfalls!=null and footfalls.particles!=null:
			footfalls.particles.emit(DUST,global_position,[tint,tint.lightened(0.4)],DUST_SCALE)
	super._tick_dead(delta)
