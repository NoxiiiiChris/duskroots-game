class_name PropGroundDecal
extends RefCounted
## Flat ground decal under a main prop: the ground the prop stands in
## (hollow, shade ring, dirt, leaves, drifts), drawn like the terrain tiles
## by tools/tile_pack/ground_decals.py. User 2026-09-27: props must look
## really connected to the ground. Lit like the ground (shaded, hard alpha)
## and tinted like the terrain top of its biome (TerrainPresenter.SURFACES).

const INDEX := "res://assets/runtime/world/props/ground/ground_decals.json"
const LIFT := 0.02            # above the ground, below the contact shadow (0.03)
## Decal diameter: share of the sprite width (rocks, bushes, props) and
## multiple of the trunk (trees).
const WIDTH_SHARE := 1.5
const TRUNK_FACTOR := 3.6
## The flat decal sits this share of its size toward the camera, where the
## sprite does not cover it.
const FORWARD := 0.15
## terrain_texel.gdshaderinc TERRAIN_SQUASH: ground texels are this share as
## deep as wide in screen rows.
const SCREEN_SQUASH := 0.70710678

static var _index: Dictionary = {}
static var _loaded := false
static var _materials: Dictionary = {}

static func index() -> Dictionary:
	if _loaded: return _index
	_loaded = true
	var file := FileAccess.open(INDEX,FileAccess.READ)
	if file==null: return _index
	var data: Variant = JSON.parse_string(file.get_as_text())
	if data is Dictionary: _index = data
	return _index

## Decal for a prop in a biome, or null (no index, unknown set). `key`
## picks the variant deterministically.
static func create(prop: Dictionary, biome: String, key: String) -> MeshInstance3D:
	var data := index()
	if data.is_empty(): return null
	var surface: Array = TerrainPresenter.SURFACES.get(biome if biome!="" else "grass",TerrainPresenter.SURFACES.grass)
	var sets: Dictionary = data.get("sets",{})
	if not sets.has(surface[0]): return null
	# On standing cover the grass itself is the ground round the prop.
	if GroundCover.covers(str(surface[0])): return null
	var entry: Dictionary = sets[surface[0]]
	var kind := "tree" if prop.category=="tree" else ("bush" if prop.category=="bush" else "rock")
	var footprint: Vector2 = prop.get("footprint",Vector2.ZERO)
	var width: float = prop.texture.get_width()*float(prop.pixel_size)*WIDTH_SHARE
	if kind=="tree" and footprint!=Vector2.ZERO: width = footprint.x*TRUNK_FACTOR
	# Largest size class that fits, never smaller than the smallest.
	var sizes: Array = data.get("sizes_m",[1.0])
	var metres: float = sizes[0]
	for size: float in sizes:
		if size<=width: metres = size
	var px_per_metre := float(data.get("px_per_metre",32))
	var variant := hash(key)%int(data.get("variants",1))
	var region_key := "%s_%d_%d" % [kind,roundi(metres*px_per_metre),absi(variant)]
	if not entry.regions.has(region_key): return null
	var decal := MeshInstance3D.new()
	decal.name = "GroundDecal"
	var quad := QuadMesh.new()
	var region: Array = entry.regions[region_key]
	# On the ground's screen-aligned texel grid (terrain_top.gdshader):
	# turned to the screen axes, texels as deep as 1/SCREEN_SQUASH wide.
	quad.size = Vector2(float(region[2]),float(region[3])/SCREEN_SQUASH)/px_per_metre
	quad.orientation = PlaneMesh.FACE_Y
	decal.mesh = quad
	decal.rotation.y = CardinalFacing.SCREEN_YAW
	decal.material_override = _material(entry,region,surface[1])
	decal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	decal.position.y = LIFT
	return decal

static func _material(entry: Dictionary, region: Array, tint: Color) -> StandardMaterial3D:
	var key := "%s/%s/%s" % [entry.texture,str(region),tint.to_html()]
	if _materials.has(key): return _materials[key]
	var material := StandardMaterial3D.new()
	material.albedo_texture = load(entry.texture)
	material.albedo_color = tint
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	material.alpha_scissor_threshold = 0.5
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 1.0
	material.metallic_specular = 0.0
	var size := Vector2(entry.size[0],entry.size[1])
	material.uv1_scale = Vector3(float(region[2])/size.x,float(region[3])/size.y,1.0)
	material.uv1_offset = Vector3(float(region[0])/size.x,float(region[1])/size.y,0.0)
	_materials[key] = material
	return material
