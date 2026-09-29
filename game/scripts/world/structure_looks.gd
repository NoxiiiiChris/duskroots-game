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

static var _materials := {}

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
## tile), "glass", "flat:<hex>", "outline".
static func material(key: String) -> Material:
	if _materials.has(key): return _materials[key]
	var result := StandardMaterial3D.new()
	result.roughness = 1.0
	result.metallic_specular = 0.0
	result.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	# Both sides: the box faces are wound like the terrain walls.
	result.cull_mode = BaseMaterial3D.CULL_DISABLED
	if key=="outline":
		result.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		result.albedo_color = NAVY
	elif key=="glass":
		result.albedo_color = Color(0.72,0.9,0.94,0.55)
		result.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		result.cull_mode = BaseMaterial3D.CULL_DISABLED
	elif key.begins_with("flat:"):
		result.albedo_color = Color(key.trim_prefix("flat:"))
	elif key.begins_with("glow:"):
		# Lamp shades and crystals: unshaded, they shine in the dark.
		result.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		result.albedo_color = Color(key.trim_prefix("glow:"))
	elif key.begins_with("ntop:") or key.begins_with("nside:"):
		# Natural plates (A4.5): the terrain pack art at the terrain's scale
		# (tops 256 px over 8 m, sides one tile per 2 m; box UVs are per 0.5 m).
		var top := key.begins_with("ntop:")
		var texture_set := key.get_slice(":",1)
		result.albedo_texture = load(TerrainPresenter.PACK_DIR+texture_set+("_top.png" if top else "_side.png"))
		var scale := COLUMN/(TerrainPresenter.TOP_TILE_METRES if top else TerrainPresenter.CELL_METRES)
		result.uv1_scale = Vector3(scale,scale,1.0)
		result.texture_repeat = true
		# An optional third slice is the biome tone (TerrainPresenter.SURFACES).
		var tone := Color(key.get_slice(":",2)) if key.get_slice_count(":")>2 else Color.WHITE
		result.albedo_color = tone if top else tone.darkened(0.08)
	else:
		var parts := key.split(":")
		var id := parts[1]
		result.albedo_texture = _look_texture(id,parts[0])
		if MaterialLooks.OPACITY.has(id):
			result.albedo_color = Color(1,1,1,float(MaterialLooks.OPACITY[id]))
			result.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_materials[key] = result
	return result

## The built-terrain look of a material as a plain texture (pack tiles for
## stone/sand/snow/earth, the 16 px patterns for the rest).
static func _look_texture(id: String, face: String) -> Texture2D:
	var pack: Dictionary = MaterialLooks.PACK_TOPS if face=="top" else MaterialLooks.PACK_SIDES
	if pack.has(id): return load(TerrainPresenter.PACK_DIR+str(pack[id])+("_top.png" if face=="top" else "_side.png"))
	return MaterialLooks.pattern(id,face)
