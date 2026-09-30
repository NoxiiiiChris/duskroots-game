class_name GroundCover
extends RefCounted
## Standing ground cover per terrain chunk (user 2026-09-28, binding): the
## cover is higher and everything standing in it — creatures and props —
## really stands IN it. Upright pixel tufts (MultiMesh, one per ~0.35 m) grow
## on the covered texture sets (STYLES: grass, swamp reeds, ...); each faces
## the screen, so the depth test does the rest: a tuft in front of a foot or
## a prop's base covers it, one behind is covered. Tufts are lit like the
## ground and tinted like its biome, so cover and terrain are one colour (no
## double overlay: props on covered ground get no flat decal or nest). Wind,
## bending away from actors and trampled trails live in
## ground_cover.gdshader, fed by GroundCoverField; props shape the cover
## through GroundCoverProps; the tuft atlases come from GroundCoverAtlas.
## A style with a "layer" (snow, desert sand) lies as one continuous layer
## (GroundCoverLayer) instead; one with a layer and tufts (desert) roots its
## tufts on the layer's surface.
##
## Heights come from a 1 m ray grid over the chunk; tufts skip water, ponds
## and puddles, edited columns (they show the biome's bare material), steep
## spots (terrace edges), a style's free ground texels (the swamp's wet
## patches) and its clearings (user 2026-09-29: free spots, grown naturally).
## No cover (tufts, rims, layers) grows through player-built pieces, floors
## or rugs (user 2026-09-29, binding for all current and future cover).

const SHADER := "res://scripts/world/cover/ground_cover.gdshader"
## Props' pixel grid.
const PX_PER_METRE := 24.0
## Short and tall variants per atlas (GroundCoverAtlas).
const SHORT_VARIANTS := 4
const TALL_VARIANTS := 4
## Standing cover per texture set (grass, grove and forest use "grass"):
## the atlas cell (incl. the bend pad), tuft spacing (jittered grid), the
## tall-patch share of the ground, each variant kind's painter and heights
## in px (GroundCoverAtlas, "tones" overrides its nest tones), free ground,
## particle tones per GroundCoverField.PARTICLES kind and shader overrides
## (ground_cover.gdshader). A layer (GroundCoverLayer) has its depth, hills,
## print refill ("drift_seconds") and depth ("print_depth") and its own
## shader overrides ("layer_shader", ground_layer.gdshader).
const STYLES := {
	"grass":{"cell":Vector2i(18,16),"spacing":0.33,"tall_share":0.3,
		"short":{"painter":"tuft","px":[6,7,8,9]},"tall":{"painter":"tuft","px":[11,13,13,15]},
		"bits":["8cb45a","6c9745"],"shader":{}},
	"swamp":{"cell":Vector2i(18,32),"spacing":0.34,"tall_share":0.35,
		"short":{"painter":"tuft","px":[7,8,9,10]},"tall":{"painter":"reed","head":"cattail","px":[19,21,23,25]},
		"free_tones":["2c3d33","3f5b4a"],"clearing":0.12,
		"bits":["8b9a3a","6f7a2c"],"drops":["3f5b4a","2c3d33"],
		# Swamp liveliness (user 2026-09-29, "sumpfig"): a wet, darker root
		# band, more dead brown stalks, warmer tips.
		"shader":{"bend_px":4.0,"wind_px":1.5,"root_shade":Vector3(0.6,0.74,0.76),"root_px":3.0,
			"dry_share":0.16,"dry_tint":Vector3(1.06,0.86,0.66),"tip_light":Vector3(1.12,1.06,0.86)}},
	# Magic (user 2026-09-29, look C): violet grass a little taller than the
	# grass (~0.4 m, patches ~0.8 m) on the flagstones, the glowing rift
	# joints stay free, pale violet glowing tips on about one tuft in eight,
	# no dry tufts; blade bits plus rising glowing sparks.
	"magic":{"cell":Vector2i(18,24),"spacing":0.33,"tall_share":0.3,
		"short":{"painter":"tuft","px":[8,9,10,11]},"tall":{"painter":"tuft","px":[16,18,18,20]},
		"free_tones":["2bb8ee","7ff4ff"],
		"bits":["7d6bc0","6250a3"],"sparks":["c9b8ff"],
		"shader":{"glow_share":0.12,"glow_strength":0.4,"tip_glow":Vector3(0.79,0.72,1.0),"dry_share":0.0}},
	# Snow (user 2026-09-29): a continuous layer (GroundCoverLayer) with small
	# hills (look C: up to ~0.4 m, ~2 m across, fBm), prints that drift shut
	# in 30 s, snow dust while walking and a burst thrown aside on landing;
	# particles start above the layer's surface.
	"snow":{"layer":true,"base_metres":0.14,"hill_metres":0.38,"hill_scale":2.2,"drift_seconds":30.0,"print_depth":0.9,
		"bits":["f6f9fe","e2eaf8"],"burst":["cbd8ee","a9bbdd"],"particle_lift":0.45,"layer_shader":{}},
	# Desert (user 2026-09-29, look A): a thin sand layer (~5 cm, low waves
	# up to ~12 cm over 4 m) the feet sink into a little, shallow prints
	# shaded by their slope that drift shut in 30 s, sparse dry straw tufts
	# in loose groups, sand grains kicked up while walking and a burst on
	# landing.
	"desert":{"layer":true,"base_metres":0.05,"hill_metres":0.12,"hill_scale":4.0,"drift_seconds":30.0,"print_depth":0.9,
		"layer_shader":{"dent_metres":0.03,"edge_metres":0.01,"edge_fray":0.005,"dent_tint":Vector3(0.9,0.84,0.78)},
		"cell":Vector2i(18,16),"spacing":0.33,"tall_share":0.3,"clearing":0.6,"density":0.3,
		"short":{"painter":"tuft","px":[5,6,7,8]},"tall":{"painter":"tuft","px":[9,10,11,12]},
		"tones":{"outline":"6e5832","shade":"927a44","base":"ad9150","light":"c6a860","high":"dcc27e"},
		"grains":["f2cf93","c28a4a"],"burst":["f8e2b0","b77e40"],"particle_lift":0.08,
		"shader":{"dry_share":0.5,"root_px":1.0}},
	# Stone (user 2026-09-29, look A, "starr + Körnchen", grown naturally):
	# hard ground, no layer; low moss cushions on the tops' world moss
	# (TerrainMoss, not the tile's repeating stripes), gravel in the
	# flagstones' joints inside irregular scree patches, the odd larger
	# pebble on bare stone, all stiff (no bend, no sway); grey grains while
	# walking.
	"stone":{"cell":Vector2i(18,10),"spacing":0.33,"tall_share":0.0,"density":0.6,"stray":0.02,
		"short":{"painter":"gravel","stiff":true,"px":[2,2,3,4],"on_tones":["34323c"],"patch":[5.0,0.4]},
		"tall":{"painter":"moss","stiff":true,"px":[3,4,5,6],"on_moss":true,
			"tones":{"outline":"2f4522","shade":"4d6b2c","base":"5f7d34","light":"6b8a3a","high":"86a64a"}},
		"grains":["96949f","5f5d69"],
		"shader":{"dry_share":0.0,"root_px":0.0,"tip_light":Vector3(1.06,1.06,1.08)}},
}
## Free ground (user 2026-09-29: free spots where water lies, grown
## naturally): texels of a set's ground tile in its "free_tones" (the
## swamp's wet patches), grown by FREE_MARGIN texels, carry no cover; a
## clearing noise opens bare patches on a style's "clearing" share of the
## ground, thinning out over CLEARING_FADE at their edges. Outside them a
## style's "density" share of the tufts grows (sparse cover: desert). A
## variant kind with "on_tones" grows only on those texels of the ground
## tile (stone: gravel in the joints), a short kind's "patch" [metres,
## share] only inside value-noise patches of that share (scree), a tall
## kind "on_moss" only on the tops' world moss (TerrainMoss); off them a
## style's "stray" share carries its largest short variant (the odd pebble).
const FREE_MARGIN := 1
## Ponds and puddles (the chunk's pools) are free too; cover grows right up
## to their outline (user 2026-09-29: reeds to the water's edge).
const POOL_MARGIN := 0.05
## A pool's outline reaches at most this many radii from its centre
## (TerracedWorldGenerator.pool_distance: 1 + 0.16 + 0.09 + 0.06).
const POOL_LOBES := 1.31
const CLEARING_METRES := 6.0
const CLEARING_FADE := 0.1
## Tall patches: value noise over PATCH_METRES cells.
const PATCH_METRES := 5.0
## Hash salts of the patch and clearing noises, the clearing edge jitter,
## the density thinning, the stray pebbles and the short kind's patches.
const PATCH_SALT := 31
const CLEARING_SALT := 53
const CLEARING_JITTER_SALT := 59
const DENSITY_SALT := 61
const STRAY_SALT := 67
## The variant a stray lies as: the last (largest) short one, the stone's
## lone pebble (GroundCoverAtlas PEBBLE_ALONE_PX).
const STRAY_VARIANT := SHORT_VARIANTS-1
const SHORT_PATCH_SALT := 73
## The height grid's margin round a quadrant (m).
const GRID_PAD := 1.0
## A 1 m height cell steeper than this carries no tufts (terrace edges).
const MAX_RISE := 0.3
const NAME := "GroundCover"
## Generator cells of streams carry this key (A4.7 terrain session).
const STREAM_KEY := "stream"
## A structure blocks the cover when it lies within the cover's reach above
## the ground, or its top is flush with the ground (this many steps below).
const STRUCTURE_FLUSH_STEPS := 1

static var _materials: Dictionary = {}   # texture set -> tuft ShaderMaterial
static var _layer_materials: Dictionary = {}   # texture set -> layer ShaderMaterial
## Every set's tuft and layer materials and the slowest print refill (s):
## GroundCoverField feeds them every frame (cleared by try_look).
static var _tuft_list: Array[ShaderMaterial] = []
static var _layer_list: Array[ShaderMaterial] = []
static var _slowest_drift := -1.0
static var _meshes: Dictionary = {}      # texture set -> QuadMesh
## The prints of the layer sets (snow, desert): one map, fed by GroundCoverField
## (client-side presentation state, like the materials).
static var _trail: GroundCoverTrail
## Review tools only (tests/capture_cover_looks.gd): looks tried in place
## of a set's STYLES entry before one becomes binding, and biomes shown as
## another covered set (a biome the world does not generate yet).
static var _looks: Dictionary = {}
static var _stand_ins: Dictionary = {}   # biome -> texture set

static func covers(texture_set: String) -> bool:
	return STYLES.has(texture_set)

static func trail() -> GroundCoverTrail:
	if _trail==null: _trail = GroundCoverTrail.new()
	return _trail

## The highest a set's cover reaches (m): a layer's base plus hills, the
## tallest tuft on top (an upper bound: the see-through silhouette starts
## there, so no foot ever shows through any of the cover).
static func cover_height(texture_set: String) -> float:
	var style := style_of(texture_set)
	var result := float(style.base_metres)+float(style.hill_metres) if has_layer(texture_set) else 0.0
	if has_tufts(texture_set): result += float((style.tall.px as Array).max())/PX_PER_METRE
	return result

## True when a set's cover grows tufts (not only a layer).
static func has_tufts(texture_set: String) -> bool:
	return style_of(texture_set).has("short")

## True when a set's cover lies as a continuous layer (snow, sand).
static func has_layer(texture_set: String) -> bool:
	return style_of(texture_set).has("layer")

## A covered set's style (a look under review wins).
static func style_of(texture_set: String) -> Dictionary:
	return _looks.get(texture_set,STYLES[texture_set])

## Review tools: shows `style` for a set (empty: back to STYLES); covers
## built afterwards use it.
static func try_look(texture_set: String, style: Dictionary) -> void:
	if style.is_empty(): _looks.erase(texture_set)
	else: _looks[texture_set] = style
	_materials.erase(texture_set)
	_layer_materials.erase(texture_set)
	_tuft_list.clear()
	_layer_list.clear()
	_slowest_drift = -1.0
	_meshes.erase(texture_set)
	GroundCoverMasks.forget(texture_set)

## The shared tuft material of a covered set with tufts (GroundCoverField
## updates the actor/trail uniforms of all of them).
static func material(texture_set: String = "grass") -> ShaderMaterial:
	assert(has_tufts(texture_set),"layer-only set: use layer_material")
	if _materials.has(texture_set): return _materials[texture_set]
	var style := style_of(texture_set)
	var result := ShaderMaterial.new()
	result.shader = load(SHADER)
	result.set_shader_parameter("atlas",ImageTexture.create_from_image(GroundCoverAtlas.build(texture_set,style)))
	result.set_shader_parameter("cell_px",Vector2(style.cell))
	set_actor_parameters(result)
	for key: String in style.shader: result.set_shader_parameter(key,style.shader[key])
	_materials[texture_set] = result
	return result

## The shared layer material of a set with a layer.
static func layer_material(texture_set: String) -> ShaderMaterial:
	if not _layer_materials.has(texture_set): _layer_materials[texture_set] = GroundCoverLayer.material(texture_set,style_of(texture_set),trail())
	return _layer_materials[texture_set]

## A set's materials: its tufts' and its layer's (review tools).
static func materials_of(texture_set: String) -> Array[ShaderMaterial]:
	var result: Array[ShaderMaterial] = []
	if has_tufts(texture_set): result.append(material(texture_set))
	if has_layer(texture_set): result.append(layer_material(texture_set))
	return result

## The view axis and the actors' contact shadow steps of a cover material
## (ground_cover_actors.gdshaderinc).
static func set_actor_parameters(result: ShaderMaterial) -> void:
	result.set_shader_parameter("view_yaw",CardinalFacing.SCREEN_YAW)
	result.set_shader_parameter("actor_shadow_core",ContactShadow.CORE)
	result.set_shader_parameter("actor_shadow_rim",ContactShadow.RIM)
	result.set_shader_parameter("shadow_core_radius",ContactShadow.CORE_RADIUS)
	result.set_shader_parameter("shadow_rim_radius",ContactShadow.RIM_RADIUS)

## The ground tile of a texture set (TerrainPresenter's pack).
static func top_tile_path(texture_set: String) -> String:
	return TerrainPresenter.PACK_DIR+texture_set+"_top.png"

## Every tuft material (cached: GroundCoverField feeds them every frame).
static func tuft_materials() -> Array[ShaderMaterial]:
	if _tuft_list.is_empty():
		for texture_set: String in STYLES:
			if has_tufts(texture_set): _tuft_list.append(material(texture_set))
	return _tuft_list

## Every layer material (cached: GroundCoverField feeds them every frame).
static func layer_materials() -> Array[ShaderMaterial]:
	if _layer_list.is_empty():
		for texture_set: String in STYLES:
			if has_layer(texture_set): _layer_list.append(layer_material(texture_set))
	return _layer_list

## The longest time a layer's prints take to drift shut (s; cached).
static func slowest_drift() -> float:
	if _slowest_drift<0.0:
		_slowest_drift = 0.0
		for texture_set: String in STYLES: _slowest_drift = maxf(_slowest_drift,float(style_of(texture_set).get("drift_seconds",0.0)))
	return _slowest_drift

static func mesh(texture_set: String) -> QuadMesh:
	if _meshes.has(texture_set): return _meshes[texture_set]
	var result := QuadMesh.new()
	result.size = Vector2(style_of(texture_set).cell)/PX_PER_METRE
	result.center_offset = Vector3(0.0,result.size.y*0.5,0.0)
	result.material = material(texture_set)
	_meshes[texture_set] = result
	return result

static func _hash(x: int, y: int, z: int) -> float:
	return float(_hash_bits(x,y,z))/float(0x1000000)

## 24 hash bits of a grid point.
static func _hash_bits(x: int, y: int, z: int = 11) -> int:
	var h := (x*374761393+y*668265263+z*144269504) & 0xFFFFFFFF
	h = ((h ^ (h >> 13))*1274126177) & 0xFFFFFFFF
	return (h ^ (h >> 16)) & 0xFFFFFF

## Heights on a 1 m grid over one chunk quadrant (world metres), from rays
## that hit terrain ground (this chunk or, on its border, the neighbour's).
## NAN where nothing was hit.
static func heights(world: GeneratedWorld, body: StaticBody3D, origin: Vector2, size: float) -> PackedFloat32Array:
	var n := int(size)+1
	var result := PackedFloat32Array()
	result.resize(n*n)
	for j in range(n):
		for i in range(n):
			var hit := world.terrain_ray(origin.x+i,origin.y+j)
			var ground: bool = not hit.is_empty() and (hit.collider==body or (hit.collider as Node).has_meta("chunk_key"))
			result[j*n+i] = hit.position.y if ground else NAN
	return result

## Builds the cover for one quadrant of a chunk (a child of the chunk body,
## freed with it): one MultiMesh per covered set growing there, null when
## nothing grows. What does not change per tuft is looked up once: the 2 m
## ground cells (covered set, tint), the chunk's edited columns, and the
## props near the quadrant sorted into 1 m buckets, so each tuft tests only
## the few props reaching its bucket (a dense forest quadrant stays well
## inside a frame).
static func build(world: GeneratedWorld, body: StaticBody3D, origin: Vector2, size: float) -> Node3D:
	# The height grid reaches GRID_PAD metres past the quadrant, so samples
	# near its edge (a layer's taper and normals) read real ground
	# and both neighbours compute the same shared edge.
	var grid := heights(world,body,origin-Vector2.ONE*GRID_PAD,size+2.0*GRID_PAD)
	var n := int(size+2.0*GRID_PAD)+1
	var from := origin-Vector2.ONE*GRID_PAD
	var offset := body.global_position
	var near := GroundCoverProps.props_near(world,origin,size)
	var stands := GroundCoverProps.stand_zones(near,body,world.props)
	var buckets := GroundCoverProps.buckets(origin-Vector2(offset.x,offset.z),size,GroundCoverProps.solids(near,body,world.props),stands,GroundCoverProps.contacts(near,body))
	var cells := _ground_cells(world,origin,size)
	var chunk := TerrainEdits.chunk_of(TerrainEdits.column_at(origin.x,origin.y))
	var edited: Dictionary = (world.edits.chunks.get(chunk,{}) as Dictionary).get("columns",{})
	var edited_base := chunk*TerrainEdits.CHUNK_COLUMNS
	var pools := _pools_near(body,origin,size)
	# Structures are looked up only on the columns they stand on in the
	# padded area (both neighbours see the same edge).
	var structures := world.structures
	var built := _structure_columns(structures,from,size+2.0*GRID_PAD)
	var patches := {}
	var spots := {}   # texture set -> [[local, variant, mirror, depth bias, colour]]
	var present := {}
	for cell: Variant in cells:
		if cell!=null: present[cell[0]] = true
	var node := Node3D.new()
	node.name = NAME
	var layers := {}   # texture set -> GroundCoverLayer surface
	for texture_set: String in present:
		var style := style_of(texture_set)
		var reach := cover_height(texture_set)
		if has_layer(texture_set):
			# A continuous layer (snow, sand) under or instead of the tufts.
			var blocked := Callable() if built.is_empty() else func(x: float, z: float, y: float) -> bool: return _blocks(structures,built,x,z,y,reach)
			var ground := {"grid":grid,"n":n,"from":from}
			var covered := _layer_columns(world,texture_set,origin,size)
			var surface: Variant = GroundCoverLayer.surface(style,origin,size,ground,covered,blocked)
			if surface!=null:
				layers[texture_set] = surface
				var layer := GroundCoverLayer.build(texture_set,surface,size,offset,buckets)
				if layer!=null:
					layer.material_override = layer_material(texture_set)
					node.add_child(layer)
		if not has_tufts(texture_set): continue
		var spacing: float = style.spacing
		var tall_share: float = style.tall_share
		var clearing := float(style.get("clearing",0.0))
		var density := float(style.get("density",1.0))
		var free_mask := GroundCoverMasks.tone_mask(texture_set,GroundCoverMasks.FREE,style.get("free_tones",[]),FREE_MARGIN)
		var short_on := GroundCoverMasks.tone_mask(texture_set,GroundCoverMasks.SHORT,style.short.get("on_tones",[]),0)
		var tall_on := GroundCoverMasks.tone_mask(texture_set,GroundCoverMasks.TALL,style.tall.get("on_tones",[]),0)
		var tall_moss := bool(style.tall.get("on_moss",false))
		var short_patch: Array = style.short.get("patch",[])
		var short_patches := {}
		var bound := not short_on.is_empty() or not tall_on.is_empty() or tall_moss
		var texels := bound or not free_mask.is_empty()
		var stray := float(style.get("stray",0.0))
		var low_tall := _low_tall(style)
		var clearings := {}
		# The last row and column may start inside and jitter out: kept only
		# while the tuft stays in the quadrant (no sparse seam at its edge).
		var steps := ceili(size/spacing)
		var seed_x := floori(origin.x/spacing)
		var seed_z := floori(origin.y/spacing)
		for j in range(steps):
			for i in range(steps):
				# One hash per tuft: jitter x, jitter z, variant pick, mirror.
				var bits := _hash_bits(seed_x+i,seed_z+j)
				var x := origin.x+(i+float(bits & 0xFF)/256.0)*spacing
				var z := origin.y+(j+float((bits >> 8) & 0xFF)/256.0)*spacing
				if x>=origin.x+size or z>=origin.y+size: continue
				var cell: Variant = _cell_at(cells,origin,size,x,z)
				if cell==null or cell[0]!=texture_set: continue
				if in_pool(pools,x,z): continue
				if not edited.is_empty() and edited.has(TerrainEdits.column_at(x,z)-edited_base): continue
				var y := height_at(grid,n,x-from.x,z-from.y)
				if is_nan(y): continue
				if _blocks(structures,built,x,z,y,reach): continue
				# Rooted on a layer's surface (sand), not under it (the prop
				# tests below use x and z only).
				if layers.has(texture_set): y += GroundCoverLayer.depth_at(layers[texture_set],x,z)
				var local := Vector3(x-offset.x,y-offset.y,z-offset.z)
				var bucket: Array = buckets[GroundCoverProps.bucket_of(origin,size,x,z)]
				if GroundCoverProps.inside_solid(bucket[0],local): continue
				# The tops' texel under the tuft (tile masks, the world moss).
				var px := TerrainTexel.texel(x,z) if texels else Vector2.ZERO
				# Free ground and clearings stay bare, except in a prop's tussock.
				var bare := GroundCoverMasks.at(free_mask,px) or (clearing>0.0 and _noise(x,z,CLEARING_METRES,CLEARING_SALT,clearings)<clearing+CLEARING_FADE*_hash(seed_x+i,seed_z+j,CLEARING_JITTER_SALT)) \
					or (density<1.0 and _hash(seed_x+i,seed_z+j,DENSITY_SALT)>=density)
				var tussock := GroundCoverProps.in_tussock(bucket[1],local)
				if bare and not tussock: continue
				var tall := tall_share>0.0 and _noise(x,z,PATCH_METRES,PATCH_SALT,patches)>1.0-tall_share
				var pick := float((bits >> 16) & 0x7F)/128.0
				var stray_pebble := false
				var low := GroundCoverProps.in_low_stand(bucket[1],local)
				var tall_count := TALL_VARIANTS
				if bound:
					# Kinds bound to the ground (stone: moss cushions on the
					# world moss, gravel in the joints of its scree patches);
					# elsewhere only the odd stray pebble and the tussock.
					if (tall_moss and TerrainMoss.at(px)) or GroundCoverMasks.at(tall_on,px):
						# Moss in a low stand: only the low cushions (never
						# gravel on the moss).
						if low: tall_count = low_tall
						if tall_count==0: continue
						tall = true
					elif tussock or (GroundCoverMasks.at(short_on,px) and (short_patch.is_empty() or _noise(x,z,float(short_patch[0]),SHORT_PATCH_SALT,short_patches)<float(short_patch[1]))): tall = false
					elif _hash(seed_x+i,seed_z+j,STRAY_SALT)<stray: stray_pebble = true
					else: continue
				elif low: tall = false
				var variant := SHORT_VARIANTS+int(pick*tall_count) if tall else (STRAY_VARIANT if stray_pebble else int(pick*SHORT_VARIANTS))
				# Field tufts stand where they grow; only the rim (below) grows
				# over a prop's base.
				_add(spots,texture_set,[local,variant,float((bits >> 23) & 1),0.0,(cell[1] as Color)*GroundCoverProps.contact_shade(bucket[2],local)])
	# Rim tufts along every stand's bottom contour inside this quadrant.
	var area := Rect2(origin,Vector2(size,size))
	for zone: Array in stands:
		var stand: Dictionary = zone[1]
		for index in range((stand.rim as Array).size()):
			var rim: Vector2 = stand.rim[index]
			var local: Vector3 = zone[0]+Vector3(rim.x,0.0,rim.y).rotated(Vector3.UP,CardinalFacing.SCREEN_YAW)
			var world_at := local+offset
			if not area.has_point(Vector2(world_at.x,world_at.z)): continue
			var cell: Variant = _cell_at(cells,origin,size,world_at.x,world_at.z)
			# The rim is part of the prop's tussock: it grows on free ground too.
			if cell==null or not has_tufts(cell[0]) or in_pool(pools,world_at.x,world_at.z): continue
			if not edited.is_empty() and edited.has(TerrainEdits.column_at(world_at.x,world_at.z)-edited_base): continue
			var y := height_at(grid,n,world_at.x-from.x,world_at.z-from.y)
			if is_nan(y): continue
			if _blocks(structures,built,world_at.x,world_at.z,y,cover_height(cell[0])): continue
			if layers.has(cell[0]): y += GroundCoverLayer.depth_at(layers[cell[0]],world_at.x,world_at.z)
			local.y = y-offset.y
			var pick := _hash(index,roundi(world_at.x*8.0),roundi(world_at.z*8.0))
			var variant := int(pick*SHORT_VARIANTS) if bool(stand.low) else SHORT_VARIANTS/2+int(pick*SHORT_VARIANTS)
			var bucket: Array = buckets[GroundCoverProps.bucket_of(origin,size,world_at.x,world_at.z)]
			_add(spots,cell[0],[local,variant,1.0 if pick<0.5 else 0.0,GroundCoverProps.RIM_BIAS,(cell[1] as Color)*GroundCoverProps.contact_shade(bucket[2],local)])
	if spots.is_empty() and node.get_child_count()==0:
		node.free()
		return null
	var basis := Basis(Vector3.UP,CardinalFacing.SCREEN_YAW)
	for texture_set: String in spots:
		var list: Array = spots[texture_set]
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_colors = true
		multimesh.use_custom_data = true
		multimesh.mesh = mesh(texture_set)
		multimesh.instance_count = list.size()
		for index in range(list.size()):
			var spot: Array = list[index]
			multimesh.set_instance_transform(index,Transform3D(basis,spot[0]))
			multimesh.set_instance_color(index,spot[4])
			multimesh.set_instance_custom_data(index,Color(float(spot[1]),float(spot[2]),float(spot[3]),_stiffness(texture_set,int(spot[1]))))
		var instance := MultiMeshInstance3D.new()
		instance.name = texture_set
		instance.multimesh = multimesh
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(instance)
	return node

## Tall variants a low prop's stand keeps: the leading ones no taller than
## the tallest short one (stone's small moss cushions; none for grass).
static func _low_tall(style: Dictionary) -> int:
	var limit: int = (style.short.px as Array).max()
	var result := 0
	for height: int in style.tall.px:
		if height>limit: break
		result += 1
	return result

## 1 for a variant of a stiff kind (moss, gravel: no bend, no sway in the
## shader), else 0.
static func _stiffness(texture_set: String, variant: int) -> float:
	var style := style_of(texture_set)
	var kind: Dictionary = style.tall if variant>=SHORT_VARIANTS else style.short
	return 1.0 if bool(kind.get("stiff",false)) else 0.0

static func _add(spots: Dictionary, texture_set: String, spot: Array) -> void:
	if not spots.has(texture_set): spots[texture_set] = []
	(spots[texture_set] as Array).append(spot)

## Covered set and tint per 2 m ground cell of the area (row-major, 2 m
## cells from `origin`): [set, tint], null where nothing grows (no ground,
## uncovered set).
static func _ground_cells(world: GeneratedWorld, origin: Vector2, size: float) -> Array:
	var cells := int(ceilf(size/2.0))
	var result: Array = []
	for j in range(cells):
		for i in range(cells):
			result.append(cover_of(world.cell_at(origin.x+i*2.0+1.0,origin.y+j*2.0+1.0)))
	return result

## [covered set, tint] of a world cell, null without standing cover
## (stream cells stay free: their carved gravel bed, A4.7 streams).
static func cover_of(cell: Dictionary) -> Variant:
	if cell.is_empty() or str(cell.get("kind",""))!="ground" or cell.has(STREAM_KEY): return null
	var biome := str(cell.get("biome",""))
	var surface: Array = TerrainPresenter.SURFACES.get(biome,[""])
	var texture_set: String = _stand_ins.get(biome,str(surface[0]))
	return [texture_set,surface[1]] if covers(texture_set) else null

## Review tools: covers built afterwards show `biome` as `texture_set`'s
## cover ("" back to its own).
static func try_biome_as(biome: String, texture_set: String) -> void:
	if texture_set.is_empty(): _stand_ins.erase(biome)
	else: _stand_ins[biome] = texture_set

static func _cell_at(cells: Array, origin: Vector2, size: float, x: float, z: float) -> Variant:
	var count := int(ceilf(size/2.0))
	return cells[clampi(floori((z-origin.y)/2.0),0,count-1)*count+clampi(floori((x-origin.x)/2.0),0,count-1)]

## The columns of set `texture_set` round a quadrant (the layer's padded
## grid, GroundCoverLayer.REACH) that carry its layer: covered ground, not
## edited. One lookup per column instead of per layer vertex.
static func _layer_columns(world: GeneratedWorld, texture_set: String, origin: Vector2, size: float) -> Dictionary:
	var reach := GroundCoverLayer.REACH
	var first := TerrainEdits.column_at(origin.x-reach,origin.y-reach)
	var last := TerrainEdits.column_at(origin.x+size+reach,origin.y+size+reach)
	var cell_sets := {}   # 2 m cell -> covered set ("" none)
	var result := {}
	for cz in range(first.y,last.y+1):
		for cx in range(first.x,last.x+1):
			var column := Vector2i(cx,cz)
			var x := (cx+0.5)*TerrainEdits.COLUMN_METRES
			var z := (cz+0.5)*TerrainEdits.COLUMN_METRES
			var key := Vector2i(floori(x/TerrainPresenter.CELL_METRES),floori(z/TerrainPresenter.CELL_METRES))
			if not cell_sets.has(key):
				var cover: Variant = cover_of(world.cell_at(x,z))
				cell_sets[key] = "" if cover==null else str(cover[0])
			if cell_sets[key]==texture_set and not world.edits.has_column(column): result[column] = true
	return result

## Bilinear height inside the grid; NAN on steep or unhit spots.
static func height_at(grid: PackedFloat32Array, n: int, lx: float, lz: float) -> float:
	var i := clampi(floori(lx),0,n-2)
	var j := clampi(floori(lz),0,n-2)
	var a := grid[j*n+i]
	var b := grid[j*n+i+1]
	var c := grid[(j+1)*n+i]
	var d := grid[(j+1)*n+i+1]
	if is_nan(a) or is_nan(b) or is_nan(c) or is_nan(d): return NAN
	if maxf(maxf(a,b),maxf(c,d))-minf(minf(a,b),minf(c,d))>MAX_RISE: return NAN
	var tx := lx-i
	var tz := lz-j
	return lerpf(lerpf(a,b,tx),lerpf(c,d,tx),tz)

## Smooth value noise in [0, 1] over `metres` cells (tall patches,
## clearings; `salt` keeps them apart); `corners` caches the corner values
## over one build.
static func _noise(x: float, z: float, metres: float, salt: int, corners: Dictionary) -> float:
	var fx := x/metres
	var fz := z/metres
	var ix := floori(fx)
	var iz := floori(fz)
	var key := Vector2i(ix,iz)
	if not corners.has(key): corners[key] = [_hash(ix,iz,salt),_hash(ix+1,iz,salt),_hash(ix,iz+1,salt),_hash(ix+1,iz+1,salt)]
	var c: Array = corners[key]
	var tx := fx-ix
	var tz := fz-iz
	tx = tx*tx*(3.0-2.0*tx)
	tz = tz*tz*(3.0-2.0*tz)
	return lerpf(lerpf(c[0],c[1],tx),lerpf(c[2],c[3],tx),tz)

## True when a structure lies within `reach` metres above ground height `y`
## at world (x, z), or its top is flush with the ground there: no cover
## grows through it.
static func built_over(structures: StructureLayer, x: float, z: float, y: float, reach: float) -> bool:
	var low := floori(y/TerrainEdits.STEP_METRES)-STRUCTURE_FLUSH_STEPS
	return structures.covers_ground(TerrainEdits.column_at(x,z),low,ceili((y+reach)/TerrainEdits.STEP_METRES))

## built_over, asked only on `columns` (_structure_columns): elsewhere
## nothing stands, so almost every root costs one lookup.
static func _blocks(structures: StructureLayer, columns: Dictionary, x: float, z: float, y: float, reach: float) -> bool:
	return columns.has(TerrainEdits.column_at(x,z)) and built_over(structures,x,z,y,reach)

## The columns of the square area from `from` of `span` m that carry a
## structure (plates, natural ledges included, and piece footprints; pieces
## anchored up to one chunk away reach in), as a set.
static func _structure_columns(structures: StructureLayer, from: Vector2, span: float) -> Dictionary:
	var first := TerrainEdits.column_at(from.x,from.y)
	var last := TerrainEdits.column_at(from.x+span,from.y+span)
	var area := Rect2i(first,last-first+Vector2i.ONE)
	var low := StructureLayer.chunk_of(first)
	var high := StructureLayer.chunk_of(last)
	var result := {}
	for cy in range(low.y-1,high.y+2):
		for cx in range(low.x-1,high.x+2):
			var chunk := Vector2i(cx,cy)
			for value: Dictionary in structures.pieces_in(chunk):
				for column: Vector2i in StructureLayer.piece_footprint(value):
					if area.has_point(column): result[column] = true
			if cx<low.x or cx>high.x or cy<low.y or cy>high.y: continue
			for key: Vector3i in structures.plates_in(chunk):
				var column := Vector2i(key.x,key.z)
				if area.has_point(column): result[column] = true
	return result

## The chunk's pools that reach into the area (a pool lies inside its
## chunk: TerracedWorldGenerator.pools).
static func _pools_near(body: Node, origin: Vector2, size: float) -> Array:
	var result: Array = []
	var area := Rect2(origin,Vector2(size,size))
	for pool: Dictionary in body.get_meta("pools",[]):
		var reach := float(pool.radius)*POOL_LOBES+POOL_MARGIN
		if area.grow(reach).has_point(Vector2(float(pool.x),float(pool.z))): result.append(pool)
	return result

## True inside a pool's rounded outline (plus POOL_MARGIN).
static func in_pool(pools: Array, x: float, z: float) -> bool:
	for pool: Dictionary in pools:
		if TerracedWorldGenerator.pool_distance(pool,x,z)*float(pool.radius)<POOL_MARGIN: return true
	return false

