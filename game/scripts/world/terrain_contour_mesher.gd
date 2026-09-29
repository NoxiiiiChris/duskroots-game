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
## the rock flattens toward edited columns (TerrainContourWalls.relief_at).
##
## Split by responsibility (2026-09-29): TerrainContourField samples the
## fields and composes the edits, TerrainContourWalls builds walls and their
## collision, TerrainContourWater lakes, ice and flood water; this class
## builds the cells, bands, tops and ramps and holds the emitted pieces.

const CELL := 2.0
const STEP := 0.25
const FINE := 8
const CLIFF_LEVELS := 6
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
## Edit column size (TerrainEdits); SOFT/HARD are the style codes.
const COLUMN := 0.5
## Edit columns along a 2 m cell.
const CELL_COLUMNS := 4
## Corners of a triangle.
const TRIANGLE := 3
## "No threshold above" (_flat_triangle, _bands).
const NO_ABOVE := 2147483647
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
var wet := false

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
	mesher.fields = TerrainContourField.create(source,seed,edits)
	mesher.rock = TerrainCliffRock.new(seed)
	mesher.stream_zone = TerrainContourStream.zone(source)
	return mesher

## Concatenates per-cell pieces in a fixed (row-major) cell order.
static func merge(source: Dictionary) -> Dictionary:
	var keys := source.keys()
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y<b.y or (a.y==b.y and a.x<b.x))
	var result := {"surfaces":{},"floor":PackedVector3Array(),"steps":PackedVector3Array(),"walls":PackedVector3Array()}
	for at: Vector2i in keys:
		var part: Dictionary = source[at]
		for faces: String in ["floor","steps","walls"]: result[faces].append_array(part[faces])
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
	for column: Vector2i in changed:
		var home := Vector2i(floori(column.x/float(CELL_COLUMNS)),floori(column.y/float(CELL_COLUMNS)))
		for dy in range(-1,2):
			for dx in range(-1,2):
				result[home+Vector2i(dx,dy)] = true
	return result

func _build(only: Array = []) -> void:
	for y in range(cy,cy+8):
		for x in range(cx,cx+8):
			var at := Vector2i(x,y)
			if not only.is_empty() and not only.has(at): continue
			piece = {"surfaces":{},"floor":PackedVector3Array(),"steps":PackedVector3Array(),"walls":PackedVector3Array()}
			pieces[at] = piece
			wet = stream_zone.has(at)
			var info := fields.cell(at)
			if fields.edited_cells.has(at):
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
	for dy in range(-TerrainContourField.REACH,TerrainContourField.REACH+1):
		for dx in range(-TerrainContourField.REACH,TerrainContourField.REACH+1):
			var other := fields.cell(at+Vector2i(dx,dy))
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
	var tone: Color = surface[1].darkened(shade(int(info.level)))
	var key := "side:"+TerrainPresenter._side_set(str(surface[0]))
	for j in range(TerrainPresenter.RAMP_SEGMENTS):
		for i in range(TerrainPresenter.RAMP_SEGMENTS):
			var quad := [grid[j][i],grid[j][i+1],grid[j+1][i+1],grid[j+1][i]]
			for tri: Array in [[quad[0],quad[1],quad[2]],[quad[0],quad[2],quad[3]]]:
				_emit(key,tri,Vector3.UP,tone,Vector2.ZERO,TerrainPresenter.CELL_METRES,true)
				piece.floor.append_array(PackedVector3Array(tri))

func _contour_cell(at: Vector2i) -> void:
	var base := at*FINE
	for j in range(FINE):
		for i in range(FINE):
			var a := fields.sample_at(base+Vector2i(i,j))
			var b := fields.sample_at(base+Vector2i(i+1,j))
			var c := fields.sample_at(base+Vector2i(i+1,j+1))
			var d := fields.sample_at(base+Vector2i(i,j+1))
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
	if not edited and fields.cell(home).get("kind","")=="ramp" and not fields.edited_cells.has(home): return
	var on_ramp := false
	for sample: Dictionary in corners:
		if not is_nan(float(sample.ramp)): on_ramp = true
	if on_ramp and not edited:
		_skirt(corners)
	elif not _flat_triangle(corners[0],corners[1],corners[2]):
		_bands(corners)
	TerrainContourWater.lake(self,corners,"water")
	TerrainContourWater.lake(self,corners,"ice")

## Next to a ramp: a direct heightfield triangle (a narrow embankment from
## the ramp edge to the surrounding ground, no vertical wall).
func _skirt(corners: Array) -> void:
	var points := []
	var level := -999
	for sample: Dictionary in corners:
		var height: float = float(sample.ramp) if not is_nan(float(sample.ramp)) else float(sample.level)
		level = maxi(level,int(sample.level))
		points.append(Vector3(sample.point.x,height*STEP-TerrainContourWater.bed(sample),sample.point.y))
	_top_polygon(points,level)

## The common case of _bands without its arrays (2026-09-29, the mesher's
## allocations kept it from scaling over worker threads): all three corners
## on one level, so one top triangle and no wall. Returns false for anything
## else (then _bands); the output is the same either way.
func _flat_triangle(a: Dictionary, b: Dictionary, c: Dictionary) -> bool:
	var level := int(a.level)
	if int(b.level)!=level or int(c.level)!=level: return false
	var flood_level := maxi(maxi(int(a.flood_level),int(b.flood_level)),int(c.flood_level))
	if level==flood_level: return false
	var wet_level := maxi(maxi(int(a.water_level),int(b.water_level)),int(c.water_level))
	var above := mini(mini(_above(a,level),_above(b,level)),_above(c,level))
	var y := float(level)*STEP
	var shelf := 1.0 if level<=wet_level else 0.0
	var ga := fields.g(a,above) if above<NO_ABOVE else -FAR
	var gb := fields.g(b,above) if above<NO_ABOVE else -FAR
	var gc := fields.g(c,above) if above<NO_ABOVE else -FAR
	var rims := Vector3(_rim(fields.g(a,level)),_rim(fields.g(b,level)),_rim(fields.g(c,level)))
	var feet := Vector3(_foot(ga),_foot(gb),_foot(gc))
	var reals := Vector3(_rim(fields.g(a,level-1)),_rim(fields.g(b,level-1)),_rim(fields.g(c,level-1)))
	_top_triangle(Vector3(a.point.x,y-TerrainContourWater.bed(a)*shelf,a.point.y),Vector3(b.point.x,y-TerrainContourWater.bed(b)*shelf,b.point.y),
		Vector3(c.point.x,y-TerrainContourWater.bed(c)*shelf,c.point.y),level,rims,feet,reals,level<flood_level)
	return true

## A top's distance to an edge (m) from the field of the level that ends
## there: its own (the drop edge) or the one below (a real edge, TerrainBare).
static func _rim(field: float) -> float:
	return clampf(field*FIELD_METRES,0.0,FAR)

## Contact shade share toward the foot of the next wall up.
static func _foot(field: float) -> float:
	return clampf(-field*FIELD_METRES,0.0,1.0)

## A sample's lowest threshold above `level`, or NO_ABOVE.
static func _above(sample: Dictionary, level: int) -> int:
	for t: int in sample.thresholds:
		if t>level: return t
	return NO_ABOVE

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
	# Thresholds may be negative (edits down to -8 m): NO_ABOVE marks none.
	var above := NO_ABOVE
	for t: int in sorted:
		if t>low and t<=high: levels.append(t)
		if t>high and above==NO_ABOVE: above = t
	# Vertex = [x, z, bed, g(levels[1]), g(levels[2]), ..., g(low), g(above),
	# flood water, g(levels[0]-1), g(levels[1]-1), ...]. g(low)/g(above) only
	# feed the edge distances of the lowest/highest band, g(level-1) each
	# band's distance to a real edge (a drop of two steps or more).
	var own_low := 2+levels.size()
	var own_above := own_low+1
	var reals := own_above+2
	var wet_level := -999
	var flood_level := -999
	for sample: Dictionary in corners:
		wet_level = maxi(wet_level,int(sample.water_level))
		flood_level = maxi(flood_level,int(sample.flood_level))
	var polygon := []
	for sample: Dictionary in corners:
		var vertex := [sample.point.x,sample.point.y,TerrainContourWater.bed(sample)]
		for k in range(1,levels.size()): vertex.append(fields.g(sample,levels[k]))
		vertex.append(fields.g(sample,low))
		vertex.append(fields.g(sample,above) if above!=NO_ABOVE else -FAR)
		vertex.append(TerrainContourWater.flood_wet(self,sample))
		for level: int in levels: vertex.append(fields.g(sample,level-1))
		polygon.append(vertex)
	# [field index, bottom, top] of the wall on every band boundary.
	var walls := []
	for band in range(levels.size()):
		var part := polygon
		if band>0: part = clip(part,2+band,true)
		if band<levels.size()-1: part = clip(part,3+band,false)
		if part.size()>=3:
			var y := float(levels[band])*STEP
			# Raised ground in a lake is dry land: no lake-bed shelving.
			var shelf := 1.0 if int(levels[band])<=wet_level else 0.0
			var fields_at := Vector3i(2+band if band>0 else own_low,3+band if band<levels.size()-1 else own_above,reals+band)
			# Ground under flood water takes the lake-bed look. At the lake
			# level itself (the beach a trench cuts through) only the part the
			# flood water covers does, so the mouth shows no sand bar.
			if int(levels[band])==flood_level:
				for covered: bool in [true,false]:
					_band_top(clip(part,own_above+1,covered),y,shelf,fields_at,int(levels[band]),covered)
			else:
				_band_top(part,y,shelf,fields_at,int(levels[band]),int(levels[band])<flood_level)
		if band>0: walls.append([2+band,float(levels[band-1]),float(levels[band])])
	TerrainContourWalls.build(self,polygon,walls,float(low),corners)

## The top of one band polygon of _bands at height `y`: `at` holds the
## vertex indices of its own edge field, the next field up and its real-edge
## field; `bed` draws the lake bed (flooded).
func _band_top(part: Array, y: float, shelf: float, at: Vector3i, level: int, bed: bool) -> void:
	if part.size()<3: return
	var points := []
	var rims := []
	var feet := []
	var reals := []
	for vertex: Array in part:
		points.append(Vector3(vertex[0],y-float(vertex[2])*shelf,vertex[1]))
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
	for i in range(1,points.size()-1):
		var tri := [points[0],points[i],points[i+1]]
		var uv2s := []
		var colors := []
		var uvs := []
		for k: int in [0,i,i+1]:
			var point: Vector3 = points[k]
			uvs.append(Vector2(float(reals[k]) if not reals.is_empty() else FAR,point.z/TerrainPresenter.TOP_TILE_METRES))
			uv2s.append(Vector2(_top_u(level,bed),float(rims[k]) if not rims.is_empty() else FAR))
			var shaded := tone
			shaded.a = float(feet[k]) if not feet.is_empty() else 1.0
			colors.append(shaded)
		emit_full(key,tri,Vector3.UP,tone,uvs,uv2s,TerrainPresenter.TOP_TILE_METRES,true,colors)
		piece.floor.append_array(PackedVector3Array(tri))
		if wet and not bed:
			TerrainContourStream.water(self,tri[0],tri[1],tri[2],level,Vector3(feet[0],feet[i],feet[i+1]) if not feet.is_empty() else Vector3(FAR,FAR,FAR))

## Top surface key at a band's centre: a material look or the blended top.
func _top_surface(centre: Vector2, level: int) -> String:
	var built := _top_key(centre,level)
	return built if not built.is_empty() else "top:blend"

## UV2.x of a top at `level` (see _top_polygon).
static func _top_u(level: int, bed: bool) -> float:
	return (float(level+TerrainPresenter.LEVEL_BIAS)+1.0)*(-1.0 if bed else 1.0)

## One top triangle straight into the piece's packed arrays (_flat_triangle;
## no per-triangle Arrays): the same output as _top_polygon over three
## points with emit_full's geometric normal and winding, so the three must
## change together. `rims`, `feet` and `reals` per corner.
func _top_triangle(p0: Vector3, p1: Vector3, p2: Vector3, level: int, rims: Vector3, feet: Vector3, reals: Vector3, bed: bool) -> void:
	var tone := Color.WHITE.darkened(shade(level))
	var key := "top:blend"
	if not bed and not fields.columns.is_empty():
		var centre := Vector2.ZERO
		centre += Vector2(p0.x,p0.z)
		centre += Vector2(p1.x,p1.z)
		centre += Vector2(p2.x,p2.z)
		key = _top_surface(centre/TRIANGLE,level)
	var u := _top_u(level,bed)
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
	c0.a = feet.x
	var c1 := tone
	c1.a = feet.y
	var c2 := tone
	c2.a = feet.z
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
	if wet and not bed: TerrainContourStream.water(self,p0,p1,p2,level,feet)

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
	if geometric:
		n = (tri[2]-tri[0]).cross(tri[1]-tri[0]).normalized()
		if n.dot(Vector3.UP)<0.0: n = -n
	var order := [0,1,2]
	var winding: Vector3 = (tri[2]-tri[0]).cross(tri[1]-tri[0])
	if winding.dot(n)<0.0: order = [0,2,1]
	var target := _surface(key)
	for i: int in order:
		var point: Vector3 = tri[i]
		target.vertices.append(point)
		target.normals.append(n)
		target.colors.append(colors[i] if not colors.is_empty() else color)
		target.uvs.append(uvs[i] if not uvs.is_empty() else Vector2(point.x,point.z)/tile)
		target.uv2s.append(uv2s[i])
