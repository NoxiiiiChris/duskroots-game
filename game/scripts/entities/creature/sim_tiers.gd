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
## full rate now (Creature.sim_full: a fish's leap); a fish past BEAT_NEAR_M
## ticks at the middle rate on screen too. The members of one group
## (Creature.sim_group: a fish school, a moth swarm) take the tier of the
## most active of them and one slot, so they keep in step.
## A subject is a Creature node (it joins by its group) or a data subject (a
## FishBody: no node, kept by its manager, joined with `join_data`): both are
## duck-typed, a data subject has the same members and `alive` and `stand_in`
## (the node that stands for it, which MobBars keys its fight by) besides. What
## only a node has (its physics interpolation, its picture's offset) is done
## for nodes alone; a data subject gets the same Placement (from, ticked,
## span, tier) and its drawer eases its picture itself (FishFlock).
##
## A creature asks at the top of its tick (step). Fail-safe: one this node
## has not placed in this tick, one in a world without it, and every one in a
## headless run (the tests; a server until A5 gives every player its sim
## distance) runs at full rate. The global physics rate is 30 Hz (user
## 2026-10-27, PhysicsRate); the player, projectiles and blows are no
## creatures and are never tiered.
## Scheduling only: what a creature does in its tick is its own.

enum Tier {NEAR,MIDDLE,FROZEN}

const GROUP := &"sim_tiered"
## The group of this node itself, so any node of the world finds it (of).
const NODE_GROUP := &"sim_tiers"
const NODE_NAME := "SimTiers"
## The radii on the ground (m, user 2026-10-26: near the picture at the
## default zoom with its corners, middle to three chunks), the way past a
## radius a creature must come to change its tier back (no flapping at the
## line), and every how many physics ticks a middle one ticks (user: 3;
## 2026-10-27 at 30 Hz still 3: every 100 ms, the world's beat).
const NEAR_M := 24.0
const MIDDLE_M := 48.0
const HYSTERESIS_M := 1.0
const MIDDLE_EVERY := 3
## A creature is placed anew every DECIDE_EVERY physics ticks in its slot
## (a group's members together in the group's), its placement holding until
## then: at full rate at the latest DECIDE_EVERY ticks after its reason
## (on screen, a fight). Placing every creature every tick cost more than a
## fish's evading (user 2026-10-26, measured at a lake with 141 fish).
const DECIDE_EVERY := 3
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
## A kind that keeps the world's beat (Creature.sim_keeps_beat: a fish,
## whose poses step on the beat anyway) ticks at the middle rate past
## BEAT_NEAR_M from the nearest player, on screen and off it up to
## MIDDLE_M; nearer, and whatever runs at full rate (a fish's leap and
## snap), as before (user 2026-10-29: on screen after a reading at the lake
## world, 120 fish, three bench pairs: fish ticks a physics tick 73 to 81 ->
## 41 to 50, the fish's scripts a tick 0.59 to 0.79 of before by the
## yardstick; off screen too, the same day). The developer switch leaves it
## out.
const BEAT_OFF_SWITCH := "--no-fish-beat"
const BEAT_NEAR_M := 8.0
## It places every creature before any of them ticks (their priority is 0).
const PRIORITY := -1000

## Whether creatures are tiered at all: never in a headless run nor with
## the developer switch (a test turns it on for its own checks).
static var enabled := DisplayServer.get_name()!="headless" and not (OFF_SWITCH in OS.get_cmdline_user_args())
## Whether a beat-keeping kind ticks at the middle rate past BEAT_NEAR_M (BEAT_OFF_SWITCH).
static var keep_beat := not (BEAT_OFF_SWITCH in OS.get_cmdline_user_args())

## Where the players stand whose distance sets the tiers (a host's every
## player; none: everything at full rate).
var viewers: Callable = func() -> Array: return []
## Subject instance id -> its Placement; the ids of creature nodes whose
## picture is eased or its offset still fading (_process looks at those alone).
var _placed := {}
var _moving := {}
## Instance id -> the data subjects joined (join_data) and not yet left or
## retired. The registry holds the subject; a node is never in it.
var _data := {}
## Group instance id -> its slot and its members placed; the next slot handed out.
var _group_slots := {}
var _group_members := {}
var _next_slot := 0

## A subject's place in the tiers, renewed every DECIDE_EVERY physics ticks.
class Placement extends RefCounted:
	var tier := Tier.NEAR
	var slot := 0
	## Its group's instance id (0: none) and whether it has its slot.
	var group := 0
	var slotted := false
	## The physics frame it was placed in last and the one its last tick ran
	## in, that tick's span (physics ticks) and where the tick began.
	var placed := -1
	var ticked := -1
	var span := 1
	var from := Vector3.ZERO
	## Its picture's offset now and the picture's own x and z beneath it.
	var offset := Vector3.ZERO
	var base := Vector2.ZERO
	var based := false

func _init() -> void:
	add_to_group(NODE_GROUP)

static func create(owner_viewers: Callable) -> SimTiers:
	var tiers := SimTiers.new()
	tiers.name = NODE_NAME
	tiers.viewers = owner_viewers
	tiers.process_physics_priority = PRIORITY
	return tiers

## `body` is tiered from now (ActorContact.enter: every creature comes into
## the world there); anything not a Creature is not (a data subject joins with
## `join_data`).
static func join(body: Node) -> void:
	if body is Creature: body.add_to_group(GROUP)

## The SimTiers of the world `from` is in (the app gives each world its own,
## beside its flock), null without one (a world with none runs every subject
## at full rate, never by another world's). A node outside any world (a
## test's) finds the first in the tree.
static func of(from: Node) -> SimTiers:
	if from==null or not from.is_inside_tree(): return null
	var world := WorldRoot.of(from)
	if world!=null: return world.get_node_or_null(NODE_NAME) as SimTiers
	return from.get_tree().get_first_node_in_group(NODE_GROUP) as SimTiers

## A data subject is placed from now, until it leaves or its `alive` is false.
## It is no Node (a Creature node, or a node standing for the subject, joins
## by `join`: one placement and one slot per subject).
func join_data(subject: Object) -> void:
	if not is_instance_valid(subject) or subject is Node: return
	_data[subject.get_instance_id()] = subject

## A data subject is placed no more: its placement, its group's share of the
## slots and its `sim_tier` go (it ticks at full rate again).
func leave_data(subject: Object) -> void:
	if not is_instance_valid(subject) or not _data.erase(subject.get_instance_id()): return
	_unplace(subject.get_instance_id())
	subject.sim_tier = null

## The delta `subject` (a Creature or a data subject) ticks with now (call it
## at the top of its tick, and its parts with their own tick, a slime's brain,
## with their creature): `delta` at full rate, MIDDLE_EVERY of them in its
## slot (the ticks since its last, at most that many), 0 when it does not tick
## this physics frame. A subject not placed within DECIDE_EVERY ticks ticks at
## full rate.
static func step(subject: Object, delta: float) -> float:
	var placed: Placement = subject.sim_tier
	var frame := Engine.get_physics_frames()
	if placed==null or placed.placed<0 or frame-placed.placed>=DECIDE_EVERY or placed.tier==Tier.NEAR:
		if placed!=null:
			placed.ticked = frame
			placed.span = 1
		return delta
	if placed.tier==Tier.FROZEN: return 0.0
	if placed.ticked==frame: return delta*float(placed.span)
	if (frame+placed.slot)%MIDDLE_EVERY!=0: return 0.0
	placed.span = clampi(frame-placed.ticked,1,MIDDLE_EVERY)
	placed.ticked = frame
	placed.from = subject.global_position
	return delta*float(placed.span)

## The physics ticks `subject`'s current tick stands for (1 at full rate).
static func span_of(subject: Object) -> int:
	var placed: Placement = subject.sim_tier
	return placed.span if placed!=null and placed.ticked==Engine.get_physics_frames() else 1

func _physics_process(_delta: float) -> void:
	if not enabled:
		if not _placed.is_empty(): _release_all()
		return
	var frame := Engine.get_physics_frames()
	# The subjects due: a new one at once, the others in their slot.
	var due: Array[Object] = []
	var seen := {}
	for node: Node in get_tree().get_nodes_in_group(GROUP):
		var creature := node as Creature
		if creature==null or not creature.is_inside_tree() or creature.is_queued_for_deletion(): continue
		_consider(creature,frame,seen,due)
	for id: int in _data.keys():
		var subject: Object = _data[id]
		if is_instance_valid(subject) and subject.alive:
			_consider(subject,frame,seen,due)
			continue
		# Retired (or freed): out of the registry, its placement goes below.
		_data.erase(id)
		if is_instance_valid(subject): subject.sim_tier = null
	for id: int in _placed.keys():
		if not seen.has(id): _unplace(id)
	if due.is_empty(): return
	var players: Array = viewers.call()
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	var bars := MobBars.of(self)
	var fighting := bars.engaged() if bars!=null else {}
	# Each one's own tier, then its group's: the most active member's.
	var own := {}
	var groups := {}
	for subject: Object in due:
		var placed: Placement = subject.sim_tier
		_regroup(subject,placed)
		var tier := _tier_of(subject,placed.tier,players,camera,fighting)
		own[subject] = tier
		if placed.group!=0: groups[placed.group] = mini(int(groups.get(placed.group,Tier.FROZEN)),tier)
	for subject: Object in due:
		var placed: Placement = subject.sim_tier
		var tier: int = groups[placed.group] if placed.group!=0 else own[subject]
		if tier==Tier.MIDDLE and placed.tier!=Tier.MIDDLE: placed.from = subject.global_position
		# What only a creature node has: its interpolation mode and its picture's offset.
		var creature := subject as Creature
		if creature!=null and (tier==Tier.MIDDLE)!=(placed.tier==Tier.MIDDLE): _drawn_by(creature,tier)
		placed.tier = tier
		placed.placed = frame
		if creature!=null and (tier==Tier.MIDDLE or placed.offset!=Vector3.ZERO): _moving[creature.get_instance_id()] = true

## Marks `subject` (not retired, in the tree if a node) as seen this tick, gives
## a new one its placement, and lists it in `due` when it is to be placed now.
func _consider(subject: Object, frame: int, seen: Dictionary, due: Array[Object]) -> void:
	var id := subject.get_instance_id()
	seen[id] = true
	var placed: Placement = _placed.get(id)
	if placed==null:
		placed = Placement.new()
		placed.ticked = frame-1
		_placed[id] = placed
		subject.sim_tier = placed
		due.append(subject)
	elif (frame+placed.slot)%DECIDE_EVERY==0 or frame-placed.placed>=DECIDE_EVERY:
		due.append(subject)

## The placement under `id` is gone with its subject: its share of its group's
## slot too.
func _unplace(id: int) -> void:
	var gone: Placement = _placed.get(id)
	if gone==null: return
	if gone.group!=0: _leave(gone.group)
	_placed.erase(id)
	_moving.erase(id)

## Each frame: a middle creature's picture between where its last tick began
## and where it stands, a picture's offset left fading out (the others have
## none to show).
func _process(delta: float) -> void:
	if _moving.is_empty(): return
	var frame := Engine.get_physics_frames()
	var fraction := Engine.get_physics_interpolation_fraction()
	for id: int in _moving.keys():
		var placed: Placement = _placed.get(id)
		var creature := instance_from_id(id) as Creature
		if placed==null or creature==null or not is_instance_valid(creature):
			_moving.erase(id)
			continue
		if placed.tier==Tier.MIDDLE:
			var share := clampf((float(frame-placed.ticked)+fraction)/float(MIDDLE_EVERY),0.0,1.0)
			placed.offset = (placed.from-creature.global_position)*(1.0-share)
		elif placed.offset!=Vector3.ZERO:
			placed.offset = placed.offset*exp(-delta/EASE_OUT_S)
			if placed.offset.length()<OFFSET_EPS: placed.offset = Vector3.ZERO
		_show(creature,placed)
		if placed.tier!=Tier.MIDDLE and placed.offset==Vector3.ZERO: _moving.erase(id)

## `subject`'s group now (sim_group) and its slot: its group's, or one of its
## own.
func _regroup(subject: Object, placed: Placement) -> void:
	var group: Object = subject.sim_group()
	var key: int = group.get_instance_id() if group!=null else 0
	if placed.slotted and key==placed.group: return
	if placed.group!=0: _leave(placed.group)
	placed.group = key
	placed.slot = _group_slot(key) if key!=0 else _take_slot()
	placed.slotted = true
	if key!=0: _group_members[key] = int(_group_members.get(key,0))+1

## A member left group `key`: its slot goes with its last member.
func _leave(key: int) -> void:
	var left := int(_group_members.get(key,0))-1
	if left>0:
		_group_members[key] = left
		return
	_group_members.erase(key)
	_group_slots.erase(key)

## The tier `subject` (now in `was`) takes by itself.
func _tier_of(subject: Object, was: int, players: Array, camera: Camera3D, fighting: Dictionary) -> int:
	if players.is_empty() or full_rate(subject,fighting): return Tier.NEAR
	var at: Vector3 = subject.global_position
	var nearest := INF
	for player: Vector3 in players: nearest = minf(nearest,Vector2(at.x-player.x,at.z-player.z).length())
	var beat: bool = keep_beat and subject.sim_keeps_beat() and nearest>BEAT_NEAR_M+(HYSTERESIS_M if was==Tier.NEAR else 0.0)
	if camera!=null and on_screen(camera,at,subject.head if subject.head>0.0 else DEFAULT_HEAD_M): return Tier.MIDDLE if beat else Tier.NEAR
	if nearest<=NEAR_M+(HYSTERESIS_M if was==Tier.NEAR else 0.0): return Tier.MIDDLE if beat else Tier.NEAR
	if nearest<=MIDDLE_M+(HYSTERESIS_M if was!=Tier.FROZEN else 0.0): return Tier.MIDDLE
	return Tier.FROZEN

## Whether `subject` runs at full rate whatever its distance: it fights a
## player (`fighting`: MobBars.engaged, keyed by nodes: a data subject by the
## node that stands for it), it is a boss, a player's companion, or its kind
## wants it now.
static func full_rate(subject: Object, fighting: Dictionary) -> bool:
	if fighting.has(subject) or subject.sim_full() or _anchor_fights(subject,fighting): return true
	if subject.spec!=null and subject.spec.role==CreatureSpec.ROLE_BOSS: return true
	return subject.entity!=null and subject.entity.faction_id==EnduringVitals.COMPANION

## Whether the node that stands for a data subject (its `stand_in`) is in
## `fighting`; a node is asked by itself (full_rate). The anchor may be null or
## gone: it is read as a Variant, so a freed one raises no error.
static func _anchor_fights(subject: Object, fighting: Dictionary) -> bool:
	if subject is Node: return false
	var anchor: Variant = subject.get(&"stand_in")
	return is_instance_valid(anchor) and fighting.has(anchor)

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

## Who draws `creature` between its ticks at `tier`: a middle one's picture
## this node eases (_process), its body drawn where its tick left it; at
## full rate and frozen the engine draws it between its physics ticks
## (PhysicsRate). Either way it starts where it stands.
static func _drawn_by(creature: Creature, tier: int) -> void:
	creature.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF if tier==Tier.MIDDLE else Node.PHYSICS_INTERPOLATION_MODE_ON
	creature.reset_physics_interpolation()

## Every subject back at full rate, a creature's picture where its body
## stands. A data subject stays joined (it is placed again when the tiers are
## switched on); only its placement goes.
func _release_all() -> void:
	for id: int in _data:
		var subject: Object = _data[id]
		if is_instance_valid(subject): subject.sim_tier = null
	for id: int in _placed:
		if _data.has(id): continue
		var creature := instance_from_id(id) as Creature
		if creature==null or not is_instance_valid(creature): continue
		var placed: Placement = _placed[id]
		placed.offset = Vector3.ZERO
		_show(creature,placed)
		if placed.tier==Tier.MIDDLE: _drawn_by(creature,Tier.NEAR)
		creature.sim_tier = null
	_placed.clear()
	_moving.clear()
	_group_slots.clear()
	_group_members.clear()

func _exit_tree() -> void:
	_release_all()
