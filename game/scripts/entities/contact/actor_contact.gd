class_name ActorContact
extends RefCounted
## How a creature's body meets the world, one rule for every mob (user
## 2026-10-01): it stands on the ground under it, also when a rift edit moves
## that ground, and walks over a gap narrower than itself (2026-10-25,
## MobFooting.bridged); it hops up steps and falls down drops instead of jumping with
## them; it wades and trudges as slowly as the player (WorldGait), floats in
## water deeper than it stands in and paddles ashore unless water is its home
## (ActorWater, 2026-10-25), keeps out of lava or burns in it, is thrown back
## by a blow (launch) and blocks terrain edits by its real body radius.
## Pure rules on the body's place and the world's queries (MobFooting,
## WorldRoot), so the same runs on a host; what is seen and heard follows its
## signals (Footfalls.follow) and its lift().

## The body came down: `drop` m below where it left the ground (0 or less
## after a hop up); `hopped` after a hop, else after a fall.
signal touched_down(drop: float, hopped: bool)
## The body stepped from dry ground into water.
signal entered_water

const PlayerScript := preload("res://scripts/gameplay/player.gd")
## Every body that stands in the world (terrain edits ask them all) and its
## radius there (m).
const GROUP := "world_actors"
const RADIUS_META := "body_radius"
## The contact a body stands through (ActorContact.of).
const CONTACT_META := &"actor_contact"
enum Air {NONE, WINDUP, JUMP, FALL}
## A rise ahead or a drop of at least STEP_MIN (m) is hopped or fallen (a
## rise as far as MobFooting lets the body climb). A smaller step is eased by
## the sprite at EASE_M_PER_S and lands nowhere: only a hop or a fall
## touches down, and the ground cover presses a crater for that alone
## (Footfalls.follow). A rise that was not hopped is eased over at most
## STEP_MIN; the rest snaps.
const STEP_MIN := 0.4
const EASE_M_PER_S := 1.5
## A hop looks this far beyond the body's edge (m), gathers for HOP_WINDUP_S,
## clears the step by HOP_CLEARANCE (m) and moves at least HOP_MIN_SPEED (m/s).
const HOP_LOOKAHEAD := 0.32
const HOP_WINDUP_S := 0.1
const HOP_CLEARANCE := 0.15
const HOP_MIN_SPEED := 1.6
## A hop out of deep water clears the bank by this much (m): high enough for
## the body to pass over the bank's wall before it comes down.
const CLIMB_OUT_CLEARANCE := 0.3
## How far beyond its body a creature looks for lava ahead (m).
const LAVA_LOOKAHEAD := 0.3
## A step into water counts after this long on dry ground (s): no splashing
## along a shoreline, none for a body set down in water.
const DRY_S := 1.0
## Knockback: a thrown body is shoved at the blow's speed, fading over
## PUSH_SECONDS; from LAUNCH_MIN_SPEED (m/s) it also leaves the ground in a
## low arc, rising at LAUNCH_UP_SHARE of that speed.
const PUSH_SECONDS := 0.3
const LAUNCH_MIN_SPEED := 3.0
const LAUNCH_UP_SHARE := 0.4
## Grounds a creature can be at home in (at_ease): open water (the gaits
## WorldGait.WATER), lava, a snow layer.
const WATER := "water"
const LAVA := "lava"
const SNOW := "snow"
## A body enters the world at its place (enter): the physics server takes a
## kinematic body's first transform at once and every later one as the motion
## of its next step, sweeping the body's shapes from the old place to the new
## (GodotPhysics3D). A creature added at the world's origin and placed after
## swept them over the whole way, and its second motion test found 48 to 143
## shapes and took 4 to 8 ms (2026-10-14). Fail-safe for every creature to
## come (the user's word, 2026-10-14: "bruchsicher"): when the contact is
## made, at the first settle, at every reset (a teleport) and once every
## physics tick after all nodes (PlacementWatch), a physics body farther than
## PLACEMENT_SLACK_M (m) from the body is put in place at once (hold_place),
## and a body placed or moved along the ground after it entered without enter
## or reset has its script kept in `placed_late` (measure_play.gd prints it,
## test_load_job and test_elemental refuse it, a debug build warns).
const PLACEMENT_SLACK_M := 1.0
static var placed_late: PackedStringArray = []

var body: CharacterBody3D
var radius: float
## (x, z, from_y) -> Dictionary: the MobFooting ground (MobDirector.ground).
var ground: Callable
## A flier off the ground: it follows the ground below without hops, falls
## or eased steps, and does not wade.
var aloft := false
## How heavily the body sets down (Footfalls weights, 1 the Rifthollow; set
## by Footfalls.follow): the ground cover presses its prints and its furrow
## as deep as that (GroundCoverPrints.depth_share).
var weight := 1.0
## The grounds that do not slow this body (WATER, LAVA, SNOW): a creature at
## home in them (user 2026-10-09: a water slime in the shallows, a flame slime
## in lava, a frost slime on snow). Nobody's by default: the player's rule.
var at_ease: Array[String] = []
var air := Air.NONE
## The sprite's feet in the air (world y), its fall speed (m/s), the time in
## the phase (s) and where it left the ground.
var air_y := 0.0
var air_vy := 0.0
var air_time := 0.0
var air_start_y := 0.0
var _hop_motion := Vector3.ZERO
var _ease := 0.0
var _wet := false
var _dry_s := 0.0
var _push := Vector3.ZERO
var _push_left := 0.0
## A shove has taken the cliff rails out of the body's way.
var _rails_open := false
## Water deeper than the body stands in: its float, its way ashore, deep
## water's lids (ActorWater).
var water: ActorWater
## The first settle has looked where the body's physics body was registered;
## where the body stood when its contact was made (it entered the world).
var _placed := false
var _entered := false
var _entered_at := Vector3.ZERO
## Status effects the body took from blows meant for creatures (spells v1,
## Documentation/plan/spells.md §7.1): one receiver for every creature that
## stands through a contact, no copy per kind. A body takes them only when it
## takes damage over time by its own rule (`take_steady`), and none of an
## element it is immune to (`damage_factor`); an Ancient has neither and
## takes none. Its pace follows their speed factor, a stagger holds it in
## place; their damage over time goes through `take_steady`.
var status := StatusEffects.new()
## The physics frame the status last ticked in: a body that settles twice in
## one tick (a stride and a drive) ticks it once.
var _status_frame := -1

## Puts `body` at `at` (world) and only then under `parent`, so its physics
## body is registered where it stands (PLACEMENT_SLACK_M has the why). Every
## creature comes into the world through here, into the simulation tiers
## (SimTiers.join) and drawn between its physics ticks (PhysicsRate).
static func enter(parent: Node3D, body: Node3D, at: Vector3) -> void:
	body.position = parent.to_local(at)
	SimTiers.join(body)
	if body is Creature: PhysicsRate.actor(body)
	parent.add_child(body)

func _init(owner_body: CharacterBody3D, body_radius: float, ground_probe: Callable) -> void:
	body = owner_body
	radius = body_radius
	ground = ground_probe
	water = ActorWater.new(self)
	body.add_to_group(GROUP)
	# Whatever stands in the world stands in its ground cover (pushes it,
	# leaves prints): no kind can forget to say so.
	body.add_to_group(GroundCoverField.ACTOR_GROUP)
	body.set_meta(RADIUS_META,radius)
	body.set_meta(CONTACT_META,self)
	PlacementWatch.follow(body,true)
	if body.is_inside_tree():
		_entered = true
		_entered_at = body.global_position
		if hold_place(): _note_placed_late()

## The contact `body` stands through, or null (the player, a prop).
static func of(body: Node) -> ActorContact:
	return body.get_meta(CONTACT_META) as ActorContact if body!=null and body.has_meta(CONTACT_META) else null

## The status entries of a blow (StatusEffects: {id, duration, magnitude})
## land on the body, by its rule (see `status`); `source` names the blow,
## `from` is where it landed. Pushes are the blow's own (knock), not entries.
func take_effects(effects: Array, source: String, from: Vector3) -> void:
	if not body.has_method("take_steady"): return
	var away := body.global_position-from
	var dir := Vector2(away.x,away.z).normalized() if Vector2(away.x,away.z).length_squared()>0.0001 else Vector2.ZERO
	for effect: Variant in effects:
		if not effect is Dictionary or not StatusEffects.DEFS.has(str(effect.get("id",""))): continue
		var id := str(effect.id)
		if StatusEffects.kind(id)=="push": continue
		var element := str(StatusEffects.DEFS[id].get("element",""))
		if not element.is_empty() and body.has_method("damage_factor") and float(body.damage_factor(element))<=0.0: continue
		status.apply(id,float(effect.get("duration",0.0)),float(effect.get("magnitude",0.0)),source,dir,true)

## One step of the status: its damage over time by element, through the body.
func _tick_status(delta: float) -> void:
	if status.effects.is_empty() or Engine.get_physics_frames()==_status_frame: return
	_status_frame = Engine.get_physics_frames()
	status.tick(delta)
	for element: String in status.dealt_last_tick:
		body.take_steady(float(status.dealt_last_tick[element]),element)

## Whoever stands in the world of `tree` blocks terrain edits under it by its
## body radius ([{position, radius}]): the player and every creature on the
## ground (a flier aloft does not stand on the ground below it).
static func occupants(tree: SceneTree, player: Node3D) -> Array:
	var result := []
	if player!=null and is_instance_valid(player): result.append({"position":player.global_position,"radius":PlayerScript.BODY_RADIUS})
	for standing: Node in tree.get_nodes_in_group(GROUP):
		# A hidden body is not there (a stage keeps its fauna switched off).
		if not (standing as Node3D).is_visible_in_tree() or (standing.has_method("grounded") and not standing.grounded()): continue
		result.append({"position":(standing as Node3D).global_position,"radius":float(standing.get_meta(RADIUS_META,0.0))})
	return result

## The world the body lives in (null outside one: tools, stages without it).
func _world() -> WorldRoot:
	return WorldRoot.of(body)

func ground_y(x: float, z: float) -> float:
	if not ground.is_valid(): return body.global_position.y
	var hit: Dictionary = ground.call(x,z,body.global_position.y)
	return float(hit.position.y) if hit.has("position") else body.global_position.y

## Keeps the body's footing after a horizontal move from `before`
## (MobFooting.guard); returns the motion that was kept.
func guard(before: Vector3) -> Vector3:
	return MobFooting.guard(body,before,radius,ground)

func airborne() -> bool:
	return air==Air.JUMP or air==Air.FALL

## A blow's shove still carries the body.
func shoved() -> bool:
	return _push_left>0.0

## The body was set down somewhere else (a spawn, a teleport): on the ground
## there, nothing to ease or to fall.
func reset() -> void:
	air = Air.NONE
	_ease = 0.0
	_dry_s = 0.0
	_push_left = 0.0
	# A reset follows a teleport: its physics body comes along at once, and
	# it is drawn there at once (PhysicsRate).
	if body.is_inside_tree():
		hold_place()
		body.reset_physics_interpolation()

## A walker's pose step moved the body by `stride` (GaitWalker.step): it is
## drawn there at once, not eased over the next tick (PhysicsRate; user
## 2026-10-27: the step stays hard, the planted foot never slides).
func stepped(stride: Vector3) -> void:
	if not stride.is_zero_approx(): body.reset_physics_interpolation()

## Keeps the body's physics body where the body stands (hold_body); true
## when it had to be put there along the ground.
func hold_place() -> bool:
	return hold_body(body)

## Keeps a kinematic body's physics body where the body stands: one farther
## than PLACEMENT_SLACK_M is put there at once, not swept there by the next
## step (GodotPhysics3D takes the first transform of a body that turns
## kinematic as it is: the mode is turned and turned back). What the body
## does is not changed: it stands where it stood. On the server the turn
## also zeroes the body's velocities and makes its broadphase pairs anew
## (no Area3D in the game reads them; a CharacterBody3D keeps its own floor
## and velocity); Jolt keeps the transform as a target instead. True when it
## was put there along the ground. For the player too (PlacementWatch).
static func hold_body(kinematic: CharacterBody3D) -> bool:
	var rid := kinematic.get_rid()
	var server: Transform3D = PhysicsServer3D.body_get_state(rid,PhysicsServer3D.BODY_STATE_TRANSFORM)
	var away := server.origin-kinematic.global_position
	if away.length()<=PLACEMENT_SLACK_M: return false
	PhysicsServer3D.body_set_mode(rid,PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_set_mode(rid,PhysicsServer3D.BODY_MODE_KINEMATIC)
	PhysicsServer3D.body_set_state(rid,PhysicsServer3D.BODY_STATE_TRANSFORM,kinematic.global_transform)
	return Vector2(away.x,away.z).length()>PLACEMENT_SLACK_M

## The body's first settle: its physics body is held in place; a body put
## there along the ground, or standing elsewhere along the ground than where
## it entered (its physics body swept already: a spawn inside another body's
## physics tick), was placed after it entered.
func _check_placement() -> void:
	_placed = true
	var moved := hold_place()
	if moved or (_entered and Vector2(_entered_at.x-body.global_position.x,_entered_at.z-body.global_position.z).length()>PLACEMENT_SLACK_M): _note_placed_late()

func _note_placed_late() -> void:
	note_placed_late(body)

## A body was placed or moved along the ground after it entered the world,
## without enter or reset: its script is kept in `placed_late` (once).
static func note_placed_late(placed: Node) -> void:
	var script := placed.get_script() as Script
	var kind := script.resource_path.get_file() if script!=null else placed.get_class()
	if placed_late.has(kind): return
	placed_late.append(kind)
	if OS.is_debug_build(): push_warning("ActorContact: %s was placed after it entered the world; use ActorContact.enter, and reset after a teleport" % kind)

## The body died: blows pass over it and terrain edits ignore it (it still
## comes down where it fell: settle).
func leave() -> void:
	body.remove_from_group(GROUP)

## A blow that landed at `from` throws the body away from it at `push` (m/s).
func knock(from: Vector3, push: float) -> void:
	var away := body.global_position-from
	away.y = 0.0
	if push>0.0 and not away.is_zero_approx(): launch(away.normalized()*push)

## A blow throws the body along `velocity` (ground plane, m/s): settle()
## carries it on, a hard one through the air (a body already in the air keeps
## its height).
func launch(velocity: Vector3) -> void:
	_push = Vector3(velocity.x,0.0,velocity.z)
	_push_left = PUSH_SECONDS
	_open_rails(not aloft)
	water.open(not aloft)
	if aloft or _push.length()<LAUNCH_MIN_SPEED: return
	if not airborne():
		air_y = body.global_position.y
		air_start_y = air_y
	air = Air.FALL
	air_time = 0.0
	air_vy = _push.length()*LAUNCH_UP_SHARE

## The ground velocity the body takes this step for the wanted one: none
## while it gathers for a hop, the hop's own while it is in the air.
## `beyond`: a step longer than the usual look ahead (m; a lunge's pose).
func steer(wanted: Vector2, beyond: float = 0.0) -> Vector2:
	match air:
		Air.WINDUP: return Vector2.ZERO
		Air.JUMP: return Vector2(_hop_motion.x,_hop_motion.z)
	# Shoved into deep water, it paddles ashore whatever its mind wants; by
	# itself it takes no step into water deeper than it stands in.
	if paddling():
		var way := shore_way()
		return Vector2(way.x,way.z)*ActorWater.PADDLE_SPEED
	if air==Air.NONE and water.deep_ahead(Vector3(wanted.x,0.0,wanted.y),beyond): return Vector2.ZERO
	return wanted

## After the horizontal move: the body takes the ground's height. Walking
## along `move` toward a rise it can climb, it hops (unless `may_hop` is off:
## a creature that hops by its own clips, an attack that must not break
## off); a drop makes it fall; smaller steps the sprite eases.
func settle(delta: float, move: Vector3 = Vector3.ZERO, may_hop: bool = true) -> void:
	_tick_status(delta)
	if not _placed: _check_placement()
	if _push_left>0.0: _shove(delta)
	elif not airborne(): _open_rails(false)
	var previous := body.global_position.y
	var here := ground_y(body.global_position.x,body.global_position.z)
	# Over a gap narrower than the body it walks on at its level (MobFooting.bridged).
	if not airborne() and here<previous-MobFooting.BRIDGE_DEPTH and MobFooting.bridged(ground,body.global_position.x,body.global_position.z,previous,radius):
		here = previous
	# Water deeper than it stands in holds it at its float height.
	water.update(here,delta)
	if water.swimming and not airborne():
		here = move_toward(previous,water.float_y,minf(absf(water.float_y-previous)*ActorWater.FLOAT_RATE,ActorWater.FLOAT_SPEED)*delta)
	elif water.swimming:
		here = water.float_y
	# A hop out of the water carries the body itself over the bank's wall
	# (on land a hop is the sprite's: the body snaps onto the ground).
	body.global_position.y = maxf(here,air_y) if water.swimming and airborne() else here
	_ease = move_toward(_ease,0.0,EASE_M_PER_S*delta)
	_watch_water(delta)
	water.open(water.wanted())
	if aloft:
		air = Air.NONE
		return
	match air:
		Air.NONE:
			# Afloat it neither hops nor falls: the water holds it; paddling, it
			# hops out onto the bank ahead (a rescue: whatever may_hop says).
			if water.swimming:
				if water.paddling(): _climb_out(here,water.shore_way())
				return
			if may_hop and move.length_squared()>0.0 and _gather(here,move): return
			var fell := previous-here
			if fell>=STEP_MIN:
				air = Air.FALL
				air_vy = 0.0
				air_time = 0.0
				air_y = previous
				air_start_y = previous
			else: _ease = maxf(_ease+fell,-STEP_MIN)
		Air.WINDUP:
			air_y = here
			air_time += delta
			if air_time>=HOP_WINDUP_S:
				air = Air.JUMP
				air_time = 0.0
		Air.JUMP, Air.FALL:
			air_time += delta
			air_vy -= PlayerScript.GRAVITY*delta
			air_y += air_vy*delta
			if air_vy<0.0 and air_y<=here: _land(here)

## The knockback's motion this step: against whatever stops the body, on its
## footing.
func _shove(delta: float) -> void:
	var before := body.global_position
	body.move_and_collide(_push*(_push_left/PUSH_SECONDS)*delta)
	guard(before)
	_push_left -= delta

## What a walking body of this contact collides with: a mob that sets its
## mask as it goes (a flier that lands) takes it from here, so the rails
## stay open while a shove carries it.
func walk_mask() -> int:
	var mask := PhysicsLayers.MOB_MASK
	if _rails_open: mask &= ~PhysicsLayers.CLIFF_RAILS
	if water.is_open(): mask &= ~PhysicsLayers.DEEP_WATER
	return mask

## A mob never walks off a cliff by itself, but a shove knocks it over the
## edge (user 2026-10-01): the rails that hold it stand open while a shove
## carries it and until it has come down.
func _open_rails(open: bool) -> void:
	if open==_rails_open: return
	_rails_open = open
	if open: body.collision_mask &= ~PhysicsLayers.CLIFF_RAILS
	# Only a body that still walks gets them back (a flier took off meanwhile).
	elif body.collision_mask&PhysicsLayers.CLIFFS: body.collision_mask |= PhysicsLayers.CLIFF_RAILS

# --- water ------------------------------------------------------------------------

## Whether the body paddles ashore (ActorWater): it swims and water is not
## its home.
func paddling() -> bool:
	return water.paddling()

## The way to the bank it paddles to (ground plane, unit), ZERO without one.
func shore_way() -> Vector3:
	return water.shore_way()

## Begins a hop when the ground ahead rises by a step the body can climb; it
## flies on at the pace it had, at least HOP_MIN_SPEED.
func _gather(here: float, move: Vector3) -> bool:
	var reach := move.normalized()*(radius+HOP_LOOKAHEAD)
	var ahead := body.global_position+reach
	var rise := ground_y(ahead.x,ahead.z)-here
	if rise<STEP_MIN or rise>MobFooting.CLIMB: return false
	# A step that is part of a cliff (or has a rock on it) is a wall: no hop.
	if body.test_move(body.global_transform,reach): return false
	air = Air.WINDUP
	air_time = 0.0
	air_y = here
	air_start_y = here
	air_vy = sqrt(2.0*PlayerScript.GRAVITY*(rise+HOP_CLEARANCE))
	_hop_motion = move.normalized()*maxf(HOP_MIN_SPEED,Vector2(body.velocity.x,body.velocity.z).length())
	return true

## Paddling at a bank it can climb (up to MobFooting.CLIMB over the float,
## with room for the raised body to move onto it), it hops out: the hop of
## `_gather` from the water, past the bank's wall it floats against.
func _climb_out(here: float, way: Vector3) -> bool:
	if way.length_squared()<=0.0: return false
	var reach := way.normalized()*(radius+HOP_LOOKAHEAD)
	var ahead := body.global_position+reach
	var rise := ground_y(ahead.x,ahead.z)-here
	if rise<=0.0 or rise>MobFooting.CLIMB: return false
	var raised := body.global_transform.translated(Vector3.UP*(rise+CLIMB_OUT_CLEARANCE))
	if body.test_move(body.global_transform,Vector3.UP*(rise+CLIMB_OUT_CLEARANCE)) or body.test_move(raised,reach): return false
	air = Air.WINDUP
	air_time = 0.0
	air_y = here
	air_start_y = here
	air_vy = sqrt(2.0*PlayerScript.GRAVITY*(rise+CLIMB_OUT_CLEARANCE))
	_hop_motion = way.normalized()*maxf(HOP_MIN_SPEED,ActorWater.PADDLE_SPEED)
	return true

func _land(here: float) -> void:
	var hopped := air==Air.JUMP
	air = Air.NONE
	air_y = here
	touched_down.emit(air_start_y-here,hopped)

## How far the sprite stands above the body (m): in the air of a hop or a
## fall, or easing after a small step (negative while it catches up a rise).
func lift() -> float:
	return (maxf(0.0,air_y-body.global_position.y) if airborne() else 0.0)+_ease

## Share of its speed the ground and its status leave the body: the
## player's rule (WorldGait: wading, a pond or lava, trudging through snow
## and swamp), times a slow it took; a stagger holds it.
func pace() -> float:
	return _ground_pace()*status_pace()

## Share of its speed its status leaves the body (a body that does not walk
## by the ground's rule, an Elemental, reads this alone).
func status_pace() -> float:
	return 0.0 if status.staggered() else status.speed_scale()

func _ground_pace() -> float:
	var in_world := _world()
	if in_world==null or aloft or air!=Air.NONE: return 1.0
	var gait := in_world.gait_at(body.global_position)
	return 1.0 if not at_ease.is_empty() and _ground_of(gait) in at_ease else float(WorldGait.SPEED.get(gait,1.0))

## The ground a gait is walked on, of those a creature can be at home in
## ("": none of them).
func _ground_of(gait: String) -> String:
	if gait in WorldGait.WATER: return LAVA if in_lava() else WATER
	var generated := _world() as GeneratedWorld
	return SNOW if gait=="trudge" and generated!=null and WorldGait.in_snow(generated,body.global_position) else ""

## Standing in lava (the player's rule, WorldRoot.lava_at).
func in_lava() -> bool:
	var in_world := _world()
	return in_world!=null and in_world.lava_at(body.global_position)

## Lava ground just beyond the body's edge along `direction`, or anywhere
## up to `reach` m beyond it (a body that needs way to stop); a body already
## in lava is free to walk (it must get out).
func lava_ahead(direction: Vector3, reach: float = LAVA_LOOKAHEAD) -> bool:
	var in_world := _world() as GeneratedWorld
	if in_world==null or direction.length_squared()<=0.0 or in_world.lava_cell(body.global_position.x,body.global_position.z): return false
	var along := Vector3(direction.x,0.0,direction.z).normalized()
	var far := maxf(reach,LAVA_LOOKAHEAD)
	var looked := 0.0
	while looked<far:
		looked = minf(looked+LAVA_LOOKAHEAD,far)
		var ahead := body.global_position+along*(radius+looked)
		if in_world.lava_cell(ahead.x,ahead.z): return true
	return false

func _watch_water(delta: float) -> void:
	var wet := not aloft and GroundSurface.is_water(_world() as GeneratedWorld,body.global_position)
	if not wet: _dry_s += delta
	elif not _wet:
		if _dry_s>=DRY_S: entered_water.emit()
		_dry_s = 0.0
	_wet = wet
