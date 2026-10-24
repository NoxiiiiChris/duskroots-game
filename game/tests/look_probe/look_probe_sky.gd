class_name LookProbeSky
extends RefCounted
## The look probe's times of day (visual-finish.md §16.2 item 1, §16.11):
## keyframes for the one DirectionalLight3D (sun by day, moon at night, with
## a direction of its own), the ambient light and the background, set on the
## App's own sun and environment. "today" keeps App.apply_atmosphere's
## two-state lerp for the comparison. Every value is a first proposal for
## the user's decision on the probe's images (user 2026-10-18: dusk is the
## blue hour; shots dusk, night, night with rain, day).

## Per key: light colour, energy, pitch and yaw (degrees; light travels along
## the node's -Z, yaw -90 = screen down-right as App.SUN_YAW_DEGREES, yaw 180
## = screen down-left), ambient colour and energy, background, night factor
## (the figure's glow, foam shimmer) and the lamps' share of their strength.
const KEYS := {
	"day":{"light":Color("ffd8ad"),"energy":0.58,"pitch":-62.0,"yaw":-90.0,
		"ambient":Color("87959b"),"ambient_energy":0.5,"background":Color("687b78"),"night":0.0,"lamps":0.0},
	"dusk":{"light":Color("7287e6"),"energy":0.26,"pitch":-24.0,"yaw":-90.0,
		"ambient":Color("5465a6"),"ambient_energy":0.72,"background":Color("1b2547"),"night":0.75,"lamps":0.85},
	"night":{"light":Color("9fb4e6"),"energy":0.26,"pitch":-42.0,"yaw":180.0,
		"ambient":Color("41558f"),"ambient_energy":0.42,"background":Color("080d20"),"night":1.0,"lamps":1.0},
	"rain":{"light":Color("8ea2cc"),"energy":0.12,"pitch":-42.0,"yaw":180.0,
		"ambient":Color("3c4c7c"),"ambient_energy":0.4,"background":Color("070b18"),"night":1.0,"lamps":1.0},
	# The thunderstorm (§16.5 W2, user 2026-10-23: by day and at night): the
	# light drops and shifts to slate and green-grey, the background darkens,
	# never black (the readability floor of the night).
	"storm_day":{"light":Color("b8c4c0"),"energy":0.3,"pitch":-55.0,"yaw":-90.0,
		"ambient":Color("5c6966"),"ambient_energy":0.55,"background":Color("3a4442"),"night":0.3,"lamps":0.6},
	"storm_night":{"light":Color("8a9cc0"),"energy":0.08,"pitch":-42.0,"yaw":180.0,
		"ambient":Color("2f3a52"),"ambient_energy":0.38,"background":Color("05080f"),"night":1.0,"lamps":1.0},
	# Underground (scene 2): App.apply_atmosphere's cave (A4.8, user
	# 2026-10-09): near black, the sun gone, night for every glow. Its
	# CAVE_* values; LookProbeCaveLook passes the App's own on top.
	"cave":{"light":Color("9fb4e6"),"energy":0.0,"pitch":-42.0,"yaw":180.0,
		"ambient":Color("0d1018"),"ambient_energy":0.06,"background":Color("050608"),"night":1.0,"lamps":1.0},
}

## Sets the App's sun and environment to `key` (KEYS) with `overrides`
## (any KEYS field) on top and the ambient energy scaled by `ambient_scale`;
## returns the night factor for the figure's glow.
static func apply(app: Node, key: String, overrides: Dictionary = {}, ambient_scale: float = 1.0) -> float:
	var values: Dictionary = (KEYS[key] as Dictionary).duplicate()
	values.merge(overrides,true)
	values.ambient_energy = float(values.ambient_energy)*ambient_scale
	var environment: Environment = app.environment_settings
	var sun: DirectionalLight3D = app.sun
	environment.background_color = values.background
	environment.ambient_light_color = values.ambient
	environment.ambient_light_energy = float(values.ambient_energy)
	sun.light_color = values.light
	sun.light_energy = float(values.energy)
	sun.rotation_degrees = Vector3(float(values.pitch),float(values.yaw),0.0)
	# What App.apply_atmosphere keeps in step with the sun.
	SpriteSunShadow.light_travel = -sun.basis.z
	RenderingServer.global_shader_parameter_set("sun_direction",sun.basis.z)
	var night := clampf(float(values.night),0.0,1.0)
	RenderingServer.global_shader_parameter_set("night_factor",night)
	return night
