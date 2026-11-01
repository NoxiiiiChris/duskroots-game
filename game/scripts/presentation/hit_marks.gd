class_name HitMarks
extends RefCounted
## Which creatures the hit marker marks, and in which colour (spells
## improvement plan, package 2; user 2026-10-21: a subtle 1-texel outline,
## briefly on a hit, under the cursor and on a lock, its colour by how well
## the attack works: white neutral, red weak, green strong; colour-blind
## colours with A9's mode). One per caster (RiftToolMagic). It keeps the marks
## only: the creature's look draws the outline once CreatureLook is in main
## (the plan's package 8). Presentation only, nothing here decides a hit.

enum Effect {NEUTRAL, WEAK, STRONG}
## How long a hit stays marked (s).
const HIT_S := 0.15

## The creature under the pointer (CombatAim) and the one an attack locked on.
var hover: Node3D = null
var lock: Node3D = null
## creature instance id -> {"until": msec, "effect": Effect}
var _hits: Dictionary = {}

## How an attack of `element` works on `body`: by its damage factor (below the
## whole, immune included: weak; above it: strong), neutral without one.
static func effect_of(body: Node, element: String) -> Effect:
	if body==null or not is_instance_valid(body) or element.is_empty() or not body.has_method("damage_factor"): return Effect.NEUTRAL
	var factor := float(body.damage_factor(element))
	if factor<1.0: return Effect.WEAK
	return Effect.STRONG if factor>1.0 else Effect.NEUTRAL

## A blow of the caster landed (WorldImpacts.landed): the creatures it hit
## are marked for HIT_S from `now_ms`, each by how the blow's element worked.
func landed(blow: Dictionary, report: Dictionary, now_ms: int) -> void:
	for id: int in _hits.keys():
		if int(_hits[id].until)<=now_ms: _hits.erase(id)
	for body: Variant in report.get("hit",[]):
		if body is Node and is_instance_valid(body):
			_hits[(body as Node).get_instance_id()] = {"until":now_ms+roundi(HIT_S*1000.0),"effect":effect_of(body,str(blow.get("element","")))}

## The mark `body` shows at `now_ms`: {"shown": bool, "effect": Effect}. A
## fresh hit shows how that hit worked; under the pointer or locked on, it
## shows how an attack of `element` (the next one) would.
func mark_of(body: Node, element: String, now_ms: int) -> Dictionary:
	if body==null or not is_instance_valid(body): return {"shown":false,"effect":Effect.NEUTRAL}
	var hit: Dictionary = _hits.get(body.get_instance_id(),{})
	if not hit.is_empty() and now_ms<int(hit.until): return {"shown":true,"effect":hit.effect}
	if not hit.is_empty(): _hits.erase(body.get_instance_id())
	if body==hover or body==lock: return {"shown":true,"effect":effect_of(body,element)}
	return {"shown":false,"effect":Effect.NEUTRAL}

## Forgets every mark (the world closes).
func clear() -> void:
	hover = null
	lock = null
	_hits.clear()
