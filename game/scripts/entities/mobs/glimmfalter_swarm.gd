class_name GlimmfalterSwarm
extends RefCounted
## The mind of a Glimmfalter swarm (cave creature, user decisions
## 2026-10-09/10): the swarm wanders slowly from find to find (crystals,
## fungi, ore veins) and rests a while at each; approached fast or struck it
## scatters and gathers again later. Each moth is a figure of its own
## (Glimmfalter); this only says where the swarm is, what it does and where
## each moth's place in it lies. Plain data and rules, stepped once per
## physics frame by whichever of its moths ticks first.
## All values are test values (user 2026-10-10).

enum Phase {REST, WANDER, SCATTER}

## It rests this long at a find (s, min..max) and gathers this long after a scatter.
const REST_SECONDS := Vector2(8.0,15.0)
const GATHER_SECONDS := 6.0
## The swarm's middle moves at this share of a moth's wandering pace, so
## every moth keeps up (the smallest flies at 0.85 of it, and its place turns).
const PACE_SHARE := 0.7
## It has arrived this close to a find (m).
const ARRIVE_DISTANCE := 0.4
## A player faster than RUSH_SPEED (m/s) this close to a moth scatters it (m).
const RUSH_RADIUS := 4.0
const RUSH_SPEED := 3.0
## A moth's place: on a ring of this radius round the middle (m, min..max),
## turning slowly in the air (rad/s, either way).
const RING := Vector2(0.3,0.9)
const TURN_RATE := 0.5
## The moths' radii on the ring follow this step from one to the next (the golden ratio's share).
const RING_STEP := 0.618

## The finds it visits in turn (world points) and the one it is at or flies to.
var stops: Array[Vector3] = []
var stop := 0
var centre := Vector3.ZERO
var phase := Phase.REST
var timer := 0.0
var pace := 0.7
var moths: Array[Glimmfalter] = []
## Where the scare came from (a scatter flies away from it).
var scare := Vector3.ZERO
var rng := RandomNumberGenerator.new()
var _frame := -1
## How far the places have turned (rad): they turn while the swarm wanders.
var _turned := 0.0

func _init(route: Array[Vector3], seed_value: int, wander_pace: float) -> void:
	stops = route
	rng.seed = seed_value
	pace = wander_pace*PACE_SHARE
	if not stops.is_empty(): centre = stops[0]
	timer = rng.randf_range(REST_SECONDS.x,REST_SECONDS.y)

func join(moth: Glimmfalter) -> void:
	moths.append(moth)

func resting() -> bool:
	return phase==Phase.REST

func scattered() -> bool:
	return phase==Phase.SCATTER

## One physics step of the swarm (the first of its moths to tick steps it).
func tick(delta: float, frame: int, player: CharacterBody3D) -> void:
	if frame==_frame: return
	_frame = frame
	# A moth freed with its chunk is no instance any more: the parameter stays untyped.
	moths.assign(moths.filter(func(moth: Variant) -> bool: return is_instance_valid(moth) and (moth as Glimmfalter).alive()))
	if phase==Phase.WANDER: _turned += TURN_RATE*delta
	if phase!=Phase.SCATTER and _rushed(player): startle(player.global_position)
	timer -= delta
	match phase:
		Phase.REST:
			if timer<=0.0 and not stops.is_empty():
				stop = (stop+1)%stops.size()
				phase = Phase.WANDER
		Phase.WANDER:
			if stops.is_empty():
				phase = Phase.REST
				return
			var to := stops[stop]-centre
			to.y = 0.0
			centre += to.limit_length(pace*delta)
			centre.y = stops[stop].y
			if to.length()<=ARRIVE_DISTANCE:
				phase = Phase.REST
				timer = rng.randf_range(REST_SECONDS.x,REST_SECONDS.y)
		Phase.SCATTER:
			# Gathered again it flies on to the find it was at or on its way to.
			if timer<=0.0: phase = Phase.WANDER

## A moth was struck or the swarm rushed at from `from`: it scatters.
func startle(from: Vector3) -> void:
	scare = from
	phase = Phase.SCATTER
	timer = GATHER_SECONDS

## The place of the moth `index` of `count` in the swarm (a world point on the ground).
func place(index: int, count: int) -> Vector3:
	var angle := TAU*float(index)/float(maxi(1,count))+(_turned if index%2==0 else -_turned)
	var radius := lerpf(RING.x,RING.y,fmod(float(index)*RING_STEP,1.0))
	return centre+Vector3(cos(angle),0.0,sin(angle))*radius

func _rushed(player: CharacterBody3D) -> bool:
	if not is_instance_valid(player) or Vector2(player.velocity.x,player.velocity.z).length()<RUSH_SPEED: return false
	return moths.any(func(moth: Glimmfalter) -> bool:
		var to: Vector3 = moth.global_position-player.global_position
		return Vector2(to.x,to.z).length()<=RUSH_RADIUS)
