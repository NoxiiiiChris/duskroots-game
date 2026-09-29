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
##
## Heights come from a 1 m ray grid over the chunk; tufts skip water, ponds
## and puddles, edited columns (they show the biome's bare material), steep
## spots (terrace edges), a style's free ground texels (the swamp's wet
## patches) and its clearings (user 2026-09-29: free spots, grown naturally).

const SHADER := "res://scripts/world/cover/ground_cover.gdshader"
## Props' pixel grid.
const PX_PER_METRE := 24.0
## Short and tall variants per atlas (GroundCoverAtlas).
const SHORT_VARIANTS := 4
const TALL_VARIANTS := 4
## Standing cover per texture set (grass, grove and forest use "grass"):
## the atlas cell (incl. the bend pad), tuft spacing (jittered grid), the
## tall-patch share of the ground, each variant kind's painter and heights
## in px (GroundCoverAtlas), free ground, particle tones per
## GroundCoverField.PARTICLES kind ("bits", "drops", "sparks") and shader
## overrides (ground_cover.gdshader).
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
	# Snow (user 2026-09-29): a continuous layer (GroundCoverSnow) with small
	# hills (look C: up to ~0.4 m, ~2 m across, fBm), prints that drift shut
	# in 30 s, snow dust while walking and a burst thrown aside on landing;
	# particles start above the layer's surface.
	"snow":{"layer":true,"base_metres":0.14,"hill_metres":0.38,"hill_scale":2.2,"drift_seconds":30.0,"print_depth":0.9,
		"bits":["f6f9fe","e2eaf8"],"burst":["cbd8ee","a9bbdd"],"particle_lift":0.45,"shader":{}},
}
## Free ground (user 2026-09-29: free spots where water lies, grown
## naturally): texels of a set's ground tile in its "free_tones" (the
## swamp's wet patches), grown by FREE_MARGIN texels, carry no cover; a
## clearing noise opens bare patches on a style's "clearing" share of the
## ground, thinning out over CLEARING_FADE at their edges.
const FREE_MARGIN := 1
## Ponds and puddles (the chunk's pools) are free too; cover grows right up
## to their outline (user 2026-09-29: reeds to the water's edge).
const POOL_MARGIN := 0.05
## A pool's outline reaches at most this many radii from its centre
## (TerracedWorldGenerator.pool_distance: 1 + 0.16 + 0.09 + 0.06).
const POOL_LOBES := 1.31
## cos of the tops' fixed 45 degree screen yaw (terrain_texel) and the
## texels across one ground tile.
const YAW_COS := 0.70710678
const TILE_TEXELS := roundi(TerrainPresenter.TOP_TILE_METRES*TerrainCliffRelief.TEXELS)
const CLEARING_METRES := 6.0
const CLEARING_FADE := 0.1
## Tall patches: value noise over PATCH_METRES cells.
const PATCH_METRES := 5.0
## Hash salts of the patch and clearing noises and the clearing edge jitter.
const PATCH_SALT := 31
const CLEARING_SALT := 53
const CLEARING_JITTER_SALT := 59
## The height grid's margin round a quadrant (m).
const GRID_PAD := 1.0
## A 1 m height cell steeper than this carries no tufts (terrace edges).
const MAX_RISE := 0.3
const NAME := "GroundCover"

static var _materials: Dictionary = {}   # texture set -> ShaderMaterial
static var _material_list: Dictionary = {}   # every set's, by set (STYLES order)
static var _meshes: Dictionary = {}      # texture set -> QuadMesh
static var _free: Dictionary = {}        # texture set -> PackedByteArray (tile texels, 1 = free)
## The prints of the layer sets (snow): one map, fed by GroundCoverField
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
## tallest tuft.
static func cover_height(texture_set: String) -> float:
	var style := style_of(texture_set)
	if style.has("layer"): return float(style.base_metres)+float(style.hill_metres)
	return float((style.tall.px as Array).max())/PX_PER_METRE

## A covered set's style (a look under review wins).
static func style_of(texture_set: String) -> Dictionary:
	return _looks.get(texture_set,STYLES[texture_set])

## Review tools: shows `style` for a set (empty: back to STYLES); covers
## built afterwards use it.
static func try_look(texture_set: String, style: Dictionary) -> void:
	if style.is_empty(): _looks.erase(texture_set)
	else: _looks[texture_set] = style
	_materials.erase(texture_set)
	_material_list.clear()
	_meshes.erase(texture_set)
	_free.erase(texture_set)

## The shared material of a covered set (GroundCoverField updates the
## actor/trail uniforms of all of them).
static func material(texture_set: String = "grass") -> ShaderMaterial:
	if _materials.has(texture_set): return _materials[texture_set]
	var style := style_of(texture_set)
	if style.has("layer"):
		_materials[texture_set] = GroundCoverSnow.material(texture_set,style,trail())
		return _materials[texture_set]
	var result := ShaderMaterial.new()
	result.shader = load(SHADER)
	result.set_shader_parameter("atlas",ImageTexture.create_from_image(GroundCoverAtlas.build(texture_set,style)))
	result.set_shader_parameter("cell_px",Vector2(style.cell))
	set_actor_parameters(result)
	for key: String in style.shader: result.set_shader_parameter(key,style.shader[key])
	_materials[texture_set] = result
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

## Every covered set's material by set (cached: GroundCoverField feeds them
## every frame).
static func materials() -> Dictionary:
	if _material_list.is_empty():
		for texture_set: String in STYLES: _material_list[texture_set] = material(texture_set)
	return _material_list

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
	# near its edge (the snow layer's taper and normals) read real ground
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
	var patches := {}
	var spots := {}   # texture set -> [[local, variant, mirror, depth bias, colour]]
	var present := {}
	for cell: Variant in cells:
		if cell!=null: present[cell[0]] = true
	var node := Node3D.new()
	node.name = NAME
	for texture_set: String in present:
		var style := style_of(texture_set)
		if style.has("layer"):
			# A continuous layer (snow) instead of tufts.
			var ground := func(x: float, z: float) -> float: return _height_at(grid,n,x-from.x,z-from.y)
			# The layer asks each 2 m cell many times: looked up once.
			var cell_sets := {}
			var covered := func(x: float, z: float) -> bool:
				var key := Vector2i(floori(x/TerrainPresenter.CELL_METRES),floori(z/TerrainPresenter.CELL_METRES))
				if not cell_sets.has(key):
					var cover: Variant = cover_of(world.cell_at(x,z))
					cell_sets[key] = "" if cover==null else str(cover[0])
				return cell_sets[key]==texture_set and not world.edits.has_column(TerrainEdits.column_at(x,z))
			var shade := func(local: Vector3) -> float: return GroundCoverProps.contact_shade(buckets[GroundCoverProps.bucket_of(origin,size,local.x+offset.x,local.z+offset.z)][2],local)
			var layer := GroundCoverSnow.build(texture_set,style,origin,size,offset,ground,covered,shade)
			if layer!=null:
				layer.material_override = material(texture_set)
				node.add_child(layer)
			continue
		var spacing: float = style.spacing
		var tall_share: float = style.tall_share
		var clearing := float(style.get("clearing",0.0))
		var free_mask := _free_mask(texture_set)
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
				var y := _height_at(grid,n,x-from.x,z-from.y)
				if is_nan(y): continue
				var local := Vector3(x-offset.x,y-offset.y,z-offset.z)
				var bucket: Array = buckets[GroundCoverProps.bucket_of(origin,size,x,z)]
				if GroundCoverProps.inside_solid(bucket[0],local): continue
				# Free ground and clearings stay bare, except in a prop's tussock.
				var bare := free_at(free_mask,x,z) or (clearing>0.0 and _noise(x,z,CLEARING_METRES,CLEARING_SALT,clearings)<clearing+CLEARING_FADE*_hash(seed_x+i,seed_z+j,CLEARING_JITTER_SALT))
				if bare and not GroundCoverProps.in_tussock(bucket[1],local): continue
				var tall: bool = _noise(x,z,PATCH_METRES,PATCH_SALT,patches)>1.0-tall_share and not GroundCoverProps.in_low_stand(bucket[1],local)
				var pick := float((bits >> 16) & 0x7F)/128.0
				var variant := SHORT_VARIANTS+int(pick*TALL_VARIANTS) if tall else int(pick*SHORT_VARIANTS)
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
			if cell==null or style_of(cell[0]).has("layer") or in_pool(pools,world_at.x,world_at.z): continue
			if not edited.is_empty() and edited.has(TerrainEdits.column_at(world_at.x,world_at.z)-edited_base): continue
			var y := _height_at(grid,n,world_at.x-from.x,world_at.z-from.y)
			if is_nan(y): continue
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
			multimesh.set_instance_custom_data(index,Color(float(spot[1]),float(spot[2]),float(spot[3]),0.0))
		var instance := MultiMeshInstance3D.new()
		instance.name = texture_set
		instance.multimesh = multimesh
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(instance)
	return node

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

## [covered set, tint] of a world cell, null without standing cover.
static func cover_of(cell: Dictionary) -> Variant:
	if cell.is_empty() or str(cell.get("kind",""))!="ground": return null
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

## Bilinear height inside the grid; NAN on steep or unhit spots.
static func _height_at(grid: PackedFloat32Array, n: int, lx: float, lz: float) -> float:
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

## A set's free texels over its ground tile (TerrainPresenter PACK_DIR
## "<set>_top.png"): its free tones, grown by FREE_MARGIN; empty without.
static func _free_mask(texture_set: String) -> PackedByteArray:
	if _free.has(texture_set): return _free[texture_set]
	var mask := PackedByteArray()
	var tones := {}
	for tone: String in style_of(texture_set).get("free_tones",[]): tones[tone] = true
	var path := top_tile_path(texture_set)
	if not tones.is_empty() and ResourceLoader.exists(path):
		var image := (load(path) as Texture2D).get_image()
		if image.is_compressed(): image.decompress()
		image.convert(Image.FORMAT_RGB8)
		var size := TILE_TEXELS
		if image.get_size()!=Vector2i(size,size): image.resize(size,size,Image.INTERPOLATE_NEAREST)
		# Tones as packed 0xRRGGBB, compared on the raw bytes.
		var wanted := {}
		for tone: String in tones: wanted[tone.hex_to_int()] = true
		var data := image.get_data()
		mask.resize(size*size)
		for y in range(size):
			for x in range(size):
				var at := (y*size+x)*3
				if not wanted.has((data[at] << 16) | (data[at+1] << 8) | data[at+2]): continue
				for dy in range(-FREE_MARGIN,FREE_MARGIN+1):
					for dx in range(-FREE_MARGIN,FREE_MARGIN+1):
						mask[posmod(y+dy,size)*size+posmod(x+dx,size)] = 1
	_free[texture_set] = mask
	return mask

## True where the ground tile shows a free texel at (x, z): the tops'
## screen-aligned texel grid (terrain_texel.gdshaderinc), one tile per
## TOP_TILE_METRES of screen metres.
static func free_at(mask: PackedByteArray, x: float, z: float) -> bool:
	if mask.is_empty(): return false
	var size := TILE_TEXELS
	var column := floori((x-z)*YAW_COS*TerrainCliffRelief.TEXELS)
	var row := floori((x+z)*TerrainCliffRelief.GROUND_ROWS*YAW_COS*TerrainCliffRelief.TEXELS)
	return mask[posmod(row,size)*size+posmod(column,size)]==1
