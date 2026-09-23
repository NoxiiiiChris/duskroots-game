class_name TerrainPresenter
extends RefCounted
## Terrain v2 presentation and collision for one generated chunk: terrace
## tops, cliff faces between levels, water with a shelving bed. Ground and
## cliff textures follow the Codex terrain contract (20 px per metre) with
## procedural placeholders; water is Claude's pixel-art shader with depth
## bands. Does not decide semantic traversal.

const TERRAIN_DIR := "res://assets/runtime/world/terrain/"
const LEGACY_GRASS := "res://assets/runtime/world/terrain/grass_a.png"
const TILE_METRES := 8.0
const PX_PER_METRE := 20
## Terrain height grid (one 0.5 m step) and the cliff texture's 1.5 m band.
const STEP_METRES := 0.5
const CLIFF_TEXTURE_METRES := 1.5
## Edges at least this high are cliffs: CLIFFS layer plus an invisible rail
## higher than a jump, so they change only on ramps. Lower edges (0.5 m
## walk-up, 1.0 m jump-up) collide on the ground layer and stay climbable.
const CLIFF_METRES := 1.4
const RAIL_METRES := 1.2
const DEEP_BLOCK_METRES := 2.0
const WATER_BED_METRES := 0.35
const WATER_SURFACE_METRES := 0.02
const WATER_SHADER := "res://scripts/world/terrain_water.gdshader"
const BIOMES := ["grass","meadow","forest_floor","dirt","sand"]
const PALETTES := {
	"grass":[Color("4f6a45"),Color("587550"),Color("5f7c55"),Color("688560"),Color("46603f")],
	"meadow":[Color("63774a"),Color("6c8150"),Color("758a56"),Color("80935f"),Color("8f8a58")],
	"forest_floor":[Color("41513a"),Color("4a5a3f"),Color("534e39"),Color("3b4834"),Color("5c5a41")],
	"dirt":[Color("7a6247"),Color("836a4d"),Color("8d7455"),Color("6f5840"),Color("977d5c")],
	"sand":[Color("b9a878"),Color("c2b181"),Color("ab9b6e"),Color("cbbb8b"),Color("a39266")],
}
const CORNERS := {"n":["nw","ne"],"s":["sw","se"],"w":["nw","sw"],"e":["ne","se"]}
const OPPOSITE := {"n":"s","e":"w","s":"n","w":"e"}
const STEP := {"n":Vector2i(0,-1),"e":Vector2i(1,0),"s":Vector2i(0,1),"w":Vector2i(-1,0)}

static var _materials: Dictionary = {}
static var _water_shader: Shader

## Shared material for a surface key ("ground:<biome>", "cliff:<biome>").
static func material(key: String) -> StandardMaterial3D:
	if _materials.has(key): return _materials[key]
	var parts := key.split(":")
	var kind := parts[0]
	var biome := parts[1] if parts.size()>1 else ""
	var texture: Texture2D
	match kind:
		"ground":
			texture = _load(["ground_"+biome+"_a.png"]+(["grass_a.png"] if biome=="grass" else []))
			if texture==null: texture = ImageTexture.create_from_image(_ground_image(biome))
		"cliff":
			texture = _load(["cliff_face_"+biome+"_a.png","cliff_face_grass_a.png"])
			if texture==null: texture = ImageTexture.create_from_image(_cliff_image(biome))
	var result := StandardMaterial3D.new()
	result.albedo_texture = texture
	result.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	result.texture_repeat = true
	result.vertex_color_use_as_albedo = true
	result.roughness = 1.0
	result.metallic_specular = 0.0
	result.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materials[key] = result
	return result

static func _load(names: Array) -> Texture2D:
	for file: String in names:
		if ResourceLoader.exists(TERRAIN_DIR+file): return load(TERRAIN_DIR+file)
	return null

## Per-chunk water material: the shader reads this chunk's shore-distance
## corner field, so depth bands continue seamlessly across chunk seams.
static func water_material(shore: PackedFloat32Array, origin: Vector2) -> ShaderMaterial:
	if _water_shader==null: _water_shader = load(WATER_SHADER)
	var image := Image.create_from_data(9,9,false,Image.FORMAT_RF,shore.to_byte_array())
	var result := ShaderMaterial.new()
	result.shader = _water_shader
	result.set_shader_parameter("shore_field",ImageTexture.create_from_image(image))
	result.set_shader_parameter("chunk_origin",origin)
	return result

static func _hash(x: int, y: int, salt: int) -> int:
	# Integer hash keeps placeholders identical on every platform and run.
	var h := (x*374761393+y*668265263+salt*144269504)^0x5bd1e995
	h = (h^(h>>13))*1274126177
	return absi(h^(h>>16))

static func _ground_image(biome: String) -> Image:
	var size := int(TILE_METRES)*PX_PER_METRE
	var colors: Array = PALETTES.get(biome,PALETTES.grass)
	var image := Image.create(size,size,false,Image.FORMAT_RGB8)
	for y in range(size):
		for x in range(size):
			var h := _hash(x,y,BIOMES.find(biome))
			image.set_pixel(x,y,colors[1+(h%3) if h%11!=0 else (4 if h%2==0 else 0)])
	return image

static func _cliff_image(biome: String) -> Image:
	var width := int(TILE_METRES)*PX_PER_METRE
	var height := int(CLIFF_TEXTURE_METRES*PX_PER_METRE)
	var lip: Array = PALETTES.get(biome,PALETTES.grass)
	var rock := [Color("5d5446"),Color("675d4d"),Color("534b3f"),Color("716655")]
	var image := Image.create(width,height,false,Image.FORMAT_RGB8)
	for y in range(height):
		for x in range(width):
			var h := _hash(x,y,17)
			var color: Color
			var lip_depth := 3+(_hash(x,0,5)%2)
			if y<lip_depth: color = lip[h%3+1]
			elif y==lip_depth: color = Color("2a2620")
			else:
				# Horizontal strata with sparse cracks read as a stepped earth cliff.
				color = rock[(y/6+(h%7==0 as int))%rock.size()]
				if (x+y/6*13)%23==0: color = Color("3a342b")
				if y==height-1: color = color.darkened(0.3)
			image.set_pixel(x,y,color)
	return image

## One cell's corner heights in metres (ramp raise, shelving water bed).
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

static func _point(at: Vector2i, corner: String, y: float, metres: float) -> Vector3:
	return Vector3((at.x+(1 if "e" in corner else 0))*metres,y,(at.y+(1 if "s" in corner else 0))*metres)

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
	var metres := 2.0
	var cx := int(row.chunk.coord.x)*8
	var cy := int(row.chunk.coord.y)*8
	var tools := {}
	var floor_faces := PackedVector3Array()
	var wall_faces := PackedVector3Array()
	var step_faces := PackedVector3Array()
	for y in range(cy,cy+8):
		for x in range(cx,cx+8):
			var at := Vector2i(x,y)
			var cell: Dictionary = cells[at]
			var water := str(cell.kind).begins_with("water")
			var p := {}
			for corner: String in ["nw","ne","sw","se"]:
				p[corner] = _point(at,corner,_corner(cells,at,corner),metres)
			# Collision floor (water keeps its bed under the surface).
			floor_faces.append_array(PackedVector3Array([p.nw,p.se,p.ne,p.nw,p.sw,p.se]))
			if water:
				var level_y := float(cell.level)*STEP_METRES+WATER_SURFACE_METRES
				var q := {}
				for corner: String in p: q[corner] = Vector3(p[corner].x,level_y,p[corner].z)
				_quad(_tool(tools,"water"),[q.nw,q.ne,q.se,q.sw],Vector3.UP,Color.WHITE,true)
			else:
				# Higher bands read slightly brighter; mounds share their band's tone.
				var band := floori(float(cell.level)/TerracedWorldGenerator.BAND_STEPS)
				var shade := Color.WHITE.darkened(0.12-0.04*float(clampi(band+1,0,3)))
				_quad(_tool(tools,"ground:"+str(cell.biome)),[p.nw,p.ne,p.se,p.sw],Vector3.ZERO,shade,true)
			for side: String in STEP:
				var other_at: Vector2i = at+STEP[side]
				var other: Dictionary = cells.get(other_at,{})
				if other.is_empty(): continue
				var mine: Array = CORNERS[side]
				var theirs: Array = CORNERS[OPPOSITE[side]]
				var low := [p[mine[0]],p[mine[1]]]
				var high := [_point(other_at,theirs[0],_corner(cells,other_at,theirs[0]),metres),
					_point(other_at,theirs[1],_corner(cells,other_at,theirs[1]),metres)]
				var inward := -Vector3(STEP[side].x,0,STEP[side].y)
				if high[0].y>low[0].y+0.001 or high[1].y>low[1].y+0.001:
					# The lower cell owns the face, so each wall exists exactly once.
					var upper: Dictionary = other
					var biome := str(upper.biome) if upper.biome!="water" else "sand"
					_wall(_tool(tools,"cliff:"+biome),low,high,inward)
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
	for key: String in keys:
		var tool: SurfaceTool = tools[key]
		if key=="water":
			var shore: PackedFloat32Array = row.get("shore",PackedFloat32Array())
			if shore.size()!=81: return null
			tool.set_material(water_material(shore,Vector2(cx,cy)*metres))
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
	body.set_meta("chunk_key",row.request.chunk_key)
	body.set_meta("faces",floor_faces)
	# Owned cells plus the neighbour ring, so edge queries never need a neighbour chunk.
	body.set_meta("cells",cells)
	body.set_meta("chunk_hash",row.chunk_hash)
	return body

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

## Quad in nw, ne, se, sw order; zero normal means "derive from geometry".
static func _quad(tool: SurfaceTool, p: Array, normal: Vector3, color: Color, world_uv: bool) -> void:
	var n: Vector3 = normal if normal!=Vector3.ZERO else (p[3]-p[0]).cross(p[1]-p[0]).normalized()
	for i: int in _front_order(p,n):
		tool.set_normal(n)
		tool.set_color(color)
		if world_uv: tool.set_uv(Vector2(p[i].x,p[i].z)/TILE_METRES)
		tool.add_vertex(p[i])

## Vertical face from the lower edge up to the neighbour's edge. The texture
## lip (v = 0) sits on the upper edge and repeats every 1.5 m downward.
static func _wall(tool: SurfaceTool, low: Array, high: Array, inward: Vector3) -> void:
	var along_x := absf(high[1].x-high[0].x)>0.001
	var points := [high[0],high[1],low[1],low[0]]
	var uvs := []
	for i in range(4):
		var along: float = points[i].x if along_x else points[i].z
		var top: float = high[0].y if i in [0,3] else high[1].y
		uvs.append(Vector2(along/TILE_METRES,(top-points[i].y)/CLIFF_TEXTURE_METRES))
	for i: int in _front_order(points,inward):
		tool.set_normal(inward)
		tool.set_color(Color("e6e6e6"))
		tool.set_uv(uvs[i])
		tool.add_vertex(points[i])
