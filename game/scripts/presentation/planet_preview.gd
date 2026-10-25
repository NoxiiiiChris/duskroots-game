class_name PlanetPreview
extends TextureRect
## Pixel-globe preview of a world (world-selection contract): a vendored
## earth-like PixelPlanets planet (MIT, art/vendor/pixelplanets/provenance.json) in an
## isolated low-resolution SubViewport, shown nearest-filtered, with our own
## look layers on it (PlanetLayers: sea glint, cloud shadows, night veins,
## the air's rim; user 2026-10-24).
##
## Planet type, palette, light and rotation come only from the descriptor's
## preview domain (seed + preview version) through the planet's own RNG:
## never time, frame rate, list order or the global RNG. Visual only: it
## reads nothing from and writes nothing to terrain, gameplay or saves.

## Earth-like worlds only (user decision 2026-09-24): continents with rivers,
## or islands in oceans. The seed varies layout and natural colours.
const PLANETS := {
	"rivers":"res://art/vendor/pixelplanets/Planets/Rivers/Rivers.tscn",
	"land_masses":"res://art/vendor/pixelplanets/Planets/LandMasses/LandMasses.tscn",
}
const TYPES := ["rivers","land_masses"]
## Planet pixels; earth-like planets have no rings, so the viewport is
## exactly one planet and the preview fills its rect (scale it by whole
## multiples of 100 for crisp pixels).
const PIXELS := 100

## Planet pixels of this preview (set_resolution; PIXELS by default).
var pixels := PIXELS
var viewport: SubViewport
var planet: Control
var layers: PlanetLayers
var planet_type := ""
var parameters := {}

func _init() -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	viewport = SubViewport.new()
	viewport.size = Vector2i(PIXELS,PIXELS)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	texture = viewport.get_texture()

## A smaller (or larger) planet rendered at its own resolution, e.g. on a
## codex page; call before show_world.
func set_resolution(count: int) -> void:
	pixels = maxi(1,count)
	viewport.size = Vector2i(pixels,pixels)

## Deterministic choice for a descriptor: {type, seed, light, rotation}.
static func parameters_for(descriptor: WorldDescriptor) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = descriptor.preview_seed()
	var type: String = TYPES[rng.randi()%TYPES.size()]
	return {"type":type,"planet_seed":rng.randi()%1000000,"colour_seed":rng.randi(),
		"light":Vector2(rng.randf_range(0.28,0.5),rng.randf_range(0.28,0.5)),"rotation":rng.randf_range(0.0,TAU),
		"land_hue":rng.randf_range(0.2,0.36),"land_sat":rng.randf_range(0.35,0.6),"dry":rng.randf_range(0.0,1.0),
		"water_hue":rng.randf_range(0.52,0.62),"water_sat":rng.randf_range(0.45,0.7),
		"land_cutoff":rng.randf_range(0.56,0.68),"river_cutoff":rng.randf_range(0.3,0.42)}

## Natural colours only: land from grassland/forest (hue 0.2-0.36) with a
## seed-weighted share of sand and earth brown; blue-turquoise water; white
## clouds with a slight cool shadow.
static func earth_colours(type: String, p: Dictionary) -> Array:
	var land := []
	for i in 4:
		var green := Color.from_hsv(float(p.land_hue),float(p.land_sat)*(1.0-i*0.08),0.72-i*0.16)
		var earth := Color.from_hsv(0.09,0.42,0.66-i*0.15)
		land.append(green.lerp(earth,float(p.dry)*(0.25+i*0.12)))
	var cloud := []
	for i in 4: cloud.append(Color.from_hsv(0.6,0.04+i*0.05,0.96-i*0.12))
	if type=="rivers":
		var river := [Color.from_hsv(float(p.water_hue),float(p.water_sat),0.72),Color.from_hsv(float(p.water_hue)+0.03,float(p.water_sat),0.42)]
		return land+river+cloud
	var water := []
	for i in 3: water.append(Color.from_hsv(float(p.water_hue)+i*0.02,float(p.water_sat),0.7-i*0.17))
	return water+land+cloud

func show_world(descriptor: WorldDescriptor) -> void:
	clear()
	if descriptor==null: return
	parameters = parameters_for(descriptor)
	planet_type = parameters.type
	var scene := load(PLANETS[planet_type]) as PackedScene
	if scene==null: return
	planet = scene.instantiate() as Control
	# Materials are sub-resources of the scene: give this instance its own.
	for child: Node in planet.get_children():
		if child is CanvasItem and child.material!=null: child.material = child.material.duplicate()
	planet.position = Vector2.ZERO
	viewport.add_child(planet)
	planet.rng.seed = int(parameters.colour_seed)
	planet.set_pixels(pixels)
	planet.set_seed(int(parameters.planet_seed))
	planet.set_colors(earth_colours(planet_type,parameters))
	for child: Node in planet.get_children():
		if not child is CanvasItem or child.material==null: continue
		var material := child.material as ShaderMaterial
		if material.get_shader_parameter("land_cutoff")!=null: material.set_shader_parameter("land_cutoff",parameters.land_cutoff)
		if material.get_shader_parameter("river_cutoff")!=null: material.set_shader_parameter("river_cutoff",parameters.river_cutoff)
	planet.set_light(parameters.light)
	planet.set_rotates(parameters.rotation)
	layers = PlanetLayers.attach(planet,planet_type,pixels,int(parameters.planet_seed))

## List thumbnails: render a few frames, then keep the still image.
func freeze_after(frames: int = 4) -> void:
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for i in range(frames): await get_tree().process_frame
	if is_instance_valid(viewport): viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED

func clear() -> void:
	if planet!=null:
		planet.queue_free()
		planet = null
	layers = null
	planet_type = ""
	parameters = {}
