class_name ElementalArtsFlame
extends ElementalArts
## Flame's two attacks (user 2026-10-09/10; the Flammenwaechter / Flame Warden).
## Ember rain (far): it flings fire up and embers come down on marked spots,
## one where the player stands and the others scattered round them; each
## leaves a slag puddle. Fire trail (near): it circles the player once and its
## whirl draws a ring of burning ground round them. Every blow of its own
## sets the player alight.

## Ember rain: how many embers by phase, how far round the player they
## scatter (m), how far two marked spots keep apart (m), the delay between
## two (s).
const EMBERS := {1:5,2:7}
const EMBER_SCATTER_M := 3.0
const EMBER_APART_M := 1.2
const EMBER_DELAY_S := 0.15
const EMBER_TRIES := 8
## Fire trail: the ring's radius round where the player stood (m), its pace
## (m/s), how fast it leaves for the ring (m/s outward), a stretch of fire
## every TRAIL_GAP_M of its way, and how far past a full turn it runs so the
## ring is closed (radians).
const TRAIL_RADIUS_M := 3.0
const TRAIL_SPEED := 6.0
const TRAIL_OUT_SPEED := 4.0
const TRAIL_GAP_M := 0.8
const TRAIL_OVERLAP := 0.3
const TRAIL_WEIGHT := 2.0
## Held up this long (s: a pillar it cannot slide round, its chamber's edge) it breaks the circle off.
const TRAIL_STUCK_S := 0.4
## Something in its way (a pillar): it gives way toward the ring's middle for this long (s) and passes it on the inside.
const TRAIL_DODGE_S := 0.35
## Every blow of its own sets alight (user 2026-10-10: the lava's afterburn).
const BURN_SECONDS := 3.0
const BURN_DPS := 4.0
## Its ground effects (game/data/effects): an ember, a stretch of the ring.
const EMBER_EFFECT := "elemental_ember"
const GROUND_FIRE_EFFECT := "elemental_ground_fire"

## The embers still to come: how many, the timer, the spots marked so far.
var embers_left := 0
var ember_wait := 0.0
var _marked: Array[Vector3] = []
## The fire trail: the ring's middle, the angle run so far, the way since the
## last stretch of fire and the ring it lays (its stretches burn one body once).
var trail_centre := Vector3.ZERO
var trail_turned := 0.0
var _trail_way := 0.0
var _stuck := 0.0
var _dodge := 0.0
var _ring := GroundEffectGroup.new()

func near() -> String:
	return "trail"

func far() -> String:
	return "ember_rain"

func plain() -> Array:
	return ["ember_rain"]

func led() -> Array:
	return ["trail"]

func two_handed() -> Array:
	return ["ember_rain"]

func blow_effects() -> Array:
	return [{"id":"burn","duration":BURN_SECONDS,"magnitude":BURN_DPS}]

func step(delta: float) -> void:
	if embers_left<=0: return
	ember_wait -= delta
	while embers_left>0 and ember_wait<=0.0:
		ember_wait += EMBER_DELAY_S
		_next_ember()

func on_pose(attack: String, plain_clip: String, pose: int) -> void:
	if attack=="ember_rain" and pose==int(actor.data.phases[plain_clip].fling[0]):
		embers_left = int(EMBERS[actor.phase])
		ember_wait = 0.0
		_marked = []

func stop() -> void:
	embers_left = 0

## The next marked spot: the first where the player stands, the others
## scattered round them and apart from each other.
func _next_ember() -> void:
	embers_left -= 1
	var at := actor.target_point()
	if not _marked.is_empty():
		for attempt in range(EMBER_TRIES):
			var offset := Vector3.RIGHT.rotated(Vector3.UP,fight.random.randf()*TAU)*sqrt(fight.random.randf())*EMBER_SCATTER_M
			at = actor.target_point()+offset
			if _marked.all(func(spot: Vector3) -> bool: return Vector2(spot.x-at.x,spot.z-at.z).length()>=EMBER_APART_M): break
	at.y = actor.contact.ground_y(at.x,at.z)
	_marked.append(at)
	GroundEffect.leave(actor,EMBER_EFFECT,at)

# --- the fire trail ----------------------------------------------------------------

func enter(_attack: String) -> void:
	fight.began("trail")
	actor.play("trail_start")
	actor.sound("trail_start",actor.global_position)

func end(_attack: String) -> void:
	match actor.plain():
		"trail_start":
			trail_centre = actor.target_point()
			trail_turned = 0.0
			_trail_way = TRAIL_GAP_M
			_stuck = 0.0
			_dodge = 0.0
			_ring = GroundEffectGroup.new(group_id("trail"))
			actor.play("trail")
		_:
			actor.attack_over()

## It circles the ring's middle with it on its left, leaving for the ring's
## radius first; it passes a pillar on the inside, and what holds it up for
## good (a step) ends the run.
func tick(_attack: String, delta: float) -> void:
	if actor.plain()!="trail": return
	var out := actor.global_position-trail_centre
	out.y = 0.0
	if out.length_squared()<=0.0001: out = -actor.ahead()
	var along := Vector3.UP.cross(out.normalized())
	_dodge = maxf(0.0,_dodge-delta)
	var outward := (-1.0 if _dodge>0.0 else clampf(TRAIL_RADIUS_M-out.length(),-1.0,1.0))*TRAIL_OUT_SPEED
	var motion := (along*TRAIL_SPEED+out.normalized()*outward)*delta
	var before := actor.global_position
	var free := actor.way.move(motion,TRAIL_WEIGHT)
	var gone := actor.global_position-before
	gone.y = 0.0
	actor.facing = OctantFacing.from_world(along,actor.facing)
	trail_turned += gone.length()/maxf(out.length(),0.5)
	_trail_way += gone.length()
	if _trail_way>=TRAIL_GAP_M:
		_trail_way = 0.0
		var ground := Vector3(before.x,actor.contact.ground_y(before.x,before.z),before.z)
		# The ring's first stretch starts one gap back along its way.
		GroundEffect.leave(actor,GROUND_FIRE_EFFECT,ground,{GroundEffect.GROUP:_ring,GroundEffect.FROM:ground-along.normalized()*TRAIL_GAP_M})
	_stuck = 0.0 if free else _stuck+delta
	if not free: _dodge = TRAIL_DODGE_S
	if _stuck>=TRAIL_STUCK_S or trail_turned>=TAU+TRAIL_OVERLAP: actor.play("trail_stop")

func as_data() -> Dictionary:
	return {"embers_left":embers_left,"ember_wait":ember_wait,"trail_centre":[trail_centre.x,trail_centre.y,trail_centre.z],
		"trail_turned":trail_turned,"marked":_marked.map(func(spot: Vector3) -> Array: return ElementalState.vector(spot)),
		"trail_way":_trail_way,"stuck":_stuck,"dodge":_dodge}

func valid_data(saved: Variant) -> bool:
	if not saved is Dictionary: return false
	var fire: Dictionary = saved
	if not ElementalState.whole(fire.get("embers_left"),0,int(EMBERS[2])) or not ElementalState.is_point(fire.get("trail_centre")): return false
	if not fire.get("marked") is Array or (fire.marked as Array).size()>int(EMBERS[2]) or not (fire.marked as Array).all(func(spot: Variant) -> bool: return ElementalState.is_point(spot)): return false
	for key: String in ["ember_wait","trail_turned","trail_way","stuck","dodge"]:
		if not ElementalState.number(fire.get(key)): return false
	return true

func restore(saved: Dictionary) -> void:
	embers_left = int(saved.embers_left)
	ember_wait = float(saved.ember_wait)
	_marked.clear()
	for spot: Variant in saved.marked: _marked.append(ElementalState.point(spot))
	trail_centre = ElementalState.point(saved.trail_centre)
	trail_turned = float(saved.trail_turned)
	_trail_way = float(saved.trail_way)
	_stuck = float(saved.stuck)
	_dodge = float(saved.dodge)
