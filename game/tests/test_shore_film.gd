extends SceneTree
## Water at a lake's shore after digging (the build look sweep of
## 2026-10-27, user 2026-10-29), headless on the generator and the mesher.
## Flood water stands over the ground below its level only: the ground
## level with a lake stays its dry shore, as in the water model
## (TerrainWater). The mesher's former bridge laid flood water up to 1 m
## over lake-level ground beside flooded columns, a thin sheet on the beach:
##   * a lake bed column dug at the shore (a break keeps the lake's level in
##     its edit: TerrainHollowOps) draws no water over the beach beside it,
##     and its pit stands under the water;
##   * a trench of gate pools dug from the shore into the land
##     (TerrainWater.merge_pools: the pools' level on their edit columns)
##     draws none over the beach along it, and stands under the water
##     joined to the lake's (one line across its mouth wet throughout; the
##     lake column's own bank stays as dry as before the trench).

const SEED := "1"
## The shore searched for: a lake column with TRENCH dry beach columns at
## the lake's level west of it, inside its chunk with MARGIN columns to
## spare, nearest the water look stage's shore first (grass start).
const AROUND := Vector2i(100,142)
const SEARCH := 24
const TRENCH := 3
const MARGIN := 2
## How deep the pit and the trench are dug (steps; a break takes a block).
const DIG := 2
const FINE := 0.25
const CELL_COLUMNS := TerrainContourMesher.CELL_COLUMNS
const COLUMN_AREA := TerrainEdits.COLUMN_METRES*TerrainEdits.COLUMN_METRES
## Water over a column counts as covering it from this share of its area.
## Film below NO_FILM (m²) counts as none: the floor's faces overlap by
## TerrainContourTops.FLOOR_OVERLAP, so slivers of water along a bank read
## as over it (the bridge's sheets were square metres). The mouth is
## crossed on MOUTH_ROWS lines, sampled every MOUTH_STEP metres.
const COVERED := 0.95
const NO_FILM := 0.01
const MOUTH_ROWS := 8
const MOUTH_STEP := 0.02

var checks := 0
var failures := 0
var generator: TerracedWorldGenerator
var natural: TerrainNaturalField

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	generator = TerracedWorldGenerator.create(WorldSeed.create(SEED),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)
	natural = TerrainNaturalField.create(generator)
	var lake := _shore()
	check(lake!=Vector2i.MAX,"Seed %s: a lake column with dry beach at its level beside it" % SEED)
	if lake!=Vector2i.MAX:
		var level := natural.column(lake).y
		var bed := natural.column(lake).x
		var dry := _mesh(lake,{})
		check(dry.film<NO_FILM,"the natural shore draws no water over its beach: %.4f m²" % dry.film)
		var pit := _mesh(lake,{lake:Vector3i(bed-DIG,TerrainEdits.HARD,level)})
		check(pit.film<NO_FILM,"a lake bed dug at the shore draws no water over the beach beside it: %.4f m² over %s" % [pit.film,pit.where])
		check(float(pit.water.get(lake,0.0))>=COLUMN_AREA*COVERED,"its pit stands under the water: %.4f m²" % float(pit.water.get(lake,0.0)))
		var pools := {}
		for k in range(1,TRENCH+1): pools[lake-Vector2i(k,0)] = Vector3i(level-DIG,TerrainEdits.HARD,level)
		var trench := _mesh(lake,pools)
		check(trench.film<NO_FILM,"a trench of gate pools draws no water over the beach along it: %.4f m² over %s" % [trench.film,trench.where])
		var full := true
		for column: Vector2i in pools: full = full and float(trench.water.get(column,0.0))>=COLUMN_AREA*COVERED
		check(full,"the trench stands under the water: %s" % trench.water)
		check(trench.joined,"its water joins the lake's across its mouth")
		check(float(trench.water.get(lake,0.0))>=float(dry.water.get(lake,0.0))-NO_FILM,"the lake column keeps its water: %.4f of %.4f m²" % [float(trench.water.get(lake,0.0)),float(dry.water.get(lake,0.0))])
	print("SHORE FILM TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

## The lake column nearest AROUND whose TRENCH west neighbours are dry beach
## at its lake's level, all inside one chunk with MARGIN to spare.
func _shore() -> Vector2i:
	var best := Vector2i.MAX
	var nearest := INF
	for dz in range(-SEARCH,SEARCH+1):
		for dx in range(-SEARCH,SEARCH+1):
			var lake := AROUND+Vector2i(dx,dz)
			var own := natural.column(lake)
			if own.y==TerrainEdits.NO_WATER or own.x>=own.y: continue
			var local := Vector2i(posmod(lake.x,TerrainEdits.CHUNK_COLUMNS),posmod(lake.y,TerrainEdits.CHUNK_COLUMNS))
			if local.x-TRENCH-MARGIN<0 or local.x+MARGIN>=TerrainEdits.CHUNK_COLUMNS or local.y-MARGIN<0 or local.y+MARGIN>=TerrainEdits.CHUNK_COLUMNS: continue
			var beach := true
			for k in range(1,TRENCH+1):
				var land := natural.column(lake-Vector2i(k,0))
				beach = beach and land.y==TerrainEdits.NO_WATER and land.x==own.y
			var distance := Vector2(lake-AROUND).length()
			if beach and distance<nearest:
				nearest = distance
				best = lake
	return best

## The chunk of `lake` meshed with the `edits` window: {film (m² of water
## over ground at the water's own level), where (column -> its film), water
## (column -> m² of water over it), joined (a line across the mouth from
## the middle of the column west of `lake` to its east edge is wet
## throughout)}.
func _mesh(lake: Vector2i, edits: Dictionary) -> Dictionary:
	var chunk := TerrainEdits.chunk_of(lake)
	var ring := generator.cells_around(ChunkCoord.create(chunk.x,chunk.y),3)
	var mesh := TerrainContourMesher.mesh(ring,chunk.x*8,chunk.y*8,generator.edge_seed(),edits,[],{"columns":{},"dry":{},"meets":{}})
	var floor: PackedVector3Array = mesh.floor
	var index := _index(floor)
	var vertices: PackedVector3Array = ((mesh.surfaces as Dictionary).get("water",{}) as Dictionary).get("vertices",PackedVector3Array())
	var result := {"film":0.0,"where":{},"water":{},"joined":false}
	for face in range(vertices.size()/3):
		var a := vertices[face*3]
		var b := vertices[face*3+1]
		var c := vertices[face*3+2]
		var centre := (a+b+c)/3.0
		var area := 0.5*absf((b.x-a.x)*(c.z-a.z)-(c.x-a.x)*(b.z-a.z))
		var column := TerrainEdits.column_at(centre.x,centre.z)
		result.water[column] = float(result.water.get(column,0.0))+area
		if _top(floor,index,Vector2(centre.x,centre.z))<centre.y-TerrainContourMesher.WATER_SURFACE-TerrainContourMesher.STEP*0.5: continue
		result.film += area
		result.where[column] = float(result.where.get(column,0.0))+area
	var surface := _index(vertices)
	var joined := false
	for row in range(MOUTH_ROWS):
		var z := (float(lake.y)+(float(row)+0.5)/float(MOUTH_ROWS))*TerrainEdits.COLUMN_METRES
		var x := (float(lake.x)-0.5)*TerrainEdits.COLUMN_METRES
		var wet := true
		while wet and x<=float(lake.x+1)*TerrainEdits.COLUMN_METRES:
			wet = not is_inf(_top(vertices,surface,Vector2(x,z)))
			x += MOUTH_STEP
		joined = joined or wet
	result.joined = joined
	return result

## Fine square -> the floor faces whose box overlaps it.
func _index(floor: PackedVector3Array) -> Dictionary:
	var result := {}
	for face in range(floor.size()/3):
		var a := floor[face*3]
		var b := floor[face*3+1]
		var c := floor[face*3+2]
		var low := Vector2i(floori(minf(a.x,minf(b.x,c.x))/FINE),floori(minf(a.z,minf(b.z,c.z))/FINE))
		var high := Vector2i(floori(maxf(a.x,maxf(b.x,c.x))/FINE),floori(maxf(a.z,maxf(b.z,c.z))/FINE))
		for y in range(low.y,high.y+1):
			for x in range(low.x,high.x+1):
				var key := Vector2i(x,y)
				if not result.has(key): result[key] = []
				(result[key] as Array).append(face)
	return result

## The highest floor face over a point, -INF where none is.
func _top(floor: PackedVector3Array, index: Dictionary, at: Vector2) -> float:
	var result := -INF
	for face: int in index.get(Vector2i(floori(at.x/FINE),floori(at.y/FINE)),[]):
		var a := floor[face*3]
		var b := floor[face*3+1]
		var c := floor[face*3+2]
		if absf((b.x-a.x)*(c.z-a.z)-(c.x-a.x)*(b.z-a.z))<TerrainContourTops.FLOOR_DEGENERATE: continue
		var d1 := (b.x-a.x)*(at.y-a.z)-(b.z-a.z)*(at.x-a.x)
		var d2 := (c.x-b.x)*(at.y-b.z)-(c.z-b.z)*(at.x-b.x)
		var d3 := (a.x-c.x)*(at.y-c.z)-(a.z-c.z)*(at.x-c.x)
		if (d1<0.0 or d2<0.0 or d3<0.0) and (d1>0.0 or d2>0.0 or d3>0.0): continue
		result = maxf(result,a.y)
	return result
