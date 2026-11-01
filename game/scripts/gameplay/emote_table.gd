class_name EmoteTable
extends RefCounted
## The emotes there are (Documentation/plan/speech-bubbles.md §2, §6,
## `game/data/ui/emotes.json`): per id its group, its glyph art (by night the
## greeting's moon), how long its bubble shows, a creature's cooldown for it
## and the call a figure with a voice gives it (pitch factors, one per
## syllable), and the emote wheel's places. Read once and shared by the simulation
## (Creature.react, EmoteEvent) and the presentation (OverheadBubbles,
## EmoteWheel). An emote with a missing or bad value is left out, said once:
## an id not in the table is refused everywhere (fails closed).

const DATA_PATH := "res://data/ui/emotes.json"
const SCHEMA := 1
const GROUPS: Array[String] = ["reaction","feeling","state","social"]
## The locale key of an emote's name is NAME_PREFIX + its id in upper case.
const NAME_PREFIX := "EMOTE_"
## A call has one to this many syllables.
const CALL_SYLLABLES := 3

static var _emotes := {}
static var _wheel: Array[String] = []
static var _read := false

## Whether `id` is an emote of the table.
static func has(id: String) -> bool:
	return _table().has(id)

## Every emote id, in the table's order.
static func ids() -> Array[String]:
	var out: Array[String] = []
	out.assign(_table().keys())
	return out

## Seconds the bubble of `id` shows (0 for an unknown id).
static func seconds(id: String) -> float:
	return float((_table().get(id,{}) as Dictionary).get("seconds",0.0))

## Seconds before the same creature shows `id` again (0 for an unknown id).
static func cooldown(id: String) -> float:
	return float((_table().get(id,{}) as Dictionary).get("cooldown",0.0))

## The glyph art of `id` ("" for an unknown id); by night its night glyph
## where it has one.
static func glyph(id: String, night: bool = false) -> String:
	var entry: Dictionary = _table().get(id,{})
	if night and entry.has("night_glyph"): return str(entry.night_glyph)
	return str(entry.get("glyph",""))

static func group(id: String) -> String:
	return str((_table().get(id,{}) as Dictionary).get("group",""))

## The call's pitch factors of `id`, one per syllable (empty: silent, or an
## unknown id).
static func call_contour(id: String) -> Array[float]:
	var out: Array[float] = []
	out.assign((_table().get(id,{}) as Dictionary).get("call",[]))
	return out

## The locale key of the name of `id`.
static func name_key(id: String) -> String:
	return NAME_PREFIX+id.to_upper()

## The emote wheel's places, clockwise from the top (only known emotes).
static func wheel() -> Array[String]:
	_table()
	return _wheel.duplicate()

static func _table() -> Dictionary:
	if _read: return _emotes
	_read = true
	if not FileAccess.file_exists(DATA_PATH):
		push_warning("EmoteTable: %s is missing; no emote is known" % DATA_PATH)
		return _emotes
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if not (parsed is Dictionary) or int(parsed.get("schema",0))!=SCHEMA or not (parsed.get("emotes") is Dictionary):
		push_warning("EmoteTable: %s is not schema %d; no emote is known" % [DATA_PATH,SCHEMA])
		return _emotes
	for id: Variant in parsed.emotes:
		var entry: Variant = parsed.emotes[id]
		var why := _refusal(entry)
		if why.is_empty(): _emotes[str(id)] = entry
		else: push_warning("EmoteTable: %s left out (%s)" % [id,why])
	var places: Variant = parsed.get("wheel",[])
	if places is Array:
		for id: Variant in places:
			if _emotes.has(str(id)) and not _wheel.has(str(id)): _wheel.append(str(id))
	return _emotes

static func _refusal(entry: Variant) -> String:
	if not (entry is Dictionary): return "not an object"
	if not str(entry.get("group","")) in GROUPS: return "unknown group"
	if str(entry.get("glyph","")).is_empty(): return "no glyph"
	for key: String in ["seconds","cooldown"]:
		var value: Variant = entry.get(key)
		if not (value is float or value is int) or float(value)<=0.0: return "%s must be above 0" % key
	if entry.has("night_glyph") and str(entry.night_glyph).is_empty(): return "empty night glyph"
	if entry.has("call"):
		var contour: Variant = entry.call
		if not (contour is Array) or (contour as Array).is_empty() or (contour as Array).size()>CALL_SYLLABLES: return "a call has 1 to %d syllables" % CALL_SYLLABLES
		for factor: Variant in contour:
			if not (factor is float or factor is int) or float(factor)<=0.0: return "a call's pitch factors are above 0"
	return ""
