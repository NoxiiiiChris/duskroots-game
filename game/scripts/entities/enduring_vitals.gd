class_name EnduringVitals
extends RefCounted
## The health of a creature that fights nobody and is never defeated (the
## Moosling and the Fadenfuchs, user 2026-10-14): a blow takes real health;
## with none left it is exhausted (its Entity takes no more damage, it flees
## slower) and RECOVER_DELAY seconds after the last blow it recovers
## RECOVER_PER_SECOND. A tamed companion takes nothing from its player.
## Simulation only, plain data: the health lives in the creature's Entity,
## the seconds since the last blow here.

## Seconds after the last blow before it recovers, and health per second then.
const RECOVER_DELAY := 5.0
const RECOVER_PER_SECOND := 1.0
const COMPANION := "player_companion"

var entity: Entity
## Seconds since the last blow that reached it (counted up to RECOVER_DELAY).
var since_hit := RECOVER_DELAY

func _init(record: Entity) -> void:
	entity = record
	if entity!=null: entity.enduring = true

## Whether a blow of `attacker` leaves it alone: a companion is spared by its
## player's blows (a blow without an attacker counts as the player's, as for
## every mob: FragmentMob.take_hit).
func spares(attacker: Node, its_player: Node) -> bool:
	return entity!=null and entity.faction_id==COMPANION and (attacker==null or attacker==its_player)

func exhausted() -> bool:
	return entity!=null and entity.exhausted()

## A blow of `amount` (`element`) reached it: returns the health it took.
## An exhausted creature takes none, but the blow still delays its recovery
## and is still reported (a loss of nothing: its bar stays up, no number
## shows); a push without damage does neither.
func take(amount: float, element: String = "") -> float:
	if entity==null or not is_finite(amount) or amount<=0.0: return 0.0
	since_hit = 0.0
	if entity.exhausted():
		entity.damaged.emit(0.0,element,false)
		return 0.0
	var before := entity.health
	entity.damage(amount,element)
	return before-entity.health

## One step of `delta` seconds: the recovery once the last blow lies far enough back.
func step(delta: float) -> void:
	if entity==null or not is_finite(delta) or delta<=0.0: return
	var waited := maxf(0.0,since_hit+delta-RECOVER_DELAY)
	since_hit = minf(since_hit+delta,RECOVER_DELAY)
	if waited>0.0: entity.heal(RECOVER_PER_SECOND*minf(waited,delta))
