class_name WorldPropScatter
extends RefCounted
## Deterministic prop placement per chunk: a jittered grid, one candidate per
## cell, decided only by world seed + chunk + cell. Load order never matters.

const CELLS_PER_AXIS := {"main":4,"cover":8}
const CHUNK_METRES := 16.0
const MARGIN := 0.6

static func candidates(seed: WorldSeed, catalog: WorldPropCatalog, coord: ChunkCoord, clearing: Vector3, clearing_radius: float) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if seed==null or catalog==null or catalog.is_empty() or coord==null: return result
	for layer: String in WorldPropCatalog.LAYERS:
		if catalog.layer_empty(layer): continue
		_layer(result,seed,catalog,coord,clearing,clearing_radius,layer)
	return result

static func _layer(result: Array[Dictionary], seed: WorldSeed, catalog: WorldPropCatalog, coord: ChunkCoord, clearing: Vector3, clearing_radius: float, layer: String) -> void:
	var cells: int = CELLS_PER_AXIS[layer]
	var cell := CHUNK_METRES/cells
	var margin := minf(MARGIN,cell*0.25)
	var domain := "props" if layer=="main" else "props-"+layer
	for gy in range(cells):
		for gx in range(cells):
			var digest := seed.domain_hash(domain,coord.key()+"/"+str(gx)+","+str(gy))
			var chance := digest.substr(0,7).hex_to_int()/float(0x10000000)
			if chance>=catalog.layer_density(layer): continue
			var jx := digest.substr(7,7).hex_to_int()/float(0x10000000)
			var jz := digest.substr(14,7).hex_to_int()/float(0x10000000)
			var x := coord.x*CHUNK_METRES+gx*cell+margin+jx*(cell-2.0*margin)
			var z := coord.y*CHUNK_METRES+gy*cell+margin+jz*(cell-2.0*margin)
			if Vector2(x-clearing.x,z-clearing.z).length()<clearing_radius: continue
			var prop := catalog.pick(digest.substr(21,7).hex_to_int(),layer)
			if prop.is_empty(): continue
			var flip := digest.substr(28,1).hex_to_int()%2==1
			result.append({"prop":prop,"x":x,"z":z,"flip":flip,"key":layer+":"+coord.key()+"/"+str(gx)+","+str(gy)})

## Builds the node for one candidate at ground height y.
static func build(candidate: Dictionary, y: float) -> StaticBody3D:
	var prop: Dictionary = candidate.prop
	var body := StaticBody3D.new()
	body.name = "Prop_"+str(prop.id)
	body.position = Vector3(candidate.x,y,candidate.z)
	body.collision_layer = 2 if float(prop.collision_radius)>0.0 else 0
	body.set_meta("prop_id",prop.id)
	var sprite := Sprite3D.new()
	sprite.name = "Sprite"
	sprite.texture = prop.texture
	sprite.pixel_size = prop.pixel_size
	sprite.centered = false
	sprite.flip_h = candidate.flip
	var size: Vector2 = prop.texture.get_size()
	var anchor: Vector2 = prop.anchor
	# Sprite3D offsets are in pixels with +y up; the anchor pixel sits on the ground.
	sprite.offset = Vector2(-(size.x-anchor.x) if candidate.flip else -anchor.x, -(size.y-anchor.y))
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.shaded = true
	if prop.layer=="cover":
		# Ground cover is dense; its shadows would cost more than they add.
		sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(sprite)
	if float(prop.collision_radius)>0.0:
		var shape := CylinderShape3D.new()
		shape.radius = prop.collision_radius
		shape.height = 2.0
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.position.y = 1.0
		body.add_child(collision)
	return body
