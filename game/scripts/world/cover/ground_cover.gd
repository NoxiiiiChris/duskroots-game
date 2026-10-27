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
## Heights come from one ray per 0.5 m terrain column (heights); tufts skip
## water, ponds and puddles, edited columns (they show the biome's bare
## material) and root by the untouched columns' ground beside them, steep
## spots (terrace edges), a style's free ground texels (the swamp's wet
## patches), its clearings (user 2026-09-29: free spots, grown naturally),
## the tops' bare ground and the ground in front of a pool a tuft would hide
## (GroundCoverClear, user 2026-09-30).
## No cover (tufts, rims, layers) grows through player-built pieces, floors
## or rugs (user 2026-09-29, binding for all current and future cover).

const SHADER := "res://scripts/world/cover/ground_cover.gdshader"
## Props' pixel grid.
const PX_PER_METRE := 24.0
## The covers' styles (GroundCoverStyles): per texture set, or per biome
## with a cover of its own on another biome's ground tile ("tile").
const STYLES := GroundCoverStyles.STYLES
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
## Tufts also keep clear the ground they would hide in front of a pool
## (GroundCoverClear).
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
const SHORT_PATCH_SALT := 73
## Hash salt of a spot kind's density (TerrainBare spots, "spots").
const SPOT_SALT := 101
## The height grid (heights, 2026-10-23: a 1 m grid ran over the 0.5 m dug
## columns, so layers floated over them): one node per terrain column, at
## its centre, GRID_STEP apart; its outermost nodes lie GRID_PAD past the
## quadrant, round the layer's padded grid (GroundCoverLayer.REACH).
const GRID_STEP := TerrainEdits.COLUMN_METRES
const GRID_PAD := 1.25
## A height cell (between four nodes) rising more than this carries no
## cover (terrace edges).
const MAX_RISE := 0.3
## Below this summed weight a supported lookup (height_at) has no ground.
const SUPPORT_EPSILON := 0.0001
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

## The ground tile under a cover (TerrainPresenter's pack): its own set's,
## or its style's "tile" (a biome's own cover on another set's tile).
static func top_tile_path(texture_set: String) -> String:
	return TerrainPresenter.PACK_DIR+str(style_of(texture_set).get("tile",texture_set))+"_top.png"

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

## The height grid of the quadrant at `origin`: {heights, nodes, first,
## step}, `nodes` x `nodes` column centres `step` apart from `first` (the
## outermost, GRID_PAD past the quadrant), so spacing and size travel with
## the heights. From rays that hit terrain ground (this chunk or, past its
## border, the neighbour's); NAN where nothing was hit.
static func heights(world: GeneratedWorld, body: StaticBody3D, origin: Vector2, size: float) -> Dictionary:
	var grid := unread_heights(origin,size)
	read_heights(world,body,grid,0,int(grid.nodes))
	return grid

## The height grid of the quadrant at `origin` before its rows are read
## (read_heights): GroundCoverQueue reads it a band of rows per job.
static func unread_heights(origin: Vector2, size: float) -> Dictionary:
	var nodes := grid_nodes(size)
	var result := PackedFloat32Array()
	result.resize(nodes*nodes)
	return {"heights":result,"nodes":nodes,"first":origin-Vector2.ONE*GRID_PAD,"step":GRID_STEP}

## Reads the rows `from` to `to` (exclusive) of the height grid `grid` with
## one terrain query for all their rays (GeneratedWorld.terrain_query).
static func read_heights(world: GeneratedWorld, body: StaticBody3D, grid: Dictionary, from: int, to: int) -> void:
	var nodes: int = grid.nodes
	var first: Vector2 = grid.first
	var result: PackedFloat32Array = grid.heights
	var query := world.terrain_query()
	var space := world.get_world_3d().direct_space_state
	for j in range(from,to):
		for i in range(nodes):
			var x := first.x+i*GRID_STEP
			var z := first.y+j*GRID_STEP
			query.from = Vector3(x,GeneratedWorld.RAY_TOP,z)
			query.to = Vector3(x,MobFooting.RAY_FLOOR,z)
			var hit := space.intersect_ray(query)
			var ground: bool = not hit.is_empty() and (hit.collider==body or (hit.collider as Node).has_meta("chunk_key"))
			result[j*nodes+i] = hit.position.y if ground else NAN
	# Written back: a packed array taken out of a dictionary may be a copy.
	grid.heights = result

## Nodes per side of the height grid of a quadrant of `size` m.
static func grid_nodes(size: float) -> int:
	return roundi((size+2.0*GRID_PAD)/GRID_STEP)+1

## The nodes of the height grid inside a quadrant of `size` m: the index of
## the first one and how many lie across it.
static func inner_nodes(size: float) -> Vector2i:
	return Vector2i(roundi((GRID_PAD+GRID_STEP*0.5)/GRID_STEP),roundi(size/GRID_STEP))

## A byte per node of the height grid `ground`: 1 where `holds` (a
## Callable(column) -> bool) says the node's column holds the cover.
static func node_support(ground: Dictionary, holds: Callable) -> PackedByteArray:
	var nodes: int = ground.nodes
	var first: Vector2 = ground.first
	var step: float = ground.step
	var result := PackedByteArray()
	result.resize(nodes*nodes)
	for j in range(nodes):
		for i in range(nodes): result[j*nodes+i] = 1 if bool(holds.call(TerrainEdits.column_at(first.x+i*step,first.y+j*step))) else 0
	return result

## Builds the cover for one quadrant of a chunk (a child of the chunk body,
## freed with it): one MultiMesh per covered set growing there, null when
## nothing grows. In one go on the calling thread; GroundCoverField grows the
## tufts on a worker with the same steps (GroundCoverBuild). `given`: the
## quadrant's GroundCoverInputs.read when the caller has it.
static func build(world: GeneratedWorld, body: StaticBody3D, origin: Vector2, size: float, given: Dictionary = {}) -> Node3D:
	var plan := GroundCoverBuild.plan(world,body,origin,size,given)
	return GroundCoverBuild.finish(plan,GroundCoverBuild.grow(plan))

## A style's short and tall variants (GroundCoverAtlas: a cell each, the
## short ones first, lowest first), one per height of its kinds' "px". A
## stray lies as the last (largest) short one, the stone's lone pebble
## (GroundCoverAtlas PEBBLE_ALONE_PX).
static func variant_counts(style: Dictionary) -> Vector2i:
	return Vector2i((style.short.px as Array).size(),(style.tall.px as Array).size())

## The variant kinds of a style in atlas order: short, tall, then its spot
## kinds ("spots", TerrainBare.spot_at: what grows on a moss or trampled
## spot), each [kind, its first variant].
static func variant_kinds(style: Dictionary) -> Array:
	var counts := variant_counts(style)
	var result: Array = [[style.short,0],[style.tall,counts.x]]
	var first := counts.x+counts.y
	for spot: String in style.get("spots",{}):
		var kind: Dictionary = style.spots[spot]
		result.append([kind,first])
		first += (kind.px as Array).size()
	return result

## A style's spot kinds: spot -> Vector2i(first variant, variants).
static func spot_variants(style: Dictionary) -> Dictionary:
	var result := {}
	var kinds := variant_kinds(style)
	var index := 2
	for spot: String in style.get("spots",{}):
		result[spot] = Vector2i(int(kinds[index][1]),(style.spots[spot].px as Array).size())
		index += 1
	return result

## Tall variants a low prop's stand keeps: the leading ones no taller than
## the tallest short one (stone's small moss cushions; none for grass).
static func _low_tall(style: Dictionary) -> int:
	var limit: int = (style.short.px as Array).max()
	var result := 0
	for height: int in style.tall.px:
		if height>limit: break
		result += 1
	return result

## Per variant of a set: 1 for a stiff kind (moss, gravel: no bend, no
## sway in the shader), else 0.
static func _stiffness(texture_set: String) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	for entry: Array in variant_kinds(style_of(texture_set)):
		var kind: Dictionary = entry[0]
		for variant in range((kind.px as Array).size()): result.append(1.0 if bool(kind.get("stiff",false)) else 0.0)
	return result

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
## (stream cells stay free: their carved bed, A4.7 streams).
static func cover_of(cell: Dictionary) -> Variant:
	if cell.is_empty() or str(cell.get("kind",""))!="ground" or cell.has(STREAM_KEY): return null
	var biome := str(cell.get("biome",""))
	if not TerrainPresenter.SURFACES.has(biome): return null
	var texture_set := cover_id(biome)
	# A biome's own cover carries its own tones, not its ground tile's tint.
	return [texture_set,Color.WHITE if style_of(texture_set).has("tile") else TerrainPresenter.SURFACES[biome][1]] if covers(texture_set) else null

## The cover a biome carries: its own (STYLES[biome] with a "tile": ash on
## the stone set) or its ground set's; a review stand-in wins.
static func cover_id(biome: String) -> String:
	if _stand_ins.has(biome): return _stand_ins[biome]
	return biome if STYLES.has(biome) and STYLES[biome].has("tile") else str(TerrainPresenter.SURFACES[biome][0])

## Review tools: covers built afterwards show `biome` as `texture_set`'s
## cover ("" back to its own).
static func try_biome_as(biome: String, texture_set: String) -> void:
	if texture_set.is_empty(): _stand_ins.erase(biome)
	else: _stand_ins[biome] = texture_set

static func _cell_at(cells: Array, origin: Vector2, size: float, x: float, z: float) -> Variant:
	var count := int(ceilf(size/2.0))
	return cells[clampi(floori((z-origin.y)/2.0),0,count-1)*count+clampi(floori((x-origin.x)/2.0),0,count-1)]

## The columns of set `texture_set` round a quadrant (as far as its height
## grid's nodes, GRID_PAD) that carry its layer: covered ground, not
## edited, not under the water model's water (a course, a filled pit) and
## not in a pond or puddle (an oasis in the sand, a frozen pond in the snow,
## A4.8):
## the layer tapers to them. One lookup per column instead of per layer
## vertex.
static func _layer_columns(world: GeneratedWorld, texture_set: String, origin: Vector2, size: float) -> Dictionary:
	var result := {}
	read_layer_columns(world,texture_set,origin,size,result,0,layer_rows(origin,size))
	return result

## The rows of columns _layer_columns reads round the quadrant at `origin`.
static func layer_rows(origin: Vector2, size: float) -> int:
	return TerrainEdits.column_at(origin.x+size+GRID_PAD,origin.y+size+GRID_PAD).y-TerrainEdits.column_at(origin.x-GRID_PAD,origin.y-GRID_PAD).y+1

## Adds the layer's columns of the rows `from` to `to` (exclusive, of
## layer_rows) to `result` (_layer_columns; GroundCoverQueue reads them a
## band of rows per job).
static func read_layer_columns(world: GeneratedWorld, texture_set: String, origin: Vector2, size: float, result: Dictionary, from: int, to: int) -> void:
	var reach := GRID_PAD
	var pools := GroundCoverClear.pools_near(world,origin,size,reach)
	var first := TerrainEdits.column_at(origin.x-reach,origin.y-reach)
	var last := TerrainEdits.column_at(origin.x+size+reach,origin.y+size+reach)
	var cell_sets := {}   # 2 m cell -> covered set ("" none)
	var lava_clear := float(style_of(texture_set).get("lava_clear_metres",0.0))
	var lava_cells := {}
	for cz in range(first.y+from,mini(first.y+to,last.y+1)):
		for cx in range(first.x,last.x+1):
			var column := Vector2i(cx,cz)
			var x := (cx+0.5)*TerrainEdits.COLUMN_METRES
			var z := (cz+0.5)*TerrainEdits.COLUMN_METRES
			var key := Vector2i(floori(x/TerrainPresenter.CELL_METRES),floori(z/TerrainPresenter.CELL_METRES))
			if not cell_sets.has(key):
				var cover: Variant = cover_of(world.cell_at(x,z))
				cell_sets[key] = "" if cover==null else str(cover[0])
			if cell_sets[key]!=texture_set or world.edits.has_column(column) or world.ground.liquid_at(column)!=null: continue
			if GroundCoverClear.in_pool(pools,x,z): continue
			if lava_clear>0.0 and _near_lava(world,x,z,lava_clear,lava_cells): continue
			result[column] = true

## Whether lava lies within `reach` metres of a ground point: a generator
## lava cell that still carries it (TerrainAsh.live_lava; the 3x3 cells round
## the point, so `reach` is at most a cell; `cells` caches cell -> lava), or
## the water model's lava on the columns round it (WorldGround.lava_near).
static func _near_lava(world: GeneratedWorld, x: float, z: float, reach: float, cells: Dictionary) -> bool:
	var metres := TerrainPresenter.CELL_METRES
	var own := Vector2i(floori(x/metres),floori(z/metres))
	for dz in range(-1,2):
		for dx in range(-1,2):
			var key := own+Vector2i(dx,dz)
			if not cells.has(key): cells[key] = TerrainAsh.live_lava(world,world.cell_at((key.x+0.5)*metres,(key.y+0.5)*metres))
			if not cells[key]: continue
			var nearest := Vector2(clampf(x,key.x*metres,(key.x+1)*metres),clampf(z,key.y*metres,(key.y+1)*metres))
			if nearest.distance_to(Vector2(x,z))<=reach: return true
	return world.ground.lava_near(x,z,reach)

## Bilinear height at world (x, z) in the height grid `ground` (heights);
## NAN on steep or unhit spots (of the nodes with weight there). With
## `support` (node_support) only the nodes it marks count, weighted afresh:
## next to a dug or raised column the cover reads the ground it stands on,
## not the hole's floor or the raised top beside it (NAN where no marked
## node has weight).
static func height_at(ground: Dictionary, x: float, z: float, support: PackedByteArray = PackedByteArray()) -> float:
	var grid: PackedFloat32Array = ground.heights
	var nodes: int = ground.nodes
	var step: float = ground.step
	var first: Vector2 = ground.first
	var fx := (x-first.x)/step
	var fz := (z-first.y)/step
	var i := clampi(floori(fx),0,nodes-2)
	var j := clampi(floori(fz),0,nodes-2)
	var tx := fx-i
	var tz := fz-j
	var at := j*nodes+i
	var total := 0.0
	var weights := 0.0
	var low := INF
	var high := -INF
	for corner in range(4):
		var node := at+(corner & 1)+(corner >> 1)*nodes
		var weight := (tx if (corner & 1)==1 else 1.0-tx)*(tz if (corner >> 1)==1 else 1.0-tz)
		# A node without weight is not read (a point on a node line, a
		# quadrant's outermost column centre: never the rim beyond it).
		if weight<=0.0 or (not support.is_empty() and support[node]==0): continue
		var y := grid[node]
		if is_nan(y): return NAN
		total += weight*y
		weights += weight
		low = minf(low,y)
		high = maxf(high,y)
	if weights<SUPPORT_EPSILON or high-low>MAX_RISE: return NAN
	return total/weights

## height_at for a point of the quadrant at `origin` from its own nodes only
## (clamped to its outermost column centres): tufts root inside the
## quadrant, so they never read the grid's rim, which changes with every
## neighbour that arrives (GroundCoverInputs.signature).
static func height_in(ground: Dictionary, origin: Vector2, size: float, x: float, z: float, support: PackedByteArray) -> float:
	var half := float(ground.step)*0.5
	return height_at(ground,clampf(x,origin.x+half,origin.x+size-half),clampf(z,origin.y+half,origin.y+size-half),support)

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
	var steps := _cover_steps(y,reach)
	return structures.covers_ground(TerrainEdits.column_at(x,z),steps.x,steps.y)

## The steps [low, high) built_over asks for cover of `reach` m on ground at
## height `y`.
static func _cover_steps(y: float, reach: float) -> Vector2i:
	return Vector2i(floori(y/TerrainEdits.STEP_METRES)-STRUCTURE_FLUSH_STEPS,ceili((y+reach)/TerrainEdits.STEP_METRES))

## built_over on the snapshot `columns` (_structure_columns), so any thread
## may ask: elsewhere nothing stands, so almost every root costs one lookup.
static func _blocks(columns: Dictionary, x: float, z: float, y: float, reach: float) -> bool:
	var spans: Variant = columns.get(TerrainEdits.column_at(x,z))
	if spans==null: return false
	var steps := _cover_steps(y,reach)
	return StructureLayer.spans_overlap(spans,steps.x,steps.y)

## The columns of the square area from `from` of `span` m that carry a
## structure (plates, natural ledges included, and piece footprints; pieces
## anchored up to one chunk away reach in), each with its ground spans
## (StructureLayer.ground_spans): a snapshot the cover's growth reads on a
## worker instead of the live structure layer (2026-10-27).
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
	for column: Vector2i in result: result[column] = structures.ground_spans(column)
	return result
