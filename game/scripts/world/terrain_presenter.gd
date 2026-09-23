class_name TerrainPresenter
extends RefCounted
## Temporary technical presentation only. Does not decide semantic traversal.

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
		# A neutral diagnostic height tint, not a biome/material selection rule.
		builder.set_color(Color("607870").lerp(Color("a3ab8b"),clampf((height+2.2)/4.4,0.0,1.0)))
		builder.add_vertex(faces[i])
	builder.generate_normals()
	builder.index()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.roughness = 1.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	builder.set_material(material)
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
	visual.name = "TechnicalTerrain"
	visual.mesh = mesh
	body.add_child(visual)
	body.set_meta("chunk_key",row.request.chunk_key)
	body.set_meta("faces",faces)
	body.set_meta("chunk_hash",row.chunk_hash)
	return body
