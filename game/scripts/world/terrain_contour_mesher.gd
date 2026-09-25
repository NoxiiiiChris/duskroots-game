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
const SOFT := 0
const HARD := 1
const NO_WATER := -32768

var cells: Dictionary
## Optional generator field: cells outside `cells` are fetched lazily (the
## headless natural-field queries of TerrainNaturalField).
var field: TerracedWorldGenerator.Field
## Global column (Vector2i) -> Vector3i(height, style, water) for every edit
## within reach of the cells being built.
var columns: Dictionary = {}
var _edit_cells := {}
var _piece: Dictionary = {}
var pieces := {}
var cx := 0
var cy := 0
var noise: FastNoiseLite
var water_noise: FastNoiseLite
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
	var weights := PackedFloat32Array()
	var levels := PackedFloat32Array()
	var water := 0.0
	var ice := 0.0
	var total := 0.0
	var water_level := -999
	var ramp_height := NAN
	for dy in range(-REACH,REACH+1):
		for dx in range(-REACH,REACH+1):
			var at := home+Vector2i(dx,dy)
			var info := cell(at)
			var centre := (Vector2(at)+Vector2(0.5,0.5))*CELL
			var distance := (point-centre).length()/CELL
			var weight := exp(-distance*distance/(2.0*SIGMA*SIGMA))
			weights.append(weight)
			levels.append(_effective(at,info,point))
			total += weight
			var kind := str(info.get("kind",""))
			if kind in WATER_KINDS: water += weight
			if kind=="ice": ice += weight
			if (kind in WATER_KINDS or kind=="ice") and absi(dx)<=1 and absi(dy)<=1:
				water_level = maxi(water_level,int(info.level))
			# Inside a ramp cell (edges inclusive) the ramp surface is exact.
			if kind=="ramp" and is_nan(ramp_height):
				var local := (point-Vector2(at)*CELL)/CELL
				if local.x>=-EPSILON and local.y>=-EPSILON and local.x<=1.0+EPSILON and local.y<=1.0+EPSILON:
					ramp_height = ramp_level(info,at,point)
	var shift := noise.get_noise_2dv(point)*NOISE_AMP
	var wet := water_noise.get_noise_2dv(point)*NOISE_AMP
	var sample := {"point":point,"weights":weights,"levels":levels,"total":total,"shift":shift,
		"water":water/total+wet-0.5 if water>0.0 else -1.0,"ice":ice/total+wet-0.5 if ice>0.0 else -1.0,
		"water_level":water_level,"ramp":ramp_height,"g":{},"edits":[],"flood":-1.0,"flood_level":-999}
	var distinct := {}
	for value: float in levels: distinct[floori(value+EPSILON)] = true
	_levels(sample,distinct)
	return sample

func _levels(sample: Dictionary, distinct: Dictionary) -> void:
	var sorted := distinct.keys()
	sorted.sort()
	sample.level = int(sorted[0])
	for t: int in sorted:
		if _g(sample,t)>=0.0: sample.level = t
	sample.thresholds = sorted

## Adds the edit columns within EDIT_REACH to a natural sample: their soft
## weights, their heights as thresholds, and flooded water.
func _compose(sample: Dictionary) -> void:
	var point: Vector2 = sample.point
	var home := Vector2i(floori(point.x/COLUMN),floori(point.y/COLUMN))
	var found := []
	var flooded := {}
	var soft_total := 0.0
	var flood_level := -999
	for dy in range(-EDIT_REACH,EDIT_REACH+1):
		for dx in range(-EDIT_REACH,EDIT_REACH+1):
			var column := home+Vector2i(dx,dy)
			var centre := (Vector2(column)+Vector2(0.5,0.5))*COLUMN
			var weight := exp(-(point-centre).length_squared()/(2.0*SOFT_SIGMA*SOFT_SIGMA))
			soft_total += weight
			if not columns.has(column): continue
			var edit: Vector3i = columns[column]
			# Style 2 (TerrainEdits.WATER_ONLY): flood water on natural ground.
			if edit.y!=2: found.append({"column":column,"h":edit.x,"style":edit.y,"w":weight})
			if edit.z!=NO_WATER and edit.z>edit.x:
				flooded[column] = true
				flood_level = maxi(flood_level,edit.z)
	if found.is_empty() and flooded.is_empty(): return
	sample.edits = found
	sample.soft_total = soft_total
	if not flooded.is_empty():
		sample.flood = _box_field(point,flooded)
		sample.flood_level = flood_level
	sample.g = {}
	var distinct := {}
	for t: int in sample.thresholds: distinct[t] = true
	for edit: Dictionary in found: distinct[int(edit.h)] = true
	_levels(sample,distinct)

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
	var edits: Array = sample.edits
	if not edits.is_empty(): value = _carve(sample,t,value)
	cache[t] = value
	return value

## CSG of the edit columns into threshold field t (see the class comment).
func _carve(sample: Dictionary, t: int, natural: float) -> float:
	var point: Vector2 = sample.point
	var raise_soft := 0.0
	var lower_soft := 0.0
	var raise_soft_set := {}
	var lower_soft_set := {}
	var raise_hard := {}
	var lower_hard := {}
	for edit: Dictionary in sample.edits:
		var raised: bool = int(edit.h)>=t
		if int(edit.style)==HARD:
			if raised: raise_hard[edit.column] = true
			else: lower_hard[edit.column] = true
		elif raised:
			raise_soft += float(edit.w)
			raise_soft_set[edit.column] = true
		else:
			lower_soft += float(edit.w)
			lower_soft_set[edit.column] = true
	var value := natural
	var wobble := noise.get_noise_2dv(point*2.3)*SOFT_NOISE
	if not raise_soft_set.is_empty(): value = maxf(value,_soft_field(point,raise_soft_set,raise_soft/float(sample.soft_total)+wobble))
	if not raise_hard.is_empty(): value = maxf(value,_box_field(point,raise_hard))
	if not lower_soft_set.is_empty(): value = minf(value,-_soft_field(point,lower_soft_set,lower_soft/float(sample.soft_total)+wobble))
	if not lower_hard.is_empty(): value = minf(value,-_box_field(point,lower_hard))
	return value

## Soft column set: the rounded Gaussian share near its edge, the true box
## distance further away (so edge and foot shading measure real metres).
func _soft_field(point: Vector2, set: Dictionary, share: float) -> float:
	var box := _box_field(point,set)
	var rounded := (share-0.5)*SOFT_SCALE
	var near := clampf(1.0-absf(box)*FIELD_METRES/SOFT_BLEND,0.0,1.0)
	return lerpf(box,rounded,near)

## Signed distance (field units) to the union of column squares in `set`:
## positive inside, exactly 0 on its boundary (column edges lie on sample
## lines, so hard walls fall on them), negative outside.
func _box_field(point: Vector2, set: Dictionary) -> float:
	var home := Vector2i(floori(point.x/COLUMN),floori(point.y/COLUMN))
	var touching := 0
	var inside := 0
	for dy in range(-1,1):
		for dx in range(-1,1):
			var column := home+Vector2i(dx,dy)
			var local := point-Vector2(column)*COLUMN
			if local.x>=-EPSILON and local.y>=-EPSILON and local.x<=COLUMN+EPSILON and local.y<=COLUMN+EPSILON:
				touching += 1
				if set.has(column): inside += 1
	var interior: bool = set.has(home) and inside==touching
	if not interior and inside>0: return 0.0
	var best := COLUMN*EDIT_REACH
	for dy in range(-EDIT_REACH,EDIT_REACH+1):
		for dx in range(-EDIT_REACH,EDIT_REACH+1):
			var column := home+Vector2i(dx,dy)
			if set.has(column)==interior: continue
			var low := Vector2(column)*COLUMN
			var q := Vector2(maxf(maxf(low.x-point.x,0.0),point.x-low.x-COLUMN),maxf(maxf(low.y-point.y,0.0),point.y-low.y-COLUMN))
			best = minf(best,q.length())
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
				_contour_cell(at)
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
		if not (sample.edits as Array).is_empty(): edited = true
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
		polygon.append(vertex)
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
			# Ground under flood water takes the lake-bed look.
			_top_polygon(points,int(levels[band]),rims,feet,int(levels[band])<flood_level)
		if band>0: _wall(polygon,2+band,float(levels[band-1]),float(levels[band]),float(low))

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
	for sample: Dictionary in corners: polygon.append([sample.point.x,sample.point.y,_wet(sample,key)])
	var piece := _clip(polygon,2,true)
	if piece.size()<3: return
	var y := float(level)*STEP+WATER_SURFACE
	var points := []
	var distances := []
	for vertex: Array in piece:
		points.append(Vector3(vertex[0],y,vertex[1]))
		# The field rises ~1 per 2.2 m across a shore: a cheap distance estimate.
		distances.append(clampf(float(vertex[2])*2.2,0.0,CELL))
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

## Vertical wall along the zero line of field `index` inside the triangle,
## from `bottom` to `top` (levels). Cliffs (>= CLIFF_LEVELS) get rails.
## `ground`: lowest level in this triangle. A cliff is judged by the whole
## drop from there, so a thin ledge inside a cliff never makes it climbable.
func _wall(polygon: Array, index: int, bottom: float, top: float, ground: float = -INF) -> void:
	var crossing := []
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
	if crossing.size()!=2 or crossing[0].distance_to(crossing[1])<0.001: return
	var along: Vector2 = crossing[1]-crossing[0]
	var normal := Vector2(-along.y,along.x).normalized()
	var mid: Vector2 = (crossing[0]+crossing[1])*0.5
	# Face the low side; the high side is where the field is positive.
	var positives := 0
	for vertex: Array in polygon:
		if float(vertex[index])>=0.0: positives += 1
	if positives>0 and normal.dot(high_side/positives-mid)>0.0: normal = -normal
	var y0 := bottom*STEP
	var y1 := top*STEP
	var p0: Vector2 = crossing[0]
	var p1: Vector2 = crossing[1]
	var quad := [Vector3(p0.x,y1,p0.y),Vector3(p1.x,y1,p1.y),Vector3(p1.x,y0,p1.y),Vector3(p0.x,y0,p0.y)]
	# Texture and tint of the terrace above (sampled just behind the wall).
	var above := mid-normal*0.3
	var info := cell(Vector2i(floori(above.x/CELL),floori(above.y/CELL)))
	var surface := TerrainPresenter._surface(str(info.get("biome","grass")))
	var key := "side:"+TerrainPresenter._side_set(str(surface[0]))
	var facing := Vector3(normal.x,0.0,normal.y)
	var tone: Color = surface[1].darkened(0.08)
	var by_x := absf(along.x)>=absf(along.y)
	# Walls darken toward their foot so wall and ground faces separate.
	var foot_tone := tone.darkened(WALL_FOOT_SHADE)
	for tri: Array in [[quad[0],quad[1],quad[2]],[quad[0],quad[2],quad[3]]]:
		var uvs := []
		var colors := []
		for point: Vector3 in tri:
			uvs.append(Vector2((point.x if by_x else point.z)/CELL,(y1-point.y)/CELL))
			colors.append(tone if absf(point.y-y1)<0.001 else foot_tone)
		_emit_full(key,tri,facing,tone,uvs,[Vector2.ZERO,Vector2.ZERO,Vector2.ZERO],TerrainPresenter.TOP_TILE_METRES,false,colors)
	var faces := PackedVector3Array([quad[3],quad[0],quad[1],quad[3],quad[1],quad[2]])
	if top-minf(bottom,ground)>=CLIFF_LEVELS or _cliff_across(mid,normal):
		var rail := [quad[0]+Vector3.UP*RAIL,quad[1]+Vector3.UP*RAIL]
		_piece.walls.append_array(PackedVector3Array([quad[3],rail[0],rail[1],quad[3],rail[1],quad[2]]))
	else:
		_piece.steps.append_array(faces)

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
	for i in range(1,points.size()-1):
		var tri := [points[0],points[i],points[i+1]]
		var uv2s := []
		var colors := []
		for k: int in [0,i,i+1]:
			uv2s.append(Vector2((float(level+TerrainPresenter.LEVEL_BIAS)+1.0)*(-1.0 if bed else 1.0),float(rims[k]) if not rims.is_empty() else FAR))
			var shaded := tone
			shaded.a = float(feet[k]) if not feet.is_empty() else 1.0
			colors.append(shaded)
		_emit_full("top:blend",tri,Vector3.UP,tone,[],uv2s,TerrainPresenter.TOP_TILE_METRES,true,colors)
		_piece.floor.append_array(PackedVector3Array(tri))

func _water_polygon(kind: String, points: Array, distances: Array) -> void:
	for i in range(1,points.size()-1):
		var order := [0,i,i+1]
		var tri := [points[0],points[i],points[i+1]]
		var extra := []
		for k: int in order: extra.append(Vector2(0.0,float(distances[k])))
		_emit_full(kind,tri,Vector3.UP,Color.WHITE,[],extra,TerrainPresenter.TOP_TILE_METRES)

func _emit(key: String, tri: Array, normal: Vector3, color: Color, uv2: Vector2, tile: float, geometric: bool) -> void:
	var extra := [uv2,uv2,uv2]
	_emit_full(key,tri,normal,color,[],extra,tile,geometric)

func _emit_uv(key: String, tri: Array, normal: Vector3, color: Color, uvs: Array) -> void:
	_emit_full(key,tri,normal,color,uvs,[Vector2.ZERO,Vector2.ZERO,Vector2.ZERO],TerrainPresenter.TOP_TILE_METRES)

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
