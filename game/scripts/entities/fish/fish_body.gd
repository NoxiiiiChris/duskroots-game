class_name FishBody
extends RefCounted
## A fish as data (Documentation/plan/fish-manager.md, package 3): the one
## thing the rules talk to. FishSwim, FishLeap, FishBrain, FishSchool and
## FishLook read and write it under the names they always had on the fish:
## its kind, form, body table and size, its place, velocity and facing, what
## its mind wants (wanted_*), its parts (swim, mind, look, vitals, flock) and
## the pose it shows. Plain typed fields and no property getters: a tick
## reads them by the thousand.
## What only a node has is reached through `node`, the node that stands for
## it in the tree (its Fish on the node path; the spawner that keeps it on the
## data path, where it only serves to find the world, its space, the camera,
## the footfalls and the sounds): `anchor()` is the node what moves with the
## fish hangs on (the glow light, the rest loop's sound). What it shows and how
## it moves against the walls are handed in as callables: `posed` shows a
## pose, `turned` shows a new facing, `slider` moves by the velocity. On the
## node path the fish node is its adapter: it gives the body its place before
## a tick and takes it back after. On the data path the body has a picture
## (FishPicture, which the flock draws) and a mover (FishMover) of its own and
## its keeper (FishBodies) ticks it. A blow, an aim and a flight weigh a body
## by a node's names (is_visible_in_tree, false once retired, its radius meta)
## and what they settle on gets its anchor (FishAnchor; WorldImpacts.found):
## the hit, the bar and the damage numbers hang on that (fish-manager.md package 4).

## It was defeated (its spawner takes it out of the water).
signal defeated(body: FishBody)
## It is being retired: its parts are still there, so whoever keeps it (its
## flock, the ticker, the tiers) lets go of it and its look is quiet.
signal retiring(body: FishBody)

## The node that stands for it in the tree (null once it is retired).
var node: Node3D
## What it shows on the data path (null on the node path, where its sprite
## does), its mover there (the node path's is the node's slide) and the
## maker of its anchor (invalid on the node path, where its node is).
var picture: FishPicture
var mover: FishMover
var anchoring: Callable
## Whether it is in the world (false from `retire` on).
var alive := true

## Its kind ("fish_trout"), its form (a morph of its export's forms; "": the
## first), its export's library.json and its kind's row of fish.json.
var kind := ""
var form := ""
var data: Dictionary = {}
var traits: Dictionary = {}
## Its size against its kind's (FishHabitat.SIZE_SPREAD).
var size := 1.0
## The player its body keeps clear of (the mobs it finds by their group).
var player: Node3D

## Where it is (world), how fast it moves (m/s) and which way it faces (an
## OctantFacing name).
var global_position := Vector3.ZERO
var velocity := Vector3.ZERO
var facing := "south"

## What its mind wants: the way on the ground plane (zero: none), how it
## swims (FishSwim's modes), where in its band (0 the top, 1 the bottom), and
## a height outside its band (a hunt; NAN: its band).
var wanted_way := Vector3.ZERO
var wanted_mode := FishSwim.HOVER
var wanted_depth := FishSwim.BAND_MIDDLE
var wanted_height := NAN

## Its figure as an aim reads it (CombatAim, as a node's `visual`).
var visual: FishPicture:
	get: return picture

## Its body (F2), its mind (F4; null: its wishes are set from outside, as on
## a test stage), how it is seen under water (F5) and its health (F6; null:
## unhurt, no blow finds it).
var swim: FishSwim
var mind: FishBrain
var look: FishLook
var vitals: FishVitals
## The flock that draws it (FishFlock; null: its own sprite draws it), the
## look its sprite wears (CreatureLook: FishLook reads its passes; null where
## no sprite wears one) and its health record (what a bar and a blow read).
var flock: FishFlock
var creature_look: CreatureLook
var entity: Entity
## What SimTiers reads of a subject besides: the height its bar and bubble stand
## over (m; 0: SimTiers takes DEFAULT_HEAD_M), its kind's traits (null: none),
## and its place in the tiers (SimTiers writes it; null: full rate).
var head := 0.0
var spec: CreatureSpec
var sim_tier: SimTiers.Placement

## Shows `pose` of `clip` for the facing now: (clip: String, pose: int).
var posed: Callable
## Shows the facing it has now, on the clip it holds: ().
var turned: Callable
## Moves it by its velocity against the walls and reports a collision: () ->
## bool. The mover takes the place and the velocity it has and hands them back
## (the node path's is the node's move_and_slide, SimTiers' span scaling in).
## Without one it stays where it is.
var slider: Callable

## The node that stands for it once one was asked for (`anchor`; null till
## then): what a report, an aim, a lock and its bar hold of it, the identity
## of its fight (SimTiers).
var stand_in: Node3D

## The clip a beat put on it (show_pose), without its direction.
var _clip := ""
## Whether its health shows (MobBars, from its first hit on).
var _on_bars := false

## Holds `pose` of `clip` (the beat's, not the sprite's clock).
func show_pose(clip: String, pose: int) -> void:
	_clip = clip
	if posed.is_valid(): posed.call(clip,pose)

## Shows it facing `direction` (an OctantFacing name), on the same pose.
func turn_to(direction: String) -> void:
	if direction==facing: return
	facing = direction
	if turned.is_valid(): turned.call()

## The clip shown (without its direction).
func shown_clip() -> String:
	return _clip

func beat_clip() -> String:
	return _clip

## Moves it by its velocity over its tick against the walls; true on a
## collision.
func slide() -> bool:
	return bool(slider.call()) if slider.is_valid() else false

## Its school keeps in step (SimTiers); a leap and a snap run at full rate
## (their reach counts ticks).
func sim_group() -> Object:
	return mind.school if mind!=null else null

func sim_full() -> bool:
	return swim!=null and (swim.jump!=FishSwim.Jump.NONE or swim.snapping)

## It keeps the world's beat, as a fish does: its poses step on it.
func sim_keeps_beat() -> bool:
	return true

## Gives it its health (F6), its spawn's id `fish_id`'s, measured to its body's
## half length by the blows that find it; false without its swim or without its
## export's element (it stays unhurt).
func give_vitals(fish_id: String) -> bool:
	if swim==null: return false
	vitals = FishVitals.create(fish_id,kind,str(data.get("element","")),float(data.runtime.swim.length_m),size)
	if vitals==null: return false
	entity = vitals.entity
	set_meta(ActorContact.RADIUS_META,swim.length()*0.5)
	if is_instance_valid(stand_in): stand_in.set_meta(ActorContact.RADIUS_META,swim.length()*0.5)
	return true

## A blow's hit (WorldImpacts): it loses `amount` and flees from `from` as
## from a fright, whoever dealt it; no push moves it (it swims off). Its
## health shows from its first hit on (MobBars, its bar over its back and
## the damage numbers; a fish never fights, so no bar before). Returns what
## it lost.
func take_hit(amount: float, from: Vector3, element: String = "", _push: float = 0.0, _attacker: Node = null) -> float:
	if vitals==null or not vitals.alive() or amount<=0.0 or not is_alive(): return 0.0
	if not _on_bars:
		_on_bars = true
		head = swim.back()
		MobBars.show_creature(entity,anchor(),head,Callable())
	if vitals.take(amount,element):
		defeated.emit(self)
		return amount
	if mind!=null: mind.hear(from)
	return amount

## Moves it by its velocity with its mover (the data path's slider): the span
## its tier stands for and the physics tick's delta, as Creature.slide.
func slide_with_mover() -> bool:
	var collided := mover.slide(global_position,velocity,SimTiers.span_of(self),node.get_physics_process_delta_time())
	global_position = mover.position
	velocity = mover.velocity
	return collided

## The node what moves with the fish hangs on (its glow light, its rest loop's
## sound): its own node on the node path; on the data path a Node3D its keeper
## makes at the first ask, places at its place after every tick (`follow`) and
## frees when it is retired.
func anchor() -> Node3D:
	if not anchoring.is_valid(): return node
	if not is_instance_valid(stand_in): stand_in = anchoring.call(self)
	return stand_in

## Puts its anchor where it is (a tick moved it); a fish with none needs none.
func follow() -> void:
	if is_instance_valid(stand_in) and stand_in.global_position!=global_position: stand_in.global_position = global_position

## Whether it is to be drawn: not retired, its picture not hidden and its node
## visible in the tree (the fish node itself, or the spawner that keeps it).
func is_shown() -> bool:
	return alive and is_instance_valid(node) and (picture==null or picture.visible) and node.is_visible_in_tree()

## A scan's question to a node (WorldImpacts.targets): whether it is shown.
func is_visible_in_tree() -> bool:
	return is_shown()

## Whether it is a fish still in the water: not retired and not going (its
## node queued to be freed), as FishSpawner.alive reads a fish.
func is_alive() -> bool:
	return alive and is_instance_valid(node) and not node.is_queued_for_deletion()

## It leaves the world: whoever keeps it lets go (`retiring`), it is no more
## alive, its mover and anchor are freed and every reference that could hold a
## cycle is cut (swim <-> body, mind <-> body <-> school, look <-> body, the
## beat loops' body, its picture and callables), so nothing of it outlives its
## node or its keeper.
func retire() -> void:
	if not alive: return
	retiring.emit(self)
	alive = false
	if mover!=null: mover.release()
	if is_instance_valid(stand_in): stand_in.queue_free()
	swim = null
	mind = null
	look = null
	flock = null
	creature_look = null
	picture = null
	mover = null
	stand_in = null
	node = null
	posed = Callable()
	turned = Callable()
	slider = Callable()
	anchoring = Callable()
