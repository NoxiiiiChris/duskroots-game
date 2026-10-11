class_name TerrainContourField
extends RefCounted
## The smoothed terrace, lake and edit fields TerrainContourMesher contours
## (split out of the mesher, A4.7 2026-09-29): the generator cells around a
## chunk, the 0.25 m sample grid with its per-sample threshold fields, and
## the CSG of the player's edit columns into them (see the mesher's class
## comment). One instance per mesher; its caches make it single-threaded per
## job. Pure data: safe on worker threads.

## The sample slots read here (TerrainSample).
const S_POINT := TerrainSample.POINT
const S_WEIGHTS := TerrainSample.WEIGHTS
const S_LEVELS := TerrainSample.LEVELS
const S_TOTAL := TerrainSample.TOTAL
const S_SHIFT := TerrainSample.SHIFT
const S_WATER := TerrainSample.WATER
const S_ICE := TerrainSample.ICE
const S_LAKE := TerrainSample.LAKE
const S_FROST := TerrainSample.FROST
const S_WATER_LEVEL := TerrainSample.WATER_LEVEL
const S_G := TerrainSample.G
const S_EDITED := TerrainSample.EDITED
const S_FLOOD := TerrainSample.FLOOD
const S_FLOOD_LEVEL := TerrainSample.FLOOD_LEVEL
const S_LEVEL := TerrainSample.LEVEL
const S_THRESHOLDS := TerrainSample.THRESHOLDS
const S_FLAGS := TerrainSample.FLAGS
const S_FLOWS := TerrainSample.FLOWS
const S_TABLE := TerrainSample.TABLE
const S_WIN_HEIGHTS := TerrainSample.WIN_HEIGHTS
const S_WIN_STYLES := TerrainSample.WIN_STYLES
const S_OWNER := TerrainSample.OWNER
const S_BANK := TerrainSample.BANK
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
## Hood flags of a cell: lake water, ice, a stream's bed.
const FLAG_WATER := 1
const FLAG_ICE := 2
const FLAG_BED := 4
## Two stream cells within this share of each other's reach tie for a
## sample (bed_owner: the higher bed takes it).
const OWNER_TIE := 0.0001
## Round bed steps (user 2026-10-07): a stream cell reaches a sample along
## its flow, its lip bowed downstream by up to ROUND_STEP metres on the
## flow's line, easing to none ROUND_REACH metres off it, where the lip
## meets the bank square (no thin tongue of one bed along the bank of the
## other; bed_owner).
const ROUND_STEP := 2.0
const ROUND_REACH := 1.6
## Toward a bank the bow eases out, gone where open ground higher than the
## bed weighs this share of a sample: the lip meets the bank straight (a
## bowed lip ran into the bank at a slant and its fall landed on the bank).
const ROUND_BANK := 0.4
## bed_owner without an owning cell (its memo: TerrainSample.OWNER, BANK).
const NO_OWNER := -1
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
## "No water level" of a sample (water_level, flood_level), and its lake
## and flood fields (water, ice, lake, flood) with none round it.
const NO_LEVEL := -999
const NO_FIELD := -1.0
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
## The 5x5 cells around a home cell, shared by all its samples: [levels,
## flags (FLAG_WATER, FLAG_ICE, FLAG_BED), lake level within one cell or
## NO_LEVEL, sorted distinct levels, whether a stream bed lies among them,
## the lake cells' frost margins (TerracedWorldGenerator.Field.frost), the
## stream cells' flows (TerrainContourStream.flow; ZERO elsewhere), whether
## a lake cell (water or ice) lies among them].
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
	return cells.get(Vector2i(clampi(at.x,_low.x,_high.x),clampi(at.y,_low.y,_high.y)),{"level":0,"kind":"ground","biome":"grass"})

func sample_at(index: Vector2i) -> Array:
	if _samples.has(index): return _samples[index]
	var sample := evaluate(Vector2(index)*(CELL/FINE))
	_samples[index] = sample
	return sample

## Smoothed terrace/lake fields at any world point, edits included (uncached).
func evaluate(point: Vector2) -> Array:
	var sample := natural_at(point)
	if edited_cells.has(Vector2i(floori(point.x/CELL),floori(point.y/CELL))): _compose(sample)
	return sample

## The level evaluate(point) lies on, without its sample where no edit and
## no stream bed reaches the point (TerrainContourWalls.cliff_across reads
## two such points for every wall): the same sums in the same order as
## natural_at and g. The fields of rising thresholds only fall there (a
## threshold's cells are among the lower one's, summed in one order), so the
## first one below zero ends the search.
func level_of(point: Vector2) -> int:
	var home := Vector2i(floori(point.x/CELL),floori(point.y/CELL))
	if edited_cells.has(home): return int(evaluate(point)[S_LEVEL])
	var hood := _hood(home)
	if hood[4]: return int(natural_at(point)[S_LEVEL])
	var levels: PackedFloat32Array = hood[0]
	var weights := _natural_table(point-Vector2(home)*CELL)
	var total := 0.0
	for weight: float in weights: total += weight
	var shift := noise.get_noise_2dv(point)*NOISE_AMP
	var sorted: Array = hood[3]
	var level := int(sorted[0])
	for t: int in sorted:
		var above := 0.0
		for i in range(levels.size()):
			if levels[i]>=float(t)-EPSILON: above += weights[i]
		if above/total+shift-0.5<0.0: break
		level = t
	return level

## True when an edited column differs from the natural ground: another
## height or built layers on top (flood water alone does not count).
func changed(column: Vector2i) -> bool:
	if _changed.has(column): return _changed[column]
	var edit: Vector3i = columns[column]
	var differs := edit.y&STYLE_MASK!=TerrainEdits.WATER_ONLY and ((edit.y>>TerrainContourMesher.LAYER_SHIFT)!=0 or edit.x!=natural_column(column).x)
	_changed[column] = differs
	return differs

## Natural level and water level at a column centre: Vector2i(level, water
## level or NO_WATER). A lake column reports its bed and the water over it
## (A4.8: real beds); the ground below the water's level near the lake holds
## it, as the mesh draws it (TerrainContourWater.wet).
func natural_column(column: Vector2i) -> Vector2i:
	var sample := natural_at((Vector2(column)+Vector2(0.5,0.5))*COLUMN)
	var wet := float(sample[S_LAKE])+TerrainContourWater.LAKE_REACH>=0.0 and int(sample[S_LEVEL])<int(sample[S_WATER_LEVEL])
	return Vector2i(int(sample[S_LEVEL]),int(sample[S_WATER_LEVEL]) if wet else NO_WATER)

## Natural fields only.
func natural_at(point: Vector2) -> Array:
	var home := Vector2i(floori(point.x/CELL),floori(point.y/CELL))
	var hood := _hood(home)
	var levels: PackedFloat32Array = hood[0]
	var flags: PackedByteArray = hood[1]
	var weights := _natural_table(point-Vector2(home)*CELL)
	var frosts: PackedFloat32Array = hood[5]
	var water := 0.0
	var ice := 0.0
	var frost := 0.0
	var total := 0.0
	for index in range(weights.size()):
		var weight: float = weights[index]
		total += weight
		var flag := flags[index]
		if flag & FLAG_WATER: water += weight
		elif flag & FLAG_ICE: ice += weight
		else: continue
		frost += weight*frosts[index]
	var shift := noise.get_noise_2dv(point)*NOISE_AMP
	var wet := water_noise.get_noise_2dv(point)*NOISE_AMP if water>0.0 or ice>0.0 else 0.0
	# The lake cells' fields: open water, ice, and both together (one lake,
	# part of it frozen: its shore is the whole lake's, and its ice ends
	# where the lake cells' frost margin, weighed like the fields, turns
	# negative: a smooth line between the cells).
	var sample := TerrainSample.create()
	sample[S_POINT] = point
	sample[S_WEIGHTS] = weights
	sample[S_LEVELS] = levels
	sample[S_TOTAL] = total
	sample[S_SHIFT] = shift
	sample[S_WATER] = water/total+wet-0.5 if water>0.0 else NO_FIELD
	sample[S_ICE] = ice/total+wet-0.5 if ice>0.0 else NO_FIELD
	sample[S_LAKE] = (water+ice)/total+wet-0.5 if water>0.0 or ice>0.0 else NO_FIELD
	sample[S_FROST] = frost/(water+ice) if water>0.0 or ice>0.0 else 0.0
	sample[S_WATER_LEVEL] = hood[2]
	sample[S_G] = {}
	sample[S_EDITED] = false
	sample[S_FLOOD] = NO_FIELD
	sample[S_FLOOD_LEVEL] = NO_LEVEL
	if hood[4]:
		sample[S_FLAGS] = flags
		sample[S_FLOWS] = hood[6]
	_levels_sorted(sample,hood[3])
	return sample

## Whether a lake cell lies among the 5x5 cells round `home`: only then a
## sample there holds a lake field (natural_at).
func lake_near(home: Vector2i) -> bool:
	return _hood(home)[7]

func _hood(home: Vector2i) -> Array:
	if _hoods.has(home): return _hoods[home]
	var levels := PackedFloat32Array()
	var flags := PackedByteArray()
	var frosts := PackedFloat32Array()
	var flows := PackedVector2Array()
	var water_level := NO_LEVEL
	var distinct := {}
	var beds := false
	var lakes := false
	for dy in range(-REACH,REACH+1):
		for dx in range(-REACH,REACH+1):
			var info := cell(home+Vector2i(dx,dy))
			levels.append(float(info.level))
			var kind := str(info.get("kind",""))
			var flag := FLAG_WATER if kind in WATER_KINDS else (FLAG_ICE if kind=="ice" else 0)
			if flag!=0: lakes = true
			distinct[int(info.level)] = true
			if flag!=0 and absi(dx)<=1 and absi(dy)<=1: water_level = maxi(water_level,int(info.get("water",info.level)))
			var flow := Vector2.ZERO
			if info.has("stream"):
				flag |= FLAG_BED
				beds = true
				flow = TerrainContourStream.flow(info)
			flags.append(flag)
			flows.append(flow)
			frosts.append(float(info.get("frost",0.0)))
	var sorted := distinct.keys()
	sorted.sort()
	var hood := [levels,flags,water_level,sorted,beds,frosts,flows,lakes]
	_hoods[home] = hood
	return hood

func _levels(sample: Array, distinct: Dictionary) -> void:
	var sorted := distinct.keys()
	sorted.sort()
	_levels_sorted(sample,sorted)

func _levels_sorted(sample: Array, sorted: Array) -> void:
	sample[S_LEVEL] = int(sorted[0])
	for t: int in sorted:
		if g(sample,t)>=0.0: sample[S_LEVEL] = t
	sample[S_THRESHOLDS] = sorted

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
func _compose(sample: Array) -> void:
	var point: Vector2 = sample[S_POINT]
	var home := Vector2i(floori(point.x/COLUMN),floori(point.y/COLUMN))
	var window := _edit_window(home)
	if window.is_empty(): return
	var table := _window_table(point-Vector2(home)*COLUMN)
	var flooded: PackedByteArray = window[3]
	sample[S_TABLE] = table
	sample[S_WIN_HEIGHTS] = window[0]
	sample[S_WIN_STYLES] = window[1]
	sample[S_EDITED] = window[2]
	if not flooded.is_empty():
		sample[S_FLOOD] = _set_field(table,flooded,1)
		sample[S_FLOOD_LEVEL] = window[4]
	sample[S_G] = {}
	var distinct := {}
	for t: int in window[5]: distinct[t] = true
	for t: int in sample[S_THRESHOLDS]: distinct[t] = true
	_levels(sample,distinct)

func _edit_window(home: Vector2i) -> Array:
	if _edit_windows.has(home): return _edit_windows[home]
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

## Stream beds are not smoothed into each other: a sample near a stream
## belongs to the bed of the stream cell that reaches it best (_reach; two
## cells within OWNER_TIE of each other: the higher one). The stream cells count
## toward a threshold only up to that bed's level, only where they hold the
## sample against the open ground below the threshold, and never on a bank
## (a sample the open ground above its bed holds on its own). So the lip of
## a cascade is the blunt line between its two beds for every step of the
## fall at once, a bank's wall runs as one line through the end of a lip,
## and no thin ledge of a bed runs on along the walls of the next one or
## along the outside of its bank (user 2026-10-01: water crept along them
## and its falls wrapped round the corners of the lip). A lip read from a
## warped point (tried 2026-10-02) left wedges of the upper bed where it ran
## into its bank. Since 2026-10-07 (user: round, slanted steps) a cell
## reaches along its own flow (_reach): the lip between two cells of one
## course runs across the flow, bowed downstream, also where the course
## runs at a slant over the cell grid; only a higher bed reaches past the
## nearest cell so (a lower one bowing into a higher bed left a lone
## sample of the higher one standing in the lower).
## Returns the owning cell's index in the sample's 5x5 cells, memoised on
## the sample with whether the sample lies on a bank; NO_OWNER without one.
func bed_owner(sample: Array) -> int:
	var cached: Variant = sample[S_OWNER]
	if cached!=null: return cached
	var owner := NO_OWNER
	var flags: Variant = sample[S_FLAGS]
	if flags!=null:
		var levels: PackedFloat32Array = sample[S_LEVELS]
		var flows: PackedVector2Array = sample[S_FLOWS]
		var bed_flags: PackedByteArray = flags
		var point: Vector2 = sample[S_POINT]
		var phase := point-Vector2(floorf(point.x/CELL),floorf(point.y/CELL))*CELL
		# The nearest stream cell first; then a higher bed may reach past it
		# with its round lip (never a lower one into a higher bed).
		var weights: PackedFloat32Array = sample[S_WEIGHTS]
		for bowed: bool in [false,true]:
			var floor_level := levels[owner] if bowed else 0.0
			var nearest := INF
			var chosen := owner
			for i in range(levels.size()):
				if not bed_flags[i]&FLAG_BED: continue
				var offset := phase-(Vector2(i%(REACH*2+1)-REACH,i/(REACH*2+1)-REACH)+Vector2(0.5,0.5))*CELL
				var bow := 0.0
				if bowed and levels[i]>floor_level: bow = 1.0-clampf(_ground_above(levels,weights,bed_flags,levels[i])/(ROUND_BANK*float(sample[S_TOTAL])),0.0,1.0)
				var reach := _reach(offset,flows[i],bow) if bow>0.0 else offset.length_squared()
				var tie := maxf(nearest,1.0)*OWNER_TIE if chosen!=NO_OWNER and nearest<INF else 0.0
				if nearest==INF or reach<nearest-tie or (reach<=nearest+tie and levels[i]>levels[chosen]):
					nearest = minf(nearest,reach)
					chosen = i
			owner = chosen
			if owner==NO_OWNER: break
		if owner!=NO_OWNER: sample[S_BANK] = _ground_above(levels,weights,bed_flags,levels[owner])/float(sample[S_TOTAL])+float(sample[S_SHIFT])>=0.5
	sample[S_OWNER] = owner
	return owner

## The weight of the open ground (no stream cell) above `level` round a
## sample.
static func _ground_above(levels: PackedFloat32Array, weights: PackedFloat32Array, flags: PackedByteArray, level: float) -> float:
	var above := 0.0
	for i in range(levels.size()):
		if not flags[i]&FLAG_BED and levels[i]>level+EPSILON: above += weights[i]
	return above

## How far (squared, m²) a stream cell flowing along `flow` reaches a sample
## `offset` from its centre: along the flow less the bow of its lip
## (ROUND_STEP, ROUND_REACH; `share` of it near a bank), and across it;
## without a flow the plain distance.
static func _reach(offset: Vector2, flow: Vector2, share: float = 1.0) -> float:
	if flow==Vector2.ZERO: return offset.length_squared()
	var across := flow.cross(offset)
	var bow := share*ROUND_STEP*(0.5+0.5*cos(PI*minf(absf(across)/ROUND_REACH,1.0)))
	var along := flow.dot(offset)-bow
	return along*along+across*across

## The weights of a sample with stream cells in its 5x5 cells, for
## threshold t: Vector3(open ground at t or above, stream cells, open ground
## below t).
func bed_shares(sample: Array, t: int) -> Vector3:
	var levels: PackedFloat32Array = sample[S_LEVELS]
	var weights: PackedFloat32Array = sample[S_WEIGHTS]
	var flags: PackedByteArray = sample[S_FLAGS]
	var result := Vector3.ZERO
	for i in range(levels.size()):
		if flags[i]&FLAG_BED: result.y += weights[i]
		elif levels[i]>=float(t)-EPSILON: result.x += weights[i]
		else: result.z += weights[i]
	return result

## The sample grid's square over a point: its lowest sample's index.
static func square_of(point: Vector2) -> Vector2i:
	return Vector2i(floori(point.x*FINE/CELL),floori(point.y*FINE/CELL))

## Terrace field for threshold t: smoothed [level >= t] plus noise, minus
## 0.5; near streams the stream cells count as their owning bed
## (bed_owner).
func g(sample: Array, t: int) -> float:
	var cache: Dictionary = sample[S_G]
	if cache.has(t): return cache[t]
	var above := 0.0
	var levels: PackedFloat32Array = sample[S_LEVELS]
	var weights: PackedFloat32Array = sample[S_WEIGHTS]
	var total := float(sample[S_TOTAL])
	var owner := bed_owner(sample)
	if owner==NO_OWNER:
		for i in range(levels.size()):
			if levels[i]>=float(t)-EPSILON: above += weights[i]
	else:
		# Summed apart, so the thresholds between two beds get exactly the
		# same field (one wall, no hair-thin band from rounding).
		var shares := bed_shares(sample,t)
		above = shares.x
		if levels[owner]>=float(t)-EPSILON and shares.y>=shares.z and not bool(sample[S_BANK]): above += shares.y
	var value: float = above/total+float(sample[S_SHIFT])-0.5
	if sample[S_EDITED]: value = _carve(sample,t,value)
	cache[t] = value
	return value

## The mesh's triangle over a point: [its three samples, the point's shares
## of them] (TerrainContourMesher._contour_cell's alternating diagonal).
func triangle_at(point: Vector2) -> Array:
	var step := CELL/FINE
	var low := square_of(point)
	var u := point.x/step-float(low.x)
	var v := point.y/step-float(low.y)
	var corners: Array
	var shares: Vector3
	# The mesher alternates by the sample's place in its cell: the same
	# parity, as a cell holds an even number of samples (FINE).
	if posmod(low.x+low.y,2)==0:
		if u>=v:
			corners = [low,low+Vector2i(1,0),low+Vector2i(1,1)]
			shares = Vector3(1.0-u,u-v,v)
		else:
			corners = [low,low+Vector2i(1,1),low+Vector2i(0,1)]
			shares = Vector3(1.0-v,u,v-u)
	elif u+v<=1.0:
		corners = [low,low+Vector2i(1,0),low+Vector2i(0,1)]
		shares = Vector3(1.0-u-v,u,v)
	else:
		corners = [low+Vector2i(1,0),low+Vector2i(1,1),low+Vector2i(0,1)]
		shares = Vector3(1.0-v,u+v-1.0,1.0-u)
	return [[sample_at(corners[0]),sample_at(corners[1]),sample_at(corners[2])],shares]

## The level of the terrain's top at a point as meshed: the threshold
## fields read between the three samples of the mesh's triangle there, as
## TerrainContourMesher._bands draws it. (`evaluate` reads the fields at the
## point itself: near a lip they step where the mesh runs straight on
## between two samples.)
func level_at(point: Vector2) -> int:
	var triangle := triangle_at(point)
	var a: Array = triangle[0][0]
	var b: Array = triangle[0][1]
	var c: Array = triangle[0][2]
	var shares: Vector3 = triangle[1]
	var level := mini(int(a[S_LEVEL]),mini(int(b[S_LEVEL]),int(c[S_LEVEL])))
	var high := maxi(int(a[S_LEVEL]),maxi(int(b[S_LEVEL]),int(c[S_LEVEL])))
	if level==high: return level
	var union := {}
	for sample: Array in [a,b,c]:
		for t: int in sample[S_THRESHOLDS]:
			if t>level and t<=high: union[t] = true
	var sorted := union.keys()
	sorted.sort()
	for t: int in sorted:
		if g(a,t)*shares.x+g(b,t)*shares.y+g(c,t)*shares.z>=0.0: level = t
	return level

## The wall topped at `top` in the mesh's triangle over a point, as
## TerrainContourWalls.crossing gives it ({} where threshold `top`'s field
## does not cross that triangle).
func wall_at(point: Vector2, top: int) -> Dictionary:
	var polygon := []
	for sample: Array in triangle_at(point)[0]: polygon.append([sample[S_POINT].x,sample[S_POINT].y,g(sample,top)])
	return TerrainContourWalls.crossing(polygon,2)

## CSG of the edit columns into threshold field t (see the class comment),
## one pass over the packed window.
func _carve(sample: Array, t: int, natural: float) -> float:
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
	var wobble := noise.get_noise_2dv(sample[S_POINT]*2.3)*SOFT_NOISE if present & (RAISE_SOFT|LOWER_SOFT) else 0.0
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
