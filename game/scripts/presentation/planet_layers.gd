class_name PlanetLayers
extends Node
## The world planet's look layers (user 2026-10-24) laid into a vendored
## PixelPlanets planet without touching its shaders: the sun's glint on open
## sea (above the water, under the land), the clouds' shadows (under the
## clouds), the night side with its rift veins and the air's rim at the edge
## (on top). Each layer is a ColorRect of the planet's size with its own
## shader (art/shaders/ui/planet); it copies the uniforms it shares with the
## planet's land or clouds once and their clock every frame, so it turns and
## drifts with them. Visual only, seeded from the world's preview seed.

const GLINT := preload("res://art/shaders/ui/planet/dr_planet_glint.gdshader")
const CLOUD_SHADOW := preload("res://art/shaders/ui/planet/dr_planet_cloud_shadow.gdshader")
const NIGHT := preload("res://art/shaders/ui/planet/dr_planet_night.gdshader")
const RIM := preload("res://art/shaders/ui/planet/dr_planet_rim.gdshader")
## The vendored planet's layer nodes.
const WATER := "Water"
const LAND := "Land"
const CLOUD := "Cloud"
## Uniforms each layer takes from the planet's land or clouds.
const CLOUD_UNIFORMS: Array[String] = ["pixels","rotation","cloud_cover","light_origin","time_speed","stretch","cloud_curve","size","OCTAVES","seed","time"]
const LAND_UNIFORMS: Array[String] = ["pixels","light_origin","rotation","time_speed","size","time"]
## The land's last light border becomes the night shader's border.
const LAND_BORDER := "light_border_2"
## Planet kinds (PlanetPreview.TYPES) whose land shader measures the light on
## the sphere and spherifies before it rotates (LandRivers; LandMasses' land
## does both the other way round).
const SPHERE_FIRST: Array[String] = ["rivers"]
## The vein net's seed: a few digits of the planet's seed, offset from zero.
const SEED_DIGITS := 997
const SEED_SCALE := 0.01
const SEED_OFFSET := 1.0

var glint: ColorRect
var cloud_shadow: ColorRect
var night: ColorRect
var rim: ColorRect
var _land: CanvasItem
var _cloud: CanvasItem

## Lays the layers into `planet` of kind `type` (after its seed, colours,
## light and rotation are set) and returns the node that keeps them in time,
## a child of the planet. A planet without land or clouds gets none (fails
## closed).
static func attach(planet: Control, type: String, pixels: int, planet_seed: int) -> PlanetLayers:
	var land := planet.get_node_or_null(LAND) as CanvasItem
	var cloud := planet.get_node_or_null(CLOUD) as CanvasItem
	if land==null or cloud==null or not land.material is ShaderMaterial or not cloud.material is ShaderMaterial:
		return null
	var layers := PlanetLayers.new()
	layers.name = "PlanetLayers"
	layers._land = land
	layers._cloud = cloud
	var water := planet.get_node_or_null(WATER) as CanvasItem
	if water!=null:
		layers.glint = _layer(planet,"Glint",GLINT,pixels,water.get_index()+1)
		layers.glint.material.set_shader_parameter("light_origin",(land.material as ShaderMaterial).get_shader_parameter("light_origin"))
	layers.cloud_shadow = _layer(planet,"CloudShadow",CLOUD_SHADOW,pixels,cloud.get_index())
	_copy(cloud.material as ShaderMaterial,layers.cloud_shadow.material as ShaderMaterial,CLOUD_UNIFORMS)
	layers.night = _layer(planet,"Night",NIGHT,pixels,cloud.get_index()+1)
	var night_material := layers.night.material as ShaderMaterial
	_copy(land.material as ShaderMaterial,night_material,LAND_UNIFORMS)
	night_material.set_shader_parameter("night_border",(land.material as ShaderMaterial).get_shader_parameter(LAND_BORDER))
	night_material.set_shader_parameter("vein_seed",float(absi(planet_seed)%SEED_DIGITS)*SEED_SCALE+SEED_OFFSET)
	night_material.set_shader_parameter("sphere_first",type in SPHERE_FIRST)
	layers.rim = _layer(planet,"Rim",RIM,pixels,planet.get_child_count())
	layers.rim.material.set_shader_parameter("light_origin",(land.material as ShaderMaterial).get_shader_parameter("light_origin"))
	planet.add_child(layers)
	return layers

func _process(_delta: float) -> void:
	sync()

## Takes the land's and the clouds' clock (the vendored planet moves it in
## its own _process).
func sync() -> void:
	if not is_instance_valid(_land) or not is_instance_valid(_cloud): return
	(night.material as ShaderMaterial).set_shader_parameter("time",(_land.material as ShaderMaterial).get_shader_parameter("time"))
	(cloud_shadow.material as ShaderMaterial).set_shader_parameter("time",(_cloud.material as ShaderMaterial).get_shader_parameter("time"))

static func _layer(planet: Control, layer_name: String, shader: Shader, pixels: int, index: int) -> ColorRect:
	var rect := ColorRect.new()
	rect.name = layer_name
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.size = Vector2(pixels,pixels)
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("pixels",float(pixels))
	rect.material = material
	planet.add_child(rect)
	planet.move_child(rect,mini(index,planet.get_child_count()-1))
	return rect

static func _copy(from: ShaderMaterial, to: ShaderMaterial, names: Array[String]) -> void:
	for uniform: String in names:
		var value: Variant = from.get_shader_parameter(uniform)
		if value!=null: to.set_shader_parameter(uniform,value)
