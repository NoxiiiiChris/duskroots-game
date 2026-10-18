class_name LookProbeLook
extends Node
## The look probe's variants (visual-finish.md §16.11): one dictionary of
## parameters per variant, applied to a shot (day, dusk, night, rain). The
## defaults are first proposals; every value is the user's decision on the
## probe's images. "today" is the game as it stands (App.apply_atmosphere,
## the build kit's lantern light, no lit window, no glow, no new effect),
## the baseline of every comparison. A value given as a Dictionary keyed by
## shot is that shot's value.

const DEFAULTS := {
	"sky":"probe","sky_overrides":{},"ambient_scale":1.0,
	"soft":true,"soft_exponent":2.0,
	"lantern_colour":Color(1.0,0.72,0.42),"lantern_energy":1.6,"lantern_range":6.5,
	"window_lit":true,"window_colour":Color(1.0,0.78,0.5),"window_energy":0.55,"window_range":3.5,
	"rift_range":5.0,
	"glow":"halo","glow_intensity":2.0,"glow_strength":1.0,"glow_bloom":0.0,"glow_threshold":0.9,"shine_energy":2.5,
	"halo_size":2.2,"halo_strength":0.5,"halo_softness":2.2,"halo_window_share":0.8,"halo_rift":false,"halo_rift_share":0.7,
	"mask":true,"stripe_energy":40.0,"stripe_lamp_size":0.06,"dapple_count":150,"dapple_size":0.22,
	"shafts":true,"shaft_strength":{"day":0.6,"dusk":0.25,"night":0.12,"rain":0.0},"shaft_width":0.9,"dust":true,"dust_strength":0.8,
	"mist":true,"mist_density":{"day":0.08,"dusk":0.32,"night":0.28,"rain":0.38},
	"mist_colour":{"day":Color(0.86,0.9,0.92),"dusk":Color(0.6,0.65,0.86),"night":Color(0.5,0.58,0.8),"rain":Color(0.48,0.54,0.68)},
	"mist_scale":0.18,"mist_lake":1.5,"mist_reach":14.0,"mist_rim":8.0,"mist_sky_share":0.5,
	"rain":{"day":false,"dusk":false,"night":false,"rain":true},"wetness":0.85,
	"streak_length":1.4,"streak_width":0.22,"streak_strength":0.5,
	"water_mirror":{"day":0.0,"dusk":0.35,"night":0.45,"rain":0.6},
	"drops":2500,"drop_colour":Color(0.72,0.8,0.94),"drop_opacity":0.35,"drop_speed":8.0,"drop_slant":Vector2(0.22,0.08),
	"twins":true,"twin_darkness":0.45,"twin_reach":1.0,"twin_tint":Color(0.04,0.05,0.09),
	"figure":"probe","figure_normals":false,"figure_diffuse":1.0,"figure_glint":0.5,"figure_glint_roughness":0.45,
	"figure_rim":0.6,"figure_rim_width":0.4,"figure_moon_rim":true,
	"buffer":"today","render_step":"high","texel_k":3,"texel_m":1.0,
	"outline":false,"outline_jump":0.35,"outline_darkness":0.45,"outline_thickness":1.0,"outline_inner":true,
}
## The user's picks (2026-10-18): round 1 glow "halo", soft_exponent 2, the
## moon's yaw 180, the sky keys as proposed; round 2 the stronger shafts with
## dust, stripe_energy 40, dapples, mist, rain and twins as proposed; round
## 3 the figure lit by the lamps without its normal pass (figure_normals
## false), today's picture (buffer "today") and no outline. Without the
## normal pass the figure's rim terms stay at zero: the ground normal meets
## the iso camera at VIEW_SIN, inside 1 - figure_rim_width.
## Named variants: overrides of DEFAULTS.
const VARIANTS := {
	"probe":{},
	"glow_engine":{"glow":"engine"},
	"glow_halo":{"glow":"halo"},
	"glow_engine_strong":{"glow":"engine","glow_intensity":3.0,"glow_bloom":0.1,"glow_threshold":0.8},
	"glow_none":{"glow":""},
	"hard_falloff":{"soft":false},
	"soft_wide":{"soft_exponent":1.2},
	"soft_tight":{"soft_exponent":3.5},
	"moon_as_sun":{"sky_overrides":{"yaw":-90.0}},
	"stripes_bright":{"stripe_energy":80.0,"window_energy":0.0},
	"twin_debug":{"twin_darkness":1.0,"twin_tint":Color(1.0,0.0,0.0)},
	"shafts_strong":{"shaft_strength":{"day":0.6,"dusk":0.25,"night":0.12,"rain":0.0}},
	"shafts_off":{"shafts":false},
	"dust_off":{"dust":false},
	"stripes_soft":{"stripe_lamp_size":0.18},
	"stripes_strong":{"stripe_energy":40.0},
	"dapples_dense":{"dapple_count":320,"dapple_size":0.16},
	"dapples_big":{"dapple_count":90,"dapple_size":0.35},
	"dapples_off":{"mask":false},
	"mist_thin":{"mist_density":{"day":0.04,"dusk":0.16,"night":0.14,"rain":0.19}},
	"mist_thick":{"mist_density":{"day":0.16,"dusk":0.6,"night":0.55,"rain":0.7}},
	"mist_off":{"mist":false},
	"wet_less":{"wetness":0.5},
	"streaks_strong":{"streak_strength":1.0},
	"streaks_long":{"streak_length":2.4,"streak_width":0.18},
	"twins_light":{"twin_darkness":0.25},
	"twins_dark":{"twin_darkness":0.65},
	"twins_off":{"twins":false},
	"ambient_up":{"ambient_scale":1.35},
	"ambient_down":{"ambient_scale":0.7},
	"figure_flat":{"figure_normals":false},
	"figure_normals":{"figure_normals":true},
	"figure_today":{"figure":"today"},
	"today_buffer":{"buffer":"today"},
	"texel":{"buffer":"texel"},
	"texel_k4":{"buffer":"texel","texel_k":4},
	"texel_m2":{"buffer":"texel","texel_k":2,"texel_m":2.0},
	"medium":{"render_step":"medium"},
	"outline":{"outline":true},
	"outline_outer":{"outline":true,"outline_inner":false},
	"texel_outline":{"buffer":"texel","outline":true},
	"outline_thick":{"outline":true,"outline_thickness":3.0},
}
## Today's night factor per shot (App.apply_atmosphere).
const TODAY_NIGHT := {"day":0.0,"dusk":0.5,"night":1.0,"rain":1.0}
const STRUCTURE_SHADER := preload("res://art/shaders/probe/dr_probe_structure.gdshader")
const OFF := {"mask":false,"shafts":false,"mist":false,"rain":false,"twins":false,"water_mirror":0.0,"figure":"today"}

var app: Node
var stage: LookProbeStage
var lights: LookProbeLights
var mask: LookProbeLightMask
var shafts: LookProbeShafts
var mist: LookProbeMist
var rain: LookProbeRain
var twins: LookProbeTwins
var figure: LookProbeFigure
## Where the light mask of each shot is saved for review ("": not), "%s" the shot.
var mask_dump := ""
## StructureLooks material -> its probe twin (dr_probe_structure).
var _structure_looks := {}

func setup(owner_app: Node, probe_stage: LookProbeStage) -> void:
	app = owner_app
	stage = probe_stage
	lights = LookProbeLights.new()
	lights.name = "ProbeLights"
	stage.add_child(lights)
	lights.setup(stage)
	mask = LookProbeLightMask.new()
	shafts = LookProbeShafts.new()
	shafts.name = "ProbeShafts"
	stage.add_child(shafts)
	shafts.setup()
	mist = LookProbeMist.new()
	mist.name = "ProbeMist"
	stage.add_child(mist)
	mist.setup()
	rain = LookProbeRain.new()
	rain.name = "ProbeRain"
	stage.add_child(rain)
	rain.setup()
	twins = LookProbeTwins.new()
	twins.name = "ProbeTwins"
	stage.add_child(twins)
	figure = LookProbeFigure.new()
	figure.setup(stage.player)

## Sets a probe global shader parameter where project.godot declares it
## (RenderingServer's own list of them answers in the editor only).
static func set_global(name: StringName, value: Variant) -> void:
	if ProjectSettings.has_setting("shader_globals/"+name): RenderingServer.global_shader_parameter_set(name,value)

## The variant `name` for `shot`, with every per-shot value resolved.
static func variant(name: String, shot: String) -> Dictionary:
	var look := DEFAULTS.duplicate()
	look.merge(VARIANTS.get(name,{}),true)
	for key: String in look:
		if look[key] is Dictionary and (look[key] as Dictionary).has(shot): look[key] = look[key][shot]
	return look

## Sets the shot (`shot`: a LookProbeSky key) in the variant `name`;
## returns the variant's values.
func apply(shot: String, name: String) -> Dictionary:
	var look: Dictionary
	var night: float
	var lamps := 1.0
	if name=="today":
		night = TODAY_NIGHT[shot]
		# The probe's keys turn the sun's yaw; App.apply_atmosphere sets only its pitch.
		app.sun.rotation_degrees = Vector3(app.sun.rotation_degrees.x,app.SUN_YAW_DEGREES,0.0)
		app.apply_atmosphere(night)
		stage.set_night(night)
		look = _today(shot)
	else:
		look = variant(name,shot)
		night = LookProbeSky.apply(app,shot,look.sky_overrides,float(look.ambient_scale))
		stage.player.glow.set_night_factor(night)
		lamps = float(LookProbeSky.KEYS[shot].lamps)
	_structures(name!="today")
	figure.apply(look)
	lights.apply(look,night,lamps)
	_mask(look,shot)
	var sun: DirectionalLight3D = app.sun
	shafts.lay(stage.crown_tree,-sun.basis.z,sun.light_color,look)
	var lake := LookProbeStage.ground_at(LookProbeStage.LAKE_AT)
	mist.apply(look,lake,LookProbeStage.LAKE_RADIUS)
	rain.apply(look,lights.pooled)
	twins.lay(stage.casters(),lights.pooled,(app.camera as Camera3D).global_transform.basis.x,look)
	return look

## The house and lantern in the probe's light (dr_probe_structure) or in
## the build kit's own materials (today).
func _structures(probe: bool) -> void:
	for mesh: MeshInstance3D in [stage.house.body,stage.lantern_body]:
		for i in range(mesh.mesh.get_surface_count()):
			var own := mesh.mesh.surface_get_material(i)
			mesh.set_surface_override_material(i,_structure_look(own) if probe else null)

func _structure_look(own: Material) -> Material:
	var standard := own as StandardMaterial3D
	if standard==null or standard.shading_mode!=BaseMaterial3D.SHADING_MODE_PER_PIXEL or standard.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED: return null
	if not _structure_looks.has(standard):
		var material := ShaderMaterial.new()
		material.shader = STRUCTURE_SHADER
		if standard.albedo_texture!=null: material.set_shader_parameter("albedo_texture",standard.albedo_texture)
		material.set_shader_parameter("albedo",standard.albedo_color)
		material.set_shader_parameter("uv1_scale",standard.uv1_scale)
		_structure_looks[standard] = material
	return _structure_looks[standard]

func _mask(look: Dictionary, shot: String) -> void:
	mask.clear()
	var on := bool(look.mask)
	if on:
		if stage.house.lit: mask.stripes(stage.house,look.window_colour,float(look.stripe_energy),float(look.stripe_lamp_size))
		if shot=="day":
			var sun: DirectionalLight3D = app.sun
			mask.dapples(stage.crown_tree,-sun.basis.z,int(look.dapple_count),float(look.dapple_size),LookProbeShafts.SEED)
	mask.show(on)
	if not mask_dump.is_empty() and on: mask.image.save_png(mask_dump % shot)

## Today's lights as the game draws them (StructurePieces, PlayerGlow), and
## none of the probe's effects.
func _today(shot: String) -> Dictionary:
	var look := variant("probe",shot)
	look.merge({"soft":false,"window_lit":false,"glow":"","lantern_colour":StructurePieces.WARM_LIGHT,
		"lantern_range":LookProbeStage.LANTERN_RANGE,"rift_range":PlayerGlow.RIFT_LIGHT_RANGE},true)
	look.merge(OFF,true)
	look["lantern_energy"] = stage.lantern_light.light_energy
	return look
