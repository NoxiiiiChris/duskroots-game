class_name TerrainPresenter
extends RefCounted
## Terrain presentation and collision for one generated chunk: terrace tops,
## cliff faces between levels, lakes (clear water or ice) on the cell grid,
## rounded ponds and puddles. Tops use hand-drawn 256 px pixel-art tiles over
## 8 m (tools/tile_pack/terrain_art.py); cliff faces use the cleaned pack cube
## sides (one per 2 m cell); water surfaces are pixel-art shaders.
## Does not decide semantic traversal.

const PACK_DIR := "res://assets/runtime/world/pack/terrain/"
const CELL_METRES := 2.0
## One seamless 256 px top tile covers 8 m (32 px per metre).
const TOP_TILE_METRES := 8.0
const STEP_METRES := 0.5
## Edges at least this high are cliffs: CLIFFS layer plus an invisible rail
## higher than a jump, so they change only on ramps. Lower edges (0.5 m
## walk-up, 1.0 m jump-up) collide on the ground layer and stay climbable.
const CLIFF_METRES := 1.4
const RAIL_METRES := 1.2
const DEEP_BLOCK_METRES := 2.0
const WATER_BED_METRES := 0.35
const WATER_SURFACE_METRES := 0.02
const POOL_SURFACE_METRES := 0.015
const SHADERS := {"water":"res://scripts/world/terrain_water.gdshader","ice":"res://scripts/world/terrain_ice.gdshader",
	"pond":"res://scripts/world/terrain_pond.gdshader","puddle":"res://scripts/world/terrain_puddle.gdshader"}
## Surface biome -> pack texture set and a tone multiplied over it.
const SURFACES := {
	"grass":["grass",Color.WHITE],"grove":["grass",Color(1.0,0.9,0.72)],"forest":["grass",Color(0.78,0.88,0.8)],
	"stone":["stone",Color.WHITE],"snow":["snow",Color.WHITE],"desert":["desert",Color.WHITE],
	"swamp":["swamp",Color.WHITE],"magic":["magic",Color.WHITE],"beach":["beach",Color.WHITE],
	"water":["desert",Color(0.78,0.74,0.66)],"ice":["snow",Color.WHITE],
}
const CORNERS := {"n":["nw","ne"],"s":["sw","se"],"w":["nw","sw"],"e":["ne","se"]}
const OPPOSITE := {"n":"s","e":"w","s":"n","w":"e"}
const STEP := {"n":Vector2i(0,-1),"e":Vector2i(1,0),"s":Vector2i(0,1),"w":Vector2i(-1,0)}

static var _materials: Dictionary = {}
static var _shaders: Dictionary = {}

const TOP_SHADER := "res://scripts/world/terrain_top.gdshader"

## Shared material for "top:<set>" (variation shader) or "side:<set>" pack textures.
static func material(key: String) -> Material:
	if _materials.has(key): return _materials[key]
	var parts := key.split(":")
	var path := PACK_DIR+parts[1]+"_"+parts[0]+".png"
	if parts[0]=="top" and ResourceLoader.exists(path):
		var top := ShaderMaterial.new()
		top.shader = load(TOP_SHADER)
		top.set_shader_parameter("base_tex",load(path))
		var overlay := PACK_DIR+parts[1]+"_overlay.png"
		if ResourceLoader.exists(overlay): top.set_shader_parameter("overlay_tex",load(overlay))
		else: top.set_shader_parameter("overlay_chance",0.0)
		top.set_shader_parameter("tile_metres",TOP_TILE_METRES)
		_materials[key] = top
		return top
	var result := StandardMaterial3D.new()
	if ResourceLoader.exists(path):
		result.albedo_texture = load(path)
	else:
		# Missing pack file: a flat neutral tone keeps the world playable.
		result.albedo_color = Color("7b8a6a")
	result.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	result.texture_repeat = true
	result.vertex_color_use_as_albedo = true
	result.roughness = 1.0
	result.metallic_specular = 0.0
	result.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materials[key] = result
	return result

static func shader(kind: String) -> Shader:
	if not _shaders.has(kind): _shaders[kind] = load(SHADERS[kind])
	return _shaders[kind]

## Per-chunk lake material: the shader reads this chunk's shore-distance
## corner field, so bands continue seamlessly across chunk seams.
static func lake_material(kind: String, depths: PackedFloat32Array, origin: Vector2) -> ShaderMaterial:
	var samples := int(round(sqrt(depths.size())))
	var image := Image.create_from_data(samples,samples,false,Image.FORMAT_RF,depths.to_byte_array())
	var result := ShaderMaterial.new()
	result.shader = shader(kind)
	result.set_shader_parameter("shore_field",ImageTexture.create_from_image(image))
	result.set_shader_parameter("chunk_origin",origin)
	return result

static func pool_material(kind: String) -> ShaderMaterial:
	var key := "pool:"+kind
	if not _materials.has(key):
		var result := ShaderMaterial.new()
		result.shader = shader(kind)
		_materials[key] = result
	return _materials[key]

## Cube-side texture set for a surface set (the beach has no own cube).
static func _side_set(texture_set: String) -> String:
	return "desert" if texture_set=="beach" else texture_set

static func _surface(biome: String) -> Array:
	return SURFACES.get(biome,SURFACES.grass)

## One cell's corner heights in metres (ramp raise, shelving lake bed).
static func _corner(cells: Dictionary, at: Vector2i, corner: String) -> float:
	var cell: Dictionary = cells[at]
	var y := float(cell.level)*STEP_METRES
	if cell.kind=="ramp" and str(cell.dir) in corner: y += float(cell.rise)*STEP_METRES
	if str(cell.kind).begins_with("water"):
		var ox := 0 if "w" in corner else 1
		var oy := 0 if "n" in corner else 1
		var submerged := true
		for dx in [ox-1,ox]:
			for dy in [oy-1,oy]:
				var other: Dictionary = cells.get(at+Vector2i(dx,dy),{})
				if other.is_empty() or not str(other.kind).begins_with("water"): submerged = false
		if submerged: y -= WATER_BED_METRES
	return y

static func _point(at: Vector2i, corner: String, y: float) -> Vector3:
	return Vector3((at.x+(1 if "e" in corner else 0))*CELL_METRES,y,(at.y+(1 if "s" in corner else 0))*CELL_METRES)

static func _cells(row: Dictionary) -> Dictionary:
	var cells := {}
	var kinds := {}
	for tile: Dictionary in row.chunk.tiles:
		var a: Dictionary = tile.address
		kinds[Vector2i(int(a.cell_x),int(a.cell_y))] = tile
	var cx := int(row.chunk.coord.x)*8
	var cy := int(row.chunk.coord.y)*8
	for surface: Dictionary in row.chunk.surfaces:
		var a: Dictionary = surface.address
		var local := Vector2i(int(a.cell_x),int(a.cell_y))
		var tile: Dictionary = kinds.get(local,{})
		if tile.is_empty(): return {}
		var contour: String = tile.contour_id
		var ramp := contour.trim_prefix("ramp_").split("_") if contour.begins_with("ramp_") else PackedStringArray(["","0"])
		cells[Vector2i(cx,cy)+local] = {"level":int(surface.elevation_mm)/TerracedWorldGenerator.STEP_MM,
			"kind":tile.terrain_id,"dir":ramp[0],"rise":int(ramp[1]),"biome":surface.material_id}
	for side: String in ["west","east","north","south"]:
		for cell: Dictionary in row.borders.get(side,[]):
			cells[Vector2i(int(cell.x),int(cell.y))] = cell
	return cells

static func build(row: Dictionary) -> StaticBody3D:
	var cells := _cells(row)
	if cells.size()!=64+36: return null
	var cx := int(row.chunk.coord.x)*8
	var cy := int(row.chunk.coord.y)*8
	var tools := {}
	var floor_faces := PackedVector3Array()
	var wall_faces := PackedVector3Array()
	var step_faces := PackedVector3Array()
	var lake_kinds := {"water":["water_shallow","water_deep"],"ice":["ice"]}
	for y in range(cy,cy+8):
		for x in range(cx,cx+8):
			var at := Vector2i(x,y)
			var cell: Dictionary = cells[at]
			var p := {}
			for corner: String in ["nw","ne","sw","se"]:
				p[corner] = _point(at,corner,_corner(cells,at,corner))
			# Collision floor (water keeps its shelving bed under the surface).
			floor_faces.append_array(PackedVector3Array([p.nw,p.se,p.ne,p.nw,p.sw,p.se]))
			var band := floori(float(cell.level)/TerracedWorldGenerator.BAND_STEPS)
			var surface := _surface(str(cell.biome))
			# Higher bands read slightly brighter; mounds share their band's tone.
			var tone: Color = surface[1].darkened(0.1-0.025*float(clampi(band,0,4)))
			var texture_set: String = surface[0]
			var top_key := "side:"+_side_set(texture_set) if cell.kind=="ramp" else "top:"+texture_set
			# Ramps show the cube side (earth/stone path) at its 2 m scale.
			_quad(_tool(tools,top_key),[p.nw,p.ne,p.se,p.sw],Vector3.ZERO,tone,CELL_METRES if cell.kind=="ramp" else TOP_TILE_METRES)
			# Lake surfaces follow the cell grid (straight shores).
			for lake: String in lake_kinds:
				if str(cell.kind) in lake_kinds[lake]:
					var level_y := float(cell.level)*STEP_METRES+WATER_SURFACE_METRES
					var q := []
					for corner: String in ["nw","ne","se","sw"]: q.append(Vector3(p[corner].x,level_y,p[corner].z))
					_quad(_tool(tools,lake),q,Vector3.UP,Color.WHITE)
			for side: String in STEP:
				var other_at: Vector2i = at+STEP[side]
				var other: Dictionary = cells.get(other_at,{})
				if other.is_empty(): continue
				var mine: Array = CORNERS[side]
				var theirs: Array = CORNERS[OPPOSITE[side]]
				var low := [p[mine[0]],p[mine[1]]]
				var high := [_point(other_at,theirs[0],_corner(cells,other_at,theirs[0])),
					_point(other_at,theirs[1],_corner(cells,other_at,theirs[1]))]
				var inward := -Vector3(STEP[side].x,0,STEP[side].y)
				if high[0].y>low[0].y+0.001 or high[1].y>low[1].y+0.001:
					# The lower cell owns the face, so each wall exists exactly once.
					var upper := _surface(str(other.biome))
					_wall(_tool(tools,"side:"+_side_set(str(upper[0]))),low,high,inward,upper[1])
					if maxf(high[0].y-low[0].y,high[1].y-low[1].y)>=CLIFF_METRES:
						var rail := [high[0]+Vector3.UP*RAIL_METRES,high[1]+Vector3.UP*RAIL_METRES]
						wall_faces.append_array(PackedVector3Array([low[0],rail[0],rail[1],low[0],rail[1],low[1]]))
					else:
						step_faces.append_array(PackedVector3Array([low[0],high[0],high[1],low[0],high[1],low[1]]))
				if cell.kind=="water_deep" and other.kind!="water_deep":
					var lid := [low[0]+Vector3.UP*DEEP_BLOCK_METRES,low[1]+Vector3.UP*DEEP_BLOCK_METRES]
					wall_faces.append_array(PackedVector3Array([low[0],lid[0],lid[1],low[0],lid[1],low[1]]))
	var mesh := ArrayMesh.new()
	var keys := tools.keys()
	keys.sort()
	var depths: PackedFloat32Array = row.get("water",PackedFloat32Array())
	for key: String in keys:
		var tool: SurfaceTool = tools[key]
		if key in lake_kinds:
			if depths.size()!=81: return null
			tool.set_material(lake_material(key,depths,Vector2(cx,cy)*CELL_METRES))
		else:
			tool.set_material(material(key))
		tool.commit(mesh)
	var body := StaticBody3D.new()
	body.name = "Terrain_"+row.request.chunk_key.replace("/","_").replace(",","_").replace("-","n")
	body.collision_layer = PhysicsLayers.GROUND
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(floor_faces)
	shape.backface_collision = true
	var collision := CollisionShape3D.new()
	collision.name = "TerrainCollision"
	collision.shape = shape
	body.add_child(collision)
	if not step_faces.is_empty():
		# Climbable step faces: the player steps/jumps up, mobs ray-snap over them.
		var step_shape := ConcavePolygonShape3D.new()
		step_shape.set_faces(step_faces)
		step_shape.backface_collision = true
		var step_collision := CollisionShape3D.new()
		step_collision.name = "StepCollision"
		step_collision.shape = step_shape
		body.add_child(step_collision)
	if not wall_faces.is_empty():
		# Separate body/layer: ground rays (props, mobs) never land on rails.
		var walls := StaticBody3D.new()
		walls.name = "Cliffs"
		walls.collision_layer = PhysicsLayers.CLIFFS
		walls.collision_mask = 0
		var wall_shape := ConcavePolygonShape3D.new()
		wall_shape.set_faces(wall_faces)
		wall_shape.backface_collision = true
		var wall_collision := CollisionShape3D.new()
		wall_collision.name = "CliffCollision"
		wall_collision.shape = wall_shape
		walls.add_child(wall_collision)
		body.add_child(walls)
	var visual := MeshInstance3D.new()
	visual.name = "GroundMesh"
	visual.mesh = mesh
	body.add_child(visual)
	var pools: Array = row.get("pools",[])
	for index in range(pools.size()):
		body.add_child(_pool(pools[index],index))
	body.set_meta("chunk_key",row.request.chunk_key)
	body.set_meta("faces",floor_faces)
	# Owned cells plus the neighbour ring, so edge queries never need a neighbour chunk.
	body.set_meta("cells",cells)
	body.set_meta("pools",pools)
	body.set_meta("chunk_hash",row.chunk_hash)
	return body

## Flat decal for a pond or puddle; the shader cuts the rounded outline.
static func _pool(pool: Dictionary, index: int) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	var extent := float(pool.radius)*2.7
	plane.size = Vector2(extent,extent)
	var instance := MeshInstance3D.new()
	instance.name = "Pool%d_%s" % [index,pool.kind]
	instance.mesh = plane
	instance.material_override = pool_material(str(pool.kind))
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.position = Vector3(float(pool.x),float(pool.level)*STEP_METRES+POOL_SURFACE_METRES,float(pool.z))
	instance.set_instance_shader_parameter("pool_center",Vector2(float(pool.x),float(pool.z)))
	instance.set_instance_shader_parameter("pool_radius",float(pool.radius))
	instance.set_instance_shader_parameter("pool_phase",pool.phase)
	return instance

static func _tool(tools: Dictionary, key: String) -> SurfaceTool:
	if not tools.has(key):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tools[key] = tool
	return tools[key]

## Triangle order that makes the quad front-facing along `normal`. Godot's
## front faces wind clockwise, and double-sided back faces get flipped
## normals, so a wrong winding lights a floor from below.
static func _front_order(p: Array, normal: Vector3) -> Array:
	var clockwise_normal: Vector3 = (p[2]-p[0]).cross(p[1]-p[0])
	return [0,1,2,0,2,3] if clockwise_normal.dot(normal)>=0.0 else [0,2,1,0,3,2]

## Quad in nw, ne, se, sw order; UVs repeat the texture every `tile_metres`.
## A zero normal means "derive from geometry".
static func _quad(tool: SurfaceTool, p: Array, normal: Vector3, color: Color, tile_metres: float = TOP_TILE_METRES) -> void:
	var n: Vector3 = normal if normal!=Vector3.ZERO else (p[3]-p[0]).cross(p[1]-p[0]).normalized()
	for i: int in _front_order(p,n):
		tool.set_normal(n)
		tool.set_color(color)
		tool.set_uv(Vector2(p[i].x,p[i].z)/tile_metres)
		tool.add_vertex(p[i])

## Vertical face from the lower edge up to the neighbour's edge. The cube
## side texture is 2 m tall; its grass/snow lip (v = 0) sits on the upper edge.
static func _wall(tool: SurfaceTool, low: Array, high: Array, inward: Vector3, tone: Color) -> void:
	var along_x := absf(high[1].x-high[0].x)>0.001
	var points := [high[0],high[1],low[1],low[0]]
	var uvs := []
	for i in range(4):
		var along: float = points[i].x if along_x else points[i].z
		var top: float = high[0].y if i in [0,3] else high[1].y
		uvs.append(Vector2(along/CELL_METRES,(top-points[i].y)/CELL_METRES))
	for i: int in _front_order(points,inward):
		tool.set_normal(inward)
		tool.set_color(tone.darkened(0.08))
		tool.set_uv(uvs[i])
		tool.add_vertex(points[i])
