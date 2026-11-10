class_name FirnhauerFigure
extends LayeredFigure
## What a Firnhauer, its juvenile or its calf looks like (user 2026-10-31): a layered figure on coded pages
## (tools/blender_pixel/coded_sheets.py). Its crystals and tusks are lit from inside: their pixels keep their painted
## tones and each flicker group steps on its own (runtime.glow: flicker_ms, the calm and the threat gains; a clip of
## threat_clips runs at threat strength). The adult and the juvenile have one real light at the crest in two states
## (runtime.glow.light); the calf none. A clip lies in one load unit (LookContract.unit_of_key): a look shows the base's frames, or a unit's
## once its owner told the figure it is held (hold_unit), swapped at present with the pose, as an Ancient's ground set
## is (AncientFigure). A clip of a unit not held shows the rest pose (fails closed); so does a ground set not held.

## As many groups as a page's codes name (coded_sheets.py, the shader's frame_group_gain).
const GAIN_GROUPS := 16
## No band colour: its lit pixels are the page's codes, and a painted tone must never match a band.
const NO_BAND := Vector3(-1000.0,-1000.0,-1000.0)
const HALO_PASS := 1
const GAIN_UNIFORM := "frame_group_gain"
## Its own sprites lie on this render layer alone, which its light leaves out: the light shines on the world round it
## and never washes out its own fur (the crystals are lit from inside already).
const OWN_LAYER := 1<<19
const ALL_LAYERS := 0xFFFFFFFF

## Its export's root (the base unit's key), set before `configure`.
var root := ""
## Whether its clip runs at threat strength now, and each group's gain this moment.
var threat := false
var gains := PackedFloat32Array()
## The further ground worn (a set's name; "": the base's).
var ground_worn := ""
var _glow: Dictionary
var _next_step_ms := PackedInt64Array()
var _rng := RandomNumberGenerator.new()
var _held_units := {}
var _threat_of_clip := {}

func configure(with_library: Dictionary, part: String = LookContract.BODY) -> bool:
	if not super.configure(with_library,part): return false
	_glow = runtime.glow
	for look: CreatureLook in [body_look,fx_look]:
		for material: ShaderMaterial in look.passes: material.set_shader_parameter("crack_colour",NO_BAND)
	gains.resize(GAIN_GROUPS)
	_next_step_ms.resize(GAIN_GROUPS)
	_rng.seed = get_instance_id()
	_body_state.pass_values[HALO_PASS]["halo_strength"] = float(_glow.halo_strength)
	_fx_state.pass_values[HALO_PASS]["halo_strength"] = 0.0
	light.light_color = Color8(int(_glow.colour[0]),int(_glow.colour[1]),int(_glow.colour[2]))
	light.light_cull_mask = ALL_LAYERS^OWN_LAYER
	visual.layers = OWN_LAYER
	fx_visual.layers = OWN_LAYER
	return true

## The load unit of `clip` ("": the base).
func unit_of(clip: String) -> String:
	return str(data.load_units.clips.get(clip,""))

## Whether `clip` can be shown now: it is of its export and its unit is held.
func can_show(clip: String) -> bool:
	if not data.timing_ms.has(clip): return false
	var unit := unit_of(clip)
	return unit.is_empty() or _held_units.has(unit)

## Whether the looks hold `unit`'s frames.
func holds(unit: String) -> bool:
	return _held_units.has(unit)

## The looks hold the frames of `unit`, which its owner has loaded (CreatureLibraries keeps it under the owner's name);
## false while it is not there.
func hold_unit(unit: String) -> bool:
	var held := Creature.held_library(CreatureLibraries.part(root,unit))
	if held.is_empty(): return false
	var frames: Dictionary = held.channel_frames
	if frames.get(LookContract.BODY) is SpriteFrames: body_look.hold_ground(unit,frames[LookContract.BODY])
	if frames.get(LookContract.FX) is SpriteFrames: fx_look.hold_ground(unit,frames[LookContract.FX])
	_held_units[unit] = true
	return true

## The looks let go of `unit`: from the next present its clips show the rest pose and its pages can be released.
func let_go(unit: String) -> void:
	_held_units.erase(unit)
	body_look.drop_ground(unit)
	fx_look.drop_ground(unit)
	if ground_worn==unit: ground_worn = ""

## The further ground set `unit` ("set:stone"; ""): worn on the clips it has, once it is held.
func wear_ground(unit: String) -> void:
	ground_worn = unit

## Shows a pose in its look units; `glow` and `pulse` are the layered figure's and mean nothing here: the crystals
## and the light go by the clip's state.
func present(clip: String, facing: String, pose: int, shown: bool, _glow_gain: float = 1.0, _pulse: float = 0.0) -> void:
	var at := clip if can_show(clip) else str(runtime.rest_clip)
	var step := pose if at==clip else 0
	var animation := at+"_"+facing
	var unit := unit_of(at)
	_body_state.ground = unit if not unit.is_empty() else LookContract.OWN_GROUND
	_fx_state.ground = _fx_unit(at,unit)
	body_look.wear(_body_state.ground)
	fx_look.wear(_fx_state.ground)
	var has_body: bool = not at in data.get("only_fx",[]) and visual.sprite_frames.has_animation(animation)
	visual.visible = shown and has_body
	if has_body:
		visual.animation = animation
		visual.frame = step
	var has_fx := fx_visual.sprite_frames.has_animation(animation)
	fx_visual.visible = shown and has_fx
	if has_fx:
		fx_visual.animation = animation
		fx_visual.frame = step
	_flicker(Time.get_ticks_msec(),_is_threat(at))
	_show_light(shown)
	_present()
	_body_state.pass_values[0].erase(GAIN_UNIFORM)
	_body_state.pass_values[HALO_PASS].erase(GAIN_UNIFORM)

## The set that holds the effects of `clip`: the worn ground's where that has them, else its unit's.
func _fx_unit(clip: String, unit: String) -> String:
	if not ground_worn.is_empty() and _held_units.has(ground_worn):
		var sets: Dictionary = (data.fx.clips.get(clip,{}) as Dictionary).get("frames",{})
		if sets.has(ground_worn.trim_prefix(LookContract.SET_PART)): return ground_worn
	return unit if not unit.is_empty() else LookContract.OWN_GROUND

func _is_threat(clip: String) -> bool:
	if not _threat_of_clip.has(clip):
		var found := false
		for pattern: Variant in _glow.threat_clips: found = found or clip.match(str(pattern))
		_threat_of_clip[clip] = found
	return _threat_of_clip[clip]

## Each group steps on by itself; a change of state steps all at once.
func _flicker(now_ms: int, threat_now: bool) -> void:
	var changed := threat_now!=threat
	threat = threat_now
	var table: Array = _glow.threat_gains if threat else _glow.calm_gains
	var stepped := false
	for group in range(GAIN_GROUPS):
		if not changed and now_ms<_next_step_ms[group]: continue
		gains[group] = float(table[_rng.randi()%table.size()])
		_next_step_ms[group] = now_ms+_rng.randi_range(int(_glow.flicker_ms[0]),int(_glow.flicker_ms[1]))
		stepped = true
	if not stepped: return
	_body_state.pass_values[0][GAIN_UNIFORM] = gains
	_body_state.pass_values[HALO_PASS][GAIN_UNIFORM] = gains

## The one real light at its crest, reaching its state's range along the ground from up there, in its state's strength,
## stepping with its crystals (no light on a calf).
func _show_light(shown: bool) -> void:
	var real: Variant = _glow.get("light")
	if not real is Dictionary or not shown:
		light.visible = false
		return
	var sum := 0.0
	for gain: float in gains: sum += gain
	var height := float(real.height_m)
	light.omni_range = Vector2(float(real.threat_range_m if threat else real.calm_range_m),height).length()
	light.light_energy = float(real.threat_energy if threat else real.calm_energy)*sum/float(GAIN_GROUPS)
	light.position = Vector3(0.0,height,0.0)
	light.visible = light.light_energy>0.0
