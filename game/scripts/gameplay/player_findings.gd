class_name PlayerFindings
extends RefCounted
## A player's personal findings in the world save (A4.8 boss rooms, user
## 2026-10-24: a block of its own per player, the start of the Dämmerkodex
## findings that A7 builds on): for now the elements whose warden this player
## has calmed once (the first victory, Documentation/plan/dungeons-and-
## bosses.md §1). Plain data beside the player's matter memory since save
## schema 10; a save from before it holds none (SaveSchema.migrate gives it
## an empty block, nothing is rewritten before the next save).

const WARDENS := "wardens"
## The elements a warden may be of.
const ELEMENTS: Array[String] = ["nature","earth","water","flame","frost","sun","moon","star"]

static func empty() -> Dictionary:
	return {WARDENS:[]}

## Whether `value` is a findings block: its warden list holds known elements,
## each once.
static func valid_data(value: Variant) -> bool:
	if not value is Dictionary or (value as Dictionary).size()!=1 or not (value as Dictionary).has(WARDENS): return false
	var wardens: Variant = value[WARDENS]
	if not wardens is Array or (wardens as Array).size()>ELEMENTS.size(): return false
	var seen := {}
	for element: Variant in wardens:
		if not element is String or not element in ELEMENTS or seen.has(element): return false
		seen[element] = true
	return true

## Whether the block holds a first victory over the warden of `element`.
static func calmed(findings: Dictionary, element: String) -> bool:
	return element in (findings.get(WARDENS,[]) as Array)

## Records the first victory over the warden of `element`; false when it was
## there already (or the element is unknown).
static func note_calmed(findings: Dictionary, element: String) -> bool:
	if not element in ELEMENTS or calmed(findings,element): return false
	(findings[WARDENS] as Array).append(element)
	return true
