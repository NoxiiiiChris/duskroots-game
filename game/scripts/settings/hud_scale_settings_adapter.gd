class_name HudScaleSettingsAdapter
extends RefCounted
## Graphics -> the size of each HUD segment (user 2026-10-16): 50 to 150 % in
## 25 % steps, one setting per segment. The segments are built after the
## settings start, so the adapter keeps the applied sizes and hands each to
## its bound targets (a property per target) at once and on every apply.
## DuskrootUiScale turns a size into pixels.

const VITALS := "graphics/hud_vitals"
const CLOCK := "graphics/hud_clock"
const WHEEL := "graphics/hud_wheel"
const BARS := "graphics/hud_bars"
const TOOL := "graphics/hud_tool"
const PANELS := "graphics/hud_panels"
## In the order the settings page shows them.
const SEGMENTS: Array[String] = [VITALS,CLOCK,WHEEL,BARS,TOOL,PANELS]
const LABELS := {VITALS:"SET_HUD_VITALS",CLOCK:"SET_HUD_CLOCK",WHEEL:"SET_HUD_WHEEL",BARS:"SET_HUD_BARS",
	TOOL:"SET_HUD_TOOL",PANELS:"SET_HUD_PANELS"}
const SIZES: Array[float] = [0.5,0.75,1.0,1.25,1.5]
const DEFAULT_SIZE := 1.0

## setting id -> applied size.
var sizes := {}
## setting id -> [[target, property], ...]
var _targets := {}

func _init() -> void:
	for id: String in SEGMENTS: sizes[id] = DEFAULT_SIZE

func label() -> String:
	return DuskrootLocale.t("SET_GROUP_HUD")

func ids() -> PackedStringArray:
	return PackedStringArray(SEGMENTS)

## `target`'s `property` follows the applied size of setting `id` from now on
## (and gets it at once).
func bind(id: String, target: Object, property: StringName) -> void:
	if not SEGMENTS.has(id) or target==null: return
	if not _targets.has(id): _targets[id] = []
	(_targets[id] as Array).append([target,property])
	target.set(property,float(sizes[id]))

func apply(values: Dictionary) -> Error:
	var checked := {}
	for id: String in SEGMENTS:
		var size: Variant = SettingsSchema.validate(id,values.get(id))
		if size==null: return ERR_INVALID_DATA
		checked[id] = float(size)
	sizes = checked
	for id: String in SEGMENTS: _push(id)
	return OK

func _push(id: String) -> void:
	var bound: Array = _targets.get(id,[])
	# A target freed with its scene drops out.
	_targets[id] = bound.filter(func(pair: Array) -> bool: return is_instance_valid(pair[0]))
	for pair: Array in _targets[id]: (pair[0] as Object).set(pair[1],float(sizes[id]))
