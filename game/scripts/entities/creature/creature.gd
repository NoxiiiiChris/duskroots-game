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

signal flung(launch: ProjectileLaunch)

## Its kind's traits (null: a kind not in game/data/creatures/kinds.json).
var spec: CreatureSpec
## The OctantFacing direction it faces.
var facing := "south"
## Its parts, where its kind has them (null otherwise).
var creature_look: CreatureLook
var contact: ActorContact
var entity: Entity
## Throws noted as not named by their kind (once each).
static var _unnamed := {}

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
