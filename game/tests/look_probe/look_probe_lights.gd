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
## The figure's rift light's own attenuation (PlayerGlow).
const RIFT_DECAY := 1.8

var stage: LookProbeStage
var window_light: OmniLight3D
var halos := {}
var shade_material: ShaderMaterial
var pane_material: ShaderMaterial
## The lights the pool keeps: position, colour, energy, range (rain
## streaks, shadow twins).
var pooled: Array[Dictionary] = []
## Further world lights the pool picks among (the storm's strike light).
var extra: Array[OmniLight3D] = []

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
		var halo := halo_node(key)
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
		rift.omni_attenuation = 0.0 if soft else RIFT_DECAY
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
	show_halo(halos[key],on,at,colour,look,share)

## A soft halo of its own (dr_probe_halo.gdshader) on a camera-facing quad,
## hidden until show_halo places it.
static func halo_node(key: String) -> MeshInstance3D:
	var halo := MeshInstance3D.new()
	halo.name = "Halo_"+key
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	halo.mesh = quad
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = HALO_SHADER
	halo.material_override = material
	halo.visible = false
	return halo

## Shows `halo` round a light at `at` in `colour`, `share` of the variant's
## halo size across (look: halo_size, halo_strength, halo_softness); hides it
## with `on` false. It stands half its size before the light toward the
## camera, so only what stands in front of the light hides it.
static func show_halo(halo: MeshInstance3D, on: bool, at: Vector3, colour: Color, look: Dictionary, share: float) -> void:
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
	var world: Array[OmniLight3D] = [stage.lantern_light,window_light]
	world.append_array(extra)
	pooled = pool(stage.player.glow.light,world,LookProbeStage.CENTRE)

## The pool laid again with the lights as they shine now (a strike's burst).
func repool() -> void:
	_pool()

## One light pool under the engine's 8 omni lights per mesh (§16.11): `first`
## (the figure's light), then the lights of `world` nearest `focus`; those
## past POOL, less the visible lights of `fixed` (lights the pool does not
## manage), are hidden. A light counts while it is visible and shines, so a
## caller sets each light's own visibility before every pooling. Returns the
## kept lights: position, colour, energy, range (rain streaks, shadow twins).
static func pool(first: OmniLight3D, world: Array[OmniLight3D], focus: Vector3, fixed: Array[OmniLight3D] = []) -> Array[Dictionary]:
	var lights: Array[OmniLight3D] = []
	if first!=null and first.visible and first.light_energy>0.0: lights.append(first)
	var shining: Array[OmniLight3D] = []
	for light: OmniLight3D in world:
		if light.visible and light.light_energy>0.0: shining.append(light)
	shining.sort_custom(func(a: OmniLight3D, b: OmniLight3D) -> bool:
		return a.global_position.distance_squared_to(focus)<b.global_position.distance_squared_to(focus))
	lights.append_array(shining)
	var budget := POOL-fixed.filter(func(light: OmniLight3D) -> bool: return light.is_visible_in_tree()).size()
	var kept: Array[Dictionary] = []
	for index in range(lights.size()):
		var light := lights[index]
		light.visible = index<budget
		if index<budget: kept.append(_record(light))
	return kept

## The pool per mesh: the lights in pool()'s order, each kept while every
## mesh of `meshes` its range reaches holds fewer than POOL kept ones (the
## engine's own limit is 8 omni lights per mesh), so far apart lights all
## shine. The visible lights of `fixed` (lights the pool does not manage)
## count first: the engine pairs a visible light with no energy too. Returns
## the kept lights as pool() does.
static func pool_by_mesh(first: OmniLight3D, world: Array[OmniLight3D], focus: Vector3, meshes: Array[MeshInstance3D], fixed: Array[OmniLight3D] = []) -> Array[Dictionary]:
	var order: Array[OmniLight3D] = []
	if first!=null and first.visible and first.light_energy>0.0: order.append(first)
	var shining: Array[OmniLight3D] = []
	for light: OmniLight3D in world:
		if light.visible and light.light_energy>0.0: shining.append(light)
	shining.sort_custom(func(a: OmniLight3D, b: OmniLight3D) -> bool:
		return a.global_position.distance_squared_to(focus)<b.global_position.distance_squared_to(focus))
	order.append_array(shining)
	var boxes: Array[AABB] = []
	for mesh: MeshInstance3D in meshes: boxes.append(mesh.global_transform*mesh.get_aabb())
	var counts := PackedInt32Array()
	counts.resize(boxes.size())
	for light: OmniLight3D in fixed:
		if not light.is_visible_in_tree(): continue
		for i: int in _reached(light,boxes): counts[i] += 1
	var kept: Array[Dictionary] = []
	for light: OmniLight3D in order:
		var reached := _reached(light,boxes)
		var fits := reached.all(func(i: int) -> bool: return counts[i]<POOL)
		light.visible = fits
		if not fits: continue
		for i: int in reached: counts[i] += 1
		kept.append(_record(light))
	return kept

## Every other omni light under `root` in `world` (the figure's warm light):
## the engine pairs them with the meshes too, even with no energy. Lights of
## another world (a SubViewport's own, as the warm-up's) reach none of ours.
static func unmanaged(root: Node, world: World3D, managed: Array[OmniLight3D]) -> Array[OmniLight3D]:
	var result: Array[OmniLight3D] = []
	for node: Node in root.find_children("*","OmniLight3D",true,false):
		var light := node as OmniLight3D
		if light.get_world_3d()==world and not managed.has(light): result.append(light)
	return result

## The meshes (indices of `boxes`) a light is paired with: the engine pairs
## them by their boxes (the light's a cube round its range), not its sphere.
static func _reached(light: OmniLight3D, boxes: Array[AABB]) -> Array[int]:
	var reached: Array[int] = []
	var reach := Vector3.ONE*light.omni_range
	var cube := AABB(light.global_position-reach,reach*2.0)
	for i in range(boxes.size()):
		if boxes[i].intersects(cube): reached.append(i)
	return reached

static func _record(light: OmniLight3D) -> Dictionary:
	return {"position":light.global_position,"colour":light.light_color,"energy":light.light_energy,"range":light.omni_range}
