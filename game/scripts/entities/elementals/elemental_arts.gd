class_name ElementalArts
extends RefCounted
## What is an element's own in a fight (user 2026-10-09: two attacks per
## element): its near and its far attack, what their poses do, what guards
## it and what its blows carry. ElementalFight picks an element attack every
## n-th time (near the one, otherwise the other) and ElementalActor leads its
## states; an attack that is one clip is `plain`, one that moves the body
## through clips of its own is `led` (enter, tick, end as the actor's states).
## Simulation only, plain state. One class per element beside this one.

var actor: ElementalActor
## Its fight, which owns it: held weakly, so the two never keep each other
## (and their scripts) alive once the fight is let go.
var fight: ElementalFight:
	get: return _fight.get_ref() as ElementalFight if _fight!=null else null
	set(value): _fight = weakref(value) if value!=null else null
var _fight: WeakRef

## The arts of `element` (null: that element is not in the game yet).
static func of(element: String, owner_actor: ElementalActor, owner_fight: ElementalFight) -> ElementalArts:
	var arts: ElementalArts = null
	match element:
		"earth": arts = ElementalArtsEarth.new()
		"flame": arts = ElementalArtsFlame.new()
	if arts!=null:
		arts.actor = owner_actor
		arts.fight = owner_fight
	return arts

## The id of the group of ground effects an attack lays (GroundEffectGroup):
## its owner, the attack and the fight's count of attacks, the same on every host.
func group_id(attack: String) -> String:
	return "%s/%s/%d" % [actor.entity.entity_id,attack,fight.attacks_done]

## The element attack when the player stands near, and otherwise.
func near() -> String:
	return ""

func far() -> String:
	return ""

## Its attacks that are one clip (the clip is named as the attack).
func plain() -> Array:
	return []

## Its attacks that lead the body through clips of their own.
func led() -> Array:
	return []

## Its attacks that need both hands at the body.
func two_handed() -> Array:
	return []

## Clips with a flash of its light: clip -> the pose it starts on.
func flash_poses() -> Dictionary:
	return {}

## The share of a hit's damage it takes in this pose (below 1: guarded, it
## neither flinches nor is thrown).
func hit_share(_attack: String, _plain_clip: String, _pose: int) -> float:
	return 1.0

## Status effects every damaging blow of its element carries.
func blow_effects() -> Array:
	return []

func step(_delta: float) -> void:
	pass

## What the pose just reached does (`plain_clip`: without its phase prefix).
func on_pose(_attack: String, _plain_clip: String, _pose: int) -> void:
	pass

func enter(_attack: String) -> void:
	pass

func tick(_attack: String, _delta: float) -> void:
	pass

## A clip of a led attack ran out.
func end(_attack: String) -> void:
	pass

## It was slain: what is still to come of its attacks is called off.
func stop() -> void:
	pass

func as_data() -> Dictionary:
	return {}

## Whether `saved` is its running attack's state (as_data).
func valid_data(saved: Variant) -> bool:
	return saved is Dictionary

## Sets its running attack back as `saved` holds it (as_data; valid_data was
## asked first). The group its effects share starts anew (it comes with A5).
func restore(_saved: Dictionary) -> void:
	pass
