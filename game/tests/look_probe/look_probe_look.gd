class_name LookProbeLook
extends Node
## The look probe's variants (visual-finish.md §16.11): one dictionary of
## parameters per variant, applied to a shot (day, dusk, night, rain). The
## defaults are first proposals; every value is the user's decision on the
## probe's images. "today" is the game as it stands (App.apply_atmosphere,
## the build kit's lantern light, no lit window, no glow, no new effect),
## the baseline of every comparison. A value given as a Dictionary keyed by
## shot is that shot's value (a shot without its own takes the value of the
## shot it is like, SHOTS).
##
## The six blocks of 2026-10-23 (user: liquid reflections, cloud shadows, a
## rim light at night, a thunderstorm, one shared wind, water caustics) sit
## in the same variants: LookProbeWind, LookProbeClouds, LookProbeMirrors,
## LookProbeWater, LookProbeShine and LookProbeStorm, each block with an
## "_off" variant beside it.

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
	# One shared wind (§16.3 item 7, WorldWind): its direction (ground x z),
	# strength (world_wind), the air's drift (m/s) and the gust bands (the
	# world's own), the cat's paws on the water, the grass.
	"wind":true,"wind_dir":WorldWind.DIRECTION,
	"wind_strength":{"day":1.0,"dusk":0.8,"night":0.6,"rain":1.6,"storm_day":2.6,"storm_night":2.6},
	"wind_speed":{"day":3.0,"dusk":2.0,"night":1.5,"rain":4.0,"storm_day":9.0,"storm_night":9.0},
	"gust_metres":WorldWind.GUST_METRES,"gust_speed":WorldWind.GUST_SPEED,"gust_width":WorldWind.GUST_WIDTH,"gust_water":0.18,"grass":true,
	# Clouds (§16.2 item 3): their cover, size (m a feature), height (m),
	# the shadow's darkness and edge, the figure's share of it.
	"clouds":true,"cloud_cover":{"day":0.45,"dusk":0.4,"night":0.0,"rain":0.85,"storm_day":0.95,"storm_night":0.95},
	"cloud_size":12.0,"cloud_height":60.0,"cloud_softness":0.12,"cloud_figure":0.5,
	"cloud_darkness":{"day":0.55,"dusk":0.45,"night":0.4,"rain":0.6,"storm_day":0.75,"storm_night":0.7},
	# The sky mirror (§16.6 R2): its share, the sky and cloud colours in it,
	# the sun's or moon's disc (colour, radius m; where it shows: disc_at,
	# screen metres from the centre), the stars, the ripples' wobble (m).
	"sky_mirror":{"day":0.2,"dusk":0.45,"night":0.5,"rain":0.35,"storm_day":0.35,"storm_night":0.4},
	"sky_colour":{"day":Color("a6bfcc"),"dusk":Color("31448a"),"night":Color("101a38"),"rain":Color("141c30"),"storm_day":Color("56625e"),"storm_night":Color("0c1018")},
	"cloud_colour":{"day":Color("eef1f2"),"dusk":Color("7a78b0"),"night":Color("2c3456"),"rain":Color("222a40"),"storm_day":Color("3c4441"),"storm_night":Color("1a1f28")},
	"disc_colour":{"day":Color("fff0d0"),"dusk":Color("c8d0ff"),"night":Color("dfe6ff"),"rain":Color("8a96b8"),"storm_day":Color.BLACK,"storm_night":Color.BLACK},
	"disc_size":{"day":0.3,"dusk":0.0,"night":0.3,"rain":0.0,"storm_day":0.0,"storm_night":0.0},"disc_at":Vector2(13.5,4.4),
	"stars":{"day":0.0,"dusk":0.0015,"night":0.006,"rain":0.0,"storm_day":0.0,"storm_night":0.0},"star_light":0.9,"sky_wobble":0.35,
	# Mirror twins (§16.6 R1): the image's opacity, fade, darkening and the
	# water's tint (a: its share), the ripples (texels, rows), the clip;
	# ice: dimmer and softer.
	"mirrors":true,"mirror_strength":0.75,"mirror_fade":0.4,"mirror_darkness":0.2,"mirror_tint":Color(0.17,0.52,0.70,0.2),
	"mirror_ripple_px":1.0,"mirror_ripple_rows":2.0,"mirror_clip":0.02,
	"ice_mirror":0.3,"ice_soft":0.6,"ice_tint":Color(0.62,0.8,0.91,0.35),"ice_clip":0.03,
	# The rim light (§16.3 item 10): on figures and creatures, on props, its
	# width (texels), the moon's share; at night only (user: night and rain).
	"rim_figure":{"day":0.0,"dusk":0.0,"night":1.6,"rain":1.6,"storm_day":0.0,"storm_night":1.6},
	"rim_prop":0.0,"rim_width":1.0,"rim_moon":1.0,
	# Glints (§16.6 R5): on wet stone (times the wetness), crystals, ice and
	# the rift's core; the facets' tilt, the highlight's power, the cut, the
	# twinkle.
	"glint_stone":{"day":0.0,"dusk":0.0,"night":0.0,"rain":1.6,"storm_day":1.2,"storm_night":1.6},
	"glint_crystal":1.2,"glint_ice":1.2,"glint_rift":0.6,"glint_tilt":0.6,"glint_power":48.0,"glint_cut":0.85,"glint_twinkle":0.3,
	# Caustics: under the water and thrown back above it (reach m), the
	# web's cells per metre and drift (m/s).
	"caustics":{"day":0.8,"dusk":0.45,"night":0.3,"rain":0.0,"storm_day":0.0,"storm_night":0.0},
	"caustic_cells":0.9,"caustic_speed":0.25,"caustic_reach":0.6,
	# The thunderstorm (§16.5 W2-W4): its strike's light (colour, energy,
	# range m), the second stroke's share, the bolt's colours and strength,
	# the after-image, the sun's burst, the sheet lightning on the ambient
	# light and the clouds, a strike's light on the clouds; the still's
	# moment on the timeline (LookProbeStorm) and A9's "flash off".
	"storm":{"day":false,"dusk":false,"night":false,"rain":false,"storm_day":true,"storm_night":true},"strike_at":Vector2(12.6,0.8),
	"strike_colour":Color(0.82,0.88,1.0),"strike_energy":5.0,"strike_range":14.0,"restrike":0.7,
	"bolt_colour":Color(0.96,0.97,1.0),"bolt_glow":Color(0.62,0.66,1.0),"bolt_strength":1.0,"after_image":0.8,
	"sun_burst":1.5,"sheet_ambient":0.8,"sheet_clouds":1.5,"strike_clouds":1.0,"storm_time":0.3,"flash_off":false,
}
## The user's picks of the six blocks (2026-10-23, round 1 on the sheets
## b1-b9 and g1-g5): every block as proposed, except the glints sparser
## (cut 0.85) and the rim light on figures and creatures only (rim_prop 0).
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
	# The six blocks of 2026-10-23.
	"wind_off":{"wind":false},
	"gusts_strong":{"gust_width":0.35,"gust_water":0.3},
	"gusts_wide":{"gust_metres":18.0},
	"grass_off":{"grass":false},
	"clouds_off":{"clouds":false},
	"clouds_thin":{"cloud_cover":0.25},
	"clouds_thick":{"cloud_cover":0.65},
	"clouds_big":{"cloud_size":55.0},
	"clouds_soft":{"cloud_softness":0.25},
	"clouds_dark":{"cloud_darkness":0.75},
	"figure_unclouded":{"cloud_figure":0.0},
	"figure_clouded":{"cloud_figure":1.0},
	"sky_off":{"sky_mirror":0.0},
	"sky_strong":{"sky_mirror":{"day":0.5,"dusk":0.7,"night":0.75,"rain":0.55,"storm_day":0.55,"storm_night":0.6}},
	"sky_weak":{"sky_mirror":{"day":0.15,"dusk":0.25,"night":0.3,"rain":0.2,"storm_day":0.2,"storm_night":0.25}},
	"stars_dense":{"stars":{"day":0.0,"dusk":0.004,"night":0.015,"rain":0.0,"storm_day":0.0,"storm_night":0.0}},
	"moon_off":{"disc_size":0.0},
	"moon_big":{"disc_size":{"day":0.9,"dusk":0.6,"night":0.8,"rain":0.0,"storm_day":0.0,"storm_night":0.0}},
	"sky_calm":{"sky_wobble":0.1},
	"sky_wavy":{"sky_wobble":0.7},
	"mirrors_off":{"mirrors":false},
	"mirrors_strong":{"mirror_strength":0.9,"mirror_darkness":0.1,"mirror_fade":0.2},
	"mirrors_weak":{"mirror_strength":0.5,"mirror_fade":0.6},
	"mirrors_calm":{"mirror_ripple_px":0.0},
	"mirrors_wavy":{"mirror_ripple_px":2.0,"mirror_ripple_rows":1.0},
	"mirrors_nofade":{"mirror_fade":0.0},
	"mirror_debug":{"mirror_strength":1.0,"mirror_fade":0.0,"mirror_darkness":0.0,"mirror_tint":Color(1.0,0.0,0.0,1.0)},
	"rim_off":{"rim_figure":0.0,"rim_prop":0.0},
	"rim_strong":{"rim_figure":3.0},
	"rim_soft":{"rim_figure":0.8},
	"rim_two":{"rim_width":2.0},
	"rim_props":{"rim_prop":{"day":0.0,"dusk":0.0,"night":0.8,"rain":0.8,"storm_day":0.0,"storm_night":0.8}},
	"rim_dusk":{"rim_figure":{"day":0.0,"dusk":1.6,"night":1.6,"rain":1.6,"storm_day":0.0,"storm_night":1.6}},
	"glints_off":{"glint_stone":0.0,"glint_crystal":0.0,"glint_ice":0.0,"glint_rift":0.0},
	"glints_proposed":{"glint_cut":0.7},
	"glints_dense":{"glint_cut":0.5},
	"glints_still":{"glint_twinkle":0.0},
	"caustics_off":{"caustics":0.0},
	"caustics_strong":{"caustics":{"day":1.4,"dusk":0.8,"night":0.55,"rain":0.0,"storm_day":0.0,"storm_night":0.0}},
	"caustics_fine":{"caustic_cells":1.6},
	"caustics_coarse":{"caustic_cells":0.5},
	"caustics_shore_off":{"caustic_reach":0.0},
	"storm_calm":{"storm_time":0.3},
	"strike":{"storm_time":0.62},
	"restrike":{"storm_time":0.72},
	"after":{"storm_time":1.0},
	"sheet":{"storm_time":2.02},
	"flash_off":{"storm_time":0.75,"flash_off":true},
	"storm_off":{"storm":false},
}
## Scene 1's shots (user 2026-10-18 and 2026-10-23): the sky key, the shot
## whose values a shot without its own takes, the focus (screen metres from
## the centre), the camera's size (m) and the figure's place. The shore
## shots stand the figure on the lake's far bank for the mirror twins (R1);
## the storm shots show the thunderstorm (W2-W4) over the whole stage.
const SHOTS := {
	"dusk":{"sky":"dusk"},
	"night":{"sky":"night"},
	"rain":{"sky":"rain"},
	"day":{"sky":"day"},
	"shore_dusk":{"sky":"dusk","like":"dusk","at":Vector2(9.8,2.6),"zoom":14.5,"figure_at":Vector2(9.6,2.0)},
	"shore_night":{"sky":"night","like":"night","at":Vector2(9.8,2.6),"zoom":14.5,"figure_at":Vector2(9.6,2.0)},
	"storm_day":{"sky":"storm_day","like":"rain"},
	"storm_night":{"sky":"storm_night","like":"rain"},
}
## The water's level (m) in scene 1.
const WATER_HEIGHT := float(LookProbeStage.WATER_LEVEL)*TerrainEdits.STEP_METRES
## The band the water lights from below reaches this far from it (m).
const WATER_REACH := 1.2
## Today's night factor per sky key (App.apply_atmosphere).
const TODAY_NIGHT := {"day":0.0,"dusk":0.5,"night":1.0,"rain":1.0,"storm_day":0.0,"storm_night":1.0}
const STRUCTURE_SHADER := preload("res://art/shaders/probe/dr_probe_structure.gdshader")
const OFF := {"mask":false,"shafts":false,"mist":false,"rain":false,"twins":false,"water_mirror":0.0,"figure":"today",
	"wind":false,"clouds":false,"sky_mirror":0.0,"mirrors":false,"rim_figure":0.0,"rim_prop":0.0,"glint_stone":0.0,
	"glint_crystal":0.0,"glint_ice":0.0,"glint_rift":0.0,"caustics":0.0,"storm":false}

var app: Node
var stage: LookProbeStage
var lights: LookProbeLights
var mask: LookProbeLightMask
var shafts: LookProbeShafts
var mist: LookProbeMist
var rain: LookProbeRain
var twins: LookProbeTwins
var figure: LookProbeFigure
var wind: LookProbeWind
var clouds: LookProbeClouds
var water: LookProbeWater
var mirrors: LookProbeMirrors
var storm: LookProbeStorm
## The shot and variant shown last (the storm's bursts lay the pool again).
var _shot := ""
var _look: Dictionary = {}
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
	wind = LookProbeWind.new()
	wind.name = "ProbeWind"
	stage.add_child(wind)
	wind.grow_grass(stage)
	clouds = LookProbeClouds.new()
	clouds.name = "ProbeClouds"
	stage.add_child(clouds)
	water = LookProbeWater.new()
	water.name = "ProbeWater"
	stage.add_child(water)
	water.build(stage.cells,LookProbeStage.CELL_METRES,mask,WATER_REACH)
	mirrors = LookProbeMirrors.new()
	mirrors.name = "ProbeMirrors"
	stage.add_child(mirrors)
	storm = LookProbeStorm.new()
	storm.name = "ProbeStorm"
	stage.add_child(storm)
	storm.setup()
	storm.burst_changed.connect(_storm_burst)
	lights.extra = [storm.strike_light]

## Sets a probe global shader parameter where project.godot declares it
## (RenderingServer's own list of them answers in the editor only).
static func set_global(name: StringName, value: Variant) -> void:
	if ProjectSettings.has_setting("shader_globals/"+name): RenderingServer.global_shader_parameter_set(name,value)

## The variant `name` for `shot`, with every per-shot value resolved (a
## shot without its own value takes the one of the shot it is like).
static func variant(name: String, shot: String) -> Dictionary:
	var look := DEFAULTS.duplicate()
	look.merge(VARIANTS.get(name,{}),true)
	var like := str((SHOTS.get(shot,{}) as Dictionary).get("like",shot))
	for key: String in look:
		if not look[key] is Dictionary: continue
		var values: Dictionary = look[key]
		if values.has(shot): look[key] = values[shot]
		elif values.has(like): look[key] = values[like]
	return look

## The focus of `shot` (a ground point) and its camera size (m; 0 keeps the
## capture's own).
static func focus(shot: String) -> Vector3:
	return LookProbeStage.ground_at((SHOTS.get(shot,{}) as Dictionary).get("at",Vector2.ZERO))

static func zoom(shot: String) -> float:
	return float((SHOTS.get(shot,{}) as Dictionary).get("zoom",0.0))

## Pins every clock of the probe at `time` (s; the stills), or lets them run
## from `time` on (`running`, the frame sequences).
func pin(time: float, running: bool = false) -> void:
	for clock: Variant in [clouds,water,storm]:
		clock.clock = time
		clock.pinned = not running

## Sets the shot (`shot`: a LookProbeSky key) in the variant `name`;
## returns the variant's values.
func apply(shot: String, name: String) -> Dictionary:
	var look: Dictionary
	var night: float
	var lamps := 1.0
	var spec: Dictionary = SHOTS.get(shot,{})
	var sky := str(spec.get("sky",shot))
	stage.player.global_position = LookProbeStage.ground_at(spec.get("figure_at",LookProbeStage.FIGURE_AT))
	if name=="today":
		night = TODAY_NIGHT[sky]
		# The probe's keys turn the sun's yaw; App.apply_atmosphere sets only its pitch.
		app.sun.rotation_degrees = Vector3(app.sun.rotation_degrees.x,app.SUN_YAW_DEGREES,0.0)
		app.apply_atmosphere(night)
		stage.set_night(night)
		look = _today(shot)
	else:
		look = variant(name,shot)
		night = LookProbeSky.apply(app,sky,look.sky_overrides,float(look.ambient_scale))
		stage.player.glow.set_night_factor(night)
		lamps = float(LookProbeSky.KEYS[sky].lamps)
	_shot = shot
	_look = look
	_structures(name!="today")
	figure.apply(look)
	var sun: DirectionalLight3D = app.sun
	storm.apply(look,LookProbeStage.ground_at(look.strike_at as Vector2),sun,app.environment_settings,clouds)
	storm.clock = float(look.storm_time)
	storm.pinned = true
	storm.prepare()
	lights.apply(look,night,lamps)
	_mask(look,shot)
	shafts.lay(stage.crown_tree,-sun.basis.z,sun.light_color,look)
	var lake := LookProbeStage.ground_at(LookProbeStage.LAKE_AT)
	mist.apply(look,lake,LookProbeStage.LAKE_RADIUS)
	rain.apply(look,lights.pooled)
	var air: Array = wind.apply(look,mist,rain.material)
	var disc := LookProbeStage.ground_at(look.disc_at as Vector2)
	clouds.apply(look,sun,air[0],float(air[1]),Vector2(disc.x,disc.z))
	water.apply(look,WATER_HEIGHT)
	twins.lay(stage.casters(),lights.pooled,(app.camera as Camera3D).global_transform.basis.x,look)
	_mirrors(look)
	LookProbeShine.apply(look,float(look.wetness) if bool(look.rain) else 0.0,stage.props,stage.prop_data)
	storm.show_now()
	return look

## The mirror twins of the figure, the props and the storm's bolt in the lake.
func _mirrors(look: Dictionary) -> void:
	# The veils (mist, rain) lie over the mirror twins while there are any;
	# without them the decided pictures keep their own order.
	var veil := LookProbeMirrors.VEIL_PRIORITY if bool(look.mirrors) else 0
	for node: GeometryInstance3D in [rain.drops] + mist.planes:
		(node.material_override as ShaderMaterial).render_priority = veil
	var casters := stage.casters()
	var bolt := storm.caster()
	if not bolt.is_empty(): casters.append(bolt)
	var environment: Environment = app.environment_settings
	mirrors.lay(casters,water,WATER_HEIGHT,WATER_HEIGHT,app.camera,environment.ambient_light_color*environment.ambient_light_energy,look)
	storm.mirror_twin = mirrors.bolt_twin

## A strike's light came or went: the pool, the rain's streaks and the shadow
## twins take it (§16.5 W3: the sprite shadows snap away from the strike).
func _storm_burst() -> void:
	if _look.is_empty(): return
	lights.repool()
	rain.streaks(_look,lights.pooled)
	twins.lay(stage.casters(),lights.pooled,(app.camera as Camera3D).global_transform.basis.x,_look)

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
	mask.show(on,needs_square(look))
	if not mask_dump.is_empty() and on: mask.image.save_png(mask_dump % shot)

## Whether the variant's water features (caustics, mirror twins) need the
## light mask's square, on which the water map lies, whatever the mask.
static func needs_square(look: Dictionary) -> bool:
	return float(look.get("caustics",0.0))>0.0 or bool(look.get("mirrors",false))

## Today's lights as the game draws them (StructurePieces, PlayerGlow), and
## none of the probe's effects.
func _today(shot: String) -> Dictionary:
	var look := variant("probe",shot)
	look.merge({"soft":false,"window_lit":false,"glow":"","lantern_colour":StructurePieces.WARM_LIGHT,
		"lantern_range":LookProbeStage.LANTERN_RANGE,"rift_range":PlayerGlow.RIFT_LIGHT_RANGE},true)
	look.merge(OFF,true)
	look["lantern_energy"] = stage.lantern_light.light_energy
	return look
