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

var actor: ElementalActor
## Its way since its whirl's last footfall (m).
var whirl_way := 0.0

func _init(of: ElementalActor) -> void:
	actor = of

static func flat(offset: Vector3) -> Vector3:
	return Vector3(offset.x,0.0,offset.z)

## The player stands in its chamber (`leashed`: with the leash it keeps hold
## by), on its level: in a cave a player on another storey above or beside
## the chamber never wakes it (user 2026-10-16).
func player_inside(leashed: bool) -> bool:
	var player := actor.player
	if not is_instance_valid(player) or absf(player.global_position.y-actor.home.y)>CHAMBER_RISE_M: return false
	return flat(player.global_position-actor.home).length()<=actor.chamber_m+(LEASH_M if leashed else 0.0)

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
	if flat(next-actor.home).length()>actor.chamber_m-actor.body_radius() and flat(next-actor.home).length()>flat(before-actor.home).length(): return false
	var stopped := actor.move_and_collide(motion)
	# Gliding, it slides round what stands in its way (a pillar); a rush ends there.
	if stopped!=null and slides: actor.move_and_collide(stopped.get_remainder().slide(stopped.get_normal()))
	whirl_way += flat(actor.global_position-before).length()
	if whirl_way>=WHIRL_STEP_M:
		whirl_way = 0.0
		footfall(weight,along)
	return stopped==null or (slides and flat(actor.global_position-before).length()>motion.length()*MIN_SLIDE_SHARE)

func footfall(weight: float, heading: Vector3 = Vector3.ZERO) -> void:
	var footfalls := Footfalls.of(actor)
	# Dust, cover and tremor only: its own sounds are heard, not the ground's step sound.
	if footfalls!=null: footfalls.land(actor.global_position,weight,WHIRL_RADIUS_M,heading,0.0,1.0,null,true)

## The ground below (x, z) from `from_y` down (MobFooting), past its own body.
func probe(x: float, z: float, from_y: float) -> Dictionary:
	return MobFooting.probe(actor.get_world_3d().direct_space_state,x,z,from_y,[actor.get_rid()]) if actor.is_inside_tree() else {}
