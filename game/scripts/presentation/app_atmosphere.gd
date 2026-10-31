class_name AppAtmosphere
extends RefCounted
## The application's environment and sun: built once at launch, then set from
## the time of day and how dark the place around the figure is.

## Light travels screen right-and-down (world +X under the isometric camera).
const SUN_YAW_DEGREES := -90.0
## Sun/moon elevation range; a floor keeps terraces from casting endless dusk shadows.
const LIGHT_MIN_ELEVATION := 38.0
const LIGHT_MAX_ELEVATION := 62.0
const NIGHT_AMBIENT := Color("4a62a8")
const NIGHT_AMBIENT_ENERGY := 0.72
const MOON_COLOR := Color("9fb4e6")
const MOON_ENERGY := 0.42
## A cave (A4.8, user 2026-10-09, light "mittel"): near black, lit by the
## figure's glow and what else shines.
const CAVE_BACKGROUND := Color("050608")
const CAVE_AMBIENT := Color("0d1018")
const CAVE_AMBIENT_ENERGY := 0.06

var app: DuskrootApp

func _init(host: DuskrootApp) -> void:
	app = host

func build() -> void:
	var environment := WorldEnvironment.new()
	var settings := Environment.new()
	settings.background_mode = Environment.BG_COLOR
	settings.background_color = Color("687b78")
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	settings.ambient_light_color = Color("87959b")
	settings.ambient_light_energy = 0.20
	settings.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	environment.environment = settings
	app.environment_settings = settings
	app.add_child(environment)
	var sun := DirectionalLight3D.new()
	app.sun = sun
	# Shadows fall in front of upright sprites (never parallel to their
	# camera-facing quads) and stay readable.
	sun.rotation_degrees = Vector3(-55,SUN_YAW_DEGREES,0)
	sun.light_color = Color("66708a")
	sun.light_energy = 0.06
	sun.shadow_enabled = true
	# Low bias: sprite shadows must touch their feet (no peter-panning gap).
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 0.6
	# Hard, stepped pixel shadow edges (user decision 2026-09-27, A4): no
	# blur (project filter quality "Hard"), and the shadow range fitted to
	# the iso view (camera 38 m out, at most ~80 m of ground in view) so the
	# shadow map spends its texels on what is visible.
	sun.shadow_blur = 0.0
	sun.directional_shadow_max_distance = 80.0
	app.add_child(sun)

func apply(night_factor: float) -> void:
	var settings := app.environment_settings
	var sun := app.sun
	if settings == null or sun == null:
		return
	# Underground the cave's dark takes the sky's place (WorldSpaces.darkness:
	# it comes and goes with the Riss-Sog).
	var dark := app.spaces.darkness() if app.spaces!=null else 0.0
	# Deep in a tunnel on the surface the same dark closes in (TunnelDepth).
	var generated := app.world_root as GeneratedWorld
	if generated!=null and generated.structure_view!=null: dark = maxf(dark,generated.structure_view.depth_view.tunnel_dark)
	var daylight := 1.0-clampf(night_factor,0.0,1.0)
	# Night follows the Codex moonlit mood (visuals v2 C): slate-blue, readable
	# surfaces, never black; the rift glow and lanterns stay the warm accents.
	settings.background_color = Color("0a1026").lerp(Color("687b78"),daylight)
	settings.ambient_light_color = NIGHT_AMBIENT.lerp(Color("87959b"),daylight)
	settings.ambient_light_energy = lerpf(NIGHT_AMBIENT_ENERGY,0.5,daylight)
	sun.light_energy = lerpf(MOON_ENERGY,0.58,daylight)*(1.0-dark)
	# A visible sun draws its shadow map and a light pass over every mesh
	# each frame, energy or not: in full dark (a cave, deep in a tunnel) it
	# is hidden. The shader variants stay the same (it is shadowed).
	sun.visible = sun.light_energy>0.0
	if dark>0.0:
		settings.background_color = settings.background_color.lerp(CAVE_BACKGROUND,dark)
		settings.ambient_light_color = settings.ambient_light_color.lerp(CAVE_AMBIENT,dark)
		settings.ambient_light_energy = lerpf(settings.ambient_light_energy,CAVE_AMBIENT_ENERGY,dark)
		night_factor = maxf(night_factor,dark)
	sun.light_color = MOON_COLOR.lerp(Color("ffd8ad"),daylight)
	sun.rotation_degrees.x = -lerpf(LIGHT_MIN_ELEVATION,LIGHT_MAX_ELEVATION,daylight)
	SpriteSunShadow.light_travel = -sun.basis.z
	# Cliff rock shades its faces against the sun in steps (terrain_cliff.gdshader).
	RenderingServer.global_shader_parameter_set("sun_direction",sun.basis.z)
	# Water foam and waterfall spray shimmer faintly at night (user 2026-09-29).
	RenderingServer.global_shader_parameter_set("night_factor",clampf(night_factor,0.0,1.0))
	WaterfallSpray.set_night(night_factor)
	if app.player != null:
		app.player.glow.set_night_factor(night_factor)
		app.player.glow.set_depth(dark)
	if app.world_root != null:
		app.world_root.set_night_factor(night_factor)
	# A moment's darkening (an ult's storm) dims what this set (WorldLightDip).
	var dip := WorldLightDip.of(app,false)
	if dip!=null: dip.apply(settings,sun)
