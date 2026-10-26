class_name SimTiers
extends Node
## How often the world's creatures are simulated by how far they are (world
## actors' performance, user 2026-10-26, after the Minecraft pattern;
## Documentation/plan/performance.md): NEAR within NEAR_M of the nearest
## player at full rate; MIDDLE up to MIDDLE_M the whole tick every
## MIDDLE_EVERY physics ticks, each creature in a slot of its own (no tick
## carries them all), with a delta that long, its picture eased each frame
## between where its last tick began and ended (its poses stay stepped on the
## beat); FROZEN beyond: loaded and shown, not simulated. At full rate
## whatever the distance: who fights a player (its kind tells MobBars, or it
## took a blow within MobBars.HIT_SECONDS), a boss (CreatureSpec.role), a
## player's companion, whatever is on screen and whatever its kind wants at
## full rate now (Creature.sim_full: a fish's leap). The members of one group
## (Creature.sim_group: a fish school, a moth swarm) take the tier of the
## most active of them and one slot, so they keep in step.
##
## A creature asks at the top of its tick (step). Fail-safe: one this node
## has not placed in this tick, one in a world without it, and every one in a
## headless run (the tests; a server until A5 gives every player its sim
## distance) runs at full rate. The global physics rate stays 60 Hz; the
## player, projectiles and blows are no creatures and are never tiered.
## Scheduling only: what a creature does in its tick is its own.

enum Tier {NEAR,MIDDLE,FROZEN}

const GROUP := &"sim_tiered"
const NODE_NAME := "SimTiers"
## The radii on the ground (m, user 2026-10-26: near the picture at the
## default zoom with its corners, middle to three chunks), the way past a
## radius a creature must come to change its tier back (no flapping at the
## line), and every how many physics ticks a middle one ticks (user: 3).
const NEAR_M := 24.0
const MIDDLE_M := 48.0
const HYSTERESIS_M := 1.0
const MIDDLE_EVERY := 3
## On screen: its feet or its head inside the picture grown by this share of
## the picture's height (a sprite is wider than its body); its head this high
## when its kind names none (m).
const SCREEN_MARGIN := 0.1
const DEFAULT_HEAD_M := 1.0
## A picture's offset left when a creature comes back to full rate fades
## with this time constant (s): no jump.
const EASE_OUT_S := 0.05
## Below this (m) an offset is gone.
const OFFSET_EPS := 0.001
## The developer switch that leaves the tiers out (a reading's comparison).
const OFF_SWITCH := "--no-sim-tiers"
## It places every creature before any of them ticks (their priority is 0).
const PRIORITY := -1000

## Whether creatures are tiered at all: never in a headless run nor with
## the developer switch (a test turns it on for its own checks).
static var enabled := DisplayServer.get_name()!="headless" and not (OFF_SWITCH in OS.get_cmdline_user_args())

## Where the players stand whose distance sets the tiers (a host's every
## player; none: everything at full rate).
var viewers: Callable = func() -> Array: return []
## Creature instance id -> its Placement.
var _placed := {}
## Group instance id -> its slot; the next slot handed out.
var _group_slots := {}
var _next_slot := 0

## A creature's place in the tiers, renewed every physics tick.
class Placement extends RefCounted:
	var tier := Tier.NEAR
	var slot := 0
	## The physics frame it was placed in and the one its last tick ran in,
	## that tick's span (physics ticks) and where the tick began.
	var placed := -1
	var ticked := -1
	var span := 1
	var from := Vector3.ZERO
	## Its picture's offset now and the picture's own x and z beneath it.
	var offset := Vector3.ZERO
	var base := Vector2.ZERO
	var based := false

static func create(owner_viewers: Callable) -> SimTiers:
	var tiers := SimTiers.new()
	tiers.name = NODE_NAME
	tiers.viewers = owner_viewers
	tiers.process_physics_priority = PRIORITY
	return tiers

## `body` is tiered from now (ActorContact.enter: every creature comes into
## the world there); anything not a Creature is not.
static func join(body: Node) -> void:
	if body is Creature: body.add_to_group(GROUP)

## The delta `creature` ticks with now (call it at the top of its tick, and
## its parts with their own tick, a slime's brain, with their creature):
## `delta` at full rate, MIDDLE_EVERY of them in its slot (the ticks since
## its last, at most that many), 0 when it does not tick this physics frame.
## A creature not placed in this frame ticks at full rate.
static func step(creature: Creature, delta: float) -> float:
	var placed: Placement = creature.sim_tier
	var frame := Engine.get_physics_frames()
	if placed==null or placed.placed!=frame or placed.tier==Tier.NEAR:
		if placed!=null:
			placed.ticked = frame
			placed.span = 1
		return delta
	if placed.tier==Tier.FROZEN: return 0.0
	if placed.ticked==frame: return delta*float(placed.span)
	if (frame+placed.slot)%MIDDLE_EVERY!=0: return 0.0
	placed.span = clampi(frame-placed.ticked,1,MIDDLE_EVERY)
	placed.ticked = frame
	placed.from = creature.global_position
	return delta*float(placed.span)

## The physics ticks `creature`'s current tick stands for (1 at full rate).
static func span_of(creature: Creature) -> int:
	var placed: Placement = creature.sim_tier
	return placed.span if placed!=null and placed.ticked==Engine.get_physics_frames() else 1

func _physics_process(_delta: float) -> void:
	if not enabled:
		if not _placed.is_empty(): _release_all()
		return
	var frame := Engine.get_physics_frames()
	var players: Array = viewers.call()
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	var bars := MobBars.of(self)
	var fighting := bars.engaged() if bars!=null else {}
	# Each creature's own tier, then its group's: the most active member's.
	var own := {}
	var groups := {}
	for node: Node in get_tree().get_nodes_in_group(GROUP):
		var creature := node as Creature
		if creature==null or not creature.is_inside_tree() or creature.is_queued_for_deletion(): continue
		var id := creature.get_instance_id()
		var placed: Placement = _placed.get(id)
		if placed==null:
			placed = Placement.new()
			placed.slot = _take_slot()
			placed.ticked = frame-1
			_placed[id] = placed
			creature.sim_tier = placed
		var tier := _tier_of(creature,placed.tier,players,camera,fighting)
		own[id] = [creature,tier]
		var group := creature.sim_group()
		if group!=null:
			var key := group.get_instance_id()
			groups[key] = mini(int(groups.get(key,Tier.FROZEN)),tier)
	for id: int in _placed.keys():
		if not own.has(id):
			_placed.erase(id)
			continue
		var creature: Creature = own[id][0]
		var placed: Placement = _placed[id]
		var tier: int = own[id][1]
		var group := creature.sim_group()
		if group!=null:
			tier = groups[group.get_instance_id()]
			placed.slot = _group_slot(group.get_instance_id())
		if tier==Tier.MIDDLE and placed.tier!=Tier.MIDDLE: placed.from = creature.global_position
		placed.tier = tier
		placed.placed = frame
	for key: int in _group_slots.keys():
		if not groups.has(key): _group_slots.erase(key)

## Each frame: a middle creature's picture between where its last tick began
## and where it stands, a picture's offset left fading out.
func _process(delta: float) -> void:
	if _placed.is_empty(): return
	var frame := Engine.get_physics_frames()
	var fraction := Engine.get_physics_interpolation_fraction()
	for id: int in _placed:
		var placed: Placement = _placed[id]
		var creature := instance_from_id(id) as Creature
		if creature==null or not is_instance_valid(creature): continue
		if placed.tier==Tier.MIDDLE:
			var share := clampf((float(frame-placed.ticked)+fraction)/float(MIDDLE_EVERY),0.0,1.0)
			placed.offset = (placed.from-creature.global_position)*(1.0-share)
		elif placed.offset!=Vector3.ZERO:
			placed.offset = placed.offset*exp(-delta/EASE_OUT_S)
			if placed.offset.length()<OFFSET_EPS: placed.offset = Vector3.ZERO
		_show(creature,placed)

## The tier `creature` (now in `was`) takes by itself.
func _tier_of(creature: Creature, was: int, players: Array, camera: Camera3D, fighting: Dictionary) -> int:
	if players.is_empty() or full_rate(creature,fighting): return Tier.NEAR
	if camera!=null and on_screen(camera,creature.global_position,creature.head if creature.head>0.0 else DEFAULT_HEAD_M): return Tier.NEAR
	var at := creature.global_position
	var nearest := INF
	for player: Vector3 in players: nearest = minf(nearest,Vector2(at.x-player.x,at.z-player.z).length())
	if nearest<=NEAR_M+(HYSTERESIS_M if was==Tier.NEAR else 0.0): return Tier.NEAR
	if nearest<=MIDDLE_M+(HYSTERESIS_M if was!=Tier.FROZEN else 0.0): return Tier.MIDDLE
	return Tier.FROZEN

## Whether `creature` runs at full rate whatever its distance: it fights a
## player (`fighting`: MobBars.engaged), it is a boss, a player's companion,
## or its kind wants it now.
static func full_rate(creature: Creature, fighting: Dictionary) -> bool:
	if fighting.has(creature) or creature.sim_full(): return true
	if creature.spec!=null and creature.spec.role==CreatureSpec.ROLE_BOSS: return true
	return creature.entity!=null and creature.entity.faction_id==EnduringVitals.COMPANION

## Whether a body at `at` with its head `head` m up shows in `camera`'s
## picture (grown by SCREEN_MARGIN).
static func on_screen(camera: Camera3D, at: Vector3, head: float) -> bool:
	var picture := camera.get_viewport().get_visible_rect()
	picture = picture.grow(picture.size.y*SCREEN_MARGIN)
	for point: Vector3 in [at,at+Vector3.UP*head]:
		if not camera.is_position_behind(point) and picture.has_point(camera.unproject_position(point)): return true
	return false

func _take_slot() -> int:
	_next_slot = (_next_slot+1)%MIDDLE_EVERY
	return _next_slot

func _group_slot(key: int) -> int:
	if not _group_slots.has(key): _group_slots[key] = _take_slot()
	return _group_slots[key]

## Offsets `creature`'s picture (and its contact shadow) by its placement's
## offset on the ground; its picture's height is its look's.
func _show(creature: Creature, placed: Placement) -> void:
	var picture := creature.picture()
	if picture==null: return
	if not placed.based:
		if placed.offset==Vector3.ZERO: return
		placed.base = Vector2(picture.position.x,picture.position.z)
		placed.based = true
	picture.position.x = placed.base.x+placed.offset.x
	picture.position.z = placed.base.y+placed.offset.z
	var shadow := creature.creature_look.contact_shadow if creature.creature_look!=null else null
	if is_instance_valid(shadow):
		shadow.position.x = placed.offset.x
		shadow.position.z = placed.offset.z
	if placed.offset==Vector3.ZERO: placed.based = false

## Every creature back at full rate, its picture where its body stands.
func _release_all() -> void:
	for id: int in _placed:
		var creature := instance_from_id(id) as Creature
		if creature==null or not is_instance_valid(creature): continue
		var placed: Placement = _placed[id]
		placed.offset = Vector3.ZERO
		_show(creature,placed)
		creature.sim_tier = null
	_placed.clear()
	_group_slots.clear()

func _exit_tree() -> void:
	_release_all()
