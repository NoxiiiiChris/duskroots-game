class_name ElementalWay
extends RefCounted
## An elemental's way through its chamber (split from ElementalActor,
## 2026-10-24). It floats: it glides evenly and keeps to its level (user
## 2026-10-10: water, snow and swamp do not slow it, a step or drop of
## ActorContact.STEP_MIN or more is a wall for it), never leaves its chamber
## and slides round what is solid; its whirl's contact with the ground is
## seen and heard through Footfalls. Whether the player stands in its chamber
## is asked here too. The states that move it say where and how heavily
## (ElementalActor, its arts).
##
## A boss hall's warden (A4.8 boss rooms, user 2026-10-18/25) keeps to its
## hall instead of a radius (`hall`): a player wakes it by crossing the seal
## into the hall and it lets go once nobody is inside; of the players in the
## hall (`bodies`) the nearest becomes its target, and it keeps a target
## until another stands TARGET_SWITCH_M nearer.

## The player counts as in its chamber within this height of its home (m).
const CHAMBER_RISE_M := 3.0
## Beyond its chamber by this much more it lets go of the player (m).
const LEASH_M := 1.0
## The whirl's contact with the ground: a footfall every WHIRL_STEP_M of its
## way, under the whirl's foot.
const WHIRL_STEP_M := 0.8
const WHIRL_RADIUS_M := 0.45
## How far ahead of its edge it looks for a step that is a wall for it (m).
const STEP_LOOK_M := 0.3
## Sliding round something counts as moving while it keeps this share of its way.
const MIN_SLIDE_SHARE := 0.2
## Another player becomes its target once it stands this much nearer (m).
const TARGET_SWITCH_M := 1.5

var actor: ElementalActor
## Its way since its whirl's last footfall (m).
var whirl_way := 0.0
## A boss hall's warden: whether a ground point (x, z) lies in its hall at
## least `inset` (m) inside the rim (Callable(point: Vector2, inset: float) ->
## bool; CaveLayout.in_boss), and the players who may stand there
## (Callable() -> Array of bodies). Unset: the radius round its home and the
## actor's one player.
var hall := Callable()
var bodies := Callable()

func _init(of: ElementalActor) -> void:
	actor = of

static func flat(offset: Vector3) -> Vector3:
	return Vector3(offset.x,0.0,offset.z)

## The player stands in its chamber (`leashed`: with the leash it keeps hold
## by), on its level: in a cave a player on another storey above or beside
## the chamber never wakes it (user 2026-10-16). In a boss hall: whether any
## player stands in the hall (past the seal; no leash: the seal is the line),
## the nearest of them becoming its target (`actor.player`).
func player_inside(leashed: bool) -> bool:
	if hall.is_valid(): return _pick_in_hall()
	var player := actor.player
	if not is_instance_valid(player) or absf(player.global_position.y-actor.home.y)>CHAMBER_RISE_M: return false
	return flat(player.global_position-actor.home).length()<=actor.chamber_m+(LEASH_M if leashed else 0.0)

## Whether a body stands in the hall on the warden's level.
func in_hall(body: Node3D) -> bool:
	return is_instance_valid(body) and absf(body.global_position.y-actor.home.y)<=CHAMBER_RISE_M and bool(hall.call(Vector2(body.global_position.x,body.global_position.z),0.0))

## The players in the hall, the nearest as the target (the present one kept
## unless another stands TARGET_SWITCH_M nearer); false when nobody is inside.
func _pick_in_hall() -> bool:
	var present: Array = bodies.call() if bodies.is_valid() else [actor.player]
	var at := actor.global_position
	var kept: Node3D = actor.player if in_hall(actor.player) and actor.player in present else null
	var best := kept
	for body: Variant in present:
		if not body is Node3D or not in_hall(body): continue
		var distance := flat((body as Node3D).global_position-at).length()
		var bar := INF if best==null else flat(best.global_position-at).length()-(TARGET_SWITCH_M if best==kept else 0.0)
		if distance<bar: best = body
	if best!=null: actor.player = best as CharacterBody3D
	return best!=null

## How many players stand in its hall (without one: whether the player stands
## in its chamber), for the health it assembles with (WardenEncounter); the
## target is left as it is.
func occupants() -> int:
	if not hall.is_valid(): return int(player_inside(false))
	var count := 0
	for body: Variant in (bodies.call() if bodies.is_valid() else [actor.player]):
		if body is Node3D and in_hall(body): count += 1
	return count

## Moves it along the ground on its level and inside its chamber; false when
## a step, the chamber's edge or something solid stopped it (`slides`: it
## slides round what is solid first). Its whirl's foot
## is seen and heard along the way.
func move(motion: Vector3, weight: float, slides: bool = true) -> bool:
	# A slow or a stagger it took from a spell (ActorContact.status_pace).
	motion *= actor.contact.status_pace()
	var before := actor.global_position
	var along := motion.normalized()
	var looked := before+along*(actor.body_radius()+STEP_LOOK_M)
	if absf(actor.contact.ground_y(looked.x,looked.z)-before.y)>=ActorContact.STEP_MIN: return false
	var next := before+motion
	if not _keeps_inside(before,next): return false
	var stopped := actor.move_and_collide(motion)
	# Gliding, it slides round what stands in its way (a pillar); a rush ends there.
	if stopped!=null and slides: actor.move_and_collide(stopped.get_remainder().slide(stopped.get_normal()))
	whirl_way += flat(actor.global_position-before).length()
	if whirl_way>=WHIRL_STEP_M:
		whirl_way = 0.0
		footfall(weight,along)
	return stopped==null or (slides and flat(actor.global_position-before).length()>motion.length()*MIN_SLIDE_SHARE)

## Whether a step from `before` to `next` keeps it inside its chamber (its
## body inside the radius, or inside the hall's rim): a step back inward is
## always allowed.
func _keeps_inside(before: Vector3, next: Vector3) -> bool:
	if hall.is_valid(): return hall_step(hall,Vector2(before.x,before.z),Vector2(next.x,next.z),Vector2(actor.home.x,actor.home.z),actor.body_radius())
	var outward := flat(next-actor.home).length()>flat(before-actor.home).length()
	return not outward or flat(next-actor.home).length()<=actor.chamber_m-actor.body_radius()

## Whether a body of `radius` may step from `before` to `next` in a hall
## (`in_hall`: ElementalWay.hall): from inside its rim only to inside it (the
## rim's lobes make a step nearer home no proof of staying in); from outside
## (pushed out, spawned there) any step that brings it nearer `home`.
static func hall_step(in_hall: Callable, before: Vector2, next: Vector2, home: Vector2, radius: float) -> bool:
	if bool(in_hall.call(before,radius)): return bool(in_hall.call(next,radius))
	return next.distance_to(home)<before.distance_to(home)

func footfall(weight: float, heading: Vector3 = Vector3.ZERO) -> void:
	var footfalls := Footfalls.of(actor)
	# Dust, cover and tremor only: its own sounds are heard, not the ground's step sound.
	if footfalls!=null: footfalls.land(actor.global_position,weight,WHIRL_RADIUS_M,heading,0.0,1.0,null,true)

## The ground below (x, z) from `from_y` down (MobFooting), past its own body.
func probe(x: float, z: float, from_y: float) -> Dictionary:
	return MobFooting.probe(actor.get_world_3d().direct_space_state,x,z,from_y,[actor.get_rid()]) if actor.is_inside_tree() else {}
