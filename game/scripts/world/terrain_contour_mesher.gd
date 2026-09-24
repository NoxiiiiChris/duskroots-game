class_name TerrainContourMesher
extends RefCounted
## Natural terrace and shore outlines for one chunk (2026-09-23).
##
## The generator's data stays a 2 m cell grid (levels in 0.5 m steps, lakes,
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

const CELL := 2.0
const STEP := 0.5
const FINE := 8
const SIGMA := 0.55
const REACH := 2
const NOISE_AMP := 0.13
const NOISE_FREQ := 0.45
const CLIFF_LEVELS := 3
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

var cells: Dictionary
var cx := 0
var cy := 0
var noise: FastNoiseLite
var water_noise: FastNoiseLite
var _low := Vector2i.ZERO
var _high := Vector2i.ZERO
var _samples := {}
var surfaces := {}
var floor_faces := PackedVector3Array()
var step_faces := PackedVector3Array()
var wall_faces := PackedVector3Array()

## `cells`: Vector2i -> generator cell dictionary covering this chunk plus at
## least one ring (three for exact seams). Returns surfaces (per material key:
## vertex arrays) plus floor/step/wall collision faces.
static func mesh(source: Dictionary, chunk_x: int, chunk_y: int, seed: int) -> Dictionary:
	var mesher := TerrainContourMesher.new()
	mesher.cells = source
	mesher.cx = chunk_x
	mesher.cy = chunk_y
	mesher.noise = _noise(seed)
	mesher.water_noise = _noise(seed+7919)
	mesher._bounds()
	mesher._build()
	return {"surfaces":mesher.surfaces,"floor":mesher.floor_faces,"steps":mesher.step_faces,"walls":mesher.wall_faces}

static func _noise(seed: int) -> FastNoiseLite:
	var result := FastNoiseLite.new()
	result.seed = seed
	result.noise_type = FastNoiseLite.TYPE_SIMPLEX
	result.frequency = NOISE_FREQ
	result.fractal_type = FastNoiseLite.FRACTAL_FBM
	result.fractal_octaves = 2
	return result

func _bounds() -> void:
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

## Smoothed terrace/lake fields at any world point (uncached).
func _evaluate(point: Vector2) -> Dictionary:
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
		"water_level":water_level,"ramp":ramp_height,"g":{}}
	var distinct := {}
	for value: float in levels: distinct[floori(value+EPSILON)] = true
	var sorted := distinct.keys()
	sorted.sort()
	sample.level = int(sorted[0])
	for t: int in sorted:
		if _g(sample,t)>=0.0: sample.level = t
	sample.thresholds = sorted
	return sample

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
	cache[t] = value
	return value

func _build() -> void:
	for y in range(cy,cy+8):
		for x in range(cx,cx+8):
			var at := Vector2i(x,y)
			var info := cell(at)
			if info.get("kind","")=="ramp":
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
				floor_faces.append_array(PackedVector3Array(tri))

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
	# The ramp cell itself is meshed by _ramp.
	if cell(home).get("kind","")=="ramp": return
	var on_ramp := false
	for sample: Dictionary in corners:
		if not is_nan(float(sample.ramp)): on_ramp = true
	if on_ramp:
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
			var own := 2+band if band>0 else own_low
			var up := 3+band if band<levels.size()-1 else own_above
			var points := []
			var rims := []
			var feet := []
			for vertex: Array in piece:
				points.append(Vector3(vertex[0],y-float(vertex[2]),vertex[1]))
				rims.append(clampf(float(vertex[own])*FIELD_METRES,0.0,FAR))
				feet.append(clampf(-float(vertex[up])*FIELD_METRES,0.0,1.0))
			_top_polygon(points,int(levels[band]),rims,feet)
		if band>0: _wall(polygon,2+band,float(levels[band-1]),float(levels[band]),float(low))

## Water/ice surface clipped to the smoothed shore; `dist` (UV2.y) is the
## estimated distance to the shoreline for the shader's bands and foam.
func _lake(corners: Array, kind: String) -> void:
	var field := "water" if kind=="water" else "ice"
	var near := false
	var level := -999
	for sample: Dictionary in corners:
		if float(sample[field])>-0.25: near = true
		level = maxi(level,int(sample.water_level))
	if not near or level==-999: return
	var polygon := []
	for sample: Dictionary in corners: polygon.append([sample.point.x,sample.point.y,float(sample[field])])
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
		wall_faces.append_array(PackedVector3Array([quad[3],rail[0],rail[1],quad[3],rail[1],quad[2]]))
	else:
		step_faces.append_array(faces)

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
## UV2.x carries level+1 so the shader blends only biomes of this level.
func _top_polygon(points: Array, level: int, rims: Array = [], feet: Array = []) -> void:
	var tone := Color.WHITE.darkened(_shade(level))
	for i in range(1,points.size()-1):
		var tri := [points[0],points[i],points[i+1]]
		var uv2s := []
		var colors := []
		for k: int in [0,i,i+1]:
			uv2s.append(Vector2(float(level)+1.0,float(rims[k]) if not rims.is_empty() else FAR))
			var shaded := tone
			shaded.a = float(feet[k]) if not feet.is_empty() else 1.0
			colors.append(shaded)
		_emit_full("top:blend",tri,Vector3.UP,tone,[],uv2s,TerrainPresenter.TOP_TILE_METRES,true,colors)
		floor_faces.append_array(PackedVector3Array(tri))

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
