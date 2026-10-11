class_name TerrainContourEdits
extends RefCounted
## The player's edit columns in TerrainContourField's samples (split out of
## the field, 2026-10-11): the packed 7x7 window of columns round a sample,
## its soft weights and box distances, and their CSG into every threshold
## field (see TerrainContourMesher's class comment). Static helpers on a
## field; pure data.

const CENTRE := TerrainContourField.CENTRE
const COLUMN := TerrainContourField.COLUMN
const EDIT_REACH := TerrainContourField.EDIT_REACH
const EPSILON := TerrainContourField.EPSILON
const FIELD_METRES := TerrainContourField.FIELD_METRES
const HARD := TerrainContourField.HARD
const LOWER_HARD := TerrainContourField.LOWER_HARD
const LOWER_SOFT := TerrainContourField.LOWER_SOFT
const NONE := TerrainContourField.NONE
const NO_LEVEL := TerrainContourField.NO_LEVEL
const NO_WATER := TerrainContourField.NO_WATER
const RAISE_HARD := TerrainContourField.RAISE_HARD
const RAISE_SOFT := TerrainContourField.RAISE_SOFT
const SOFT_BLEND := TerrainContourField.SOFT_BLEND
const SOFT_NOISE := TerrainContourField.SOFT_NOISE
const SOFT_SCALE := TerrainContourField.SOFT_SCALE
const SOFT_SIGMA := TerrainContourField.SOFT_SIGMA
const STYLE_MASK := TerrainContourField.STYLE_MASK
const TABLE_LIMIT := TerrainContourField.TABLE_LIMIT
const WINDOW := TerrainContourField.WINDOW
## The sample slots read here (TerrainSample).
const S_EDITED := TerrainSample.EDITED
const S_FLOOD := TerrainSample.FLOOD
const S_FLOOD_LEVEL := TerrainSample.FLOOD_LEVEL
const S_G := TerrainSample.G
const S_POINT := TerrainSample.POINT
const S_TABLE := TerrainSample.TABLE
const S_THRESHOLDS := TerrainSample.THRESHOLDS
const S_WIN_HEIGHTS := TerrainSample.WIN_HEIGHTS
const S_WIN_STYLES := TerrainSample.WIN_STYLES

## Soft weights, box distances and the touching columns of the 7x7 edit
## window around a point, by the point's offset inside its column:
## [weights, distances, weight total, touching window indices].
static func window_table(f: TerrainContourField, phase: Vector2) -> Array:
	var key := Vector2i(roundi(phase.x*1024.0),roundi(phase.y*1024.0))
	if f.window_tables.has(key): return f.window_tables[key]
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
	if f.window_tables.size()<TABLE_LIMIT: f.window_tables[key] = table
	return table

## Adds the edit columns within EDIT_REACH to a natural sample: packed window
## heights/styles for the threshold fields, their heights as thresholds, and
## flooded water.
static func compose(f: TerrainContourField, sample: Array) -> void:
	var point: Vector2 = sample[S_POINT]
	var home := Vector2i(floori(point.x/COLUMN),floori(point.y/COLUMN))
	var window := edit_window(f,home)
	if window.is_empty(): return
	var table := window_table(f,point-Vector2(home)*COLUMN)
	var flooded: PackedByteArray = window[3]
	sample[S_TABLE] = table
	sample[S_WIN_HEIGHTS] = window[0]
	sample[S_WIN_STYLES] = window[1]
	sample[S_EDITED] = window[2]
	if not flooded.is_empty():
		sample[S_FLOOD] = set_field(table,flooded,1)
		sample[S_FLOOD_LEVEL] = window[4]
	sample[S_G] = {}
	var distinct := {}
	for t: int in window[5]: distinct[t] = true
	for t: int in sample[S_THRESHOLDS]: distinct[t] = true
	f.set_levels(sample,distinct)

static func edit_window(f: TerrainContourField, home: Vector2i) -> Array:
	if f.edit_windows.has(home): return f.edit_windows[home]
	var heights := PackedInt32Array()
	heights.resize(WINDOW*WINDOW)
	heights.fill(NONE)
	var styles := PackedByteArray()
	styles.resize(WINDOW*WINDOW)
	var flooded := PackedByteArray()
	var flood_level := NO_LEVEL
	var any := false
	var distinct := {}
	var index := 0
	for dy in range(-EDIT_REACH,EDIT_REACH+1):
		for dx in range(-EDIT_REACH,EDIT_REACH+1):
			var column := home+Vector2i(dx,dy)
			if f.columns.has(column):
				var edit: Vector3i = f.columns[column]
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
	f.edit_windows[home] = window
	return window

## CSG of the edit columns into threshold field t (see the class comment),
## one pass over the packed window.
static func carve(f: TerrainContourField, sample: Array, t: int, natural: float) -> float:
	var heights: PackedInt32Array = sample[S_WIN_HEIGHTS]
	var styles: PackedByteArray = sample[S_WIN_STYLES]
	var table: Array = sample[S_TABLE]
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
	var wobble := f.noise.get_noise_2dv(sample[S_POINT]*2.3)*SOFT_NOISE if present & (RAISE_SOFT|LOWER_SOFT) else 0.0
	if present & RAISE_SOFT:
		var soft := soft_field(table,bits,RAISE_SOFT,raised/total+wobble)
		# A rounded edge never reaches into an edited column that is lower
		# (no leftover bits after a cut in the other style).
		if present & (LOWER_SOFT|LOWER_HARD): soft = minf(soft,-set_field(table,bits,LOWER_SOFT|LOWER_HARD))
		value = maxf(value,soft)
	if present & RAISE_HARD: value = maxf(value,set_field(table,bits,RAISE_HARD))
	if present & LOWER_SOFT:
		var soft := soft_field(table,bits,LOWER_SOFT,lowered/total+wobble)
		if present & (RAISE_SOFT|RAISE_HARD): soft = minf(soft,-set_field(table,bits,RAISE_SOFT|RAISE_HARD))
		value = minf(value,-soft)
	if present & LOWER_HARD: value = minf(value,-set_field(table,bits,LOWER_HARD))
	return value

## Soft column set: the rounded Gaussian share near its edge, the true box
## distance further away (so edge and foot shading measure real metres).
static func soft_field(table: Array, bits: PackedByteArray, mask: int, share: float) -> float:
	var box := set_field(table,bits,mask)
	var rounded := (share-0.5)*SOFT_SCALE
	var near := clampf(1.0-absf(box)*FIELD_METRES/SOFT_BLEND,0.0,1.0)
	return lerpf(box,rounded,near)

## Signed distance (field units) to the union of window columns whose bit
## matches `mask`: positive inside, exactly 0 on its boundary (column edges
## lie on sample lines, so hard walls fall on them), negative outside.
static func set_field(table: Array, bits: PackedByteArray, mask: int) -> float:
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
