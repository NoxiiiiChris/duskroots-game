class_name SpellResolver
extends RefCounted
## What one cast of a spell does for its caster (spells improvement plan,
## package 1; user 2026-10-21: the resolver now, its bonuses from A6): the
## spell's data (SpellSpec, immutable) with the caster's focus form shape and
## modifiers (spell levels, element imprints, material sockets, fusions: the
## Rissgeflecht fills them in A6) gives the spec the cast uses. Pure: no
## scene, no state, no random draw, so every peer resolves the same spec from
## the same input. Nothing to change gives the spell's own spec back.
##
## A modifier is plain data: {"source": who grants it (a level, an imprint),
## "key": the number it changes, "op": ADD, MUL or SET, "value": a number}, or
## a rider {"source", "op": RIDER, "element": an element or "*", "rider": a
## StatusEffects entry}. A number resolves in a fixed order (GodotPrompter
## ability-system, stat modifiers): its value, plus every ADD, times (1 + v)
## for every MUL, then the last SET; a source counts once per number (its last
## entry: a level replaces its own earlier one, two sources stack). A rider
## replaces the one of its id for that element or joins the list. The result
## passes SpellSpec's checks again: a set that breaks a bound gives null
## (fails closed).

const ADD := "add"
const MUL := "mul"
const SET := "set"
const RIDER := "rider"
const OPS: Array[String] = [ADD,MUL,SET,RIDER]
## Entry keys that are no number a modifier may change.
const STRUCTURE: Array[String] = ["kind","form","element","cast","move","riders","element_push","shapes","shape","sources"]
## The shape a spell with focus-form shapes takes without a focus form of its
## own: v1's rift spells are the Klinge's (spells.md §2).
const DEFAULT_SHAPE := "blade"
## The snapshot's format (SpellAuthority puts it into a cast that differs from
## its spell's data).
const REVISION := 1

## The spec a cast of `base` takes with the focus form `focus` and `mods`:
## `base` itself when nothing changes it, null when the result breaks a bound.
static func resolve(base: SpellSpec, focus: String = "", mods: Array = []) -> SpellSpec:
	if base==null: return null
	var form := focus if base.shapes.has(focus) else DEFAULT_SHAPE
	var part: Dictionary = base.shapes.get(form,{})
	if part.is_empty() and mods.is_empty(): return base
	var entry := base.entry.duplicate(true)
	entry.erase("shapes")
	entry.merge(part,true)
	if base.shapes.has(form): entry["shape"] = form
	if not _apply(entry,mods): return null
	return SpellSpec.from_data(base.id,entry)

## What a cast carries of `spec` when it differs from its spell's data
## (plain values: any peer rebuilds the same spec with `from_snapshot`).
static func snapshot(spec: SpellSpec) -> Dictionary:
	return {"rev":REVISION,"entry":spec.entry.duplicate(true)}

## The spec a cast's `snapshot` names for `spell_id`, or null when it is not
## one of this format or does not validate.
static func from_snapshot(spell_id: String, data: Variant) -> SpellSpec:
	if not data is Dictionary or int(data.get("rev",0))!=REVISION or not data.get("entry") is Dictionary: return null
	return SpellSpec.from_data(spell_id,data.entry)

## Applies `mods` to `entry` in place; false when one is malformed.
static func _apply(entry: Dictionary, mods: Array) -> bool:
	var numbers := {}   # key -> {source -> modifier}
	var riders: Array[Dictionary] = []
	var sources: Array[String] = []
	for mod: Variant in mods:
		if not mod is Dictionary: return false
		var source := str(mod.get("source",""))
		var op := str(mod.get("op",""))
		if source.is_empty() or not op in OPS: return false
		if not source in sources: sources.append(source)
		if op==RIDER:
			riders.append(mod)
			continue
		var key := str(mod.get("key",""))
		var value: Variant = mod.get("value")
		if key.is_empty() or key in STRUCTURE or not (value is float or value is int) or not is_finite(float(value)): return false
		if entry.has(key) and not (entry[key] is float or entry[key] is int): return false
		(numbers.get_or_add(key,{}) as Dictionary)[source] = mod
	for key: String in numbers:
		entry[key] = _number(float(entry.get(key,0.0)),(numbers[key] as Dictionary).values())
	for mod: Dictionary in riders:
		if not _rider(entry,mod): return false
	entry["sources"] = sources
	return true

## `value` through `mods`: every ADD, then every MUL as (1 + v), then the last SET.
static func _number(value: float, mods: Array) -> float:
	var running := value
	for mod: Dictionary in mods:
		if mod.op==ADD: running += float(mod.value)
	for mod: Dictionary in mods:
		if mod.op==MUL: running *= 1.0+float(mod.value)
	for mod: Dictionary in mods:
		if mod.op==SET: running = float(mod.value)
	return running

## The rider of `mod` replaces the one of its id for its element or joins them.
static func _rider(entry: Dictionary, mod: Dictionary) -> bool:
	var rider: Variant = mod.get("rider")
	if not rider is Dictionary or str(rider.get("id","")).is_empty(): return false
	var element := str(mod.get("element",SpellSpec.ANY_ELEMENT))
	var all: Dictionary = (entry.get("riders") as Dictionary).duplicate(true) if entry.get("riders") is Dictionary else {}
	var list: Array = (all.get(element) as Array).filter(func(old: Variant) -> bool:
		return not old is Dictionary or str(old.get("id",""))!=str(rider.id)) if all.get(element) is Array else []
	list.append((rider as Dictionary).duplicate())
	all[element] = list
	entry["riders"] = all
	return true
