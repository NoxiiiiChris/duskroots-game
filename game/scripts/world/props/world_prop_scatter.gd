class_name WorldPropScatter
extends RefCounted
## Deterministic prop placement per chunk: a jittered grid, one candidate per
## cell, decided only by world seed + chunk + cell. Load order never matters.
## `biome_at(x, z) -> String` picks each candidate's biome (density and prop
## weights); an empty biome skips the candidate. Props render as wind-swayed
## Y-billboard quads (world_prop_wind.gdshader).

const CELLS_PER_AXIS := {"main":4,"cover":8}
const CHUNK_METRES := 16.0
const MARGIN := 0.6
const WIND_SHADER := "res://scripts/world/props/world_prop_wind.gdshader"
## Spare texels left and right of each sprite for swayed rows.
const WIND_PAD := 4
## Largest sway (texels at the top row) per category at wind 1.0.
const SWAY_PX := {"tree":3.0,"bush":1.5,"plant":1.0,"rock":0.0,"prop":0.0}
static var _materials: Dictionary = {}

static func candidates(seed: WorldSeed, catalog: WorldPropCatalog, coord: ChunkCoord, clearing: Vector3, clearing_radius: float, biome_at: Callable = Callable()) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if seed==null or catalog==null or catalog.is_empty() or coord==null: return result
	for layer: String in WorldPropCatalog.LAYERS:
		_layer(result,seed,catalog,coord,clearing,clearing_radius,layer,biome_at)
	return result

static func _layer(result: Array[Dictionary], seed: WorldSeed, catalog: WorldPropCatalog, coord: ChunkCoord, clearing: Vector3, clearing_radius: float, layer: String, biome_at: Callable) -> void:
	var cells: int = CELLS_PER_AXIS[layer]
	var cell := CHUNK_METRES/cells
	var margin := minf(MARGIN,cell*0.25)
	var domain := "props" if layer=="main" else "props-"+layer
	for gy in range(cells):
		for gx in range(cells):
			var digest := seed.domain_hash(domain,coord.key()+"/"+str(gx)+","+str(gy))
			var chance := digest.substr(0,7).hex_to_int()/float(0x10000000)
			var jx := digest.substr(7,7).hex_to_int()/float(0x10000000)
			var jz := digest.substr(14,7).hex_to_int()/float(0x10000000)
			var x := coord.x*CHUNK_METRES+gx*cell+margin+jx*(cell-2.0*margin)
			var z := coord.y*CHUNK_METRES+gy*cell+margin+jz*(cell-2.0*margin)
			var biome := str(biome_at.call(x,z)) if biome_at.is_valid() else WorldPropCatalog.ANY
			if biome.is_empty() or catalog.layer_empty(layer,biome) or chance>=catalog.layer_density(layer,biome): continue
			if Vector2(x-clearing.x,z-clearing.z).length()<clearing_radius: continue
			var prop := catalog.pick(digest.substr(21,7).hex_to_int(),layer,biome)
			if prop.is_empty(): continue
			var flip := digest.substr(28,1).hex_to_int()%2==1
			result.append({"prop":prop,"x":x,"z":z,"flip":flip,"key":layer+":"+coord.key()+"/"+str(gx)+","+str(gy)})

## One shared wind material per prop texture and orientation.
static func wind_material(prop: Dictionary, mirrored: bool) -> ShaderMaterial:
	var key: String = prop.id+("/m" if mirrored else "")
	if _materials.has(key): return _materials[key]
	var texture: Texture2D = prop.texture
	var material := ShaderMaterial.new()
	material.shader = load(WIND_SHADER)
	material.set_shader_parameter("albedo_tex",texture)
	material.set_shader_parameter("tex_width",float(texture.get_width()))
	material.set_shader_parameter("tex_height",float(texture.get_height()))
	material.set_shader_parameter("pad",float(WIND_PAD))
	material.set_shader_parameter("max_sway_px",float(SWAY_PX.get(prop.category,0.0)))
	material.set_shader_parameter("sway",float(prop.get("wind",0.0)))
	material.set_shader_parameter("mirrored",mirrored)
	_materials[key] = material
	return material

## Builds the node for one candidate at ground height y.
static func build(candidate: Dictionary, y: float) -> StaticBody3D:
	var prop: Dictionary = candidate.prop
	var body := StaticBody3D.new()
	body.name = "Prop_"+str(prop.id)
	body.position = Vector3(candidate.x,y,candidate.z)
	body.collision_layer = 2 if float(prop.collision_radius)>0.0 else 0
	body.set_meta("prop_id",prop.id)
	var texture: Texture2D = prop.texture
	var size := Vector2(texture.get_size())
	var anchor: Vector2 = prop.anchor
	var pixel: float = prop.pixel_size
	var ax := size.x-anchor.x if candidate.flip else anchor.x
	var quad := QuadMesh.new()
	quad.size = Vector2((size.x+2.0*WIND_PAD)*pixel,size.y*pixel)
	# Put the anchor texel (foot of the sprite) at the node origin.
	quad.center_offset = Vector3(quad.size.x/2.0-(WIND_PAD+ax)*pixel,anchor.y*pixel-quad.size.y/2.0,0.0)
	var visual := MeshInstance3D.new()
	visual.name = "Sprite"
	visual.mesh = quad
	visual.material_override = wind_material(prop,candidate.flip)
	if prop.layer=="cover":
		# Ground cover is dense; its shadows would cost more than they add.
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(visual)
	if float(prop.collision_radius)>0.0:
		var shape := CylinderShape3D.new()
		shape.radius = prop.collision_radius
		shape.height = 2.0
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.position.y = 1.0
		body.add_child(collision)
	return body
