class_name LookProbeLights
extends Node3D
## The look probe's lights (visual-finish.md §16.11): the islands of light
## (the lantern, the lit window, the figure's rift light) with the soft
## falloff of dr_probe_light.gdshaderinc, and the glow A/B: the engine's glow
## (Environment, HDR threshold) against a soft halo of its own
## (dr_probe_halo.gdshader). One pool under the engine's 8 omni lights per
## mesh, as §16.11 asks: the figure's light first, then the world's lights
## nearest the focus. Every number comes from the variant (LookProbeLook);
## the defaults there are first proposals for the user's decision.

const GLOW_SHADER := preload("res://art/shaders/probe/dr_probe_glow.gdshader")
const HALO_SHADER := preload("res://art/shaders/probe/dr_probe_halo.gdshader")
## At most this many local lights (the engine's limit per mesh is 8).
const POOL := 8
## The window light stands this far outside the pane (m).
const WINDOW_OUT := 0.45

var stage: LookProbeStage
var window_light: OmniLight3D
var halos := {}
var shade_material: ShaderMaterial
var pane_material: ShaderMaterial
## The lights the pool keeps: position, colour, energy, range (rain
## streaks, shadow twins).
var pooled: Array[Dictionary] = []

func setup(probe_stage: LookProbeStage) -> void:
	stage = probe_stage
	window_light = OmniLight3D.new()
	window_light.name = "WindowLight"
	window_light.shadow_enabled = false
	add_child(window_light)
	var corners := stage.house.window_corners
	var middle := (corners[0]+corners[2])*0.5
	window_light.global_position = middle+Vector3(WINDOW_OUT,0.0,0.0)
	shade_material = ShaderMaterial.new()
	shade_material.shader = GLOW_SHADER
	pane_material = ShaderMaterial.new()
	pane_material.shader = GLOW_SHADER
	for key: String in ["lantern","window","rift"]:
		var halo := MeshInstance3D.new()
		halo.name = "Halo_"+key
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE
		halo.mesh = quad
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := ShaderMaterial.new()
		material.shader = HALO_SHADER
		halo.material_override = material
		add_child(halo)
		halos[key] = halo

## Applies a variant's lights and glow; `night` the shot's night factor,
## `lamps` the share of their strength the lamps burn with.
func apply(look: Dictionary, night: float, lamps: float) -> void:
	var soft := bool(look.soft)
	LookProbeLook.set_global("probe_light",Vector4(1.0 if soft else 0.0,float(look.soft_exponent),0.0,0.0))
	var lantern := stage.lantern_light
	lantern.light_color = look.lantern_colour
	lantern.light_energy = float(look.lantern_energy)*lamps
	lantern.omni_range = float(look.lantern_range)
	lantern.omni_attenuation = 0.0 if soft else LookProbeStage.LANTERN_DECAY
	var lit := bool(look.window_lit) and night>=0.5
	stage.house.set_lit(lit)
	window_light.visible = lit
	window_light.light_color = look.window_colour
	window_light.light_energy = float(look.window_energy)
	window_light.omni_range = float(look.window_range)
	window_light.omni_attenuation = 0.0 if soft else LookProbeStage.LANTERN_DECAY
	var rift: OmniLight3D = stage.player.glow.light
	if rift!=null:
		rift.omni_attenuation = 0.0 if soft else 1.8
		rift.omni_range = float(look.rift_range)
	_glow(look,night,lit)
	_pool()

## The engine glow or the halos (look.glow: "", "engine" or "halo").
func _glow(look: Dictionary, night: float, lit: bool) -> void:
	var mode := str(look.glow)
	var environment := _environment()
	if environment!=null:
		environment.glow_enabled = mode=="engine"
		environment.glow_intensity = float(look.glow_intensity)
		environment.glow_strength = float(look.glow_strength)
		environment.glow_bloom = float(look.glow_bloom)
		environment.glow_hdr_threshold = float(look.glow_threshold)
	# What shines: brighter than white for the engine glow's threshold.
	var energy := float(look.shine_energy) if mode=="engine" else 1.0
	shade_material.set_shader_parameter("colour",LookProbeStage.LANTERN_GLOW)
	shade_material.set_shader_parameter("energy",energy if night>=0.5 else 1.0)
	stage.lantern_shade.material_override = shade_material
	pane_material.set_shader_parameter("colour",LookProbeHouse.WINDOW_GLOW)
	pane_material.set_shader_parameter("energy",energy)
	if lit: stage.house.pane.material_override = pane_material
	var halo_on := mode=="halo" and night>=0.5
	_halo("lantern",halo_on,stage.lantern_light_at,LookProbeStage.LANTERN_GLOW,look,1.0)
	var corners := stage.house.window_corners
	_halo("window",halo_on and lit,(corners[0]+corners[2])*0.5+Vector3(0.05,0.0,0.0),LookProbeHouse.WINDOW_GLOW,look,float(look.halo_window_share))
	var rift: OmniLight3D = stage.player.glow.light
	_halo("rift",halo_on and rift!=null and bool(look.halo_rift),
		rift.global_position if rift!=null else Vector3.ZERO,rift.light_color if rift!=null else Color.WHITE,look,float(look.halo_rift_share))

func _halo(key: String, on: bool, at: Vector3, colour: Color, look: Dictionary, share: float) -> void:
	var halo: MeshInstance3D = halos[key]
	halo.visible = on
	if not on: return
	var size := float(look.halo_size)*share
	halo.global_position = at
	halo.scale = Vector3(size,size,size)
	var material := halo.material_override as ShaderMaterial
	material.set_shader_parameter("colour",colour)
	material.set_shader_parameter("strength",float(look.halo_strength))
	material.set_shader_parameter("softness",float(look.halo_softness))
	material.set_shader_parameter("pull",size*0.5)

func _environment() -> Environment:
	var app := stage.get_parent()
	return app.environment_settings if app!=null and "environment_settings" in app else null

## The pool: the figure's light first, then the lights nearest the focus.
func _pool() -> void:
	pooled.clear()
	var lights: Array[OmniLight3D] = []
	var rift: OmniLight3D = stage.player.glow.light
	if rift!=null and rift.visible and rift.light_energy>0.0: lights.append(rift)
	var world: Array[OmniLight3D] = []
	for light: OmniLight3D in [stage.lantern_light,window_light]:
		if light.visible and light.light_energy>0.0: world.append(light)
	world.sort_custom(func(a: OmniLight3D, b: OmniLight3D) -> bool:
		return a.global_position.distance_squared_to(LookProbeStage.CENTRE)<b.global_position.distance_squared_to(LookProbeStage.CENTRE))
	lights.append_array(world)
	for index in range(lights.size()):
		var light := lights[index]
		light.visible = index<POOL
		if index<POOL: pooled.append({"position":light.global_position,"colour":light.light_color,"energy":light.light_energy,"range":light.omni_range})
