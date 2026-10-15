class_name TerrainContourTops
extends RefCounted
## The tops of TerrainContourMesher's cells and bands (split out of the
## mesher, 2026-10-11): their surface (the blended biome top or a built
## material's look), their vertex data (see the mesher's class comment and
## terrain_top.gdshader) and the floor's collision faces, written straight
## into the piece's packed arrays. Static helpers on a mesher; pure data.

const CELL := TerrainContourMesher.CELL
const COLUMN := TerrainContourMesher.COLUMN
const FAR := TerrainContourMesher.FAR
const LAYER_SHIFT := TerrainContourMesher.LAYER_SHIFT
const MATERIAL_MASK := TerrainContourMesher.MATERIAL_MASK
const TRIANGLE := TerrainContourMesher.TRIANGLE

## Top material key of a band at `level` around `point`, or "" (biome look).
static func key_at(m: TerrainContourMesher, point: Vector2, level: int) -> String:
	var edit: Variant = m.fields.columns.get(Vector2i(floori(point.x/COLUMN),floori(point.y/COLUMN)))
	if edit==null: return ""
	var column: Vector3i = edit
	var first := (column.y>>LAYER_SHIFT)&MATERIAL_MASK
	if column.x!=level: return ""
	if first>0: return "mtop:"+MaterialRegistry.id_of(first)
	# Dug below the natural surface: the ground there is the biome's own
	# material at that depth (earth under grass, stone further down), never
	# the grass top again (user 2026-09-28).
	var home := Vector2i(floori(point.x/COLUMN),floori(point.y/COLUMN))
	var natural := m.fields.natural_column(home).x
	if level>=natural: return ""
	var biome := str(m.fields.cell(Vector2i(floori(point.x/CELL),floori(point.y/CELL))).get("biome","grass"))
	return "mtop:"+MaterialRegistry.natural(biome,natural,level)

## Flat or sloped top polygon (convex, fan) on the blended top material;
## UV2.x carries level+LEVEL_BIAS+1 (always positive, also below 0 m) so the
## shader blends only biomes of this level.
## `bed`: flooded ground; UV2.x turns negative so the top shader draws the
## lake bed instead of the cell's biome. UV.x: distance to a real edge
## (`reals`, TerrainBare's eroded band; FAR without).
static func polygon(m: TerrainContourMesher, points: Array, level: int, rims: Array = [], feet: Array = [], bed: bool = false, reals: Array = []) -> void:
	var tone := Color.WHITE.darkened(TerrainContourMesher.shade(level))
	var key := "top:blend"
	if not bed and not m.fields.columns.is_empty():
		var centre := Vector2.ZERO
		for point: Vector3 in points: centre += Vector2(point.x,point.z)
		key = surface_at(m,centre/points.size(),level)
	var u := u_of(level,bed)
	var shaded := not feet.is_empty()
	for i in range(1,points.size()-1):
		var p0: Vector3 = points[0]
		var p1: Vector3 = points[i]
		var p2: Vector3 = points[i+1]
		var contact := Vector3(feet[0],feet[i],feet[i+1]) if shaded else Vector3(FAR,FAR,FAR)
		emit(m,key,tone,u,p0,p1,p2,Vector3(rims[0],rims[i],rims[i+1]) if not rims.is_empty() else Vector3(FAR,FAR,FAR),
			contact if shaded else Vector3.ONE,Vector3(reals[0],reals[i],reals[i+1]) if not reals.is_empty() else Vector3(FAR,FAR,FAR))
		if m.wet and not bed: TerrainContourStream.water(m,p0,p1,p2,level,contact)

## Top surface key at a band's centre: a material look or the blended top.
static func surface_at(m: TerrainContourMesher, centre: Vector2, level: int) -> String:
	var built := key_at(m,centre,level)
	return built if not built.is_empty() else "top:blend"

## UV2.x of a top at `level` (see polygon).
static func u_of(level: int, bed: bool) -> float:
	return (float(level+TerrainPresenter.LEVEL_BIAS)+1.0)*(-1.0 if bed else 1.0)

## One top triangle of the mesher's flat path (_flat_triangle): never
## flooded ground. `rims`, `feet` and `reals` per corner.
static func triangle(m: TerrainContourMesher, p0: Vector3, p1: Vector3, p2: Vector3, level: int, rims: Vector3, feet: Vector3, reals: Vector3) -> void:
	var key := "top:blend"
	if not m.fields.columns.is_empty():
		var centre := Vector2.ZERO
		centre += Vector2(p0.x,p0.z)
		centre += Vector2(p1.x,p1.z)
		centre += Vector2(p2.x,p2.z)
		key = surface_at(m,centre/TRIANGLE,level)
	emit(m,key,Color.WHITE.darkened(TerrainContourMesher.shade(level)),u_of(level,false),p0,p1,p2,rims,feet,reals)
	if m.wet: TerrainContourStream.water(m,p0,p1,p2,level,feet)

## One top triangle straight into the piece's packed arrays (no Arrays a
## triangle), wound front-facing along its geometric normal as emit_full
## winds it, and into the floor's collision faces as given. `u`: UV2.x
## (u_of); `rims` (UV2.y), `shades` (COLOR.a) and `reals` (UV.x) per
## corner.
static func emit(m: TerrainContourMesher, key: String, tone: Color, u: float, p0: Vector3, p1: Vector3, p2: Vector3, rims: Vector3, shades: Vector3, reals: Vector3) -> void:
	var winding := (p2-p0).cross(p1-p0)
	var n := winding.normalized()
	if n.dot(Vector3.UP)<0.0: n = -n
	var target := m.arrays_of(key)
	var vertices: PackedVector3Array = target.vertices
	var normals: PackedVector3Array = target.normals
	var colors: PackedColorArray = target.colors
	var uvs: PackedVector2Array = target.uvs
	var uv2s: PackedVector2Array = target.uv2s
	var c0 := tone
	c0.a = shades.x
	var c1 := tone
	c1.a = shades.y
	var c2 := tone
	c2.a = shades.z
	var tile := TerrainPresenter.TOP_TILE_METRES
	vertices.append(p0)
	uvs.append(Vector2(reals.x,p0.z/tile))
	uv2s.append(Vector2(u,rims.x))
	colors.append(c0)
	if winding.dot(n)<0.0:
		vertices.append(p2)
		uvs.append(Vector2(reals.z,p2.z/tile))
		uv2s.append(Vector2(u,rims.z))
		colors.append(c2)
		vertices.append(p1)
		uvs.append(Vector2(reals.y,p1.z/tile))
		uv2s.append(Vector2(u,rims.y))
		colors.append(c1)
	else:
		vertices.append(p1)
		uvs.append(Vector2(reals.y,p1.z/tile))
		uv2s.append(Vector2(u,rims.y))
		colors.append(c1)
		vertices.append(p2)
		uvs.append(Vector2(reals.z,p2.z/tile))
		uv2s.append(Vector2(u,rims.z))
		colors.append(c2)
	normals.append(n)
	normals.append(n)
	normals.append(n)
	var faces: PackedVector3Array = m.piece.floor
	faces.append(p0)
	faces.append(p1)
	faces.append(p2)
