class_name GroundCoverBuild
extends RefCounted
## One quadrant's cover in three steps (2026-10-10, split out of
## GroundCover.build so the tufts grow off the main thread):
##   * plan (main thread): everything read from the world, the tree and the
##     static caches, as plain data;
##   * grow (any thread): where every tuft roots and what it looks like, and
##     a layer's surface and mesh arrays, from the plan alone;
##   * finish (main thread): the nodes.
## What does not change per tuft is looked up once in the plan: the 2 m
## ground cells (covered set, tint), the chunk's edited columns, the props
## near the quadrant sorted into 1 m buckets, so each tuft tests only the
## few props reaching its bucket, and the height grid's nodes on untouched
## columns (tufts root by them, never by a dug floor or a raised top).
##
## Structures in reach are looked up on a snapshot of their columns
## (GroundCover._structure_columns), paving on its footprints: every
## quadrant grows on a worker (2026-10-27; by a floor it grew on the main
## thread before, 17.7 to 22.0 ms a quadrant in bench_cover.gd --structures).

## Floats of one tuft in a MultiMesh buffer: transform, colour, custom data.
const TRANSFORM_FLOATS := 12
const INSTANCE_FLOATS := TRANSFORM_FLOATS+4+4
## Mask keys of a covered set in the plan.
const MASK_FREE := "free"
const MASK_SHORT := "short"
const MASK_TALL := "tall"

## The plan of the quadrant at `origin`; `given`: its GroundCoverInputs.read
## when the caller has it; `columns`: layered set -> its layer's columns
## (GroundCover._layer_columns) the caller read already (GroundCoverQueue
## reads them a band of rows per job).
static func plan(world: GeneratedWorld, body: StaticBody3D, origin: Vector2, size: float, given: Dictionary = {}, columns: Dictionary = {}) -> Dictionary:
	var read := given if not given.is_empty() else GroundCoverInputs.read(world,body,origin,size)
	var pad := GroundCover.GRID_PAD
	var from := origin-Vector2.ONE*pad
	var offset := body.global_position
	var near: Array = read.near
	var stands := GroundCoverProps.stand_zones(near,body,world.props)
	var paving: Array = read.paving
	var cells: Array = read.cells
	var chunk := TerrainEdits.chunk_of(TerrainEdits.column_at(origin.x,origin.y))
	# Structures are looked up only on the columns they stand on in the
	# padded area (both neighbours see the same edge).
	var built := GroundCover._structure_columns(world.structures,from,size+2.0*pad)
	var present := {}
	for cell: Variant in cells:
		if cell!=null: present[cell[0]] = true
	var covered := {}   # layered set -> its layer's columns
	var masks := {}     # tufted set -> {MASK_*: PackedByteArray}
	for texture_set: String in present:
		var style := GroundCover.style_of(texture_set)
		if GroundCover.has_layer(texture_set): covered[texture_set] = columns[texture_set] if columns.has(texture_set) else GroundCover._layer_columns(world,texture_set,origin,size)
		if GroundCover.has_tufts(texture_set):
			masks[texture_set] = {
				MASK_FREE:GroundCoverMasks.tone_mask(texture_set,GroundCoverMasks.FREE,style.get("free_tones",[]),GroundCover.FREE_MARGIN),
				MASK_SHORT:GroundCoverMasks.tone_mask(texture_set,GroundCoverMasks.SHORT,style.short.get("on_tones",[]),0),
				MASK_TALL:GroundCoverMasks.tone_mask(texture_set,GroundCoverMasks.TALL,style.tall.get("on_tones",[]),0)}
	# The water model's water on the quadrant's columns (a course, a filled pit).
	var liquid := {}
	var first := TerrainEdits.column_at(origin.x,origin.y)
	var last := TerrainEdits.column_at(origin.x+size,origin.y+size)
	for cz in range(first.y,last.y+1):
		for cx in range(first.x,last.x+1):
			if world.ground.liquid_at(Vector2i(cx,cz))!=null: liquid[Vector2i(cx,cz)] = true
	var ground: Dictionary = read.grid
	var solid_list := GroundCoverProps.solids(near,body,world.props)+paving
	return {"origin":origin,"size":size,"offset":offset,"grid":ground,"stands":stands,"paving":paving,"solids":solid_list,
		"support":GroundCover.node_support(ground,func(column: Vector2i) -> bool: return not world.edits.has_column(column)),
		"buckets":GroundCoverProps.buckets(origin-Vector2(offset.x,offset.z),size,solid_list,stands,GroundCoverProps.contacts(near,body)),
		"cells":cells,"edited":((world.edits.chunks.get(chunk,{}) as Dictionary).get("columns",{}) as Dictionary).duplicate(),
		"edited_base":chunk*TerrainEdits.CHUNK_COLUMNS,"built":built,"present":present,
		"pools":read.pools,"bare_cells":read.bare_cells,
		"natural":GroundCoverClear.natural_of(world),"covered":covered,"masks":masks,"liquid":liquid,
		"rifts":body.get_meta(TerrainRifts.CLEARINGS_META,[])}

## Grows the plan's cover: {"layers": set -> its layer's mesh arrays
## (GroundCoverLayer.mesh_arrays), "tufts": set -> MultiMesh buffer,
## "surfaces": where its drawn layers lie, each {origin, span, depths}
## (GroundCoverTrail.ground: prints lie only there)}. Reads the plan only.
static func grow(plan: Dictionary) -> Dictionary:
	var origin: Vector2 = plan.origin
	var size: float = plan.size
	var offset: Vector3 = plan.offset
	var ground: Dictionary = plan.grid
	var support: PackedByteArray = plan.support
	var stands: Array = plan.stands
	var paving: Array = plan.paving
	var buckets: Array = plan.buckets
	var cells: Array = plan.cells
	var edited: Dictionary = plan.edited
	var edited_base: Vector2i = plan.edited_base
	var built: Dictionary = plan.built
	var pools: Array = plan.pools
	var bare_cells: Array = plan.bare_cells
	var natural: TerrainNaturalField = plan.natural
	var liquid: Dictionary = plan.liquid
	var rifts: Array = plan.rifts
	var patches := {}
	var spots := {}   # texture set -> [[local, variant, mirror, depth bias, colour]]
	var layers := {}  # texture set -> GroundCoverLayer surface
	for texture_set: String in plan.present:
		var style := GroundCover.style_of(texture_set)
		var reach := GroundCover.cover_height(texture_set)
		if GroundCover.has_layer(texture_set):
			# A continuous layer (snow, sand) under or instead of the tufts.
			var blocked := Callable() if built.is_empty() and paving.is_empty() else func(x: float, z: float, y: float) -> bool: return GroundCover._blocks(built,x,z,y,reach) or GroundCoverProps.inside_solid(paving,Vector3(x-offset.x,0.0,z-offset.z),GroundCoverLayer.STEP)
			var surface: Variant = GroundCoverLayer.surface(style,origin,size,ground,plan.covered[texture_set],blocked)
			if surface!=null: layers[texture_set] = surface
		if not GroundCover.has_tufts(texture_set): continue
		var spacing: float = style.spacing
		var tall_share: float = style.tall_share
		var clearing := float(style.get("clearing",0.0))
		var density := float(style.get("density",1.0))
		var free_mask: PackedByteArray = plan.masks[texture_set][MASK_FREE]
		var short_on: PackedByteArray = plan.masks[texture_set][MASK_SHORT]
		var tall_on: PackedByteArray = plan.masks[texture_set][MASK_TALL]
		var tall_moss := bool(style.tall.get("on_moss",false))
		var short_patch: Array = style.short.get("patch",[])
		var short_patches := {}
		var tall_bound := not tall_on.is_empty() or tall_moss
		var bound := not short_on.is_empty() or tall_bound
		var texels := bound or not free_mask.is_empty()
		var stray := float(style.get("stray",0.0))
		var low_tall := GroundCover._low_tall(style)
		var counts := GroundCover.variant_counts(style)
		var spot_ranges := GroundCover.spot_variants(style)
		# How far every spot lies from what the cover gives way to (the
		# style's "transition", GroundCoverZones).
		var open_map := GroundCoverZones.open_map(plan,style)
		var meadow_corners := {}
		var meadow_details := {}
		var clearings := {}
		var hidden := GroundCoverClear.hidden(reach)
		# The last row and column may start inside and jitter out: kept only
		# while the tuft stays in the quadrant (no sparse seam at its edge).
		var steps := ceili(size/spacing)
		var seed_x := floori(origin.x/spacing)
		var seed_z := floori(origin.y/spacing)
		for j in range(steps):
			for i in range(steps):
				# One hash per tuft: jitter x, jitter z, variant pick, mirror.
				var bits := GroundCover._hash_bits(seed_x+i,seed_z+j)
				var x := origin.x+(i+float(bits & 0xFF)/256.0)*spacing
				var z := origin.y+(j+float((bits >> 8) & 0xFF)/256.0)*spacing
				if x>=origin.x+size or z>=origin.y+size: continue
				var cell: Variant = GroundCover._cell_at(cells,origin,size,x,z)
				if cell==null or cell[0]!=texture_set: continue
				var column := TerrainEdits.column_at(x,z)
				if GroundCoverClear.in_pool(pools,x,z) or liquid.has(column): continue
				if not edited.is_empty() and edited.has(column-edited_base): continue
				var y := GroundCover.height_in(ground,origin,size,x,z,support)
				if is_nan(y): continue
				if GroundCover._blocks(built,x,z,y,reach): continue
				if TerrainRifts.clears(rifts,x,z): continue
				# Rooted on a layer's surface (sand), not under it (the prop
				# tests below use x and z only).
				if layers.has(texture_set): y = GroundCoverLayer.top_at(layers[texture_set],x,z,y)
				var local := Vector3(x-offset.x,y-offset.y,z-offset.z)
				var bucket: Array = buckets[GroundCoverProps.bucket_of(origin,size,x,z)]
				if GroundCoverProps.inside_solid(bucket[0],local): continue
				# The tops' texel under the tuft (tile masks, the world moss).
				var px := TerrainTexel.texel(x,z) if texels else Vector2.ZERO
				# Free ground, the tops' bare ground, clearings and the ground in
				# front of a pool stay bare, except in a prop's tussock.
				var bare_cell: Variant = GroundCover._cell_at(bare_cells,origin,size,x,z)
				var bare := GroundCoverMasks.at(free_mask,px) or (clearing>0.0 and GroundCover._noise(x,z,GroundCover.CLEARING_METRES,GroundCover.CLEARING_SALT,clearings)<clearing+GroundCover.CLEARING_FADE*GroundCover._hash(seed_x+i,seed_z+j,GroundCover.CLEARING_JITTER_SALT)) \
					or (density<1.0 and GroundCover._hash(seed_x+i,seed_z+j,GroundCover.DENSITY_SALT)>=density) or GroundCoverClear.bare(natural,bare_cell,x,z) \
					or GroundCoverClear.hides_pool(pools,x,z,hidden)
				var tussock := GroundCoverProps.in_tussock(bucket[1],local)
				if bare and not tussock: continue
				# A moss or trampled spot (TerrainBare.spot_at) grows its own
				# kind instead of the field's (only with the style's "spots").
				var spot := "" if spot_ranges.is_empty() or bare_cell==null or tussock else TerrainBare.spot_at(str(bare_cell[0]),x,z)
				if spot_ranges.has(spot):
					if GroundCover._hash(seed_x+i,seed_z+j,GroundCover.SPOT_SALT)>=float(style.spots[spot].get("density",1.0)): continue
					var kinds: Vector2i = spot_ranges[spot]
					var own := kinds.x+mini(floori(float((bits >> 16) & 0x7F)/128.0*kinds.y),kinds.y-1)
					GroundCover._add(spots,texture_set,[local,own,float((bits >> 23) & 1),0.0,(cell[1] as Color)*GroundCoverProps.contact_shade(bucket[2],local)])
					continue
				# A meadow's zone and the thinning toward what the cover gives
				# way to (GroundCoverZones; neither without its style key).
				var lean := GroundCoverZones.meadow(style,x,z,GroundCover._hash(seed_x+i,seed_z+j,GroundCoverZones.BORDER_SALT),meadow_corners,meadow_details)
				var open := GroundCoverZones.open_at(style,open_map,x,z)
				if not tussock and not GroundCoverZones.grows(style,open,GroundCover._hash(seed_x+i,seed_z+j,GroundCoverZones.THIN_SALT)): continue
				var share := (tall_share if lean<0.0 else GroundCoverZones.tall_share(style,lean))*open
				var tall := share>0.0 and GroundCover._noise(x,z,GroundCover.PATCH_METRES,GroundCover.PATCH_SALT,patches)>1.0-share
				var pick := float((bits >> 16) & 0x7F)/128.0
				var stray_pebble := false
				var low := GroundCoverProps.in_low_stand(bucket[1],local)
				var tall_count := counts.y
				if bound:
					# Kinds bound to the ground (stone: moss cushions on the
					# world moss, gravel in the joints of its scree patches);
					# elsewhere only the odd stray pebble and the tussock.
					if tall_bound and ((tall_moss and TerrainMoss.at(px)) or GroundCoverMasks.at(tall_on,px)):
						# Moss in a low stand: only the low cushions (never
						# gravel on the moss).
						if low: tall_count = low_tall
						if tall_count==0: continue
						tall = true
					# An unbound tall kind grows in its patches (ash: charred scrub).
					elif tall and not tall_bound and not low: pass
					elif tussock or (GroundCoverMasks.at(short_on,px) and (short_patch.is_empty() or GroundCover._noise(x,z,float(short_patch[0]),GroundCover.SHORT_PATCH_SALT,short_patches)<float(short_patch[1]))): tall = false
					elif GroundCover._hash(seed_x+i,seed_z+j,GroundCover.STRAY_SALT)<stray:
						stray_pebble = true
						tall = false
					else: continue
				elif low: tall = false
				var variant := counts.x+GroundCoverZones.pick_variant(tall_count,pick,lean,open) if tall else (counts.x-1 if stray_pebble else GroundCoverZones.pick_variant(counts.x,pick,lean,open))
				# Field tufts stand where they grow; only the rim (below) grows
				# over a prop's base.
				GroundCover._add(spots,texture_set,[local,variant,float((bits >> 23) & 1),0.0,(cell[1] as Color)*GroundCoverProps.contact_shade(bucket[2],local)])
	# Rim tufts along every stand's bottom contour inside this quadrant.
	var area := Rect2(origin,Vector2(size,size))
	for zone: Array in stands:
		var stand: Dictionary = zone[1]
		for index in range((stand.rim as Array).size()):
			var rim: Vector2 = stand.rim[index]
			var local: Vector3 = zone[0]+Vector3(rim.x,0.0,rim.y).rotated(Vector3.UP,CardinalFacing.SCREEN_YAW)
			var world_at := local+offset
			if not area.has_point(Vector2(world_at.x,world_at.z)): continue
			var cell: Variant = GroundCover._cell_at(cells,origin,size,world_at.x,world_at.z)
			# The rim is part of the prop's tussock: it grows on free ground too.
			if cell==null or not GroundCover.has_tufts(cell[0]) or GroundCoverClear.in_pool(pools,world_at.x,world_at.z): continue
			# No tuft in the water model's water either (a course, a filled pit).
			var column := TerrainEdits.column_at(world_at.x,world_at.z)
			if liquid.has(column): continue
			if not edited.is_empty() and edited.has(column-edited_base): continue
			var y := GroundCover.height_in(ground,origin,size,world_at.x,world_at.z,support)
			if is_nan(y): continue
			if GroundCover._blocks(built,world_at.x,world_at.z,y,GroundCover.cover_height(cell[0])) or GroundCoverProps.inside_solid(paving,local): continue
			if layers.has(cell[0]): y = GroundCoverLayer.top_at(layers[cell[0]],world_at.x,world_at.z,y)
			local.y = y-offset.y
			var pick := GroundCover._hash(index,roundi(world_at.x*8.0),roundi(world_at.z*8.0))
			var short := GroundCover.variant_counts(GroundCover.style_of(cell[0])).x
			var variant := int(pick*short) if bool(stand.low) else short/2+int(pick*short)
			var bucket: Array = buckets[GroundCoverProps.bucket_of(origin,size,world_at.x,world_at.z)]
			GroundCover._add(spots,cell[0],[local,variant,1.0 if pick<0.5 else 0.0,GroundCoverProps.RIM_BIAS,(cell[1] as Color)*GroundCoverProps.contact_shade(bucket[2],local)])
	var tufts := {}
	for texture_set: String in spots: tufts[texture_set] = _buffer(texture_set,spots[texture_set])
	var meshes := {}
	var surfaces: Array[Dictionary] = []
	for texture_set: String in layers:
		var surface: Dictionary = layers[texture_set]
		var arrays := GroundCoverLayer.mesh_arrays(surface,size,offset,buckets)
		if arrays.is_empty(): continue
		meshes[texture_set] = arrays
		surfaces.append({"origin":surface.origin,"span":surface.span,"depths":surface.depths})
	return {"layers":meshes,"tufts":tufts,"surfaces":surfaces}

## The MultiMesh buffer of a set's tufts (3D transforms, colours, custom
## data: variant, mirror, depth bias, stiffness).
static func _buffer(texture_set: String, list: Array) -> PackedFloat32Array:
	var basis := Basis(Vector3.UP,CardinalFacing.SCREEN_YAW)
	var stiffness := GroundCover._stiffness(texture_set)
	var buffer := PackedFloat32Array()
	buffer.resize(list.size()*INSTANCE_FLOATS)
	var at := 0
	for spot: Array in list:
		var root: Vector3 = spot[0]
		var tint: Color = spot[4]
		for row in range(3):
			buffer[at] = basis.x[row]
			buffer[at+1] = basis.y[row]
			buffer[at+2] = basis.z[row]
			buffer[at+3] = root[row]
			at += 4
		buffer[at] = tint.r
		buffer[at+1] = tint.g
		buffer[at+2] = tint.b
		buffer[at+3] = tint.a
		buffer[at+4] = float(spot[1])
		buffer[at+5] = float(spot[2])
		buffer[at+6] = float(spot[3])
		buffer[at+7] = stiffness[int(spot[1])]
		at += 8
	return buffer

## The quadrant's node from its plan and what grew: a layer's mesh and one
## MultiMesh per covered set, null when nothing grows.
static func finish(plan: Dictionary, grown: Dictionary) -> Node3D:
	var node := Node3D.new()
	node.name = GroundCover.NAME
	for texture_set: String in grown.layers:
		var layer := GroundCoverLayer.mesh_node(texture_set,grown.layers[texture_set])
		layer.material_override = GroundCover.layer_material(texture_set)
		node.add_child(layer)
	var tufts: Dictionary = grown.tufts
	if tufts.is_empty() and node.get_child_count()==0:
		node.free()
		return null
	for texture_set: String in tufts:
		var buffer: PackedFloat32Array = tufts[texture_set]
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_colors = true
		multimesh.use_custom_data = true
		multimesh.mesh = GroundCover.mesh(texture_set)
		multimesh.instance_count = buffer.size()/INSTANCE_FLOATS
		multimesh.buffer = buffer
		var instance := MultiMeshInstance3D.new()
		instance.name = texture_set
		instance.multimesh = multimesh
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(instance)
	return node
