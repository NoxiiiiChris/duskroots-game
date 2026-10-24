class_name StructureLooks
extends RefCounted
## Looks of the structure layer (split out of StructurePresenter in A4.5):
## the palette, cached materials by key ("top:<id>"/"side:<id>" built
## terrain patterns, "ntop:"/"nside:" natural pack art, "glass",
## "flat:<hex>", "glow:<hex>", "outline") and the small prism and ring
## meshes of cores, pylons and echoes.

const COLUMN := TerrainEdits.COLUMN_METRES
const NAVY := Color("050918")
const SLATE := Color("646c84")
const SLATE_DARK := Color("474e62")
const BRONZE := Color("c88a4a")
const SAPPHIRE := Color("2f7fff")
const RIFT := Color("3fc9b8")
const WOOD := "planks"
const GLASS := Color(0.72,0.9,0.94,0.55)
## The structure shaders (dr_world_structure.gdshaderinc): lit, lit and
## see-through, unshaded.
const SURFACE_SHADER := preload("res://art/shaders/world/dr_world_structure.gdshader")
const GLASS_SHADER := preload("res://art/shaders/world/dr_world_structure_glass.gdshader")
const FLAT_SHADER := preload("res://art/shaders/world/dr_world_structure_flat.gdshader")

static var _materials := {}
## The materials whose accent pixels glow (MaterialLooks.GLOWS): material ->
## its glow at the pulse's full step.
static var _glowing := {}
## The pulse's step the glowing materials show.
static var _pulse_step := 0

## The Dämmerstein's glow pulses in hard steps (user 2026-10-23: "stufig
## pulsierend"): the glow's share at each step, steps a second.
const GLOW_PULSE := [0.6,0.75,0.9,1.0,0.9,0.75]
const GLOW_PULSE_FPS := 3.0

## Stacked octagonal (or `sides`-gon) prisms: [[radius, bottom, top, colour], ...].
static func prism_mesh(tiers: Array, sides: int = 8) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tier: Array in tiers:
		var radius: float = tier[0]
		var bottom: float = tier[1]
		var top: float = tier[2]
		var colour: Color = tier[3]
		for index in range(sides):
			var a := TAU*(index+0.5)/sides
			var b := TAU*(index+1.5)/sides
			var pa := Vector3(cos(a)*radius,0,sin(a)*radius)
			var pb := Vector3(cos(b)*radius,0,sin(b)*radius)
			var normal := (pa+pb).normalized()
			st.set_color(colour.darkened(0.12))
			st.set_normal(normal)
			for point: Vector3 in [pa+Vector3.UP*bottom,pa+Vector3.UP*top,pb+Vector3.UP*top,pa+Vector3.UP*bottom,pb+Vector3.UP*top,pb+Vector3.UP*bottom]:
				st.add_vertex(point)
			st.set_color(colour.lightened(0.12))
			st.set_normal(Vector3.UP)
			for point: Vector3 in [Vector3(0,top,0),pb+Vector3.UP*top,pa+Vector3.UP*top]:
				st.add_vertex(point)
	var mesh := st.commit()
	mesh.surface_set_material(0,vertex_colour())
	return mesh

## A flat ring (annulus) at height `y`: outer radius `radius`, `width` wide.
static func ring_mesh(radius: float, y: float, width: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var inner := maxf(0.0,radius-width)
	for index in range(16):
		var a := TAU*index/16.0
		var b := TAU*(index+1)/16.0
		var oa := Vector3(cos(a)*radius,y,sin(a)*radius)
		var ob := Vector3(cos(b)*radius,y,sin(b)*radius)
		var ia := Vector3(cos(a)*inner,y,sin(a)*inner)
		var ib := Vector3(cos(b)*inner,y,sin(b)*inner)
		for point: Vector3 in [oa,ob,ib,oa,ib,ia]: st.add_vertex(point)
	return st.commit()

static func vertex_colour() -> StandardMaterial3D:
	if _materials.has("vertex"): return _materials.vertex
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 1.0
	material.metallic_specular = 0.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materials["vertex"] = material
	return material

static func flat(colour: Color, unshaded: bool = false) -> StandardMaterial3D:
	var key := "flat:%s:%s" % [colour.to_html(),unshaded]
	if _materials.has(key): return _materials[key]
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 1.0
	material.metallic_specular = 0.0
	if unshaded: material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if colour.a<1.0: material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materials[key] = material
	return material

static func glow(colour: Color) -> StandardMaterial3D:
	var key := "glow:"+colour.to_html()
	if _materials.has(key): return _materials[key]
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = colour
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materials[key] = material
	return material

static func line_material(colour: Color = RIFT) -> StandardMaterial3D:
	var key := "line:"+colour.to_html()
	if _materials.has(key): return _materials[key]
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(colour,0.85)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materials[key] = material
	return material

## Surface material by key: "top:<id>"/"side:<id>" (16 px pattern, 0.5 m per
## tile), "ntop:"/"nside:" (natural plates), "glass", "flat:<hex>",
## "glow:<hex>", "outline". A ShaderMaterial of the structure shaders (A4.8
## part 8, build-rework.md §2.8): the look of the StandardMaterial3D it
## replaced, with the cave view, the views' rasters and the cave memory. Kept
## for the app's life and given through TerrainCastShaders, which swaps in
## the shadow twin while a cut is on.
static func material(key: String) -> Material:
	if _materials.has(key): return _materials[key]
	var result := ShaderMaterial.new()
	var shader := SURFACE_SHADER
	if key=="outline":
		shader = FLAT_SHADER
		result.set_shader_parameter(&"albedo",NAVY)
	elif key=="glass":
		shader = GLASS_SHADER
		result.set_shader_parameter(&"albedo",GLASS)
	elif key.begins_with("flat:"):
		result.set_shader_parameter(&"albedo",Color(key.trim_prefix("flat:")))
	elif key.begins_with("glow:"):
		# Lamp shades and crystals: unshaded, they shine in the dark.
		shader = FLAT_SHADER
		result.set_shader_parameter(&"albedo",Color(key.trim_prefix("glow:")))
	elif key.begins_with("ntop:") or key.begins_with("nside:"):
		# Natural plates (A4.5): the terrain pack art at the terrain's scale
		# (tops 256 px over 8 m, sides one tile per 2 m; box UVs are per 0.5 m).
		var top := key.begins_with("ntop:")
		var texture_set := key.get_slice(":",1)
		result.set_shader_parameter(&"albedo_texture",load(TerrainPresenter.PACK_DIR+texture_set+("_top.png" if top else "_side.png")))
		var scale := COLUMN/(TerrainPresenter.TOP_TILE_METRES if top else TerrainPresenter.CELL_METRES)
		result.set_shader_parameter(&"uv1_scale",Vector2(scale,scale))
		# An optional third slice is the biome tone (TerrainPresenter.SURFACES).
		var tone := Color(key.get_slice(":",2)) if key.get_slice_count(":")>2 else Color.WHITE
		result.set_shader_parameter(&"albedo",tone if top else tone.darkened(0.08))
	else:
		var parts := key.split(":")
		var id := parts[1]
		result.set_shader_parameter(&"albedo_texture",_look_texture(id,parts[0]))
		if MaterialLooks.OPACITY.has(id):
			shader = GLASS_SHADER
			result.set_shader_parameter(&"albedo",Color(1,1,1,float(MaterialLooks.OPACITY[id])))
		elif MaterialLooks.GLOWS.has(id):
			result.set_shader_parameter(&"glow_mask",MaterialLooks.glow_mask(id,parts[0]))
			_glowing[result] = float(MaterialLooks.GLOWS[id])
			result.set_shader_parameter(&"glow",float(_glowing[result])*float(GLOW_PULSE[_pulse_step]))
	TerrainCastShaders.give(result,shader)
	_materials[key] = result
	return result

## The pulse's step at `seconds` (GLOW_PULSE); the glowing materials take
## it when it changes. Returns its share (the Dämmerstein's lights follow it).
static func pulse(seconds: float) -> float:
	var step := posmod(int(floorf(seconds*GLOW_PULSE_FPS)),GLOW_PULSE.size())
	if step!=_pulse_step:
		_pulse_step = step
		for material: ShaderMaterial in _glowing:
			material.set_shader_parameter(&"glow",float(_glowing[material])*float(GLOW_PULSE[step]))
	return float(GLOW_PULSE[step])

## The built-terrain look of a material as a plain texture (pack tiles for
## stone/sand/snow/earth, the 16 px patterns for the rest).
static func _look_texture(id: String, face: String) -> Texture2D:
	var pack: Dictionary = MaterialLooks.PACK_TOPS if face=="top" else MaterialLooks.PACK_SIDES
	if pack.has(id): return load(TerrainPresenter.PACK_DIR+str(pack[id])+("_top.png" if face=="top" else "_side.png"))
	return MaterialLooks.pattern(id,face)
