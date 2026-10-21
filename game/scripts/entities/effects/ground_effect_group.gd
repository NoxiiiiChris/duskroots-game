class_name GroundEffectGroup
extends RefCounted
## What the ground effects of one attack share (creature-architecture.md
## 11.2.3): the attack makes one and hands it to each effect it leaves. A row
## of columns hits each body once (its volley); the stretches of a ring burn
## a body once a crossing (its cooldown), join into one wall (the last
## stretch's spot, the arc so far, one picture seed) and share their lights
## (the count laid). Simulation state: serialisable through `as_data`.

## Its id, the same on every host (its attack names it: its owner, the
## attack and the fight's count; else its first effect: its owner, its spec
## and the owner's count of the groups of its own it left).
var id := ""
## The bodies its effects have hit so far (spared by the next ones).
var volley: Array = []
## The clock (its owner's or an effect's own) from which a crossing may hit again.
var until := 0.0
## How many effects of it were laid so far.
var laid := 0
## The spot of the stretch laid last (null: none yet), the arc so far (texels)
## and the seed its pictures share (null: none yet).
var last: Variant = null
var arc := 0.0
var picture_seed: Variant = null

func _init(group_id: String = "") -> void:
	id = group_id

## Its state as plain data: its bodies by `id_of` (an entity id, the player as such).
func as_data(id_of: Callable) -> Dictionary:
	var bodies: Array[String] = []
	for body: Variant in volley: bodies.append(str(id_of.call(body)))
	return {"id":id,"volley":bodies,"until":until,"laid":laid,"last":[last.x,last.y,last.z] if last is Vector3 else null,"arc":arc,"picture_seed":picture_seed}
