class_name SpellImpactCache
extends RefCounted
## The aim preview's last predicted impact (Spell.impact), kept while what it
## was asked with stays the same (spells count run 2026-10-25: the bolt's way
## was traced again every frame with the pointer still). Its inputs are
## compared on a grid: the spell and its element, the hand, the aim and the
## heading on QUANTUM_M, the charge share in SHARE_STEP. The world may change
## under a still pointer (a wall raised, a dent), so a kept impact is asked
## anew after REFRESH_S at the latest. One per caster (RiftToolMagic).

## The grid the hand, the aim and the heading are compared on (m), the step
## a charge share is compared in, and how long an impact is kept at most (s).
const QUANTUM_M := 0.01
const SHARE_STEP := 0.01
const REFRESH_S := 0.2

var _key: Array = []
var _until := -INF
var _impact: Dictionary = {}

## The impact `kind` predicts from `from` at `aim` along `heading` with
## `share` charged in `element` (Spell.impact through `queries`), at `now_s`
## (s): the kept one while its inputs stay the same and it is younger than
## REFRESH_S, else asked anew.
func impact(kind: Spell, queries: SpellQueries, from: Vector3, aim: Vector3, heading: Vector3, share: float, element: String, now_s: float) -> Dictionary:
	var key := [kind.spec.id,element,grid(from),grid(aim),grid(heading),roundi(share/SHARE_STEP)]
	if key==_key and now_s<_until: return _impact
	_impact = kind.impact(queries,from,aim,heading,share,element)
	_key = key
	_until = now_s+REFRESH_S
	return _impact

## The next impact is asked anew whatever it is asked with (the scene changed
## where the caller knows it did).
func clear() -> void:
	_key = []
	_until = -INF

## `point` on the grid its inputs are compared on.
static func grid(point: Vector3) -> Vector3i:
	return Vector3i((point/QUANTUM_M).round())
