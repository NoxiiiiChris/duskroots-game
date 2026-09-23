class_name TerrainPresenter
extends RefCounted
## Ground presentation for generated chunks: a procedural pixel ground tile
## (placeholder until Sprite-Fusion terrain tiles exist) over the height mesh.
## Does not decide semantic traversal.

const TILE_METRES := 8.0
const TILE_PIXELS := 64
const GRASS := [Color("566b4f"),Color("5d7355"),Color("647a5a"),Color("6c8160"),Color("4d6147")]
static var _material: StandardMaterial3D

const GROUND_TEXTURE := "res://assets/runtime/world/terrain/grass_a.png"

static func ground_material() -> StandardMaterial3D:
	if _material!=null: return _material
	if ResourceLoader.exists(GROUND_TEXTURE):
		_material = _make_material(load(GROUND_TEXTURE))
		return _material
	var image := Image.create(TILE_PIXELS,TILE_PIXELS,false,Image.FORMAT_RGB8)
	for y in range(TILE_PIXELS):
		for x in range(TILE_PIXELS):
			# Integer hash keeps the tile identical on every platform and run.
			var h := (x*374761393+y*668265263)^0x5bd1e995
			h = (h^(h>>13))*1274126177
			h = absi(h^(h>>16))
			var shade: int = 1+(h%3) if h%11!=0 else (4 if h%2==0 else 3)
			image.set_pixel(x,y,GRASS[shade])
	_material = _make_material(ImageTexture.create_from_image(image))
	return _material

static func _make_material(texture: Texture2D) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.texture_repeat = true
	material.vertex_color_use_as_albedo = true
	material.roughness = 1.0
	material.metallic_specular = 0.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material

static func build(row: Dictionary) -> StaticBody3D:
	var heights: Dictionary = {}
	for surface: Dictionary in row.chunk.surfaces:
		var a: Dictionary = surface.address
		var x: int = int(a.chunk_x)*8+int(a.cell_x)
		var y: int = int(a.chunk_y)*8+int(a.cell_y)
		heights[str(x)+","+str(y)] = surface.elevation_mm
	for side: String in ["west","east","north","south"]:
		for point: Dictionary in row.borders[side]:
			var key: String = point.x+","+point.y
			if heights.has(key) and heights[key]!=point.height_mm: return null
			heights[key] = point.height_mm
	var cx := int(row.chunk.coord.x)*8
	var cy := int(row.chunk.coord.y)*8
	var vertices := PackedVector3Array()
	for y in range(9):
		for x in range(9):
			var key := str(cx+x)+","+str(cy+y)
			if not heights.has(key): return null
			vertices.append(Vector3((cx+x)*2.0,float(heights[key])/1000.0,(cy+y)*2.0))
	var indices := PackedInt32Array()
	for y in range(8):
		for x in range(8):
			var nw := y*9+x
			# Fixed NW-SE diagonal, upward-facing triangles in Godot X/Z space.
			indices.append_array(PackedInt32Array([nw,nw+10,nw+1,nw,nw+9,nw+10]))
	var faces := PackedVector3Array()
	for i in indices: faces.append(vertices[i])
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(faces.size()):
		var height := faces[i].y
		# Subtle height shading multiplied over the ground tile.
		builder.set_color(Color("c9cfbf").lerp(Color.WHITE,clampf((height+2.2)/4.4,0.0,1.0)))
		builder.set_uv(Vector2(faces[i].x,faces[i].z)/TILE_METRES)
		builder.add_vertex(faces[i])
	builder.generate_normals()
	builder.index()
	builder.set_material(ground_material())
	var mesh := builder.commit()
	var body := StaticBody3D.new()
	body.name = "Terrain_"+row.request.chunk_key.replace("/","_").replace(",","_").replace("-","n")
	body.collision_layer = 1
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	shape.backface_collision = true
	var collision := CollisionShape3D.new()
	collision.name = "TerrainCollision"
	collision.shape = shape
	body.add_child(collision)
	var visual := MeshInstance3D.new()
	visual.name = "GroundMesh"
	visual.mesh = mesh
	body.add_child(visual)
	body.set_meta("chunk_key",row.request.chunk_key)
	body.set_meta("faces",faces)
	body.set_meta("chunk_hash",row.chunk_hash)
	return body
