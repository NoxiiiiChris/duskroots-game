class_name KeyRamp
extends RefCounted
## The key ramps of the self-modelled creatures (user 2026-10-09): what the
## game recolours per variant wears a key ramp, the exact light series of one
## tone, and the creature shader swaps those exact colours step by step
## (dr_creature_crack_glow: swap_from, swap_to). The Erzknacker's ore by its
## vein, the Hohlspinne's mark by the rift's element, the rock splinters'
## stone by the ground they are torn from.
## The ramps and their variants come from each creature's character.json,
## copied by tools/blender_pixel/key_ramps_export.py into DATA_PATH.

const DATA_PATH := "res://data/creatures/key_ramps.json"
## Tones the shader swaps at most (its array size).
const MAX_TONES := 9

static var _table: Dictionary = {}

## creature -> {key, ramp, light_step, variants {id: {ramp, glow}}}.
static func table() -> Dictionary:
	if _table.is_empty() and FileAccess.file_exists(DATA_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		if parsed is Dictionary: _table = parsed
	return _table

## A creature's key ramp as rendered (dark to light, sRGB 0..255 triples).
static func ramp(creature: String) -> Array:
	return table().get(creature,{}).get("ramp",[])

## Shows `creature` in its `variant`; an unknown one keeps the rendered ramp
## (it fails closed: no swap, never a wrong one). True when it swapped.
static func dress(material: ShaderMaterial, creature: String, variant: String, glow: float = 0.0) -> bool:
	var entry: Dictionary = table().get(creature,{}).get("variants",{}).get(variant,{})
	if entry.is_empty():
		clear(material)
		return false
	swap(material,ramp(creature),entry.ramp,glow if bool(entry.glow) else 0.0)
	return true

## Swaps the tones of `from` for those of `to` (equal counts, at most MAX_TONES).
static func swap(material: ShaderMaterial, from: Array, to: Array, glow: float = 0.0) -> void:
	if from.size()!=to.size() or from.is_empty() or from.size()>MAX_TONES:
		clear(material)
		return
	material.set_shader_parameter("swap_from",_padded(from))
	material.set_shader_parameter("swap_to",_padded(to))
	material.set_shader_parameter("swap_count",from.size())
	material.set_shader_parameter("swap_glow",glow)

static func clear(material: ShaderMaterial) -> void:
	material.set_shader_parameter("swap_count",0)
	material.set_shader_parameter("swap_glow",0.0)

## A ramp of `count` tones around `tone` at `index` (dark to light): each
## neighbour one light step (`light_step`, linear) apart, as the toon light
## renders one tone; above full light a channel stays at white.
static func around(tone: Color, index: int, count: int, light_step: float) -> Array:
	var result := []
	var linear := tone.srgb_to_linear()
	for i in range(count):
		var gain := pow(light_step,float(index-i))
		var lit := Color(minf(1.0,linear.r*gain),minf(1.0,linear.g*gain),minf(1.0,linear.b*gain)).linear_to_srgb()
		result.append([roundf(lit.r*255.0),roundf(lit.g*255.0),roundf(lit.b*255.0)])
	return result

static func _padded(tones: Array) -> PackedVector3Array:
	var packed := PackedVector3Array()
	for tone: Array in tones: packed.append(Vector3(float(tone[0]),float(tone[1]),float(tone[2])))
	packed.resize(MAX_TONES)
	return packed
