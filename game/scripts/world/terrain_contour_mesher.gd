class_name TerrainContourMesher
extends RefCounted
## Natural terrace and shore outlines for one chunk (2026-09-23).
##
## The generator's data stays a 2 m cell grid (levels in 0.25 m steps,
## lakes). Presentation and collision no longer follow the cell squares:
##   * For every terrace level t the cell indicator [level >= t] is smoothed
##     with a Gaussian over the 5x5 neighbourhood and shifted by world-seeded
##     fBm noise; the terrace edge is where that field crosses 0.5. The same
##     is done for lake water and ice. Nested levels share one noise, so the
##     outlines of stacked levels never cross.
##   * The fields are sampled on a 0.25 m grid and contoured per triangle
##     (marching triangles): flat tops per level band, vertical walls along
##     the zero lines, and water surfaces over the ground below their level
##     (lakes have real, stepped beds since A4.8).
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
## the rock flattens toward edited columns (TerrainContourWalls.relief_at).
##
## Split by responsibility (2026-09-29): TerrainContourField samples the
## fields and composes the edits, TerrainContourWalls builds walls and their
## collision, TerrainContourWater lakes, ice and flood water; this class
## builds the cells, bands and tops and holds the emitted pieces.

## The sample slots read here (TerrainSample).
const S_POINT := TerrainSample.POINT
const S_FLOOD_LEVEL := TerrainSample.FLOOD_LEVEL
const S_LEVEL := TerrainSample.LEVEL
const S_THRESHOLDS := TerrainSample.THRESHOLDS
const CELL := 2.0
const STEP := 0.25
const FINE := 8
const CLIFF_LEVELS := 6
const WATER_SURFACE := 0.02
const WATER_KINDS := ["water_shallow","water_deep"]
const EPSILON := 0.0001
## The terrace field rises about 1 per 2.2 m across an edge: field -> metres.
const FIELD_METRES := 2.2
## Edge readability (2026-09-24): top faces carry the distance to their own
## drop edge (UV2.y, outline + lip of built tops) and to the foot of the
## next wall up that rises a real edge's height (COLOR.a, contact shade),
## both in metres; "no edge" is FAR.
const FAR := 9.0
const WALL_FOOT_SHADE := 0.3
## Edit column size (TerrainEdits); SOFT/HARD are the style codes.
const COLUMN := 0.5
## Edit columns along a 2 m cell.
const CELL_COLUMNS := 4
## Corners of a triangle.
const TRIANGLE := 3
## "No threshold above" (_flat_triangle, _bands).
const NO_ABOVE := 2147483647
## Steps a drop needs to count as a real edge (0.5 m): outline, lip and
## contact shade (_real_above, terrain_top.gdshader).
const REAL_STEPS := 2
const SOFT := 0
const HARD := 1
const NO_WATER := -32768
## Window style field: bits 0-1 style, above them the packed layers: top
## material (6 bits), its step count (8), the material below (6), its count
## (8) — 30 bits (A4 widened the material index from 4 to 6 bits).
const STYLE_MASK := 3
const LAYER_SHIFT := 2
const MATERIAL_MASK := 63
const COUNT_SHIFT := 6
const SECOND_SHIFT := 14
const SECOND_COUNT_SHIFT := 20
## The fields of this build.
var fields: TerrainContourField
## The piece (one 2 m cell's output) being emitted, and all built pieces.
var piece: Dictionary = {}
var pieces := {}
var cx := 0
var cy := 0
## The natural cliff rock of this build (TerrainCliffRelief), memoized.
var rock: TerrainCliffRock
## Cells on or beside a stream (TerrainContourStream.zone): their beds get
## water; `wet`: the cell being built is one of them.
var stream_zone := {}
## Cells on or beside a stream bed at lake level (the lake fills it,
## TerrainContourWater.wet).
var lake_zone := {}
var wet := false
## Whether no triangle of the cell being built can draw lake, ice or flood
## water (_waterless).
var waterless := false
## The water model of the edits (TerrainWater.window): column -> Vector4i of
## the courses' water, and the generator stream cells whose water is gone;
## the cells round the courses (TerrainContourStream.flow_zone: their water
## follows the samples, so these cells are always contoured).
var flows := {}
var dry := {}
var flow_zone := {}
## The cells where the model's water may run out as a film
## (TerrainContourStream.film_zone).
var film_zone := {}
## A course's column as a stream cell (fine_info).
var _fine := {}
## The corner samples of the marching triangle being emitted (empty in a
## uniform cell): TerrainContourStream.band_bed reads them.
var band_corners: Array = []

## `cells`: Vector2i -> generator cell dictionary covering this chunk plus at
## least one ring (three for exact seams). `edits`: see `columns` (with the
## water model's pools merged in as flood water, TerrainWater.merge_pools).
## `only`: cells to (re)build; empty builds the whole chunk. `water`:
## TerrainWater.window (courses and dry stream cells). Returns the merged
## surfaces (per material key: vertex arrays) and floor/step/wall collision
## faces of the built cells, plus `pieces` (cell -> the same, per cell).
static func mesh(source: Dictionary, chunk_x: int, chunk_y: int, seed: int, edits: Dictionary = {}, only: Array = [], water: Dictionary = {}) -> Dictionary:
	var mesher := create(source,seed,edits,water)
	mesher.cx = chunk_x
	mesher.cy = chunk_y
	mesher._build(only)
	var merged := merge(mesher.pieces)
	merged["pieces"] = mesher.pieces
	return merged

static func create(source: Dictionary, seed: int, edits: Dictionary = {}, water: Dictionary = {}) -> TerrainContourMesher:
	var mesher := TerrainContourMesher.new()
	mesher.fields = TerrainContourField.create(source,seed,edits)
	mesher.rock = TerrainCliffRock.new(seed)
	mesher.flows = water.get("columns",{})
	mesher.dry = water.get("dry",{})
	mesher.stream_zone = TerrainContourStream.zone(source)
	mesher.flow_zone = TerrainContourStream.flow_zone(mesher.flows)
	mesher.film_zone = TerrainContourStream.film_zone(mesher.flow_zone,mesher.dry)
	mesher.stream_zone.merge(mesher.flow_zone)
	mesher.lake_zone = TerrainContourStream.zone(source,true)
	return mesher

## A course's column as a stream cell (TerrainContourStream._course),
## memoised: its cell's biome, its flow, its liquid.
func fine_info(column: Vector2i, value: Vector4i) -> Dictionary:
	var cached: Variant = _fine.get(column)
	if cached!=null: return cached
	var cell := TerrainWater.cell_of(column)
	var info := {"x":cell.x,"y":cell.y,"level":value.x,"kind":"ground","biome":str(fields.cell(cell).get("biome","grass")),"stream":1,
		"in":{},"out":{},"flow":TerrainWater.direction(value)}
	if value.z&TerrainWater.FLAG_LAVA: info["lava"] = true
	_fine[column] = info
	return info

## Concatenates per-cell pieces in a fixed (row-major) cell order.
static func merge(source: Dictionary) -> Dictionary:
	var keys := source.keys()
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y<b.y or (a.y==b.y and a.x<b.x))
	var result := {"surfaces":{},"floor":PackedVector3Array(),"steps":PackedVector3Array(),"walls":PackedVector3Array(),
		"rails":TerrainContourWalls.rail_sets()}
	for at: Vector2i in keys:
		var part: Dictionary = source[at]
		for faces: String in ["floor","steps","walls"]: result[faces].append_array(part[faces])
		for held in range(CliffRails.SETS):
			var rails: PackedVector3Array = result.rails[held]
			rails.append_array(part.rails[held])
			result.rails[held] = rails
		for key: String in part.surfaces:
			var from: Dictionary = part.surfaces[key]
			if not result.surfaces.has(key):
				result.surfaces[key] = {"vertices":PackedVector3Array(),"normals":PackedVector3Array(),"colors":PackedColorArray(),
					"uvs":PackedVector2Array(),"uv2s":PackedVector2Array()}
			var into: Dictionary = result.surfaces[key]
			for array: String in ["vertices","normals","colors","uvs","uv2s"]: into[array].append_array(from[array])
	return result

## Cells an edit of `changed` columns can alter (for dirty rebuilds).
static func reach_cells(changed: Array) -> Dictionary:
	var result := {}
	for column: Vector2i in changed: mark_around(result,Vector2i(floori(column.x/float(CELL_COLUMNS)),floori(column.y/float(CELL_COLUMNS))))
	return result

## Marks a cell and its eight neighbours in `cells` (cell -> true).
static func mark_around(cells: Dictionary, cell: Vector2i) -> void:
	for dy in range(-1,2):
		for dx in range(-1,2): cells[cell+Vector2i(dx,dy)] = true

func _build(only: Array = []) -> void:
	for y in range(cy,cy+8):
		for x in range(cx,cx+8):
			var at := Vector2i(x,y)
			if not only.is_empty() and not only.has(at): continue
			piece = {"surfaces":{},"floor":PackedVector3Array(),"steps":PackedVector3Array(),"walls":PackedVector3Array(),
				"rails":TerrainContourWalls.rail_sets(),"falls":[]}
			pieces[at] = piece
			wet = stream_zone.has(at)
			band_corners = []
			var info := fields.cell(at)
			if flow_zone.has(at): _contour_cell(at)
			elif fields.edited_cells.has(at):
				if not _flat_interior(at,info): _contour_cell(at)
			elif not _uniform(at,info):
				_contour_cell(at)

## Whether a cell kind is a lake's water or ice.
static func lake_kind(kind: String) -> bool:
	return kind in WATER_KINDS or kind=="ice"

## Cells whose whole 5x5 neighbourhood is flat ground on one level (or one
## lake on one level) need no contouring: one quad, exact and cheap.
func _uniform(at: Vector2i, info: Dictionary) -> bool:
	var kind := str(info.get("kind",""))
	var lake := lake_kind(kind)
	for dy in range(-TerrainContourField.REACH,TerrainContourField.REACH+1):
		for dx in range(-TerrainContourField.REACH,TerrainContourField.REACH+1):
			var other := fields.cell(at+Vector2i(dx,dy))
			var other_kind := str(other.get("kind",""))
			if int(other.level)!=int(info.level): return false
			var other_lake := lake_kind(other_kind)
			if other_lake!=lake: return false
			if lake and (other_kind=="ice")!=(kind=="ice"): return false
	var y := float(info.level)*STEP
	var corners := [Vector2(at)*CELL,Vector2(at+Vector2i(1,0))*CELL,Vector2(at+Vector2i(1,1))*CELL,Vector2(at+Vector2i(0,1))*CELL]
	var top := []
	for corner: Vector2 in corners: top.append(Vector3(corner.x,y,corner.y))
	_top_polygon(top,int(info.level))
	if lake:
		var surface := float(info.get("water",info.level))*STEP+WATER_SURFACE
		var water := []
		for corner: Vector2 in corners: water.append(Vector3(corner.x,surface,corner.y))
		TerrainContourWater.polygon(self,"ice" if kind=="ice" else "water",water,[CELL,CELL,CELL,CELL])
	return true

## Cells deep inside an edit: every column any of its samples can see is set
## to one height, dry, with no natural water nearby. The contour result there
## is exactly flat at that height (the edit CSG wins every threshold), so one
## fan is emitted without sampling. Its rim keeps the 0.25 m vertices of the
## neighbouring contour cells (no T-junctions).
func _flat_interior(at: Vector2i, info: Dictionary) -> bool:
	var low := at*CELL_COLUMNS-Vector2i(TerrainContourField.EDIT_REACH,TerrainContourField.EDIT_REACH)
	var height := TerrainContourField.NONE
	for y in range(low.y,low.y+CELL_COLUMNS+TerrainContourField.EDIT_REACH*2+1):
		for x in range(low.x,low.x+CELL_COLUMNS+TerrainContourField.EDIT_REACH*2+1):
			var edit: Variant = fields.columns.get(Vector2i(x,y))
			if edit==null: return false
			var column: Vector3i = edit
			if column.y&STYLE_MASK==TerrainEdits.WATER_ONLY or (column.z!=NO_WATER and column.z>column.x): return false
			if height==TerrainContourField.NONE: height = column.x
			elif column.x!=height: return false
	# One fan needs one top material over the cell's own columns.
	var top := -1
	for y in range(at.y*CELL_COLUMNS,at.y*CELL_COLUMNS+CELL_COLUMNS):
		for x in range(at.x*CELL_COLUMNS,at.x*CELL_COLUMNS+CELL_COLUMNS):
			var packed: int = (fields.columns[Vector2i(x,y)] as Vector3i).y>>LAYER_SHIFT
			if top<0: top = packed&MATERIAL_MASK
			elif packed&MATERIAL_MASK!=top: return false
	for dy in range(-TerrainContourField.REACH,TerrainContourField.REACH+1):
		for dx in range(-TerrainContourField.REACH,TerrainContourField.REACH+1):
			var kind := str(fields.cell(at+Vector2i(dx,dy)).get("kind",""))
			if lake_kind(kind): return false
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

## Whether no sample of the cell `at` holds a lake or flood field: its
## samples lie in the cell and the three after it, and none of those has a
## lake cell among its 5x5 cells, lies in the lake zone (a stream bed the
## lake fills, TerrainContourWater._channel) or sees an edit. Then
## TerrainContourWater.lake returns before it draws for every triangle.
func _waterless(at: Vector2i) -> bool:
	for corner: Vector2i in TerrainContourStream.SQUARE:
		var home := at+corner
		if lake_zone.has(home) or fields.edited_cells.has(home) or fields.lake_near(home): return false
	return true

func _contour_cell(at: Vector2i) -> void:
	waterless = _waterless(at)
	var base := at*FINE
	for j in range(FINE):
		for i in range(FINE):
			var a := fields.sample_at(base+Vector2i(i,j))
			var b := fields.sample_at(base+Vector2i(i+1,j))
			var c := fields.sample_at(base+Vector2i(i+1,j+1))
			var d := fields.sample_at(base+Vector2i(i,j+1))
			# Alternate the diagonal so contours do not lean one way
			# (TerrainContourField.triangle_at reads the same triangles).
			if (i+j)%2==0:
				_triangle([a,b,c])
				_triangle([a,c,d])
			else:
				_triangle([a,b,d])
				_triangle([b,c,d])

func _triangle(corners: Array) -> void:
	band_corners = corners
	if not _flat_triangle(corners[0],corners[1],corners[2]): _bands(corners)
	if waterless: return
	var lava := _lava_flood(corners)
	TerrainContourWater.lake(self,corners,"water",not lava)
	TerrainContourWater.lake(self,corners,"ice")
	if lava: TerrainContourWater.lava_pool(self,corners)

## Whether the flood water at a triangle is a pool of lava (TerrainWater): a
## lava pool's column under or beside its middle.
func _lava_flood(corners: Array) -> bool:
	if flows.is_empty(): return false
	var flooded := false
	for sample: Array in corners: flooded = flooded or int(sample[S_FLOOD_LEVEL])!=TerrainContourField.NO_LEVEL
	if not flooded: return false
	var middle: Vector2 = (corners[0][S_POINT]+corners[1][S_POINT]+corners[2][S_POINT])/3.0
	var home := Vector2i(floori(middle.x/COLUMN),floori(middle.y/COLUMN))
	for dy in range(-1,2):
		for dx in range(-1,2):
			var value: Variant = flows.get(home+Vector2i(dx,dy))
			if value!=null and (value as Vector4i).z&TerrainWater.FLAG_POOL: return (value as Vector4i).z&TerrainWater.FLAG_LAVA!=0
	return false

## The common case of _bands without its arrays (2026-09-29, the mesher's
## allocations kept it from scaling over worker threads): all three corners
## on one level, so one top triangle and no wall. Returns false for anything
## else (then _bands); the output is the same either way.
func _flat_triangle(a: Array, b: Array, c: Array) -> bool:
	var level := int(a[S_LEVEL])
	if int(b[S_LEVEL])!=level or int(c[S_LEVEL])!=level: return false
	# Ground a pool of flood water may cover is split along its shore (_bands).
	if level<=maxi(maxi(int(a[S_FLOOD_LEVEL]),int(b[S_FLOOD_LEVEL])),int(c[S_FLOOD_LEVEL])): return false
	var above := _real_above(level,mini(mini(_above(a,level),_above(b,level)),_above(c,level)))
	var y := float(level)*STEP
	var ga := fields.g(a,above) if above<NO_ABOVE else -FAR
	var gb := fields.g(b,above) if above<NO_ABOVE else -FAR
	var gc := fields.g(c,above) if above<NO_ABOVE else -FAR
	var rims := Vector3(_rim(fields.g(a,level)),_rim(fields.g(b,level)),_rim(fields.g(c,level)))
	var feet := Vector3(_foot(ga),_foot(gb),_foot(gc))
	var reals := Vector3(_rim(fields.g(a,level-1)),_rim(fields.g(b,level-1)),_rim(fields.g(c,level-1)))
	_top_triangle(Vector3(a[S_POINT].x,y,a[S_POINT].y),Vector3(b[S_POINT].x,y,b[S_POINT].y),Vector3(c[S_POINT].x,y,c[S_POINT].y),level,rims,feet,reals)
	return true

## A top's distance to an edge (m) from the field of the level that ends
## there: its own (the drop edge) or the one below (a real edge, TerrainBare).
static func _rim(field: float) -> float:
	return clampf(field*FIELD_METRES,0.0,FAR)

## Contact shade share toward the foot of the next wall up.
static func _foot(field: float) -> float:
	return clampf(-field*FIELD_METRES,0.0,1.0)

## The threshold whose field gives a top at `level` its contact shade, for
## the next threshold `above` it: a wall of a single step casts none (user
## 2026-10-07: only real edges, 0.5 m or more, draw their lines), so the
## field one step higher, which meets the same wall only where it rises on.
static func _real_above(level: int, above: int) -> int:
	return maxi(above,level+REAL_STEPS) if above<NO_ABOVE else above

## A sample's lowest threshold above `level`, or NO_ABOVE.
static func _above(sample: Array, level: int) -> int:
	for t: int in sample[S_THRESHOLDS]:
		if t>level: return t
	return NO_ABOVE

## Marching triangles over the nested level fields: one flat band per level,
## a wall on every zero line between bands.
func _bands(corners: Array) -> void:
	var low := 999
	var high := -999
	var union := {}
	for sample: Array in corners:
		low = mini(low,int(sample[S_LEVEL]))
		high = maxi(high,int(sample[S_LEVEL]))
		for t: int in sample[S_THRESHOLDS]: union[t] = true
	var levels := [low]
	var sorted := union.keys()
	sorted.sort()
	# Thresholds may be negative (edits down to TerrainEdits.MIN_HEIGHT): NO_ABOVE marks none.
	var above := NO_ABOVE
	for t: int in sorted:
		if t>low and t<=high: levels.append(t)
		if t>high and above==NO_ABOVE: above = t
	# Vertex = [x, z, g(levels[1]), g(levels[2]), ..., g(low), g(above),
	# flood water, g(levels[0]-1), g(levels[1]-1), ..., then each band's
	# contact-shade field (_real_above)]. g(low)/g(above) only feed the edge
	# distances of the lowest/highest band, g(level-1) each band's distance
	# to a real edge (a drop of two steps or more).
	var own_low := 1+levels.size()
	var own_above := own_low+1
	var reals := own_above+2
	var shades := reals+levels.size()
	var flood_level := TerrainContourField.NO_LEVEL
	for sample: Array in corners: flood_level = maxi(flood_level,int(sample[S_FLOOD_LEVEL]))
	var polygon := []
	for sample: Array in corners:
		var vertex := [sample[S_POINT].x,sample[S_POINT].y]
		for k in range(1,levels.size()): vertex.append(fields.g(sample,levels[k]))
		vertex.append(fields.g(sample,low))
		vertex.append(fields.g(sample,above) if above!=NO_ABOVE else -FAR)
		vertex.append(TerrainContourWater.flood_wet(self,sample))
		for level: int in levels: vertex.append(fields.g(sample,level-1))
		for band in range(levels.size()):
			var shade_at := _real_above(int(levels[band]),int(levels[band+1]) if band<levels.size()-1 else above)
			vertex.append(fields.g(sample,shade_at) if shade_at!=NO_ABOVE else -FAR)
		polygon.append(vertex)
	# [field index, bottom, top] of the wall on every band boundary.
	var walls := []
	for band in range(levels.size()):
		var part := polygon
		if band>0: part = clip(part,1+band,true)
		if band<levels.size()-1: part = clip(part,2+band,false)
		if part.size()>=3:
			var y := float(levels[band])*STEP
			var fields_at := Vector3i(1+band if band>0 else own_low,shades+band,reals+band)
			# Ground under flood water takes the lake-bed look: the part the
			# flood water covers (at the lake level itself, the beach a trench
			# cuts through, the mouth shows no sand bar; lower ground beside a
			# pool stays dry ground, and a stream on it keeps its water).
			if int(levels[band])<=flood_level:
				for covered: bool in [true,false]:
					_band_top(clip(part,own_above+1,covered),y,fields_at,int(levels[band]),covered)
			else:
				_band_top(part,y,fields_at,int(levels[band]),false)
		if band>0: walls.append([1+band,float(levels[band-1]),float(levels[band])])
	TerrainContourWalls.build(self,polygon,walls,float(low),corners)

## The top of one band polygon of _bands at height `y`: `at` holds the
## vertex indices of its own edge field, the next field up and its real-edge
## field; `bed` draws the lake bed (flooded).
func _band_top(part: Array, y: float, at: Vector3i, level: int, bed: bool) -> void:
	if part.size()<3: return
	var points := []
	var rims := []
	var feet := []
	var reals := []
	for vertex: Array in part:
		points.append(Vector3(vertex[0],y,vertex[1]))
		rims.append(_rim(float(vertex[at.x])))
		feet.append(_foot(float(vertex[at.y])))
		reals.append(_rim(float(vertex[at.z])))
	_top_polygon(points,level,rims,feet,bed,reals)

## Sutherland-Hodgman clip of a convex polygon against value[index] >= 0
## (keep_positive) or < 0; every vertex field is interpolated linearly.
static func clip(polygon: Array, index: int, keep_positive: bool) -> Array:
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

## Top material key of a band at `level` around `point`, or "" (biome look).
func _top_key(point: Vector2, level: int) -> String:
	var edit: Variant = fields.columns.get(Vector2i(floori(point.x/COLUMN),floori(point.y/COLUMN)))
	if edit==null: return ""
	var column: Vector3i = edit
	var first := (column.y>>LAYER_SHIFT)&MATERIAL_MASK
	if column.x!=level: return ""
	if first>0: return "mtop:"+MaterialRegistry.id_of(first)
	# Dug below the natural surface: the ground there is the biome's own
	# material at that depth (earth under grass, stone further down), never
	# the grass top again (user 2026-09-28).
	var home := Vector2i(floori(point.x/COLUMN),floori(point.y/COLUMN))
	var natural := fields.natural_column(home).x
	if level>=natural: return ""
	var biome := str(fields.cell(Vector2i(floori(point.x/CELL),floori(point.y/CELL))).get("biome","grass"))
	return "mtop:"+MaterialRegistry.natural(biome,natural,level)

static func shade(level: int) -> float:
	var band := floori(float(level)/TerracedWorldGenerator.BAND_STEPS)
	return 0.1-0.025*float(clampi(band,0,4))

## Flat or sloped top polygon (convex, fan) on the blended top material;
## UV2.x carries level+LEVEL_BIAS+1 (always positive, also below 0 m) so the
## shader blends only biomes of this level.
## `bed`: flooded ground; UV2.x turns negative so the top shader draws the
## lake bed instead of the cell's biome. UV.x: distance to a real edge
## (`reals`, TerrainBare's eroded band; FAR without).
func _top_polygon(points: Array, level: int, rims: Array = [], feet: Array = [], bed: bool = false, reals: Array = []) -> void:
	var tone := Color.WHITE.darkened(shade(level))
	var key := "top:blend"
	if not bed and not fields.columns.is_empty():
		var centre := Vector2.ZERO
		for point: Vector3 in points: centre += Vector2(point.x,point.z)
		key = _top_surface(centre/points.size(),level)
	var u := _top_u(level,bed)
	var shaded := not feet.is_empty()
	for i in range(1,points.size()-1):
		var p0: Vector3 = points[0]
		var p1: Vector3 = points[i]
		var p2: Vector3 = points[i+1]
		var contact := Vector3(feet[0],feet[i],feet[i+1]) if shaded else Vector3(FAR,FAR,FAR)
		_emit_top(key,tone,u,p0,p1,p2,Vector3(rims[0],rims[i],rims[i+1]) if not rims.is_empty() else Vector3(FAR,FAR,FAR),
			contact if shaded else Vector3.ONE,Vector3(reals[0],reals[i],reals[i+1]) if not reals.is_empty() else Vector3(FAR,FAR,FAR))
		if wet and not bed: TerrainContourStream.water(self,p0,p1,p2,level,contact)

## Top surface key at a band's centre: a material look or the blended top.
func _top_surface(centre: Vector2, level: int) -> String:
	var built := _top_key(centre,level)
	return built if not built.is_empty() else "top:blend"

## UV2.x of a top at `level` (see _top_polygon).
static func _top_u(level: int, bed: bool) -> float:
	return (float(level+TerrainPresenter.LEVEL_BIAS)+1.0)*(-1.0 if bed else 1.0)

## One top triangle of _flat_triangle: never flooded ground. `rims`, `feet`
## and `reals` per corner.
func _top_triangle(p0: Vector3, p1: Vector3, p2: Vector3, level: int, rims: Vector3, feet: Vector3, reals: Vector3) -> void:
	var key := "top:blend"
	if not fields.columns.is_empty():
		var centre := Vector2.ZERO
		centre += Vector2(p0.x,p0.z)
		centre += Vector2(p1.x,p1.z)
		centre += Vector2(p2.x,p2.z)
		key = _top_surface(centre/TRIANGLE,level)
	_emit_top(key,Color.WHITE.darkened(shade(level)),_top_u(level,false),p0,p1,p2,rims,feet,reals)
	if wet: TerrainContourStream.water(self,p0,p1,p2,level,feet)

## One top triangle straight into the piece's packed arrays (no Arrays a
## triangle), wound front-facing along its geometric normal as emit_full
## winds it, and into the floor's collision faces as given. `u`: UV2.x
## (_top_u); `rims` (UV2.y), `shades` (COLOR.a) and `reals` (UV.x) per
## corner.
func _emit_top(key: String, tone: Color, u: float, p0: Vector3, p1: Vector3, p2: Vector3, rims: Vector3, shades: Vector3, reals: Vector3) -> void:
	var winding := (p2-p0).cross(p1-p0)
	var n := winding.normalized()
	if n.dot(Vector3.UP)<0.0: n = -n
	var target := _surface(key)
	var vertices: PackedVector3Array = target.vertices
	var normals: PackedVector3Array = target.normals
	var colors: PackedColorArray = target.colors
	var uvs: PackedVector2Array = target.uvs
	var uv2s: PackedVector2Array = target.uv2s
	var c0 := tone
	c0.a = shades.x
	var c1 := tone
	c1.a = shades.y
	var c2 := tone
	c2.a = shades.z
	var tile := TerrainPresenter.TOP_TILE_METRES
	vertices.append(p0)
	uvs.append(Vector2(reals.x,p0.z/tile))
	uv2s.append(Vector2(u,rims.x))
	colors.append(c0)
	if winding.dot(n)<0.0:
		vertices.append(p2)
		uvs.append(Vector2(reals.z,p2.z/tile))
		uv2s.append(Vector2(u,rims.z))
		colors.append(c2)
		vertices.append(p1)
		uvs.append(Vector2(reals.y,p1.z/tile))
		uv2s.append(Vector2(u,rims.y))
		colors.append(c1)
	else:
		vertices.append(p1)
		uvs.append(Vector2(reals.y,p1.z/tile))
		uv2s.append(Vector2(u,rims.y))
		colors.append(c1)
		vertices.append(p2)
		uvs.append(Vector2(reals.z,p2.z/tile))
		uv2s.append(Vector2(u,rims.z))
		colors.append(c2)
	normals.append(n)
	normals.append(n)
	normals.append(n)
	var faces: PackedVector3Array = piece.floor
	faces.append(p0)
	faces.append(p1)
	faces.append(p2)

## The piece's vertex arrays of surface `key` (created on first use).
func _surface(key: String) -> Dictionary:
	var surfaces: Dictionary = piece.surfaces
	if not surfaces.has(key):
		surfaces[key] = {"vertices":PackedVector3Array(),"normals":PackedVector3Array(),"colors":PackedColorArray(),
			"uvs":PackedVector2Array(),"uv2s":PackedVector2Array()}
	return surfaces[key]

## One triangle with per-vertex UV, UV2 and colours (TerrainCliffRelief).
func emit_triangle(key: String, tri: Array, normal: Vector3, uvs: Array, uv2s: Array, colors: Array) -> void:
	emit_full(key,tri,normal,Color.WHITE,uvs,uv2s,TerrainPresenter.TOP_TILE_METRES,false,colors)

func _emit(key: String, tri: Array, normal: Vector3, color: Color, uv2: Vector2, tile: float, geometric: bool) -> void:
	var extra := [uv2,uv2,uv2]
	emit_full(key,tri,normal,color,[],extra,tile,geometric)

## Appends one triangle, wound front-facing along its normal (the flat path
## repeats this in _top_triangle).
func emit_full(key: String, tri: Array, normal: Vector3, color: Color, uvs: Array, uv2s: Array, tile: float, geometric: bool = false, colors: Array = []) -> void:
	var n := normal
	var winding: Vector3 = (tri[2]-tri[0]).cross(tri[1]-tri[0])
	if geometric:
		n = winding.normalized()
		if n.dot(Vector3.UP)<0.0: n = -n
	var flipped := winding.dot(n)<0.0
	var target := _surface(key)
	var to_vertices: PackedVector3Array = target.vertices
	var to_normals: PackedVector3Array = target.normals
	var to_colors: PackedColorArray = target.colors
	var to_uvs: PackedVector2Array = target.uvs
	var to_uv2s: PackedVector2Array = target.uv2s
	var tinted := not colors.is_empty()
	var mapped := not uvs.is_empty()
	for corner in range(TRIANGLE):
		var i := corner if corner==0 or not flipped else TRIANGLE-corner
		var point: Vector3 = tri[i]
		to_vertices.append(point)
		to_normals.append(n)
		to_colors.append(colors[i] if tinted else color)
		to_uvs.append(uvs[i] if mapped else Vector2(point.x,point.z)/tile)
		to_uv2s.append(uv2s[i])
