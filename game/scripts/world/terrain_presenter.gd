class_name TerrainPresenter
extends RefCounted
## Terrain presentation and collision for one generated chunk. The geometry
## (terrace tops, walls along natural contoured edges, lake beds and
## surfaces) comes from TerrainContourMesher, normally built on the
## generation worker; this class turns it into meshes, materials, collision
## and the rounded ponds and puddles. Tops use hand-drawn 256 px pixel-art
## tiles over 8 m (tools/tile_pack/terrain_art.py); natural walls from 0.5 m
## are rock (TerrainCliffRelief), lower steps use the cleaned pack cube sides;
## water surfaces are pixel-art shaders.
## Does not decide semantic traversal.

const PACK_DIR := "res://assets/runtime/world/pack/terrain/"
const CELL_METRES := 2.0
## One seamless 256 px top tile covers 8 m (32 px per metre).
const TOP_TILE_METRES := 8.0
const STEP_METRES := 0.25
## Deep water stays closed until the movement package opens it: its lids
## stand to the top of the world, so no fall or jump from a cliff ends in it.
const DEEP_BLOCK_TOP := TerrainEdits.MAX_HEIGHT*STEP_METRES
## The chunk's bodies and shapes that attach_sides builds beside the rails
## (swap replaces them), and a rail body's name before its side's index.
const SIDE_NODES: Array[String] = ["StepCollision","Cliffs","DeepWater"]
const RAIL_NODE := "Rails"
const POOL_SURFACE_METRES := 0.015
## Meeting points of lava and water one chunk's lava cools round. Keep in
## step with the size of terrain_lava.gdshader's meets array.
const MAX_MEETS := 8
## Murky ponds (look "murky": the swamp) are the one water in swamp tones
## (terrain_water_surface.gdshaderinc uniforms); every other pond and
## every puddle is the water as it is, a frozen pond the lakes' ice.
const MURKY_POND := {"shallow_color":Color(0.365,0.557,0.408),"mid_color":Color(0.216,0.435,0.376),"deep_color":Color(0.114,0.259,0.255),
	"shallow_alpha":0.7,"mid_alpha":0.88,"deep_alpha":0.94}
## A pool's depth per metre inside its outline (terrain_water.gdshader
## pool_slope): a pond reaches the mid tone, a puddle stays a film.
const POOL_SLOPES := {"pond":0.5,"puddle":0.0}
const SHADERS := {"water":"res://scripts/world/terrain_water.gdshader","ice":"res://scripts/world/terrain_ice.gdshader",
	"stream":"res://scripts/world/terrain_stream.gdshader","lava":"res://scripts/world/terrain_lava.gdshader"}
## Surface biome -> pack texture set and a tone multiplied over it.
const SURFACES := {
	"grass":["grass",Color.WHITE],"grove":["grass",Color(1.0,0.9,0.72)],"forest":["grass",Color(0.78,0.88,0.8)],
	"stone":["stone",Color.WHITE],"snow":["snow",Color.WHITE],"desert":["desert",Color.WHITE],
	"swamp":["swamp",Color.WHITE],"magic":["magic",Color.WHITE],"beach":["beach",Color.WHITE],
	# Ash fields (fragment mobs 2026-09-29): the stone set darkened to obsidian ash.
	"ash":["stone",Color(0.36,0.34,0.4)],
	"water":["desert",Color(0.78,0.74,0.66)],"ice":["snow",Color.WHITE],
}
## Blended tops: texture sets in shader slot order, and biome -> map index
## (at most BIOME_SLOTS, the size of the top shader's per-biome arrays).
const TOP_SETS := ["grass","stone","snow","desert","swamp","magic","beach"]
## Stone moss (A4.7 with the ground-cover session, user 2026-09-29/30): the
## stone set's tops and rims paint the world moss field (TerrainMoss) over
## the moss-free rock tile as low stepped mounds (terrain_stone_moss
## .gdshaderinc); its cracks (STONE_CRACK, tools/tile_pack/bare_art.py rock)
## take the deep tone, rock darker than STONE_MOSS_SPLIT darkens the moss a
## step. STONE_MOSS: deep, dark, mid, light, high.
const STONE_MOSS_SET := "stone"
const STONE_CRACK := Color("5f5d69")
const STONE_MOSS_SPLIT := Color("8a8794")
const STONE_MOSS := [Color("2f4522"),Color("4d6b2c"),Color("6b8a3a"),Color("8aa84a"),Color("a6c35e")]
const BIOME_INDEX := ["grass","grove","forest","stone","snow","desert","swamp","magic","beach","water","ice","ash"]
## Entries of the top shader's per-biome arrays (BIOME_INDEX fits).
const BIOME_SLOTS := 12
## Biome map B: a stream cell with its own water, one holding lava (read as
## its own bed; the ash beside it cracks densely) and one whose water is the
## lake's (TerracedWorldGenerator.Field.holds_lake).
const STREAM_OWN := 0.5
const STREAM_LAVA := 0.625
const STREAM_LAKE := 1.0
const STEP := {"n":Vector2i(0,-1),"e":Vector2i(1,0),"s":Vector2i(0,1),"w":Vector2i(-1,0)}

static var _materials: Dictionary = {}
static var _shaders: Dictionary = {}

const TOP_SHADER := "res://scripts/world/terrain_top.gdshader"
## Biome map G channel = (terrace level (0.25 m steps) + LEVEL_BIAS) / 255 in
## a float map, so the lowest level (TerrainEdits.MIN_HEIGHT, -16 m) is 0.
## Must match terrain_top.gdshader.
const LEVEL_BIAS := -TerrainEdits.MIN_HEIGHT

## Shared material for "side:<set>" pack textures (tops use blend_material).
static func material(key: String) -> Material:
	if key.begins_with("mtop:") or key.begins_with("mside:") or key.begins_with("mwall:"): return MaterialLooks.material(key)
	if key==TerrainCliffRelief.KEY: return TerrainCliffRelief.material()
	if _materials.has(key): return _materials[key]
	var parts := key.split(":")
	var path := PACK_DIR+parts[1]+"_"+parts[0]+".png"
	# Walls use the side shader (the former StandardMaterial3D look plus the
	# A4 housing cutaway).
	var result := ShaderMaterial.new()
	TerrainCastShaders.give(result,load(SIDE_SHADER))
	if ResourceLoader.exists(path):
		result.set_shader_parameter("albedo_texture",load(path))
	else:
		# Missing pack file: a flat neutral tone keeps the world playable.
		result.set_shader_parameter("albedo",Color("7b8a6a"))
		result.set_shader_parameter("albedo_texture",_white())
	_materials[key] = result
	return result

const SIDE_SHADER := "res://scripts/world/terrain_side.gdshader"
static var _white_texture: ImageTexture
static func _white() -> ImageTexture:
	if _white_texture==null:
		var image := Image.create(1,1,false,Image.FORMAT_RGB8)
		image.fill(Color.WHITE)
		_white_texture = ImageTexture.create_from_image(image)
	return _white_texture

static func shader(kind: String) -> Shader:
	if not _shaders.has(kind): _shaders[kind] = load(SHADERS[kind])
	return _shaders[kind]

## Per-chunk ice material: the shader reads this chunk's shore-distance
## corner field, so bands continue seamlessly across chunk seams (lake water
## reads its depth from the depth texture and needs none).
static func ice_material(depths: PackedFloat32Array, origin: Vector2) -> ShaderMaterial:
	var samples := int(round(sqrt(depths.size())))
	var image := Image.create_from_data(samples,samples,false,Image.FORMAT_RF,depths.to_byte_array())
	var result := ShaderMaterial.new()
	TerrainCastShaders.give(result,shader("ice"))
	result.set_shader_parameter("shore_field",ImageTexture.create_from_image(image))
	result.set_shader_parameter("chunk_origin",origin)
	return result

## Per-chunk lava material with the points where it meets water (`meets`,
## column -> surface, in the chunk's window; MeetSteam.points, the
## MAX_MEETS nearest to the chunk's middle `centre`, m): the lava round them
## is a cooled crust (terrain_lava.gdshader).
static func lava_material(meets: Dictionary, centre: Vector2) -> ShaderMaterial:
	var result := pool_material(TerrainContourStream.LAVA_KEY).duplicate() as ShaderMaterial
	# A copy is not held yet: it follows the cutaway like the one it was made of.
	TerrainCastShaders.give(result,shader(TerrainContourStream.LAVA_KEY))
	var near: Array[Vector2] = []
	for at: Vector3 in MeetSteam.points(meets): near.append(Vector2(at.x,at.z))
	near.sort_custom(func(a: Vector2, b: Vector2) -> bool:
		var da := a.distance_squared_to(centre)
		var db := b.distance_squared_to(centre)
		return da<db or (da==db and a<b))
	var points := PackedVector2Array(near.slice(0,MAX_MEETS))
	var count := points.size()
	points.resize(MAX_MEETS)
	result.set_shader_parameter("meets",points)
	result.set_shader_parameter("meet_count",count)
	return result

## Per-chunk blended top material: shared biome textures plus this chunk's
## 10x10 biome/level map (with the border ring, so borders blend across seams).
static func blend_material(cells: Dictionary, cx: int, cy: int) -> ShaderMaterial:
	var result := ShaderMaterial.new()
	TerrainCastShaders.give(result,load(TOP_SHADER))
	result.set_shader_parameter("base_atlas",_atlas("top"))
	result.set_shader_parameter("over_atlas",_atlas("overlay"))
	result.set_shader_parameter("atlas_slots",float(TOP_SETS.size()))
	_bare_parameters(result)
	moss_parameters(result)
	var sets := PackedInt32Array()
	var tints := PackedVector3Array()
	var bare_of := PackedInt32Array()
	var bare_share := PackedFloat32Array()
	var stream_beds := PackedInt32Array()
	var lake_beds := PackedInt32Array()
	for index in range(BIOME_SLOTS):
		var biome: String = BIOME_INDEX[mini(index,BIOME_INDEX.size()-1)]
		var surface := _surface(biome)
		bare_of.append(TerrainBare.slot(biome))
		bare_share.append(TerrainBare.share(biome))
		stream_beds.append(TerrainBare.stream_bed(biome))
		lake_beds.append(TerrainBare.lake_bed(biome))
		sets.append(maxi(0,TOP_SETS.find(str(surface[0]))))
		var tint: Color = surface[1]
		tints.append(Vector3(tint.r,tint.g,tint.b))
	result.set_shader_parameter("set_of",sets)
	result.set_shader_parameter("bare_of",bare_of)
	result.set_shader_parameter("bare_share",bare_share)
	result.set_shader_parameter("stream_bed_of",stream_beds)
	result.set_shader_parameter("lake_bed_of",lake_beds)
	result.set_shader_parameter("tint_of",tints)
	result.set_shader_parameter("bed_biome",BIOME_INDEX.find("water"))
	result.set_shader_parameter("ash_biome",BIOME_INDEX.find("ash"))
	result.set_shader_parameter("tile_metres",TOP_TILE_METRES)
	var image := Image.create(10,10,false,Image.FORMAT_RGBAF)
	for y in range(10):
		for x in range(10):
			var cell: Dictionary = cells.get(Vector2i(cx-1+x,cy-1+y),cells.get(Vector2i(cx+clampi(x-1,0,7),cy+clampi(y-1,0,7)),{}))
			var index := maxi(0,BIOME_INDEX.find(str(cell.get("biome","grass"))))
			var climate := maxi(0,BIOME_INDEX.find(str(cell.get("climate",cell.get("biome","grass")))))
			var stream := 0.0
			if cell.has("lava"): stream = STREAM_LAVA
			elif cell.has("stream"): stream = STREAM_LAKE if TerrainContourStream.lake_water(cell) else STREAM_OWN
			image.set_pixel(x,y,Color(index/255.0,(int(cell.get("level",0))+LEVEL_BIAS)/255.0,stream,climate/255.0))
	result.set_shader_parameter("biome_map",ImageTexture.create_from_image(image))
	result.set_shader_parameter("chunk_origin",Vector2(cx,cy)*CELL_METRES)
	return result

## Stone moss of the tops and cliff rims (terrain_stone_moss.gdshaderinc),
## in the tile's own colour values (as the tops sample the atlas).
static func moss_parameters(result: ShaderMaterial) -> void:
	var tones := PackedVector3Array()
	for tone: Color in STONE_MOSS: tones.append(_tone(tone))
	result.set_shader_parameter("moss_slot",TOP_SETS.find(STONE_MOSS_SET))
	result.set_shader_parameter("moss_crack",_tone(STONE_CRACK))
	result.set_shader_parameter("moss_split",_tone(STONE_MOSS_SPLIT))
	result.set_shader_parameter("moss_tones",tones)

static func _tone(tone: Color) -> Vector3:
	return Vector3(tone.r,tone.g,tone.b)

## Bare ground tuning of the top shader (TerrainBare).
static func _bare_parameters(result: ShaderMaterial) -> void:
	result.set_shader_parameter("bare_atlas",_atlas("bare",TerrainBare.SETS))
	result.set_shader_parameter("bare_slots",float(TerrainBare.SETS.size()))
	result.set_shader_parameter("bare_patch_metres",TerrainBare.PATCH_METRES)
	result.set_shader_parameter("bare_detail_metres",TerrainBare.DETAIL_METRES)
	result.set_shader_parameter("bare_detail",TerrainBare.DETAIL)
	result.set_shader_parameter("bare_patch_shift",TerrainBare.PATCH_SHIFT)
	result.set_shader_parameter("bare_detail_shift",TerrainBare.DETAIL_SHIFT)
	result.set_shader_parameter("bare_edge_metres",TerrainBare.EDGE_METRES)
	result.set_shader_parameter("bare_edge_limit",TerrainBare.EDGE_LIMIT)
	result.set_shader_parameter("bare_edge_gaps",TerrainBare.EDGE_GAPS)
	result.set_shader_parameter("bare_edge_gap_metres",TerrainBare.EDGE_GAP_METRES)
	result.set_shader_parameter("bare_gap_shift",TerrainBare.GAP_SHIFT)
	result.set_shader_parameter("bare_dither",TerrainBare.DITHER)
	TerrainBare.spot_parameters(result)

static var _atlases: Dictionary = {}
## One texture holding a 256 px tile per set side by side (`sets` order,
## "<set>_<kind>.png"), built once from the pack PNGs. A missing file leaves
## its slot neutral instead of breaking the terrain.
static func _atlas(kind: String, sets: Array = TOP_SETS) -> ImageTexture:
	if _atlases.has(kind): return _atlases[kind]
	var size := 256
	var atlas := Image.create(size*sets.size(),size,false,Image.FORMAT_RGBA8)
	atlas.fill(Color(0,0,0,0) if kind=="overlay" else Color(0.48,0.54,0.42,1.0))
	for slot in range(sets.size()):
		var path: String = PACK_DIR+sets[slot]+"_"+kind+".png"
		if not ResourceLoader.exists(path): continue
		var image: Image = (load(path) as Texture2D).get_image()
		if image==null: continue
		image = image.duplicate()
		if image.is_compressed(): image.decompress()
		image.convert(Image.FORMAT_RGBA8)
		if image.get_size()!=Vector2i(size,size): image.resize(size,size,Image.INTERPOLATE_NEAREST)
		atlas.blit_rect(image,Rect2i(0,0,size,size),Vector2i(slot*size,0))
	_atlases[kind] = ImageTexture.create_from_image(atlas)
	return _atlases[kind]

## The shared material of a liquid surface of `kind` (SHADERS), or of the
## ponds of `look` ("murky": MURKY_POND, "frozen": ice with no shore field).
static func pool_material(kind: String, look: String = "") -> ShaderMaterial:
	var key := "pool:"+kind+":"+look
	if not _materials.has(key):
		var result := ShaderMaterial.new()
		TerrainCastShaders.give(result,shader("ice" if look=="frozen" else kind))
		if look=="murky":
			for parameter: String in MURKY_POND: result.set_shader_parameter(parameter,MURKY_POND[parameter])
		_materials[key] = result
	return _materials[key]

## Cube-side texture set for a surface set (the beach has no own cube).
static func _side_set(texture_set: String) -> String:
	return "desert" if texture_set=="beach" else texture_set

static func _surface(biome: String) -> Array:
	return SURFACES.get(biome,SURFACES.grass)

static func _cells(row: Dictionary) -> Dictionary:
	var cells := {}
	var kinds := {}
	for tile: Dictionary in row.chunk.tiles:
		var a: Dictionary = tile.address
		kinds[Vector2i(int(a.cell_x),int(a.cell_y))] = tile
	var cx := int(row.chunk.coord.x)*8
	var cy := int(row.chunk.coord.y)*8
	var ring: Dictionary = row.get("mesh",{}).get("ring",{})
	for surface: Dictionary in row.chunk.surfaces:
		var a: Dictionary = surface.address
		var local := Vector2i(int(a.cell_x),int(a.cell_y))
		var tile: Dictionary = kinds.get(local,{})
		if tile.is_empty(): return {}
		cells[Vector2i(cx,cy)+local] = {"level":int(surface.elevation_mm)/TerracedWorldGenerator.STEP_MM,
			"kind":tile.terrain_id,"biome":surface.material_id}
		# Stream cells keep their stream data (no ground cover, the bed look),
		# water cells their climate (the bed under the water).
		var generated: Dictionary = ring.get(Vector2i(cx,cy)+local,{})
		if generated.has("stream") or generated.has("climate"): cells[Vector2i(cx,cy)+local] = generated
	for side: String in ["west","east","north","south"]:
		for cell: Dictionary in row.borders.get(side,[]):
			cells[Vector2i(int(cell.x),int(cell.y))] = cell
	return cells

## Whole chunk body in one call (tests, tools). The streaming world uses the
## staged build_visual / attach_floor / attach_sides over several frames.
static func build(row: Dictionary) -> StaticBody3D:
	var body := build_visual(row)
	if body==null: return null
	for part in range(FLOOR_PARTS): attach_floor(body,part)
	attach_sides(body)
	return body

## The floor collision is split into chunk quadrants (4x4 cells each): each
## BVH build stays small enough for one frame, and an edit swap refreshes
## only the quadrants it touched.
const FLOOR_PARTS := 4

static func floor_part_name(part: int) -> String:
	return "TerrainCollision" if part==0 else "TerrainCollision%d" % part

static func _part_of(cell: Vector2i) -> int:
	return (1 if posmod(cell.x,8)>=4 else 0)+(2 if posmod(cell.y,8)>=4 else 0)

## Floor faces of one quadrant, from the mesher's per-cell pieces.
static func floor_part(data: Dictionary, part: int) -> PackedVector3Array:
	var result := PackedVector3Array()
	var pieces: Dictionary = data.get("pieces",{})
	var keys := pieces.keys()
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y<b.y or (a.y==b.y and a.x<b.x))
	for at: Vector2i in keys:
		if _part_of(at)==part: result.append_array(pieces[at].floor)
	return result

## Stage 1: body with the ground mesh, pools and metadata, no collision yet.
static func build_visual(row: Dictionary) -> StaticBody3D:
	var cells := _cells(row)
	if cells.size()!=64+36: return null
	var cx := int(row.chunk.coord.x)*8
	var cy := int(row.chunk.coord.y)*8
	var data: Dictionary = row.get("mesh",{})
	if data.is_empty():
		# Rows built without the worker (tests, tools): contour from the ring we have.
		data = TerrainContourMesher.mesh(cells,cx,cy,0)
	var depths: PackedFloat32Array = row.get("water",PackedFloat32Array())
	if depths.size()!=81:
		# A chunk may carry only the shore of a neighbour's lake.
		depths = PackedFloat32Array()
		depths.resize(81)
	var body := StaticBody3D.new()
	body.name = "Terrain_"+row.request.chunk_key.replace("/","_").replace(",","_").replace("-","n")
	body.collision_layer = PhysicsLayers.GROUND
	var meets: Dictionary = (row.get("flows",{}) as Dictionary).get("meets",{})
	var visual := MeshInstance3D.new()
	visual.name = "GroundMesh"
	visual.mesh = array_mesh(data,cells,depths,cx,cy,meets)
	body.add_child(visual)
	body.set_meta("mesh_data",data)
	TerrainShadowMesh.attach(body)
	var pools: Array = row.get("pools",[])
	for index in range(pools.size()):
		body.add_child(_pool(pools[index],index))
	body.set_meta("chunk_key",row.request.chunk_key)
	body.set_meta("mesh_data",data)
	body.set_meta("depths",depths)
	# Owned cells plus the neighbour ring, so edge queries never need a neighbour chunk.
	body.set_meta("cells",cells)
	body.set_meta("pools",pools)
	body.set_meta("chunk_hash",row.chunk_hash)
	update_pools(body,row.get("edits",{}))
	_attach_spray(body,data)
	_attach_steam(body,meets,Vector2i(cx,cy)*TerrainWater.CELL_COLUMNS)
	return body

## Spray at the feet of the chunk's waterfalls; a swap replaces it only when
## its falls changed (the running spray keeps going otherwise).
static func _attach_spray(body: StaticBody3D, data: Dictionary) -> void:
	var falls := WaterfallSpray.falls_of(data.get("pieces",{}))
	if body.has_meta("falls") and body.get_meta("falls")==falls: return
	body.set_meta("falls",falls)
	for node: Node in body.get_children():
		if node is WaterfallSpray:
			body.remove_child(node)
			node.queue_free()
	for spray: WaterfallSpray in WaterfallSpray.create_all(falls): body.add_child(spray)

## Steam over the chunk's meeting points of lava and water (`meets`:
## TerrainWater.meets in the chunk's window); a swap replaces it only when
## they changed.
static func _attach_steam(body: StaticBody3D, meets: Dictionary, origin: Vector2i) -> void:
	if body.has_meta("meets") and body.get_meta("meets")==meets: return
	body.set_meta("meets",meets)
	for node: Node in body.get_children():
		if node is MeetSteam:
			body.remove_child(node)
			node.queue_free()
	for steam: MeetSteam in MeetSteam.create_all(meets,origin): body.add_child(steam)

## Stage 2 (one job per quadrant): walkable ground collision.
static func attach_floor(body: StaticBody3D, part: int) -> void:
	var data: Dictionary = body.get_meta("mesh_data")
	var shape := ConcavePolygonShape3D.new()
	# The flag before the faces: set after them it sends the shape to the
	# physics server a second time (here and in attach_sides).
	shape.backface_collision = true
	shape.set_faces(floor_part(data,part))
	var collision := CollisionShape3D.new()
	collision.name = floor_part_name(part)
	collision.shape = shape
	body.add_child(collision)

## Stage 3, the last of a build and a swap: climbable step faces, cliff
## walls and their rails, deep water's lids and closed rails (own
## bodies/layers); then the body's mesh data lets its merged copy go
## (TerrainMeshData).
static func attach_sides(body: StaticBody3D) -> void:
	var held: Dictionary = body.get_meta("mesh_data")
	var data := TerrainMeshData.merged_of(held)
	var cells: Dictionary = body.get_meta("cells")
	var key: String = body.get_meta("chunk_key")
	var origin := _origin(key)
	var step_faces: PackedVector3Array = data.steps
	var rails: Array = data.rails
	var wall_faces: PackedVector3Array = data.walls
	var deep_faces: PackedVector3Array = (rails[CliffRails.CLOSED] as PackedVector3Array).duplicate()
	deep_faces.append_array(_deep_lids(cells,origin.x,origin.y))
	if not step_faces.is_empty():
		# Climbable step faces: the player steps/jumps up, mobs ray-snap over them.
		var step_shape := ConcavePolygonShape3D.new()
		step_shape.backface_collision = true
		step_shape.set_faces(step_faces)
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
		wall_shape.backface_collision = true
		wall_shape.set_faces(wall_faces)
		var wall_collision := CollisionShape3D.new()
		wall_collision.name = "CliffCollision"
		wall_collision.shape = wall_shape
		walls.add_child(wall_collision)
		body.add_child(walls)
	if not deep_faces.is_empty():
		# Deep water holds the mobs, the player swims (PhysicsLayers.DEEP_WATER).
		var deep := StaticBody3D.new()
		deep.name = "DeepWater"
		deep.collision_layer = PhysicsLayers.DEEP_WATER
		deep.collision_mask = 0
		var deep_shape := ConcavePolygonShape3D.new()
		deep_shape.backface_collision = true
		deep_shape.set_faces(deep_faces)
		var deep_collision := CollisionShape3D.new()
		deep_collision.name = "DeepCollision"
		deep_collision.shape = deep_shape
		deep.add_child(deep_collision)
		body.add_child(deep)
	# One body per side the cliffs drop toward: a rail's body tells which
	# side of it lies below (CliffRails).
	for side in range(CliffRails.SIDES.size()):
		var rail_faces: PackedVector3Array = rails[side]
		if rail_faces.is_empty(): continue
		var rail := StaticBody3D.new()
		rail.name = RAIL_NODE+str(side)
		rail.collision_layer = PhysicsLayers.CLIFF_RAILS
		rail.collision_mask = 0
		rail.set_meta(CliffRails.SIDE_META,CliffRails.SIDES[side])
		var rail_shape := ConcavePolygonShape3D.new()
		rail_shape.backface_collision = true
		rail_shape.set_faces(rail_faces)
		var rail_collision := CollisionShape3D.new()
		rail_collision.name = "RailCollision"
		rail_collision.shape = rail_shape
		rail.add_child(rail_collision)
		body.add_child(rail)
	TerrainMeshData.keep_pieces(held)

## Atomic rebuild swap (edits): new mesh and all collision faces replace the
## old ones in the same frame, so there is never a hole or a flicker. `flows`
## is the chunk's new water window (TerrainWater.window), `fill` the fresh
## columns its new water fills in (WaterFill.plan), `drain` the columns
## whose old water drains away (WaterFill.drained).
static func swap(body: StaticBody3D, data: Dictionary, edits: Dictionary = {}, changed_cells: Array = [], flows: Dictionary = {}, fill: Dictionary = {}, drain: Dictionary = {}) -> void:
	var running := WaterFill.stop(body)
	var origin := _origin(str(body.get_meta("chunk_key")))
	WaterFill.drain(body,origin*TerrainWater.CELL_COLUMNS,drain)
	var cells: Dictionary = body.get_meta("cells")
	var meets: Dictionary = flows.get("meets",{})
	var mesh := array_mesh(data,cells,body.get_meta("depths"),origin.x,origin.y,meets)
	body.set_meta("mesh_data",data)
	(body.get_node("GroundMesh") as MeshInstance3D).mesh = mesh
	var parts := {}
	for at: Vector2i in changed_cells: parts[_part_of(at)] = true
	for part in range(FLOOR_PARTS):
		if changed_cells.is_empty() or parts.has(part):
			(body.get_node(floor_part_name(part)).shape as ConcavePolygonShape3D).set_faces(floor_part(data,part))
	var replaced := SIDE_NODES.duplicate()
	for side in range(CliffRails.SIDES.size()): replaced.append(RAIL_NODE+str(side))
	for name: String in replaced:
		var old := body.get_node_or_null(name)
		if old!=null:
			body.remove_child(old)
			old.queue_free()
	attach_sides(body)
	update_pools(body,edits)
	_attach_spray(body,data)
	_attach_steam(body,meets,origin*TerrainWater.CELL_COLUMNS)
	WaterFill.attach(body,origin*TerrainWater.CELL_COLUMNS,fill,running)

## Chunk origin in cells from its key "overworld/x,y".
static func _origin(key: String) -> Vector2i:
	var parts := key.get_slice("/",1).split(",")
	return Vector2i(int(parts[0])*8,int(parts[1])*8)

## Ponds and puddles vanish where an edit touches their outline.
static func update_pools(body: StaticBody3D, edits: Dictionary) -> void:
	var pools: Array = body.get_meta("pools",[])
	for index in range(pools.size()):
		var pool: Dictionary = pools[index]
		var node := body.get_node_or_null("Pool%d_%s" % [index,pool.kind])
		if node==null: continue
		var touched := false
		for column: Vector2i in edits:
			var centre := (Vector2(column)+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES
			if TerrainPools.distance(pool,centre.x,centre.y)<0.35:
				touched = true
				break
		node.visible = not touched

## Deep water keeps the mobs out (the player swims, PhysicsLayers.DEEP_WATER):
## invisible lids along its cell edges, from its bed to DEEP_BLOCK_TOP.
static func _deep_lids(cells: Dictionary, cx: int, cy: int) -> PackedVector3Array:
	var faces := PackedVector3Array()
	for y in range(cy,cy+8):
		for x in range(cx,cx+8):
			var at := Vector2i(x,y)
			var cell: Dictionary = cells.get(at,{})
			if cell.get("kind","")!="water_deep": continue
			var bed := float(cell.level)*STEP_METRES
			for side: String in STEP:
				var other: Dictionary = cells.get(at+STEP[side],{})
				if other.is_empty() or other.kind=="water_deep": continue
				var edge := _edge(at,side)
				var low := [Vector3(edge[0].x,bed,edge[0].y),Vector3(edge[1].x,bed,edge[1].y)]
				var lid := [Vector3(edge[0].x,DEEP_BLOCK_TOP,edge[0].y),Vector3(edge[1].x,DEEP_BLOCK_TOP,edge[1].y)]
				faces.append_array(PackedVector3Array([low[0],lid[0],lid[1],low[0],lid[1],low[1]]))
	return faces

## Ground mesh with its materials from mesher output; `meets` (TerrainWater
## meets in the chunk's window) cool the lava round them to a crust.
static func array_mesh(data: Dictionary, cells: Dictionary, depths: PackedFloat32Array, cx: int, cy: int, meets: Dictionary = {}) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var surfaces: Dictionary = data.surfaces
	var keys := surfaces.keys()
	keys.sort()
	for key: String in keys:
		var surface: Dictionary = surfaces[key]
		if surface.vertices.is_empty(): continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = surface.vertices
		arrays[Mesh.ARRAY_NORMAL] = surface.normals
		arrays[Mesh.ARRAY_COLOR] = surface.colors
		arrays[Mesh.ARRAY_TEX_UV] = surface.uvs
		arrays[Mesh.ARRAY_TEX_UV2] = surface.uv2s
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var index := mesh.get_surface_count()-1
		if key=="top:blend":
			mesh.surface_set_material(index,blend_material(cells,cx,cy))
		elif key==TerrainContourStream.LAVA_KEY and not meets.is_empty():
			mesh.surface_set_material(index,lava_material(meets,Vector2(cx,cy)*CELL_METRES+Vector2.ONE*ChunkRuntimeCoordinator.CHUNK_METRES*0.5))
		elif key in [TerrainContourStream.KEY,TerrainContourStream.LAVA_KEY,"water"]:
			mesh.surface_set_material(index,pool_material(key))
		elif key=="ice":
			mesh.surface_set_material(index,ice_material(depths,Vector2(cx,cy)*CELL_METRES))
		else:
			mesh.surface_set_material(index,material(key))
	return mesh

## The two end points (x, z) of one cell edge.
static func _edge(at: Vector2i, side: String) -> Array:
	var nw := Vector2(at)*CELL_METRES
	var se := Vector2(at+Vector2i(1,1))*CELL_METRES
	match side:
		"n": return [nw,Vector2(se.x,nw.y)]
		"s": return [Vector2(nw.x,se.y),se]
		"w": return [nw,Vector2(nw.x,se.y)]
	return [Vector2(se.x,nw.y),se]

## The height (m) a pond's or puddle's decal is drawn at: its water's surface.
static func pool_surface(pool: Dictionary) -> float:
	return float(pool.level)*STEP_METRES+POOL_SURFACE_METRES

## Flat decal for a pond or puddle; the shader cuts the rounded outline.
static func _pool(pool: Dictionary, index: int) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	var extent := float(pool.radius)*2.7
	plane.size = Vector2(extent,extent)
	var instance := MeshInstance3D.new()
	instance.name = "Pool%d_%s" % [index,pool.kind]
	instance.mesh = plane
	var look := str(pool.get("look",""))
	instance.material_override = pool_material("water",look if look in ["murky","frozen"] else "")
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.position = Vector3(float(pool.x),pool_surface(pool),float(pool.z))
	instance.set_instance_shader_parameter("pool_center",Vector2(float(pool.x),float(pool.z)))
	instance.set_instance_shader_parameter("pool_radius",float(pool.radius))
	instance.set_instance_shader_parameter("pool_phase",pool.phase)
	if look!="frozen": instance.set_instance_shader_parameter("pool_slope",POOL_SLOPES[str(pool.kind)])
	return instance
