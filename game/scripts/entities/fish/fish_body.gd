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
## it in the tree (its Fish on the node path; a fish the manager keeps hands
## an anchor): the glow light is added to it, the rest loop is keyed and
## anchored by it, and the world, the footfalls, the sounds and the camera are
## found through it. What it shows and how it moves against the walls are its
## node's, handed in as callables: `posed` shows a pose, `turned` shows a new
## facing, `slider` moves by the velocity. The fish node is its adapter: it
## gives the body its place before a tick and takes it back after.

## The node that stands for it in the tree (null once it is retired).
var node: Node3D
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

## The clip a beat put on it (show_pose), without its direction.
var _clip := ""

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

## Whether it is a fish still in the water: not retired and not going (its
## node queued to be freed), as FishSpawner.alive reads a fish.
func is_alive() -> bool:
	return alive and is_instance_valid(node) and not node.is_queued_for_deletion()

## It leaves the world: it is no more alive and every reference that could
## hold a cycle is cut (swim <-> body, mind <-> body <-> school, look <->
## body, the beat loops' body), so nothing of it outlives its node.
func retire() -> void:
	alive = false
	swim = null
	mind = null
	look = null
	flock = null
	creature_look = null
	node = null
	posed = Callable()
	turned = Callable()
	slider = Callable()
