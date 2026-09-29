class_name TerrainContourField
extends RefCounted
## The smoothed terrace, lake and edit fields TerrainContourMesher contours
## (split out of the mesher, A4.7 2026-09-29): the generator cells around a
## chunk, the 0.25 m sample grid with its per-sample threshold fields, and
## the CSG of the player's edit columns into them (see the mesher's class
## comment). One instance per mesher; its caches make it single-threaded per
## job. Pure data: safe on worker threads.

const CELL := TerrainContourMesher.CELL
const FINE := TerrainContourMesher.FINE
const COLUMN := TerrainContourMesher.COLUMN
const EPSILON := TerrainContourMesher.EPSILON
const FIELD_METRES := TerrainContourMesher.FIELD_METRES
const WATER_KINDS := TerrainContourMesher.WATER_KINDS
const STYLE_MASK := TerrainContourMesher.STYLE_MASK
const NO_WATER := TerrainContourMesher.NO_WATER
const HARD := TerrainContourMesher.HARD
## Natural fields: Gaussian over the 5x5 cells (sigma in cells), edge noise
## (amplitude in field units, frequency).
const SIGMA := 0.55
const REACH := 2
const NOISE_AMP := 0.13
const NOISE_FREQ := 0.45
## Edit columns (TerrainEdits): search reach around a sample (columns), soft
## kernel and field scale, edge wobble.
const EDIT_REACH := 3
const SOFT_SIGMA := 0.22
const SOFT_SCALE := 0.23
const SOFT_NOISE := 0.08
## Metres around a soft edge that follow the rounded shape (beyond: distance).
const SOFT_BLEND := 0.5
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
## Seed offset of the lake-shore noise.
const WATER_SEED := 7919
var cells: Dictionary
## Optional generator field: cells outside `cells` are fetched lazily (the
## headless natural-field queries of TerrainNaturalField).
var field: TerracedWorldGenerator.Field
## Global column (Vector2i) -> Vector3i(height, style, water) for every edit
## within reach of the cells being built.
var columns: Dictionary = {}
## 2 m cells whose samples can see an edited column.
var edited_cells := {}
var _natural_tables := {}
var _window_tables := {}
var noise: FastNoiseLite
var water_noise: FastNoiseLite
var _low := Vector2i.ZERO
var _high := Vector2i.ZERO
var _samples := {}
## Memo of changed() per column.
var _changed := {}
## The 5x5 cells around a home cell, shared by all its samples: [infos,
## levels (ramps filled per sample), flags (1 water, 2 ice, 4 ramp), lake
## level within one cell or -999, has ramps, sorted distinct levels].
var _hoods := {}

## The packed 7x7 edit window around a column, shared by the samples of that
## column: [heights, styles, any height edit, flooded (empty if none), flood
## level, edit heights], or [] without edits.
var _edit_windows := {}


static func create(source: Dictionary, seed: int, edits: Dictionary) -> TerrainContourField:
	var result := TerrainContourField.new()
	result.cells = source
	result.columns = edits
	result.noise = _noise(seed)
	result.water_noise = _noise(seed+WATER_SEED)
	result._bounds()
	result._index_edits()
	return result

## Marks the 2 m cells whose samples (or ledge probes) can see an edited
## column: the cells an edit of them rebuilds.
func _index_edits() -> void:
	edited_cells = TerrainContourMesher.reach_cells(columns.keys())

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

func sample_at(index: Vector2i) -> Dictionary:
	if _samples.has(index): return _samples[index]
	var sample := evaluate(Vector2(index)*(CELL/FINE))
	_samples[index] = sample
	return sample

## Smoothed terrace/lake fields at any world point, edits included (uncached).
func evaluate(point: Vector2) -> Dictionary:
	var sample := natural_at(point)
	if edited_cells.has(Vector2i(floori(point.x/CELL),floori(point.y/CELL))): _compose(sample)
	return sample

## True when an edited column differs from the natural ground: another
## height or built layers on top (flood water alone does not count).
func changed(column: Vector2i) -> bool:
	if _changed.has(column): return _changed[column]
	var edit: Vector3i = columns[column]
	var differs := edit.y&STYLE_MASK!=TerrainEdits.WATER_ONLY and ((edit.y>>TerrainContourMesher.LAYER_SHIFT)!=0 or edit.x!=natural_column(column).x)
	_changed[column] = differs
	return differs

## Natural level and water level at a column centre: Vector2i(level, water
## level or NO_WATER). Lake columns report their surface level as both.
func natural_column(column: Vector2i) -> Vector2i:
	var sample := natural_at((Vector2(column)+Vector2(0.5,0.5))*COLUMN)
	var wet := maxf(float(sample.water),float(sample.ice))>=0.0
	return Vector2i(int(sample.level),int(sample.water_level) if wet else NO_WATER)

## Natural fields only.
func natural_at(point: Vector2) -> Dictionary:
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
		if g(sample,t)>=0.0: sample.level = t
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
func g(sample: Dictionary, t: int) -> float:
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
