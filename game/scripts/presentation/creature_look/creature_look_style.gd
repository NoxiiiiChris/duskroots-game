class_name CreatureLookStyle
extends RefCounted
## One individual's own look values (creature look part; Codex's read p,
## 2026-10-16): its element tint, its key ramp swap (KeyRamp: the
## Erzknacker's ore, the Hohlspinne's mark, a rock splinter's ground) and any
## further uniform its kind sets per individual. Never shared between
## individuals. A change is applied whole (`apply`): every value it holds is
## set again, a key ramp it no longer wears is cleared, so no value of an
## earlier dress stays behind.

## The element tint (Entity.ELEMENT_TINTS); null: the shader's own.
var tint: Variant = null
## The key ramp swap: tones from, tones to, the glow of the swapped tones;
## empty `swap_from`: none (cleared).
var swap_from: Array = []
var swap_to: Array = []
var swap_glow := 0.0
## Whether a key ramp was ever dressed (KeyRamp's rule: only a dressed pass
## has its swap set, to a ramp or cleared).
var key_dressed := false
## Further uniforms of this individual: name -> value.
var uniforms := {}
## Uniforms of this individual on its body pass alone (the Slime's tint and
## hit flash: its form's halo keeps its own colour), with their own record.
var body_uniforms := {}
## The uniforms the last apply set (tint and further ones): one no longer
## held goes back to the shader's default at the next apply.
var _applied := {}
var _body_applied := {}

## Wears `creature`'s key ramp variant (KeyRamp.dress); an unknown variant
## wears none (fails closed: never a wrong swap). True when it swaps.
func key_variant(creature: String, variant: String, glow: float = 0.0) -> bool:
	var entry: Dictionary = KeyRamp.table().get(creature,{}).get("variants",{}).get(variant,{})
	if entry.is_empty():
		key_swap([],[])
		return false
	key_swap(KeyRamp.ramp(creature),entry.ramp,glow if bool(entry.glow) else 0.0)
	return true

## Swaps the tones `from` for `to` (KeyRamp.swap's rules: equal counts, at
## most KeyRamp.MAX_TONES; anything else wears none).
func key_swap(from: Array, to: Array, glow: float = 0.0) -> void:
	key_dressed = true
	var valid := from.size()==to.size() and not from.is_empty() and from.size()<=KeyRamp.MAX_TONES
	swap_from = from.duplicate() if valid else []
	swap_to = to.duplicate() if valid else []
	swap_glow = glow if valid else 0.0

## Sets every value on each pass whose shader takes it (KeyRamp's swap on the
## body pass only, as KeyRamp dressed it).
func apply(passes: Array[ShaderMaterial]) -> void:
	var held := uniforms.duplicate()
	if tint!=null: held["element_tint"] = tint
	for index in range(passes.size()):
		var material := passes[index]
		# A value an earlier dress set and this one does not hold: the shader's default (null).
		for uniform_name: String in _applied:
			if not held.has(uniform_name): material.set_shader_parameter(uniform_name,null)
		for uniform_name: String in held: material.set_shader_parameter(uniform_name,held[uniform_name])
		if index==0:
			# One no longer held on the body: what every pass holds, else the shader's default.
			for uniform_name: String in _body_applied:
				if not body_uniforms.has(uniform_name): material.set_shader_parameter(uniform_name,held.get(uniform_name))
			for uniform_name: String in body_uniforms: material.set_shader_parameter(uniform_name,body_uniforms[uniform_name])
		# A dressed body pass wears its ramp or is cleared; one never dressed keeps the shader's default.
		if index==0 and key_dressed and FrameReader.takes(material.shader,"swap_count"):
			if swap_from.is_empty(): KeyRamp.clear(material)
			else: KeyRamp.swap(material,swap_from,swap_to,swap_glow)
	_applied = held
	_body_applied = body_uniforms.duplicate()
