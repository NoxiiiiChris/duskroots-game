class_name Creature
extends CharacterBody3D
## The thin base of every creature (Documentation/plan/creature-architecture.md
## sections 5 and 7.3, user 2026-10-15/17): the body (CharacterBody3D, the
## physics adapter), its facing, its kind's immutable traits (CreatureSpec)
## and accessors to the parts a kind is made of where it has them: its look
## (CreatureLook), its world contact (ActorContact), its record (Entity).
## Everything else is the kind's own and stays composed there: its tick and
## the order of it, its state machine or brain or command driver, home and
## flight, life rules, hit rules (no take_hit here: reacting to a hit, taking
## damage and being pushed are capabilities a kind brings), random draws.
## Nothing is built here: a kind calls the base where it does that work today.
##
## Throwing goes one way for every creature: `fling` hands a resolved
## ProjectileLaunch to whoever spawned it (`flung`, FragmentSpawner ->
## Flinging); the creature never touches the world itself.
##
## Reacting goes one way too (Documentation/plan/speech-bubbles.md §5):
## `react` shows an emote over its head (spotting the player, losing the
## track, sleeping, taming, attacking, fleeing hurt), refused for an emote
## not in EmoteTable and inside its cooldown, so a hook may call it every
## tick; it emits `reacted` and its bubble (OverheadBubbles) shows it.

signal flung(launch: ProjectileLaunch)
signal reacted(emote_id: String)

## Seconds after any reaction before the next one shows.
const REACT_GAP_SECONDS := 1.0

## Its kind's traits (null: a kind not in game/data/creatures/kinds.json).
var spec: CreatureSpec
## The OctantFacing direction it faces.
var facing := "south"
## Its parts, where its kind has them (null otherwise).
var creature_look: CreatureLook
var contact: ActorContact
var entity: Entity
## The ground effects it has left on a group of their own so far (GroundEffect:
## that group's id counts them, the same on every host).
var effect_groups := 0
## The height its bar and bubble stand over (m; 0 until its kind names it,
## MobBars.show_creature, else its collision shape's top).
var head := 0.0
## Its place in the simulation tiers (SimTiers; null: full rate).
var sim_tier: SimTiers.Placement
## Emote id -> the msec it may show again; the msec any reaction may show.
var _react_ready := {}
var _react_gap_until := 0
## Throws noted as not named by their kind (once each).
static var _unnamed := {}
## Reactions noted as not in EmoteTable (once each).
static var _unknown_reactions := {}
## Every kind's library (the one builder's load result: library.json and
## its SpriteFrames) by its export root, or by its load unit's key (an
## Ancient's ground set), shared by every individual of every kind and every
## thing flung; CreatureLibraries owns their lifetime.
static var _libraries: Dictionary = {}

## Its kind's traits by its kind's id (read once, shared).
func take_spec(kind_id: String) -> void:
	spec = CreatureSpec.of(kind_id)

## Throws `launch` (its spec must be one its kind names; a throw it does not
## name, or one of a creature without a known kind, is refused, said once:
## fails closed).
func fling(launch: ProjectileLaunch) -> void:
	if spec==null or not spec.throws_spec(launch.spec_id):
		var kind := spec.kind if spec!=null else "<no known kind>"
		var key := kind+"/"+launch.spec_id
		if not _unnamed.has(key):
			_unnamed[key] = true
			push_warning("Creature: a %s throws %s, which its kind does not name; refused" % [kind,launch.spec_id])
		return
	flung.emit(launch)

## Shows emote `emote_id` over it (EmoteTable), unless that emote is inside
## its cooldown or any reaction inside REACT_GAP_SECONDS (`now_msec` < 0: the
## clock now). An emote not in the table is refused, said once (fails
## closed). True when it reacted.
func react(emote_id: String, now_msec: int = -1) -> bool:
	if not EmoteTable.has(emote_id):
		if not _unknown_reactions.has(emote_id):
			_unknown_reactions[emote_id] = true
			push_warning("Creature: reaction %s is not in EmoteTable; refused" % emote_id)
		return false
	var now := now_msec if now_msec>=0 else Time.get_ticks_msec()
	if now<_react_gap_until or now<int(_react_ready.get(emote_id,0)): return false
	_react_ready[emote_id] = now+roundi(EmoteTable.cooldown(emote_id)*1000.0)
	_react_gap_until = now+roundi(REACT_GAP_SECONDS*1000.0)
	reacted.emit(emote_id)
	var bubbles := OverheadBubbles.of(self,head_height())
	if bubbles!=null: bubbles.emote(emote_id,OverheadBubbles.REACTION)
	return true

## The height over its feet its bubble stands on (m): its kind's `head`, else
## the top of its first collision shape, else OverheadBubbles.DEFAULT_HEAD.
func head_height() -> float:
	if head>0.0 and is_finite(head): return head
	for child: Node in get_children():
		var held := child as CollisionShape3D
		if held==null or held.shape==null: continue
		var top := held.position.y+held.shape.get_debug_mesh().get_aabb().end.y
		if top>0.0 and is_finite(top): return top
	return OverheadBubbles.DEFAULT_HEAD

## Turns it to face `direction` (an OctantFacing name); a kind with a look
## turns its sprite and pivot too.
func turn_to(direction: String) -> void:
	facing = direction

## Holds `pose` of `clip`, a beat's pose (BeatLoops, a walker): the kind that
## plays its clips so brings it.
func show_pose(_clip: String, _pose: int) -> void:
	pass

## The clip a beat put on it (show_pose) while it still shows it; "" once
## it shows a clip of its own (BeatLoops leads on from there).
func beat_clip() -> String:
	return ""

## Moves it by its velocity (m/s) over its tick: move_and_slide, over the
## physics ticks the tick stands for when it is simulated less often
## (SimTiers: a middle one's tick goes as far as its ticks would have).
func slide() -> bool:
	var span := SimTiers.span_of(self)
	if span==1: return move_and_slide()
	velocity *= float(span)
	var collided := move_and_slide()
	velocity /= float(span)
	return collided

## The node that shows it (SimTiers eases it between ticks): its kind's
## `visual`, null without one.
func picture() -> Node3D:
	return get(&"visual") as Node3D

## The group it keeps in step with (SimTiers: one tier and one slot for all
## of them; a fish's school, a moth's swarm), null for none.
func sim_group() -> Object:
	return null

## Whether it must be simulated at full rate now whatever its distance (a
## kind's own reason: a fish in its leap).
func sim_full() -> bool:
	return false

## Whether its kind keeps the world's beat on screen (SimTiers.BEAT_NEAR_M:
## its poses step on the beat, so it ticks at the middle rate there).
func sim_beat_on_screen() -> bool:
	return false

## Whether the runtime export of a creature exists (spawners fail closed).
static func library_exists(root: String) -> bool:
	return FileAccess.file_exists(root+"library.json")

## The library of `root`: the one held, else built here at once (the
## loader builds it ahead on a worker, `adopt_library`).
static func library_of(root: String) -> Dictionary:
	if not _libraries.has(root):
		CreatureFrameLoader.built_on_use(root)
		_libraries[root] = build_library(root)
		CreatureLibraries.on_release(root,Callable(Creature,"_drop"))
	return _libraries[root]

## The library held for `key` when it can be shown, else {}: a unit someone
## else loads (an Ancient's ground set, LookContract.set_key) is read here,
## never built.
static func held_library(key: String) -> Dictionary:
	var held: Dictionary = _libraries.get(key,{})
	return held if LookContract.loaded(held) else {}

## The library of `root` is no longer owned (CreatureLibraries): dropped.
static func _drop(root: String) -> void:
	_libraries.erase(root)

## The library of `root` from its files: touches no shared state, so
## CreatureFrameLoader builds it on a worker and hands it to adopt_library.
## The one builder of the creature look part (CreatureLibraryBuilder): its
## frames from the export's sheets where the job chose them (LookContract.
## backend), else from its single frames; a library that fails has none.
static func build_library(root: String) -> Dictionary:
	return CreatureLibraryBuilder.build_library(root)

## Main thread: takes a library built ahead, unless one is held already.
static func adopt_library(root: String, entry: Variant) -> void:
	if entry is Dictionary and not _libraries.has(root):
		_libraries[root] = entry
		CreatureLibraries.on_release(root,Callable(Creature,"_drop"))
