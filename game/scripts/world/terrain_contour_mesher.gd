class_name TerrainContourMesher
extends RefCounted
## Natural terrace and shore outlines for one chunk (2026-09-23).
##
## The generator's data stays a 2 m cell grid (levels in 0.25 m steps, lakes,
## ramps). Presentation and collision no longer follow the cell squares:
##   * For every terrace level t the cell indicator [level >= t] is smoothed
##     with a Gaussian over the 5x5 neighbourhood and shifted by world-seeded
##     fBm noise; the terrace edge is where that field crosses 0.5. The same
##     is done for lake water and ice. Nested levels share one noise, so the
##     outlines of stacked levels never cross.
##   * The fields are sampled on a 0.25 m grid and contoured per triangle
##     (marching triangles): flat tops per level band, vertical walls along
##     the zero lines, water surfaces clipped to the shore, and a lake bed
##     that shelves smoothly down from the shoreline.
## Corners round with a radius that follows the local shape (a lone corner
## rounds more than a long straight edge), staircases become slopes and
## bays, and the noise makes every edge individual. Everything depends only
## on world coordinates and cells within three cells, so neighbouring chunks
## agree exactly at their seams. Pure data: safe on worker threads.
##
## Edits (A1, 2026-09-24, alpha-plan §3.1): player columns of 0.5 m with a
## height in 0.25 m steps compose into every threshold field as CSG,
## G_t = min(max(natural_t, raise_t), -lower_t), so untouched terrain keeps
## exactly the natural field. "soft" columns use a small Gaussian over
## columns plus noise (organic edge, a lone column stays a round dot), "hard"
## columns a box distance field with walls on the column edges. Flooded
## columns add water at their stored level. Output is also kept per 2 m cell
## ("pieces") so an edit rebuilds only the cells it can reach.
##
## Materials (A3, alpha-plan §5.1, look variant C): the edit window packs a
## column's top two built layers into its style field (TerrainEdits.window).
## Tops whose column is built up to exactly that level take the material
## look ("mtop:<id>"); walls are split per layer ("mside:<id>"), natural
## ground below keeps the biome look (MaterialLooks).
##
## Natural walls from 0.5 m are rock (A4.7, TerrainCliffRelief, "cliff"),
## pushed out along the field-gradient normals; lower steps keep the pack's
## side look ("side:<set>"). Next to edits (2026-09-29) a wall is split per
## step: natural steps stay rock, dug steps show the ground's material, and
## the rock flattens toward edited columns (relief_at).

const CELL := 2.0
const STEP := 0.25
const FINE := 8
const SIGMA := 0.55
const REACH := 2
const NOISE_AMP := 0.13
const NOISE_FREQ := 0.45
const CLIFF_LEVELS := 6
const RAIL := 1.2
const LEDGE_PROBE := 0.6
const WATER_BED := 0.35
const WATER_SURFACE := 0.02
const WATER_KINDS := ["water_shallow","water_deep"]
const EPSILON := 0.0001
## The terrace field rises about 1 per 2.2 m across an edge: field -> metres.
const FIELD_METRES := 2.2
## Edge readability (2026-09-24): top faces carry the distance to their own
## drop edge (UV2.y, outline + lip) and to the foot of the next wall up
## (COLOR.a, contact shade), both in metres; "no edge" is FAR.
const FAR := 9.0
const WALL_FOOT_SHADE := 0.3
## Edit columns (TerrainEdits): size, search reach around a sample (columns),
## soft kernel and field scale, edge wobble. SOFT/HARD are the style codes.
const COLUMN := 0.5
const EDIT_REACH := 3
const SOFT_SIGMA := 0.22
const SOFT_SCALE := 0.23
const SOFT_NOISE := 0.08
## Metres around a soft edge that follow the rounded shape (beyond: distance).
const SOFT_BLEND := 0.5
## Flood water may reach this far past its flooded columns (metres), up to the
## rounded wall of the pit.
const FLOOD_SPILL := 0.35
## Natural lake field margin within which flood water joins the lake.
const LAKE_BRIDGE := 0.3
## How far past flooded columns (metres) the join may cover lake-level ground.
const LAKE_BRIDGE_METRES := 1.0
## Lake field margin that counts as open water at a flooded mouth (foam).
const MOUTH_OPEN := 1.0
const SOFT := 0
const HARD := 1
const NO_WATER := -32768
## Packed 7x7 edit window (see _compose): side, "no edit", centre index,
## per-threshold membership bits, lookup-table cap.
const WINDOW := EDIT_REACH*2+1
const NONE := -2147483648
const CENTRE := EDIT_REACH*WINDOW+EDIT_REACH
const RAISE_SOFT := 1
const RAISE_HARD := 2
const LOWER_SOFT := 4
const LOWER_HARD := 8
const TABLE_LIMIT := 4096
## Window style field: bits 0-1 style, above them the packed layers: top
## material (6 bits), its step count (8), the material below (6), its count
## (8) — 30 bits (A4 widened the material index from 4 to 6 bits).
const STYLE_MASK := 3
const LAYER_SHIFT := 2
const MATERIAL_BITS := 6
const MATERIAL_MASK := 63
const COUNT_SHIFT := 6
const SECOND_SHIFT := 14
const SECOND_COUNT_SHIFT := 20
## Walls of one triangle this close (m, about a texel) show as one wall.
const MERGE_METRES := 0.03
## Natural rock is flat at edited columns and full from this far (m) away:
## deeper than its deepest block, so it never reaches into them.
const EDIT_CLEARANCE := 1.0
## How far (m) out and in from a wall the natural ground is read (dug or
## natural steps), and behind it the terrace (biome, rock set).
const NATURAL_PROBE := 0.25
const TERRACE_PROBE := 0.3

var cells: Dictionary
## Optional generator field: cells outside `cells` are fetched lazily (the
## headless natural-field queries of TerrainNaturalField).
var field: TerracedWorldGenerator.Field
## Global column (Vector2i) -> Vector3i(height, style, water) for every edit
## within reach of the cells being built.
var columns: Dictionary = {}
var _edit_cells := {}
var _natural_tables := {}
var _window_tables := {}
var _piece: Dictionary = {}
var pieces := {}
var cx := 0
var cy := 0
var noise: FastNoiseLite
var water_noise: FastNoiseLite
## The natural cliff rock of this build (TerrainCliffRelief), memoized.
var rock: TerrainCliffRock
var _low := Vector2i.ZERO
var _high := Vector2i.ZERO
var _samples := {}

## `cells`: Vector2i -> generator cell dictionary covering this chunk plus at
## least one ring (three for exact seams). `edits`: see `columns`. `only`:
## cells to (re)build; empty builds the whole chunk. Returns the merged
## surfaces (per material key: vertex arrays) and floor/step/wall collision
## faces of the built cells, plus `pieces` (cell -> the same, per cell).
static func mesh(source: Dictionary, chunk_x: int, chunk_y: int, seed: int, edits: Dictionary = {}, only: Array = []) -> Dictionary:
	var mesher := create(source,seed,edits)
	mesher.cx = chunk_x
	mesher.cy = chunk_y
	mesher._build(only)
	var merged := merge(mesher.pieces)
	merged["pieces"] = mesher.pieces
	return merged

static func create(source: Dictionary, seed: int, edits: Dictionary = {}) -> TerrainContourMesher:
	var mesher := TerrainContourMesher.new()
	mesher.cells = source
	mesher.columns = edits
	mesher.noise = _noise(seed)
	mesher.water_noise = _noise(seed+7919)
	mesher.rock = TerrainCliffRock.new(seed)
	mesher._bounds()
	mesher._index_edits()
	return mesher

## Concatenates per-cell pieces in a fixed (row-major) cell order.
static func merge(source: Dictionary) -> Dictionary:
	var keys := source.keys()
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y<b.y or (a.y==b.y and a.x<b.x))
	var result := {"surfaces":{},"floor":PackedVector3Array(),"steps":PackedVector3Array(),"walls":PackedVector3Array()}
	for at: Vector2i in keys:
		var piece: Dictionary = source[at]
		for faces: String in ["floor","steps","walls"]: result[faces].append_array(piece[faces])
		for key: String in piece.surfaces:
			var from: Dictionary = piece.surfaces[key]
			if not result.surfaces.has(key):
				result.surfaces[key] = {"vertices":PackedVector3Array(),"normals":PackedVector3Array(),"colors":PackedColorArray(),
					"uvs":PackedVector2Array(),"uv2s":PackedVector2Array()}
			var into: Dictionary = result.surfaces[key]
			for array: String in ["vertices","normals","colors","uvs","uv2s"]: into[array].append_array(from[array])
	return result

## 2 m cells whose samples (or ledge probes) can see an edited column.
func _index_edits() -> void:
	for column: Vector2i in columns:
		var home := Vector2i(floori(column.x/4.0),floori(column.y/4.0))
		for dy in range(-1,2):
			for dx in range(-1,2):
				_edit_cells[home+Vector2i(dx,dy)] = true

## Cells an edit of `changed` columns can alter (for dirty rebuilds).
static func reach_cells(changed: Array) -> Dictionary:
	var result := {}
	for column: Vector2i in changed:
		var home := Vector2i(floori(column.x/4.0),floori(column.y/4.0))
		for dy in range(-1,2):
			for dx in range(-1,2):
				result[home+Vector2i(dx,dy)] = true
	return result

static func _noise(seed: int) -> FastNoiseLite:
	var result := FastNoiseLite.new()
	result.seed = seed
	result.noise_type = FastNoiseLite.TYPE_SIMPLEX
	result.frequency = NOISE_FREQ
	result.fractal_type = FastNoiseLite.FRACTAL_FBM
	result.fractal_octaves = 2
	return result

func _bounds() -> void:
	if field!=null: return
	var first := true
	for at: Vector2i in cells:
		if first:
			_low = at
			_high = at
			first = false
		_low = Vector2i(mini(_low.x,at.x),mini(_low.y,at.y))
		_high = Vector2i(maxi(_high.x,at.x),maxi(_high.y,at.y))

## Cell at `at`; outside the known area the nearest known cell stands in.
func cell(at: Vector2i) -> Dictionary:
	var found: Dictionary = cells.get(at,{})
	if not found.is_empty(): return found
	if field!=null:
		found = field.cell(at.x,at.y)
		cells[at] = found
		return found
	return cells.get(Vector2i(clampi(at.x,_low.x,_high.x),clampi(at.y,_low.y,_high.y)),{"level":0,"kind":"ground","biome":"grass","dir":"","rise":0})

static func _ease(t: float) -> float:
	return TerrainPresenter._ease(clampf(t,0.0,1.0))

## Ramp height (in levels) at a world point, measured inside the ramp cell.
static func ramp_level(ramp: Dictionary, at: Vector2i, point: Vector2) -> float:
	var local := (point-Vector2(at)*CELL)/CELL
	local = Vector2(clampf(local.x,0.0,1.0),clampf(local.y,0.0,1.0))
	var t := 0.0
	match str(ramp.dir):
		"n": t = 1.0-local.y
		"s": t = local.y
		"e": t = local.x
		"w": t = 1.0-local.x
	return float(ramp.level)+float(ramp.rise)*_ease(t)

## Level a cell contributes to the terrace fields near `point`: its own
## level, or for a ramp its height at the closest point of the ramp.
func _effective(at: Vector2i, info: Dictionary, point: Vector2) -> float:
	return ramp_level(info,at,point) if info.get("kind","")=="ramp" else float(info.level)

func _sample(index: Vector2i) -> Dictionary:
	if _samples.has(index): return _samples[index]
	var sample := _evaluate(Vector2(index)*(CELL/FINE))
	_samples[index] = sample
	return sample

## Smoothed terrace/lake fields at any world point, edits included (uncached).
func _evaluate(point: Vector2) -> Dictionary:
	var sample := _natural(point)
	if _edit_cells.has(Vector2i(floori(point.x/CELL),floori(point.y/CELL))): _compose(sample)
	return sample

## Natural level and water level at a column centre: Vector2i(level, water
## level or NO_WATER). Lake columns report their surface level as both.
func natural_column(column: Vector2i) -> Vector2i:
	var sample := _natural((Vector2(column)+Vector2(0.5,0.5))*COLUMN)
	var wet := maxf(float(sample.water),float(sample.ice))>=0.0
	return Vector2i(int(sample.level),int(sample.water_level) if wet else NO_WATER)

## Natural fields only.
func _natural(point: Vector2) -> Dictionary:
	var home := Vector2i(floori(point.x/CELL),floori(point.y/CELL))
	var hood := _hood(home)
	var infos: Array = hood[0]
	var levels: PackedFloat32Array = hood[1]
	var flags: PackedByteArray = hood[2]
	var weights := _natural_table(point-Vector2(home)*CELL)
	var water := 0.0
	var ice := 0.0
	var total := 0.0
	var ramp_height := NAN
	if hood[4]:
		levels = levels.duplicate()
	for index in range(weights.size()):
		var weight: float = weights[index]
		total += weight
		var flag := flags[index]
		if flag==0: continue
		if flag & 1: water += weight
		elif flag & 2: ice += weight
		elif flag & 4:
			var at := home+Vector2i(index%(REACH*2+1)-REACH,index/(REACH*2+1)-REACH)
			levels[index] = ramp_level(infos[index],at,point)
			# Inside a ramp cell (edges inclusive) the ramp surface is exact.
			if is_nan(ramp_height):
				var local := (point-Vector2(at)*CELL)/CELL
				if local.x>=-EPSILON and local.y>=-EPSILON and local.x<=1.0+EPSILON and local.y<=1.0+EPSILON:
					ramp_height = levels[index]
	var shift := noise.get_noise_2dv(point)*NOISE_AMP
	var wet := water_noise.get_noise_2dv(point)*NOISE_AMP if water>0.0 or ice>0.0 else 0.0
	var sample := {"point":point,"weights":weights,"levels":levels,"total":total,"shift":shift,
		"water":water/total+wet-0.5 if water>0.0 else -1.0,"ice":ice/total+wet-0.5 if ice>0.0 else -1.0,
		"water_level":hood[3],"ramp":ramp_height,"g":{},"edited":false,"flood":-1.0,"flood_level":-999}
	if hood[4]:
		var distinct := {}
		for value: float in levels: distinct[floori(value+EPSILON)] = true
		_levels(sample,distinct)
	else:
		_levels_sorted(sample,hood[5])
	return sample

## The 5x5 cells around a home cell, shared by all its samples: [infos,
## levels (ramps filled per sample), flags (1 water, 2 ice, 4 ramp), lake
## level within one cell or -999, has ramps, sorted distinct levels].
var _hoods := {}

func _hood(home: Vector2i) -> Array:
	if _hoods.has(home): return _hoods[home]
	var infos := []
	var levels := PackedFloat32Array()
	var flags := PackedByteArray()
	var water_level := -999
	var ramps := false
	var distinct := {}
	for dy in range(-REACH,REACH+1):
		for dx in range(-REACH,REACH+1):
			var info := cell(home+Vector2i(dx,dy))
			infos.append(info)
			levels.append(float(info.level))
			var kind := str(info.get("kind",""))
			var flag := 1 if kind in WATER_KINDS else (2 if kind=="ice" else (4 if kind=="ramp" else 0))
			flags.append(flag)
			if flag & 4: ramps = true
			else: distinct[int(info.level)] = true
			if flag & 3 and absi(dx)<=1 and absi(dy)<=1: water_level = maxi(water_level,int(info.level))
	var sorted := distinct.keys()
	sorted.sort()
	var hood := [infos,levels,flags,water_level,ramps,sorted]
	_hoods[home] = hood
	return hood

func _levels(sample: Dictionary, distinct: Dictionary) -> void:
	var sorted := distinct.keys()
	sorted.sort()
	_levels_sorted(sample,sorted)

func _levels_sorted(sample: Dictionary, sorted: Array) -> void:
	sample.level = int(sorted[0])
	for t: int in sorted:
		if _g(sample,t)>=0.0: sample.level = t
	sample.thresholds = sorted

## Gaussian weights of the 5x5 cells around a point, by the point's offset
## inside its cell. Sample points lie on a 0.25 m grid, so a mesher sees only
## a handful of offsets: the weights are computed once per offset.
func _natural_table(phase: Vector2) -> PackedFloat32Array:
	var key := Vector2i(roundi(phase.x*1024.0),roundi(phase.y*1024.0))
	if _natural_tables.has(key): return _natural_tables[key]
	var table := PackedFloat32Array()
	for dy in range(-REACH,REACH+1):
		for dx in range(-REACH,REACH+1):
			var distance := (phase-(Vector2(dx,dy)+Vector2(0.5,0.5))*CELL).length()/CELL
			table.append(exp(-distance*distance/(2.0*SIGMA*SIGMA)))
	if _natural_tables.size()<TABLE_LIMIT: _natural_tables[key] = table
	return table

## Soft weights, box distances and the touching columns of the 7x7 edit
## window around a point, by the point's offset inside its column:
## [weights, distances, weight total, touching window indices].
func _window_table(phase: Vector2) -> Array:
	var key := Vector2i(roundi(phase.x*1024.0),roundi(phase.y*1024.0))
	if _window_tables.has(key): return _window_tables[key]
	var weights := PackedFloat32Array()
	var distances := PackedFloat32Array()
	var touching := PackedInt32Array()
	var total := 0.0
	for dy in range(-EDIT_REACH,EDIT_REACH+1):
		for dx in range(-EDIT_REACH,EDIT_REACH+1):
			var low := Vector2(dx,dy)*COLUMN
			var weight := exp(-(phase-low-Vector2(COLUMN,COLUMN)*0.5).length_squared()/(2.0*SOFT_SIGMA*SOFT_SIGMA))
			weights.append(weight)
			total += weight
			var q := Vector2(maxf(maxf(low.x-phase.x,0.0),phase.x-low.x-COLUMN),maxf(maxf(low.y-phase.y,0.0),phase.y-low.y-COLUMN))
			distances.append(q.length())
			var local := phase-low
			if local.x>=-EPSILON and local.y>=-EPSILON and local.x<=COLUMN+EPSILON and local.y<=COLUMN+EPSILON:
				touching.append(weights.size()-1)
	var table := [weights,distances,total,touching]
	if _window_tables.size()<TABLE_LIMIT: _window_tables[key] = table
	return table

## Adds the edit columns within EDIT_REACH to a natural sample: packed window
## heights/styles for the threshold fields, their heights as thresholds, and
## flooded water.
func _compose(sample: Dictionary) -> void:
	var point: Vector2 = sample.point
	var home := Vector2i(floori(point.x/COLUMN),floori(point.y/COLUMN))
	var window := _edit_window(home)
	if window.is_empty(): return
	var table := _window_table(point-Vector2(home)*COLUMN)
	var flooded: PackedByteArray = window[3]
	sample.table = table
	sample.win_heights = window[0]
	sample.win_styles = window[1]
	sample.edited = window[2]
	if not flooded.is_empty():
		sample.flood = _set_field(table,flooded,1)
		sample.flood_level = window[4]
	sample.g = {}
	var distinct := {}
	for t: int in window[5]: distinct[t] = true
	for t: int in sample.thresholds: distinct[t] = true
	_levels(sample,distinct)

## The packed 7x7 edit window around a column, shared by the samples of that
## column: [heights, styles, any height edit, flooded (empty if none), flood
## level, edit heights], or [] without edits.
var _edit_windows := {}

func _edit_window(home: Vector2i) -> Array:
	if _edit_windows.has(home): return _edit_windows[home]
	var heights := PackedInt32Array()
	heights.resize(WINDOW*WINDOW)
	heights.fill(NONE)
	var styles := PackedByteArray()
	styles.resize(WINDOW*WINDOW)
	var flooded := PackedByteArray()
	var flood_level := -999
	var any := false
	var distinct := {}
	var index := 0
	for dy in range(-EDIT_REACH,EDIT_REACH+1):
		for dx in range(-EDIT_REACH,EDIT_REACH+1):
			var column := home+Vector2i(dx,dy)
			if columns.has(column):
				var edit: Vector3i = columns[column]
				# Style 2 (TerrainEdits.WATER_ONLY): flood water on natural ground.
				if edit.y&STYLE_MASK!=TerrainEdits.WATER_ONLY:
					heights[index] = edit.x
					styles[index] = edit.y&STYLE_MASK
					distinct[edit.x] = true
					any = true
				if edit.z!=NO_WATER and edit.z>edit.x:
					if flooded.is_empty(): flooded.resize(WINDOW*WINDOW)
					flooded[index] = 1
					flood_level = maxi(flood_level,edit.z)
			index += 1
	var window := [heights,styles,any,flooded,flood_level,distinct.keys()] if any or not flooded.is_empty() else []
	_edit_windows[home] = window
	return window

## Terrace field for threshold t: smoothed [level >= t] plus noise, minus 0.5.
func _g(sample: Dictionary, t: int) -> float:
	var cache: Dictionary = sample.g
	if cache.has(t): return cache[t]
	var above := 0.0
	var levels: PackedFloat32Array = sample.levels
	var weights: PackedFloat32Array = sample.weights
	for i in range(levels.size()):
		if levels[i]>=float(t)-EPSILON: above += weights[i]
	var value: float = above/float(sample.total)+float(sample.shift)-0.5
	if sample.edited: value = _carve(sample,t,value)
	cache[t] = value
	return value

## CSG of the edit columns into threshold field t (see the class comment),
## one pass over the packed window.
func _carve(sample: Dictionary, t: int, natural: float) -> float:
	var heights: PackedInt32Array = sample.win_heights
	var styles: PackedByteArray = sample.win_styles
	var table: Array = sample.table
	var weights: PackedFloat32Array = table[0]
	var bits := PackedByteArray()
	bits.resize(heights.size())
	# Soft rounding counts every raised (or lowered) column, whatever its
	# style: a soft column keeps its shape when a neighbour turns hard, and a
	# soft and a hard column of one height join without a zero-width seam
	# (user bug 2026-09-27: neighbours changed shape, the boundary flickered).
	var raised := 0.0
	var lowered := 0.0
	var present := 0
	for k in range(heights.size()):
		var h := heights[k]
		if h==NONE: continue
		var bit := 0
		if h>=t:
			bit = RAISE_HARD if styles[k]==HARD else RAISE_SOFT
			raised += weights[k]
		else:
			bit = LOWER_HARD if styles[k]==HARD else LOWER_SOFT
			lowered += weights[k]
		bits[k] = bit
		present |= bit
	var value := natural
	var total: float = table[2]
	var wobble := noise.get_noise_2dv(sample.point*2.3)*SOFT_NOISE if present & (RAISE_SOFT|LOWER_SOFT) else 0.0
	if present & RAISE_SOFT:
		var soft := _soft_field(table,bits,RAISE_SOFT,raised/total+wobble)
		# A rounded edge never reaches into an edited column that is lower
		# (no leftover bits after a cut in the other style).
		if present & (LOWER_SOFT|LOWER_HARD): soft = minf(soft,-_set_field(table,bits,LOWER_SOFT|LOWER_HARD))
		value = maxf(value,soft)
	if present & RAISE_HARD: value = maxf(value,_set_field(table,bits,RAISE_HARD))
	if present & LOWER_SOFT:
		var soft := _soft_field(table,bits,LOWER_SOFT,lowered/total+wobble)
		if present & (RAISE_SOFT|RAISE_HARD): soft = minf(soft,-_set_field(table,bits,RAISE_SOFT|RAISE_HARD))
		value = minf(value,-soft)
	if present & LOWER_HARD: value = minf(value,-_set_field(table,bits,LOWER_HARD))
	return value

## Soft column set: the rounded Gaussian share near its edge, the true box
## distance further away (so edge and foot shading measure real metres).
func _soft_field(table: Array, bits: PackedByteArray, mask: int, share: float) -> float:
	var box := _set_field(table,bits,mask)
	var rounded := (share-0.5)*SOFT_SCALE
	var near := clampf(1.0-absf(box)*FIELD_METRES/SOFT_BLEND,0.0,1.0)
	return lerpf(box,rounded,near)

## Signed distance (field units) to the union of window columns whose bit
## matches `mask`: positive inside, exactly 0 on its boundary (column edges
## lie on sample lines, so hard walls fall on them), negative outside.
func _set_field(table: Array, bits: PackedByteArray, mask: int) -> float:
	var touching: PackedInt32Array = table[3]
	var inside := 0
	for k: int in touching:
		if bits[k] & mask: inside += 1
	var interior: bool = (bits[CENTRE] & mask)!=0 and inside==touching.size()
	if not interior and inside>0: return 0.0
	var distances: PackedFloat32Array = table[1]
	var best := COLUMN*EDIT_REACH
	for k in range(bits.size()):
		if ((bits[k] & mask)!=0)==interior: continue
		best = minf(best,distances[k])
	return (best if interior else -best)/FIELD_METRES

func _build(only: Array = []) -> void:
	for y in range(cy,cy+8):
		for x in range(cx,cx+8):
			var at := Vector2i(x,y)
			if not only.is_empty() and not only.has(at): continue
			_piece = {"surfaces":{},"floor":PackedVector3Array(),"steps":PackedVector3Array(),"walls":PackedVector3Array()}
			pieces[at] = _piece
			var info := cell(at)
			if _edit_cells.has(at):
				if not _flat_interior(at,info): _contour_cell(at)
			elif info.get("kind","")=="ramp":
				_ramp(at,info)
			elif not _uniform(at,info):
				_contour_cell(at)

## Cells whose whole 5x5 neighbourhood is flat ground on one level (or one
## lake on one level) need no contouring: one quad, exact and cheap.
func _uniform(at: Vector2i, info: Dictionary) -> bool:
	var kind := str(info.get("kind",""))
	var lake := kind in WATER_KINDS or kind=="ice"
	for dy in range(-REACH,REACH+1):
		for dx in range(-REACH,REACH+1):
			var other := cell(at+Vector2i(dx,dy))
			var other_kind := str(other.get("kind",""))
			if int(other.level)!=int(info.level) or other_kind=="ramp": return false
			var other_lake := other_kind in WATER_KINDS or other_kind=="ice"
			if other_lake!=lake: return false
			if lake and (other_kind=="ice")!=(kind=="ice"): return false
	var y := float(info.level)*STEP
	var corners := [Vector2(at)*CELL,Vector2(at+Vector2i(1,0))*CELL,Vector2(at+Vector2i(1,1))*CELL,Vector2(at+Vector2i(0,1))*CELL]
	var bed := WATER_BED if lake else 0.0
	var top := []
	for corner: Vector2 in corners: top.append(Vector3(corner.x,y-bed,corner.y))
	_top_polygon(top,int(info.level))
	if lake:
		var water := []
		for corner: Vector2 in corners: water.append(Vector3(corner.x,y+WATER_SURFACE,corner.y))
		_water_polygon("ice" if kind=="ice" else "water",water,[CELL,CELL,CELL,CELL])
	return true

## Cells deep inside an edit: every column any of its samples can see is set
## to one height, dry, with no natural water nearby. The contour result there
## is exactly flat at that height (the edit CSG wins every threshold), so one
## fan is emitted without sampling. Its rim keeps the 0.25 m vertices of the
## neighbouring contour cells (no T-junctions).
func _flat_interior(at: Vector2i, info: Dictionary) -> bool:
	var low := at*4-Vector2i(EDIT_REACH,EDIT_REACH)
	var height := NONE
	for y in range(low.y,low.y+4+EDIT_REACH*2+1):
		for x in range(low.x,low.x+4+EDIT_REACH*2+1):
			var edit: Variant = columns.get(Vector2i(x,y))
			if edit==null: return false
			var column: Vector3i = edit
			if column.y&STYLE_MASK==TerrainEdits.WATER_ONLY or (column.z!=NO_WATER and column.z>column.x): return false
			if height==NONE: height = column.x
			elif column.x!=height: return false
	# One fan needs one top material over the cell's own columns.
	var top := -1
	for y in range(at.y*4,at.y*4+4):
		for x in range(at.x*4,at.x*4+4):
			var packed: int = (columns[Vector2i(x,y)] as Vector3i).y>>LAYER_SHIFT
			if top<0: top = packed&MATERIAL_MASK
			elif packed&MATERIAL_MASK!=top: return false
	for dy in range(-REACH,REACH+1):
		for dx in range(-REACH,REACH+1):
			var kind := str(cell(at+Vector2i(dx,dy)).get("kind",""))
			if kind in WATER_KINDS or kind=="ice": return false
	var y := float(height)*STEP
	var origin := Vector2(at)*CELL
	var step := CELL/FINE
	var rim := [Vector3(origin.x+CELL*0.5,y,origin.y+CELL*0.5)]
	for side: Array in [[Vector2(0,0),Vector2(1,0)],[Vector2(CELL,0),Vector2(0,1)],[Vector2(CELL,CELL),Vector2(-1,0)],[Vector2(0,CELL),Vector2(0,-1)]]:
		for i in range(FINE):
			var point: Vector2 = origin+side[0]+side[1]*step*i
			rim.append(Vector3(point.x,y,point.y))
	rim.append(rim[1])
	_top_polygon(rim,height)
	return true

func _ramp(at: Vector2i, info: Dictionary) -> void:
	var p := {}
	for corner: String in ["nw","ne","sw","se"]:
		var point := Vector2(at.x+(1 if "e" in corner else 0),at.y+(1 if "s" in corner else 0))*CELL
		var height := float(info.level)+(float(info.rise) if str(info.dir) in corner else 0.0)
		p[corner] = Vector3(point.x,height*STEP,point.y)
	var grid := TerrainPresenter._ramp_grid(p)
	var surface := TerrainPresenter._surface(str(info.biome))
	var tone: Color = surface[1].darkened(_shade(int(info.level)))
	var key := "side:"+TerrainPresenter._side_set(str(surface[0]))
	for j in range(TerrainPresenter.RAMP_SEGMENTS):
		for i in range(TerrainPresenter.RAMP_SEGMENTS):
			var quad := [grid[j][i],grid[j][i+1],grid[j+1][i+1],grid[j+1][i]]
			for tri: Array in [[quad[0],quad[1],quad[2]],[quad[0],quad[2],quad[3]]]:
				_emit(key,tri,Vector3.UP,tone,Vector2.ZERO,TerrainPresenter.CELL_METRES,true)
				_piece.floor.append_array(PackedVector3Array(tri))

func _contour_cell(at: Vector2i) -> void:
	var base := at*FINE
	for j in range(FINE):
		for i in range(FINE):
			var a := _sample(base+Vector2i(i,j))
			var b := _sample(base+Vector2i(i+1,j))
			var c := _sample(base+Vector2i(i+1,j+1))
			var d := _sample(base+Vector2i(i,j+1))
			# Alternate the diagonal so contours do not lean one way.
			if (i+j)%2==0:
				_triangle([a,b,c])
				_triangle([a,c,d])
			else:
				_triangle([a,b,d])
				_triangle([b,c,d])

func _triangle(corners: Array) -> void:
	var centroid: Vector2 = (corners[0].point+corners[1].point+corners[2].point)/3.0
	var home := Vector2i(floori(centroid.x/CELL),floori(centroid.y/CELL))
	var edited := false
	for sample: Dictionary in corners:
		if sample.edited: edited = true
	# The ramp cell itself is meshed by _ramp (or, near edits, by _skirt).
	if not edited and cell(home).get("kind","")=="ramp" and not _edit_cells.has(home): return
	var on_ramp := false
	for sample: Dictionary in corners:
		if not is_nan(float(sample.ramp)): on_ramp = true
	if on_ramp and not edited:
		_skirt(corners)
	else:
		_bands(corners)
	_lake(corners,"water")
	_lake(corners,"ice")

## Next to a ramp: a direct heightfield triangle (a narrow embankment from
## the ramp edge to the surrounding ground, no vertical wall).
func _skirt(corners: Array) -> void:
	var points := []
	var level := -999
	for sample: Dictionary in corners:
		var height: float = float(sample.ramp) if not is_nan(float(sample.ramp)) else float(sample.level)
		level = maxi(level,int(sample.level))
		points.append(Vector3(sample.point.x,height*STEP-_bed(sample),sample.point.y))
	_top_polygon(points,level)

## Marching triangles over the nested level fields: one flat band per level,
## a wall on every zero line between bands.
func _bands(corners: Array) -> void:
	var low := 999
	var high := -999
	var union := {}
	for sample: Dictionary in corners:
		low = mini(low,int(sample.level))
		high = maxi(high,int(sample.level))
		for t: int in sample.thresholds: union[t] = true
	var levels := [low]
	var sorted := union.keys()
	sorted.sort()
	var above := -1
	for t: int in sorted:
		if t>low and t<=high: levels.append(t)
		if t>high and above<0: above = t
	# Vertex = [x, z, bed, g(levels[1]), g(levels[2]), ..., g(low), g(above)].
	# The last two only feed the edge distances of the lowest/highest band.
	var own_low := 2+levels.size()
	var own_above := own_low+1
	var wet_level := -999
	var flood_level := -999
	for sample: Dictionary in corners:
		wet_level = maxi(wet_level,int(sample.water_level))
		flood_level = maxi(flood_level,int(sample.flood_level))
	var polygon := []
	for sample: Dictionary in corners:
		var vertex := [sample.point.x,sample.point.y,_bed(sample)]
		for k in range(1,levels.size()): vertex.append(_g(sample,levels[k]))
		vertex.append(_g(sample,low))
		vertex.append(_g(sample,above) if above>=0 else -FAR)
		vertex.append(_flood_wet(sample))
		polygon.append(vertex)
	# [field index, bottom, top] of the wall on every band boundary.
	var walls := []
	for band in range(levels.size()):
		var piece := polygon
		if band>0: piece = _clip(piece,2+band,true)
		if band<levels.size()-1: piece = _clip(piece,3+band,false)
		if piece.size()>=3:
			var y := float(levels[band])*STEP
			# Raised ground in a lake is dry land: no lake-bed shelving.
			var shelf := 1.0 if int(levels[band])<=wet_level else 0.0
			var own := 2+band if band>0 else own_low
			var up := 3+band if band<levels.size()-1 else own_above
			var points := []
			var rims := []
			var feet := []
			for vertex: Array in piece:
				points.append(Vector3(vertex[0],y-float(vertex[2])*shelf,vertex[1]))
				rims.append(clampf(float(vertex[own])*FIELD_METRES,0.0,FAR))
				feet.append(clampf(-float(vertex[up])*FIELD_METRES,0.0,1.0))
			# Ground under flood water takes the lake-bed look. At the lake
			# level itself (the beach a trench cuts through) only the part the
			# flood water covers does, so the mouth shows no sand bar.
			if int(levels[band])==flood_level:
				_top_split(piece,y,shelf,own,up,int(levels[band]),own_above+1)
			else:
				_top_polygon(points,int(levels[band]),rims,feet,int(levels[band])<flood_level)
		if band>0: walls.append([2+band,float(levels[band-1]),float(levels[band])])
	_walls(polygon,walls,float(low),corners)

## One top band split by the flood-water field at `wet`: covered part with
## the lake-bed look, the rest as normal ground.
func _top_split(piece: Array, y: float, shelf: float, own: int, up: int, level: int, wet: int) -> void:
	for covered: bool in [true,false]:
		var part := _clip(piece,wet,covered)
		if part.size()<3: continue
		var points := []
		var rims := []
		var feet := []
		for vertex: Array in part:
			points.append(Vector3(vertex[0],y-float(vertex[2])*shelf,vertex[1]))
			rims.append(clampf(float(vertex[own])*FIELD_METRES,0.0,FAR))
			feet.append(clampf(-float(vertex[up])*FIELD_METRES,0.0,1.0))
		_top_polygon(points,level,rims,feet,covered)

## Water/ice surface clipped to the smoothed shore; `dist` (UV2.y) is the
## estimated distance to the shoreline for the shader's bands and foam.
func _lake(corners: Array, kind: String) -> void:
	var key := "water" if kind=="water" else "ice"
	var near := false
	var level := -999
	for sample: Dictionary in corners:
		if _wet(sample,key)>-0.25: near = true
		level = maxi(level,int(sample.water_level))
		if key=="water": level = maxi(level,int(sample.flood_level))
	if not near or level==-999: return
	var polygon := []
	for sample: Dictionary in corners: polygon.append([sample.point.x,sample.point.y,_wet(sample,key),_shore(sample,key)])
	var piece := _clip(polygon,2,true)
	if piece.size()<3: return
	var y := float(level)*STEP+WATER_SURFACE
	var points := []
	var distances := []
	for vertex: Array in piece:
		points.append(Vector3(vertex[0],y,vertex[1]))
		# The field rises ~1 per 2.2 m across a shore: a cheap distance estimate.
		distances.append(clampf(float(vertex[3])*2.2,0.0,CELL))
	_water_polygon(kind,points,distances)

## Lake field (water or ice) at a sample. Flood water fills exactly where the
## ground (edits included) lies below its surface near flooded columns, so its
## shoreline, foam and the dug pit's rounded edge are the same contour.
func _wet(sample: Dictionary, key: String) -> float:
	var value := float(sample[key])
	if key!="water" or int(sample.flood_level)==-999: return value
	var reach := float(sample.flood)+FLOOD_SPILL/FIELD_METRES
	var below := -_g(sample,int(sample.flood_level))
	# Where a flooded trench meets its lake, water also covers the lake-level
	# ground between them, so trench and lake join into one surface.
	var bridge := minf(minf(float(sample.flood)+LAKE_BRIDGE_METRES/FIELD_METRES,-_g(sample,int(sample.flood_level)+1)),value+LAKE_BRIDGE)
	return maxf(value,maxf(minf(reach,below),bridge))

## The flood-water part of `_wet` alone (trench plus its join with the
## lake); -FAR without flood water nearby.
func _flood_wet(sample: Dictionary) -> float:
	if int(sample.flood_level)==-999: return -FAR
	var reach := float(sample.flood)+FLOOD_SPILL/FIELD_METRES
	var below := -_g(sample,int(sample.flood_level))
	var bridge := minf(minf(float(sample.flood)+LAKE_BRIDGE_METRES/FIELD_METRES,-_g(sample,int(sample.flood_level)+1)),float(sample.water)+LAKE_BRIDGE)
	return maxf(minf(reach,below),bridge)

## Shore-distance field for the water shader's foam and shallow bands. Like
## `_wet`, but where a flooded trench joins its lake the mouth counts as open
## water: the natural shoreline crossing the mouth drew a foam line and a
## pale shallow band there, which read as a sand bar (user 2026-09-26).
## The trench's own banks keep their foam (the flood field is 0 there).
func _shore(sample: Dictionary, key: String) -> float:
	var wet := _wet(sample,key)
	if key!="water" or int(sample.flood_level)==-999: return wet
	var mouth := minf(float(sample.flood)+LAKE_BRIDGE_METRES/FIELD_METRES,float(sample[key])+MOUTH_OPEN)
	return maxf(wet,minf(mouth,maxf(wet,0.0)+MOUTH_OPEN))

## Lake bed depth below the terrace level at a sample: shelves in from the shore.
func _bed(sample: Dictionary) -> float:
	var wet := maxf(float(sample.water),float(sample.ice))
	return WATER_BED*clampf(wet*4.0,0.0,1.0) if wet>0.0 else 0.0

## Sutherland-Hodgman clip of a convex polygon against value[index] >= 0
## (keep_positive) or < 0; every vertex field is interpolated linearly.
static func _clip(polygon: Array, index: int, keep_positive: bool) -> Array:
	var result := []
	var count := polygon.size()
	for i in range(count):
		var current: Array = polygon[i]
		var following: Array = polygon[(i+1)%count]
		var a := float(current[index])
		var b := float(following[index])
		var inside_a := a>=0.0 if keep_positive else a<0.0
		var inside_b := b>=0.0 if keep_positive else b<0.0
		if inside_a: result.append(current)
		if inside_a!=inside_b:
			var t := a/(a-b)
			var mixed := []
			for k in range(current.size()): mixed.append(lerpf(float(current[k]),float(following[k]),t))
			result.append(mixed)
	return result

## The walls of a triangle, bottom up: [field index, bottom, top] (levels)
## per band boundary. Every wall keeps its own collision. Walls whose lines
## coincide (within MERGE_METRES: the band between them has no width, as
## where an edit meets a cliff or nested levels share an edge) show as one
## wall on the lowest line, so the rock runs from the real foot to the real
## rim with one fringe instead of stacked walls.
## `ground`: lowest level in this triangle (see _wall_collision).
## `corners`: the triangle's samples (the field normals of natural rock).
func _walls(polygon: Array, walls: Array, ground: float, corners: Array) -> void:
	var run := {}
	for wall: Array in walls:
		var line := _crossing(polygon,int(wall[0]))
		if line.is_empty(): continue
		_wall_collision(line,float(wall[1]),float(wall[2]),ground)
		if not run.is_empty() and _coincide(run.line,line):
			run.top = float(wall[2])
			continue
		if not run.is_empty(): _wall_look(run.line,run.bottom,run.top,run.level,corners)
		run = {"line":line,"bottom":float(wall[1]),"top":float(wall[2]),"level":int(wall[2])}
	if not run.is_empty(): _wall_look(run.line,run.bottom,run.top,run.level,corners)

## Where field `index` crosses the triangle: {p0, p1 (x, z), edges ([i, t]
## per end: from corner i toward the next), normal (toward the low side),
## mid}, or {} when it does not.
static func _crossing(polygon: Array, index: int) -> Dictionary:
	var crossing := []
	var edges := []
	var high_side := Vector2.ZERO
	var count := polygon.size()
	for i in range(count):
		var a: Array = polygon[i]
		var b: Array = polygon[(i+1)%count]
		var va := float(a[index])
		var vb := float(b[index])
		if va>=0.0: high_side += Vector2(a[0],a[1])
		if (va>=0.0)!=(vb>=0.0):
			var t := va/(va-vb)
			crossing.append(Vector2(lerpf(a[0],b[0],t),lerpf(a[1],b[1],t)))
			edges.append([i,t])
	if crossing.size()!=2 or crossing[0].distance_to(crossing[1])<0.001: return {}
	var along: Vector2 = crossing[1]-crossing[0]
	var normal := Vector2(-along.y,along.x).normalized()
	var mid: Vector2 = (crossing[0]+crossing[1])*0.5
	# Face the low side; the high side is where the field is positive.
	var positives := 0
	for vertex: Array in polygon:
		if float(vertex[index])>=0.0: positives += 1
	if positives>0 and normal.dot(high_side/positives-mid)>0.0: normal = -normal
	return {"p0":crossing[0],"p1":crossing[1],"edges":edges,"normal":normal,"mid":mid}

## True when two wall lines of a triangle run within MERGE_METRES.
static func _coincide(a: Dictionary, b: Dictionary) -> bool:
	var a0: Vector2 = a.p0
	var a1: Vector2 = a.p1
	return (a0.distance_to(b.p0)<=MERGE_METRES and a1.distance_to(b.p1)<=MERGE_METRES) or \
		(a0.distance_to(b.p1)<=MERGE_METRES and a1.distance_to(b.p0)<=MERGE_METRES)

## Collision of one wall from `bottom` to `top` (levels): a climbable step
## face, or from CLIFF_LEVELS a cliff wall with a rail. A cliff is judged by
## the whole drop from `ground` (the triangle's lowest level), so a thin
## ledge inside a cliff never makes it climbable.
func _wall_collision(line: Dictionary, bottom: float, top: float, ground: float) -> void:
	var p0: Vector2 = line.p0
	var p1: Vector2 = line.p1
	var y0 := bottom*STEP
	var y1 := top*STEP
	var quad := [Vector3(p0.x,y1,p0.y),Vector3(p1.x,y1,p1.y),Vector3(p1.x,y0,p1.y),Vector3(p0.x,y0,p0.y)]
	if top-minf(bottom,ground)>=CLIFF_LEVELS or _cliff_across(line.mid,line.normal):
		var rail := [quad[0]+Vector3.UP*RAIL,quad[1]+Vector3.UP*RAIL]
		_piece.walls.append_array(PackedVector3Array([quad[3],rail[0],rail[1],quad[3],rail[1],quad[2]]))
	else:
		_piece.steps.append_array(PackedVector3Array([quad[3],quad[0],quad[1],quad[3],quad[1],quad[2]]))

## The look of a wall (or of coincident walls, see _walls) from `bottom` to
## `top` (levels) along the zero line of threshold `level`'s field: its
## natural steps from 0.5 m are rock (A4.7, TerrainCliffRelief), built
## layers, dug steps and low natural steps flat faces (_wall_segments).
func _wall_look(line: Dictionary, bottom: float, top: float, level: int, corners: Array) -> void:
	var p0: Vector2 = line.p0
	var p1: Vector2 = line.p1
	var normal: Vector2 = line.normal
	var mid: Vector2 = line.mid
	var y0 := bottom*STEP
	var y1 := top*STEP
	var biome := _terrace_biome(mid-normal*TERRACE_PROBE,int(top))
	var surface := TerrainPresenter._surface(biome)
	var key := "side:"+TerrainPresenter._side_set(str(surface[0]))
	var edited := false
	for corner: Dictionary in corners:
		if corner.edited: edited = true
	# Every natural run from 0.5 m is rock; the rest stays flat.
	var flat := []
	var normals := []
	for segment: Array in _wall_segments(mid,normal,int(bottom),int(top),key,edited):
		if segment[2]!=key or not TerrainCliffRelief.applies(float(segment[0]),float(segment[1])):
			flat.append(segment)
			continue
		if normals.is_empty():
			var gradients := []
			for corner: Dictionary in corners: gradients.append(_gradient(corner,level))
			var edges: Array = line.edges
			normals = [_edge_normal(gradients,edges[0],normal),_edge_normal(gradients,edges[1],normal)]
		var rim := int(segment[1])
		TerrainCliffRelief.emit(self,p0,p1,normals[0],normals[1],float(segment[0])*STEP,float(rim)*STEP,
			_terrace_biome(mid-normal*TERRACE_PROBE,rim),rim==int(top))
	var facing := Vector3(normal.x,0.0,normal.y)
	var tone: Color = surface[1].darkened(0.08)
	var along := p1-p0
	var by_x := absf(along.x)>=absf(along.y)
	# Walls darken toward their foot so wall and ground faces separate.
	var foot_tone := tone.darkened(WALL_FOOT_SHADE)
	var height := y1-y0
	var built_tone := Color.WHITE.darkened(0.08)
	var built_foot := built_tone.darkened(WALL_FOOT_SHADE)
	for segment: Array in flat:
		var s0 := float(segment[0])*STEP
		var s1 := float(segment[1])*STEP
		var part := [Vector3(p0.x,s1,p0.y),Vector3(p1.x,s1,p1.y),Vector3(p1.x,s0,p1.y),Vector3(p0.x,s0,p0.y)]
		var built: bool = str(segment[2]).begins_with("mside:")
		for tri: Array in [[part[0],part[1],part[2]],[part[0],part[2],part[3]]]:
			var uvs := []
			var colors := []
			for point: Vector3 in tri:
				uvs.append(Vector2((point.x if by_x else point.z)/CELL,(y1-point.y)/CELL))
				# Same foot-to-top gradient as one whole quad would get.
				var t := clampf((point.y-y0)/maxf(height,0.001),0.0,1.0)
				colors.append(built_foot.lerp(built_tone,t) if built else foot_tone.lerp(tone,t))
			_emit_full(segment[2],tri,facing,tone,uvs,[Vector2.ZERO,Vector2.ZERO,Vector2.ZERO],TerrainPresenter.TOP_TILE_METRES,false,colors)

## Biome of the terrace at `level` or above nearest to `point`: a smoothed
## wall can run over cells of the ground below it, whose biome is not the
## terrace's (a mountain wall took the meadow's rock).
func _terrace_biome(point: Vector2, level: int) -> String:
	var home := Vector2i(floori(point.x/CELL),floori(point.y/CELL))
	var info := cell(home)
	if _top_level(info)>=level: return str(info.get("biome","grass"))
	var found := str(info.get("biome","grass"))
	var nearest := INF
	for dy in range(-1,2):
		for dx in range(-1,2):
			var at := home+Vector2i(dx,dy)
			var other := cell(at)
			if _top_level(other)<level: continue
			var distance := ((Vector2(at)+Vector2(0.5,0.5))*CELL).distance_squared_to(point)
			if distance<nearest:
				nearest = distance
				found = str(other.get("biome","grass"))
	return found

## Highest level of a generator cell (a ramp's upper end).
static func _top_level(info: Dictionary) -> int:
	return int(info.level)+(int(info.get("rise",0)) if info.get("kind","")=="ramp" else 0)

## Share of the rock relief that shows at a wall end `p` (outward normal
## `n`) of rock at form size `scale` topped at `level`: none where the
## terrace behind breaks in rock of another form size (the columns would
## not join), none on edited ground and full from EDIT_CLEARANCE metres
## away from it, so rock never reaches into dug, raised or built columns and
## ends flat where their walls continue it. Neighbouring pieces get the same
## at a shared end.
func relief_at(p: Vector2, n: Vector2, level: int, scale: float) -> float:
	if not is_equal_approx(TerrainCliffRelief.scale_of(_terrace_biome(p-n*TERRACE_PROBE,level)),scale): return 0.0
	if not _edit_cells.has(Vector2i(floori(p.x/CELL),floori(p.y/CELL))): return 1.0
	var reach := ceili(EDIT_CLEARANCE/COLUMN)
	var home := Vector2i(floori(p.x/COLUMN),floori(p.y/COLUMN))
	var nearest := EDIT_CLEARANCE
	for dy in range(-reach,reach+1):
		for dx in range(-reach,reach+1):
			var at := home+Vector2i(dx,dy)
			if not columns.has(at) or not _changed(at): continue
			var low := Vector2(at)*COLUMN
			nearest = minf(nearest,Vector2(maxf(maxf(low.x-p.x,0.0),p.x-low.x-COLUMN),maxf(maxf(low.y-p.y,0.0),p.y-low.y-COLUMN)).length())
	return nearest/EDIT_CLEARANCE

## Memo of _changed per column.
var _changed_columns := {}

## True when an edited column differs from the natural ground: another
## height or built layers on top (flood water alone does not count).
func _changed(column: Vector2i) -> bool:
	if _changed_columns.has(column): return _changed_columns[column]
	var edit: Vector3i = columns[column]
	var changed := edit.y&STYLE_MASK!=TerrainEdits.WATER_ONLY and ((edit.y>>LAYER_SHIFT)!=0 or edit.x!=natural_column(column).x)
	_changed_columns[column] = changed
	return changed

## [[from step, to step, surface key], ...] of a wall from `bottom` to `top`
## at `mid`, bottom up: the built column on either side that reaches the
## wall's top gives its layers ("mside:<id>"). Near edits (`edited`), steps
## outside the natural wall at this place were dug (or raised without a
## material): they show what digging there yields (user 2026-09-29, "soil"):
## the biome's earth, sand or snow near the surface ("mside:<id>",
## MaterialRegistry.natural), and rock (`natural`) where that is stone.
## Every other step is `natural`.
func _wall_segments(mid: Vector2, normal: Vector2, bottom: int, top: int, natural: String, edited: bool) -> Array:
	var edit: Variant = null
	for side: float in [-0.25,0.25]:
		var probe := mid+normal*side
		var candidate: Variant = columns.get(Vector2i(floori(probe.x/COLUMN),floori(probe.y/COLUMN)))
		if candidate!=null and (candidate as Vector3i).x>=top and ((candidate as Vector3i).y>>LAYER_SHIFT)!=0: edit = candidate
	if edit==null and not edited: return [[bottom,top,natural]]
	var low := int(_natural(mid+normal*NATURAL_PROBE).level)
	var high := int(_natural(mid-normal*NATURAL_PROBE).level)
	var biome := _terrace_biome(mid-normal*TERRACE_PROBE,high)
	var result := []
	for step in range(bottom+1,top+1):
		var key := natural if edit==null else _step_key(edit,step,natural)
		if key==natural and edited and (step<=low or step>high):
			var material := MaterialRegistry.natural(biome,high,step)
			if material!="stone": key = "mside:"+material
		if not result.is_empty() and result[-1][2]==key: result[-1][1] = step
		else: result.append([step-1,step,key])
	return result

## Outward normal where a threshold field crosses a triangle edge ([i, t]:
## from corner i toward the next): minus the field gradients at both corners
## (`gradients`, per corner), blended. Both triangles of an edge get the
## same, so rock walls meet without cracks; `fallback` if it vanishes.
static func _edge_normal(gradients: Array, edge: Array, fallback: Vector2) -> Vector2:
	var i: int = edge[0]
	var gradient := (gradients[i] as Vector2).lerp(gradients[(i+1)%gradients.size()],float(edge[1]))
	return -gradient.normalized() if gradient.length_squared()>EPSILON*EPSILON else fallback

## Gradient of threshold field `level` at a sample (central differences).
func _gradient(sample: Dictionary, level: int) -> Vector2:
	var point: Vector2 = sample.point
	var index := Vector2i(roundi(point.x*FINE/CELL),roundi(point.y*FINE/CELL))
	return Vector2(_g(_sample(index+Vector2i(1,0)),level)-_g(_sample(index-Vector2i(1,0)),level),
		_g(_sample(index+Vector2i(0,1)),level)-_g(_sample(index-Vector2i(0,1)),level))

## Surface key of the step (step-1..step) of an edited column.
static func _step_key(edit: Vector3i, step: int, natural: String) -> String:
	var packed := edit.y>>LAYER_SHIFT
	var first := packed&MATERIAL_MASK
	var first_count := (packed>>COUNT_SHIFT)&255
	var second := (packed>>SECOND_SHIFT)&MATERIAL_MASK
	var second_count := (packed>>SECOND_COUNT_SHIFT)&255
	if step>edit.x: return natural
	if first>0 and step>edit.x-first_count: return "mside:"+MaterialRegistry.id_of(first)
	if second>0 and step>edit.x-first_count-second_count: return "mside:"+MaterialRegistry.id_of(second)
	return natural

## Top material key of a band at `level` around `point`, or "" (biome look).
func _top_key(point: Vector2, level: int) -> String:
	var edit: Variant = columns.get(Vector2i(floori(point.x/COLUMN),floori(point.y/COLUMN)))
	if edit==null: return ""
	var column: Vector3i = edit
	var first := (column.y>>LAYER_SHIFT)&MATERIAL_MASK
	if column.x!=level: return ""
	if first>0: return "mtop:"+MaterialRegistry.id_of(first)
	# Dug below the natural surface: the ground there is the biome's own
	# material at that depth (earth under grass, stone further down), never
	# the grass top again (user 2026-09-28).
	var home := Vector2i(floori(point.x/COLUMN),floori(point.y/COLUMN))
	var natural := natural_column(home).x
	if level>=natural: return ""
	var biome := str(cell(Vector2i(floori(point.x/CELL),floori(point.y/CELL))).get("biome","grass"))
	return "mtop:"+MaterialRegistry.natural(biome,natural,level)

## Contour smoothing can leave a thin intermediate ledge at the foot (or lip)
## of a cliff; each of its walls alone is a climbable step. Probe the real
## ground a little way out on both sides: a total drop of CLIFF_LEVELS across
## that span makes every wall in it a railed cliff wall.
func _cliff_across(mid: Vector2, normal: Vector2) -> bool:
	var low := int(_evaluate(mid+normal*LEDGE_PROBE).level)
	var high := int(_evaluate(mid-normal*LEDGE_PROBE).level)
	return high-low>=CLIFF_LEVELS

static func _shade(level: int) -> float:
	var band := floori(float(level)/TerracedWorldGenerator.BAND_STEPS)
	return 0.1-0.025*float(clampi(band,0,4))

## Flat or sloped top polygon (convex, fan) on the blended top material;
## UV2.x carries level+LEVEL_BIAS+1 (always positive, also below 0 m) so the
## shader blends only biomes of this level.
## `bed`: flooded ground; UV2.x turns negative so the top shader draws the
## lake bed instead of the cell's biome.
func _top_polygon(points: Array, level: int, rims: Array = [], feet: Array = [], bed: bool = false) -> void:
	var tone := Color.WHITE.darkened(_shade(level))
	var key := "top:blend"
	if not bed and not columns.is_empty():
		var centre := Vector2.ZERO
		for point: Vector3 in points: centre += Vector2(point.x,point.z)
		var built := _top_key(centre/points.size(),level)
		if not built.is_empty(): key = built
	for i in range(1,points.size()-1):
		var tri := [points[0],points[i],points[i+1]]
		var uv2s := []
		var colors := []
		for k: int in [0,i,i+1]:
			uv2s.append(Vector2((float(level+TerrainPresenter.LEVEL_BIAS)+1.0)*(-1.0 if bed else 1.0),float(rims[k]) if not rims.is_empty() else FAR))
			var shaded := tone
			shaded.a = float(feet[k]) if not feet.is_empty() else 1.0
			colors.append(shaded)
		_emit_full(key,tri,Vector3.UP,tone,[],uv2s,TerrainPresenter.TOP_TILE_METRES,true,colors)
		_piece.floor.append_array(PackedVector3Array(tri))

func _water_polygon(kind: String, points: Array, distances: Array) -> void:
	for i in range(1,points.size()-1):
		var order := [0,i,i+1]
		var tri := [points[0],points[i],points[i+1]]
		var extra := []
		for k: int in order: extra.append(Vector2(0.0,float(distances[k])))
		_emit_full(kind,tri,Vector3.UP,Color.WHITE,[],extra,TerrainPresenter.TOP_TILE_METRES)

## One triangle with per-vertex UV, UV2 and colours (TerrainCliffRelief).
func emit_triangle(key: String, tri: Array, normal: Vector3, uvs: Array, uv2s: Array, colors: Array) -> void:
	_emit_full(key,tri,normal,Color.WHITE,uvs,uv2s,TerrainPresenter.TOP_TILE_METRES,false,colors)

func _emit(key: String, tri: Array, normal: Vector3, color: Color, uv2: Vector2, tile: float, geometric: bool) -> void:
	var extra := [uv2,uv2,uv2]
	_emit_full(key,tri,normal,color,[],extra,tile,geometric)

## Appends one triangle, wound front-facing along its normal.
func _emit_full(key: String, tri: Array, normal: Vector3, color: Color, uvs: Array, uv2s: Array, tile: float, geometric: bool = false, colors: Array = []) -> void:
	var n := normal
	if geometric:
		n = (tri[2]-tri[0]).cross(tri[1]-tri[0]).normalized()
		if n.dot(Vector3.UP)<0.0: n = -n
	var order := [0,1,2]
	var winding: Vector3 = (tri[2]-tri[0]).cross(tri[1]-tri[0])
	if winding.dot(n)<0.0: order = [0,2,1]
	var surfaces: Dictionary = _piece.surfaces
	if not surfaces.has(key):
		surfaces[key] = {"vertices":PackedVector3Array(),"normals":PackedVector3Array(),"colors":PackedColorArray(),
			"uvs":PackedVector2Array(),"uv2s":PackedVector2Array()}
	var target: Dictionary = surfaces[key]
	for i: int in order:
		var point: Vector3 = tri[i]
		target.vertices.append(point)
		target.normals.append(n)
		target.colors.append(colors[i] if not colors.is_empty() else color)
		target.uvs.append(uvs[i] if not uvs.is_empty() else Vector2(point.x,point.z)/tile)
		target.uv2s.append(uv2s[i])
