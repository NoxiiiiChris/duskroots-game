class_name ElementalFist
extends Node3D
## The body of an elemental's fist while it sticks in the ground (user
## 2026-10-10: the player can hit it there). It stands in the world like a
## creature (ActorContact.GROUP) only while it is exposed, and hands every
## hit on to the elemental it belongs to.

## Its radius in a blow (m).
const RADIUS := 0.3

var actor: ElementalActor
var hand: ElementalHand

static func create(owner_actor: ElementalActor, of_hand: ElementalHand) -> ElementalFist:
	var fist := ElementalFist.new()
	fist.actor = owner_actor
	fist.hand = of_hand
	fist.name = "Fist_"+of_hand.side
	fist.top_level = true
	fist.set_meta(ActorContact.RADIUS_META,RADIUS)
	return fist

## Follows its hand: in reach of blows only while it is exposed.
func follow() -> void:
	var exposed := hand.exposed()
	if exposed: global_position = hand.at
	if exposed and not is_in_group(ActorContact.GROUP): add_to_group(ActorContact.GROUP)
	elif not exposed and is_in_group(ActorContact.GROUP): remove_from_group(ActorContact.GROUP)

func take_hit(amount: float, from: Vector3, element: String = "", _push: float = 0.0, attacker: Node = null) -> float:
	return actor.fist_hit(amount,from,element,attacker) if hand.exposed() else 0.0
