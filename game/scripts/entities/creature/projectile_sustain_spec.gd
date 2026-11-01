class_name ProjectileSustainSpec
extends RefCounted
## What a projectile carries with it while it flies, beside its trail and
## light (bolt v2 sustain, user 2026-10-21; looks 2026-10-25): a wisp of
## smoke, steam or dust behind it in the elements that have one, motes
## orbiting its core and a contact shadow on the ground under it. The
## `sustain` block of a ProjectileSpec; ProjectileSustain shows it. Refused
## whole with its spec when its data is wrong (fails closed).

## The wisp's particle preset (PixelParticles) and how often it is shed (s);
## element -> its ramp of colours (first, middle, last); an element without
## one sheds no wisp.
var wisp_particle := ""
var wisp_every := 0.0
var wisp_colours := {}
## The motes: how many, their orbit's radius round the core (m), the time
## of one turn (s) and their size in texels (PixelParticles.TEXEL), each
## twinkling between the two on the beat; 0 motes: none.
var mote_count := 0
var mote_radius_m := 0.0
var mote_turn_s := 0.0
var mote_texels: Array[int] = []
## The contact shadow's ground ellipse (m, screen width and depth; ZERO:
## none) and how high over the ground it still shows (m).
var shadow_size := Vector2.ZERO
var shadow_reach_m := 0.0

## The sustain of `data` (a spec's `sustain` block); its faults go to `errors`.
static func read(data: Variant, errors: PackedStringArray) -> ProjectileSustainSpec:
	var sustain := ProjectileSustainSpec.new()
	if not data is Dictionary:
		errors.append("sustain %s" % str(data))
		return sustain
	if (data as Dictionary).has("wisp"): sustain._read_wisp(data.wisp,errors)
	if (data as Dictionary).has("motes"): sustain._read_motes(data.motes,errors)
	if (data as Dictionary).has("shadow"): sustain._read_shadow(data.shadow,errors)
	return sustain

## The wisp's colours in `element_id` (empty: it sheds none there).
func wisp_for(element_id: String) -> Array[Color]:
	var colours: Array[Color] = []
	colours.assign(wisp_colours.get(element_id,[]))
	return colours

func _read_wisp(data: Variant, errors: PackedStringArray) -> void:
	var wisp: Dictionary = data if data is Dictionary else {}
	wisp_particle = str(wisp.get("particle",""))
	if not PixelParticles.PRESETS.has(wisp_particle): errors.append("wisp particle %s" % wisp_particle)
	wisp_every = ProjectileSpec._positive(wisp,"every",errors)
	var colours: Dictionary = wisp.get("colours",{}) if wisp.get("colours") is Dictionary else {}
	if colours.is_empty(): errors.append("a wisp in no element")
	for element_id: Variant in colours:
		if not str(element_id) in Entity.all_elements(): errors.append("wisp element %s" % str(element_id))
		var ramp: Array[Color] = []
		for colour: Variant in (colours[element_id] if colours[element_id] is Array else [null]):
			if colour is Array and (colour as Array).size()==3: ramp.append(Color8(int(colour[0]),int(colour[1]),int(colour[2])))
			else: errors.append("wisp colour %s" % str(colour))
		wisp_colours[str(element_id)] = ramp

func _read_motes(data: Variant, errors: PackedStringArray) -> void:
	var motes: Dictionary = data if data is Dictionary else {}
	var count: Variant = motes.get("count")
	mote_count = int(count) if (count is int or count is float) and float(count)>=1.0 else 0
	if mote_count==0: errors.append("mote count %s" % str(count))
	mote_radius_m = ProjectileSpec._positive(motes,"radius_m",errors)
	mote_turn_s = ProjectileSpec._positive(motes,"turn_s",errors)
	var texels: Variant = motes.get("texels")
	if texels is Array and (texels as Array).size()==2 and int(texels[0])>=1 and int(texels[1])>=int(texels[0]):
		mote_texels.assign([int(texels[0]),int(texels[1])])
	else: errors.append("mote texels %s" % str(texels))

func _read_shadow(data: Variant, errors: PackedStringArray) -> void:
	var shadow: Dictionary = data if data is Dictionary else {}
	var size: Variant = shadow.get("size_m")
	if size is Array and (size as Array).size()==2 and float(size[0])>0.0 and float(size[1])>0.0: shadow_size = Vector2(float(size[0]),float(size[1]))
	else: errors.append("shadow size %s" % str(size))
	shadow_reach_m = ProjectileSpec._positive(shadow,"reach_m",errors)
