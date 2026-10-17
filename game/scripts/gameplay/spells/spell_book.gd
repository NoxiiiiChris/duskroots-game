class_name SpellBook
extends RefCounted
## Every spell's combat values (game/data/spells/combat.json), loaded once
## and shared (SpellSpec is immutable). An entry that does not validate is
## left out and named once, so a broken entry fails closed instead of
## casting with half its values.

const PATH := "res://data/spells/combat.json"
const VERSION := 1

static var _specs: Dictionary = {}
static var _loaded := false
## Ids whose entry did not validate (tests read it).
static var rejected: Array[String] = []

## The spell `id`, or null when it does not exist or did not validate.
static func spec(id: String) -> SpellSpec:
	return _all().get(id) as SpellSpec

## Every valid spell id, in the data's order.
static func ids() -> Array[String]:
	var result: Array[String] = []
	result.assign(_all().keys())
	return result

## Parses the data text into specs (tests feed their own text).
static func parse(text: String) -> Dictionary:
	var result := {}
	rejected.clear()
	var root: Variant = JSON.parse_string(text)
	if not root is Dictionary or int(root.get("version",0))!=VERSION or not root.get("spells") is Dictionary: return result
	for id: Variant in root.spells:
		var built := SpellSpec.from_data(str(id),root.spells[id])
		if built==null:
			rejected.append(str(id))
			push_warning("SpellBook: spell %s does not validate and is left out" % id)
			continue
		result[str(id)] = built
	return result

## Forgets what was loaded (tests).
static func reset() -> void:
	_specs = {}
	_loaded = false
	rejected.clear()
	SpellKinds.reset()

static func _all() -> Dictionary:
	if not _loaded:
		_loaded = true
		_specs = parse(FileAccess.get_file_as_string(PATH) if FileAccess.file_exists(PATH) else "")
	return _specs
