extends SceneTree
## Water fit (A4.8, user 2026-10-01: "no water standing past its ground"),
## headless on the generated chunk meshes (TerrainContourMesher): every
## outer edge of every liquid surface (lake and flood water, ice, stream
## water, lava) is measured against the terrain beside it. An edge is right
## when the same liquid goes on beyond it, when a bank stands there (ground
## at least as high as the surface, or a wall rising past it from the edge:
## a hard edit can leave a rim without width), when the liquid falls over it as a
## sheet, or when the liquid has run out there (a film whose edge lies on its
## own ground). Everything else is a fault:
##   flush  the surface ends on ground level with its bed: no bank holds it
##   drop   the surface ends over lower ground or air without a falling
##          sheet (it hangs past its edge)
##   step   the surface ends above lower liquid without a falling sheet
##   bare   a surface with no ground under its edge at all
## Every falling sheet is measured too: its liquid lies behind its top edge
## (or a sheet above lands there: a fall running on over a ledge), and it
## lands in liquid (or on a ledge another sheet runs on from):
##   source a sheet with no liquid behind its lip
##   hang   a sheet that ends in the air above what lies in front of it
##   lost   a sheet that lands on dry ground (its liquid ends there)
##   cut    a sheet that runs into ground standing in front of it
##   double two sheets hanging at one place
## The same on edited terrain (EDIT_SEED, WaterScenes): the water model's
## courses and pools after a pit dug into a bed, a trench that diverts a
## stream, a filled bed, a side channel with a pit, a level dead-end
## channel, a pit joined to a bed, a trench from a lake and a pit in a lava
## stream. And on the depth forms that hold water (FORM_SEED, the nearest
## of each within FORM_REGIONS regions of the spawn): a crater lake, a
## closed mountain lake, a mountain lake with an outflow, and the groundwater
## in a shaft and in a spiral sinkhole. And in caves (A4.8 cave waters,
## CAVE_SEED): every chunk holding a cave's lake, brook or lava, of CAVE_IDS
## caves per tier and element.
## Usage: Godot --headless --path game --script res://tests/test_water_fit.gd -- [--seeds=1,2] [--chunks=N] [--list] [--edits] [--forms] [--caves] [--cave-ids=N]
## --list prints every fault's place (for captures); --edits and --forms
## skip the seeds' audit; --caves runs the caves' audit alone (--cave-ids:
## that many caves per tier and element).

const SEEDS := ["1","2","3"]
## The edit scenes' seed and their shapes: the stream cells edited (indices
## into WaterScenes.trace; the every-open-way scenes are WaterScenes' own),
## the lake trench (columns, steps below the lake).
const EDIT_SEED := "1"
const PIT_AT := 4
const TRENCH := Vector2i(6,10)
const GATE := Vector2i(8,4)
## The depth form scenes' seed and how far (regions) round the spawn's they
## are searched.
const FORM_SEED := "1"
const FORM_REGIONS := 10
## The caves' seed, how many caves per tier and element the suite audits,
## and the rift elements with waters of their own (CaveWaters).
const CAVE_SEED := "1"
const CAVE_IDS := 1
const CAVE_ELEMENTS := ["",CaveWaters.WATER,CaveWaters.FLAME,CaveWaters.FROST]
## Chunks audited per seed: a square of this radius (chunks) round the spawn
## (the suite's size; --chunks=8 is the wide run of a water change).
const CHUNKS := 4
const CHUNK_CELLS := 8
const LIQUIDS := ["water","ice","stream","lava"]
## A surface triangle counts as lying flat from this normal up.
const FLAT := 0.9
## How far (m) beyond an edge's middle the ground is read (and how far along
## the edge, off the sample grid's lines, where a point lies in no
## triangle; SHIFTS: where it still does), and how far in from the chunk's
## border an edge must lie to be judged (the neighbour chunk holds what lies
## beyond).
const PROBE := 0.06
const NUDGE := 0.0137
## The liquid behind a sheet's lip is read at these shares of the probe's
## reach too: a wedge of it thinner than the probe still feeds its fall.
const REACHES := [1.0,0.3,0.1,0.03]
## Two points are one from this distance (m) down (a shared edge's ends, a
## sheet's corners above each other; the mesher draws no shorter wall).
const WELD := 0.001
const SHIFTS := [Vector2(0.0071,0.0113),Vector2(-0.0113,0.0071)]
const BORDER := 0.1
## Edges of a surface strip thinner than this (m, the mesher shows walls
## that close as one: TerrainContourWalls.MERGE_METRES) are not judged.
const HAIRLINE := TerrainContourWalls.MERGE_METRES
## The same liquid goes on when a surface lies within this (m) of the
## edge's height at the probe.
const SAME := 0.03
## A bank holds the liquid when the ground at the probe lies at most this
## far (m) below the surface (a lake stands TerrainContourMesher.WATER_SURFACE
## above its bank's step); a film has run out where its edge lies at most
## this far above the ground under it.
const BANK := 0.035
## Ground this far (m) or less below the surface is level with its bed
## (flush); deeper is a drop.
const BED := 0.2
## A falling sheet covers an edge when its top edge runs within COVER (m)
## of the edge's middle at the edge's height there (within SAME; a sheet's
## top slants where a film runs out along its lip): the probe's reach, a
## hair-thin strip it may cross, and the sheet's stand-off.
const COVER := PROBE+HAIRLINE+TerrainContourStream.SHEET_OFFSET
## A sheet's lip and foot are read this far (m) behind and in front of it
## (it stands TerrainContourStream.SHEET_OFFSET in front of its wall); its
## foot lies at most FOOT (m) above the ground or liquid it lands on (FOOT
## is the audit's height tolerance at a sheet's foot throughout: a slot's
## wall, a sheet running on, liquid round the foot). It
## lands in liquid when liquid lies at its foot, or within LANDING (m) round
## it at most LEDGE_DROP (m) lower (read on RINGS circles of RING_POINTS
## points: a rock ledge at the water's edge, a lake's shore); ground more
## than CUT above its foot in front cuts it. Sheets shorter than MIN_SHEET
## (m) are not judged (the stubs where a lip runs into its bank).
const LIP := TerrainContourStream.SHEET_OFFSET+PROBE
const FOOT := 0.05
const LANDING := 0.6
const LEDGE_DROP := 0.5
const CUT := 0.3
const RINGS := 3
const RING_POINTS := 8
const MIN_SHEET := 0.05
## A sheet runs on from another's foot when its top edge lies within
## ONWARD (m) of that foot, at its height (within FOOT). Two sheets whose
## top edges' ends lie within DOUBLE (m) of each other hang at one place.
const ONWARD := 0.5
const DOUBLE := 0.02
## Bin size (m) of the triangle lookups.
const BIN := 0.5
## A seed holds at least this many outer edges and this many falls per
## chunk on average (the developer seeds hold about 50 and 5), an edit
## scene at least MIN_EDGES outer edges in all: the audit never passes on a
## world without liquid or without falls.
const MIN_EDGES := 10
const MIN_SHEETS := 1
## Faults listed per kind and seed without --list.
const SHOWN := 6

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

## Audits the seeds' chunks round the spawn, then the edit scenes.
func run() -> void:
	var seeds: Array = SEEDS
	var radius := CHUNKS
	var list := false
	var caves_only := false
	var cave_ids := CAVE_IDS
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--seeds="): seeds = argument.trim_prefix("--seeds=").split(",")
		elif argument.begins_with("--chunks="): radius = int(argument.trim_prefix("--chunks="))
		elif argument=="--list": list = true
		elif argument=="--edits" or argument=="--forms": seeds = []
		elif argument=="--caves": caves_only = true
		elif argument.begins_with("--cave-ids="): cave_ids = int(argument.trim_prefix("--cave-ids="))
	if caves_only:
		_caves(list,cave_ids)
		print("WATER FIT TESTS: %d checks, %d failures" % [checks,failures])
		quit(1 if failures else 0)
		return
	for seed_text: String in seeds:
		var generator := TerracedWorldGenerator.create(WorldSeed.create(seed_text),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)
		var home := ChunkRuntimeCoordinator.coord_for_position(TerracedWorldGenerator.SPAWN)
		var faults := {}
		var judged := Vector2i.ZERO
		for cy in range(home.y-radius,home.y+radius+1):
			for cx in range(home.x-radius,home.x+radius+1):
				judged += _audit(generator,ChunkCoord.create(cx,cy),faults)
		var chunks := (radius*2+1)*(radius*2+1)
		var total := 0
		for kind: String in faults: total += (faults[kind] as Array).size()
		check(judged.x>=MIN_EDGES*chunks and judged.y>=MIN_SHEETS*chunks,"Seed %s: liquid to measure (%d outer edges, %d falls)" % [seed_text,judged.x,judged.y])
		check(total==0,"Seed %s: every liquid edge ends at a bank, a fall or more liquid, every fall hangs between its liquid and its landing (%d faults on %d outer edges and %d falls: %s)" % [seed_text,total,judged.x,judged.y,_summary(faults)])
		_print(faults,"seed "+seed_text,list)
	_edited(list)
	_forms(list)
	_caves(list,cave_ids)
	print("WATER FIT TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

## Prints the faults' places (--list: all, else SHOWN per kind): `below` is
## how far the liquid stands above what lies beyond it (m).
static func _print(faults: Dictionary, name: String, list: bool) -> void:
	for kind: String in faults:
		var places: Array = faults[kind]
		for index in range(places.size() if list else mini(places.size(),SHOWN)):
			var fault: Dictionary = places[index]
			print("  %s %s %s at %.2f, %.2f, %.2f (%.2f m above what lies beyond)" % [name,kind,fault.liquid,fault.at.x,fault.at.y,fault.at.z,fault.below])

## The edit scenes: each one's edits and water model, then the audit of
## every chunk its edits or its water touch.
func _edited(list: bool) -> void:
	var scenes := WaterScenes.create(EDIT_SEED)
	var trace := scenes.trace()
	var lava := scenes.trace(true)
	var shore: Variant = scenes.shore()
	var cell: Vector2i = trace[WaterScenes.WAYS_AT] if trace.size()>WaterScenes.WAYS_AT else Vector2i.ZERO
	var dir := scenes.open_side(cell) if not trace.is_empty() else Vector2i.ZERO
	check(not trace.is_empty() and not lava.is_empty() and shore!=null and dir!=Vector2i.ZERO,"Seed %s: a stream, a lava stream, a shore and open ground to edit" % EDIT_SEED)
	if trace.is_empty() or lava.is_empty() or shore==null or dir==Vector2i.ZERO: return
	var fill := scenes.fill_plan(trace[PIT_AT])
	fill.merge(scenes.fill_plan(trace[PIT_AT+1]))
	var plans := {
		"pit in a bed":scenes.pit_plan(trace[PIT_AT]),
		"diverting trench":scenes.trench_plan(trace[TRENCH.x],trace[TRENCH.y]),
		"filled bed":fill,
		"side channel with a pit":scenes.arm_plan(cell,dir),
		"level dead-end channel":scenes.channel_plan(cell,dir),
		"pit joined to a bed":scenes.joined_plan(cell,dir),
		"trench from a lake":WaterScenes.gate_plan(shore,GATE.x,GATE.y),
		"pit in a lava stream":scenes.pit_plan(lava[lava.size()/2]),
	}
	for name: String in plans:
		var edits := TerrainEdits.new()
		var water := scenes.water(edits)
		var touched: Array = WaterScenes.apply(edits,plans[name])
		water.update(touched)
		touched.append_array(water.columns.keys())
		var chunks := {}
		for column: Vector2i in touched: chunks[TerrainEdits.chunk_of(column)] = true
		var faults := {}
		var judged := Vector2i.ZERO
		for chunk: Vector2i in chunks:
			var flows := water.window(chunk,ChunkRuntimeCoordinator.EDIT_MARGIN)
			var data := TerrainContourMesher.mesh(scenes.generator.cells_around(ChunkCoord.create(chunk.x,chunk.y),3),chunk.x*CHUNK_CELLS,chunk.y*CHUNK_CELLS,scenes.generator.edge_seed(),
				TerrainWater.merge_pools(edits.window(chunk,ChunkRuntimeCoordinator.EDIT_MARGIN),flows),[],flows)
			var metres := float(CHUNK_CELLS)*TerrainContourMesher.CELL
			judged += _measure(data,Rect2(Vector2(chunk)*metres,Vector2(metres,metres)).grow(-BORDER),faults)
		var total := 0
		for kind: String in faults: total += (faults[kind] as Array).size()
		check(judged.x>=MIN_EDGES,"Edits, %s: liquid to measure (%d outer edges)" % [name,judged.x])
		check(total==0,"Edits, %s: every liquid edge and fall fits (%d faults on %d outer edges and %d falls: %s)" % [name,total,judged.x,judged.y,_summary(faults)])
		_print(faults,name,list)

## The depth forms that hold water: which scene a form is, or "".
static func _wet_form(form: Dictionary) -> String:
	match int(form.kind):
		TerrainDepths.CRATER: return "crater lake" if int(form.lake)!=TerrainDepths.NO_TABLE else ""
		TerrainDepths.LAKE: return "mountain lake, "+str(form.variant)
		TerrainDepths.SINKHOLE: return "groundwater in a %s sinkhole" % form.variant if int(form.bottom)<TerracedWorldGenerator.WATER_LEVEL else ""
	return ""

## The depth form scenes: the nearest form of each scene, every chunk its
## reach touches audited.
func _forms(list: bool) -> void:
	var generator := TerracedWorldGenerator.create(WorldSeed.create(FORM_SEED),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)
	var depths := generator.depth_sites()
	var metres := float(CHUNK_CELLS)*TerrainContourMesher.CELL
	var home := depths.region_of(floori(TerracedWorldGenerator.SPAWN.x/generator.cell_metres()),floori(TerracedWorldGenerator.SPAWN.z/generator.cell_metres()))
	var scenes := {"crater lake":null,"mountain lake, closed":null,"mountain lake, outflow":null,"groundwater in a shaft sinkhole":null,"groundwater in a spiral sinkhole":null}
	for ry in range(home.y-FORM_REGIONS,home.y+FORM_REGIONS+1):
		for rx in range(home.x-FORM_REGIONS,home.x+FORM_REGIONS+1):
			var form := depths.site(generator,Vector2i(rx,ry))
			var name := _wet_form(form)
			if not scenes.has(name): continue
			if scenes[name]==null or TerracedWorldGenerator.from_spawn(form.centre)<TerracedWorldGenerator.from_spawn(scenes[name].centre): scenes[name] = form
	for name: String in scenes:
		check(scenes[name]!=null,"Forms, %s: one within %d regions of the spawn of seed %s" % [name,FORM_REGIONS,FORM_SEED])
		if scenes[name]==null: continue
		var form: Dictionary = scenes[name]
		var centre: Vector2 = form.centre
		var reach: float = form.reach
		var faults := {}
		var judged := Vector2i.ZERO
		for cy in range(floori((centre.y-reach)/metres),floori((centre.y+reach)/metres)+1):
			for cx in range(floori((centre.x-reach)/metres),floori((centre.x+reach)/metres)+1): judged += _audit(generator,ChunkCoord.create(cx,cy),faults)
		var total := 0
		for kind: String in faults: total += (faults[kind] as Array).size()
		check(judged.x>=MIN_EDGES,"Forms, %s: liquid to measure (%d outer edges)" % [name,judged.x])
		check(total==0,"Forms, %s at %s: every liquid edge and fall fits (%d faults on %d outer edges and %d falls: %s)" % [name,centre,total,judged.x,judged.y,_summary(faults)])
		_print(faults,name,list)

## The caves' waters: per tier and element `count` caves of CAVE_SEED, every
## chunk within a ring of one holding a lake, a brook or lava audited.
func _caves(list: bool, count: int) -> void:
	var seed := WorldSeed.create(CAVE_SEED)
	for element: String in CAVE_ELEMENTS:
		for tier in range(CaveLayout.TIER_COUNT):
			var faults := {}
			var judged := Vector2i.ZERO
			var liquid := 0
			for index in range(count):
				var id := "r.%d.%d" % [index*3+1,-index]
				var cave := CaveLayout.create(seed,id,tier,element)
				if cave==null or cave.waters==null: continue
				var generator := TerracedWorldGenerator.create(seed,WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)
				generator.cave = cave
				generator.cave_id = id
				var cells := cave.waters.lake_water.keys()
				for record: Dictionary in cave.waters.traces: cells.append_array(record.cells)
				liquid += cells.size()
				var chunks := {}
				for cell: Vector2i in cells:
					for dy in range(-1,2):
						for dx in range(-1,2): chunks[Vector2i(floori(float(cell.x)/CHUNK_CELLS)+dx,floori(float(cell.y)/CHUNK_CELLS)+dy)] = true
				for chunk: Vector2i in chunks: judged += _audit(generator,ChunkCoord.create(chunk.x,chunk.y),faults)
			var total := 0
			for kind: String in faults: total += (faults[kind] as Array).size()
			var name := "Caves, tier %d element '%s'" % [tier,element]
			if liquid>0: check(judged.x>=MIN_EDGES,name+": liquid to measure (%d outer edges)" % judged.x)
			check(total==0,name+": every liquid edge and fall fits (%d faults on %d outer edges and %d falls: %s)" % [total,judged.x,judged.y,_summary(faults)])
			_print(faults,name,list)

## The faults as "kind count, ...".
static func _summary(faults: Dictionary) -> String:
	var parts := []
	for kind: String in faults: parts.append("%s %d" % [kind,(faults[kind] as Array).size()])
	return ", ".join(parts)

## Audits one chunk's mesh into `faults` (kind -> [{liquid, at, below}]);
## returns the outer edges and the sheets judged.
func _audit(generator: TerracedWorldGenerator, coord: ChunkCoord, faults: Dictionary) -> Vector2i:
	var data := TerrainContourMesher.mesh(generator.cells_around(coord,3),coord.x*CHUNK_CELLS,coord.y*CHUNK_CELLS,generator.edge_seed())
	var metres := float(CHUNK_CELLS)*TerrainContourMesher.CELL
	return _measure(data,Rect2(Vector2(coord.x,coord.y)*metres,Vector2(metres,metres)).grow(-BORDER),faults)

## Measures a mesh's liquids inside `area` (see the header) into `faults`.
static func _measure(data: Dictionary, area: Rect2, faults: Dictionary) -> Vector2i:
	var ground := {}
	var liquid := {}
	var flats := []    # [a, b, c, liquid key]
	var sheets := []   # [top a, top b, foot height, facing, liquid key]
	for key: String in data.surfaces:
		var wet := LIQUIDS.has(key)
		if not wet and not key.begins_with("top:") and not key.begins_with("mtop:"): continue
		var vertices: PackedVector3Array = data.surfaces[key].vertices
		var normals: PackedVector3Array = data.surfaces[key].normals
		var i := 0
		while i<vertices.size():
			var triangle := [vertices[i],vertices[i+1],vertices[i+2]]
			if normals[i].y<FLAT:
				if wet:
					# A sheet is two triangles, one after the other.
					var sheet := _sheet(vertices,i,normals[i],key)
					if not sheet.is_empty(): sheets.append(sheet)
					i += TerrainContourMesher.TRIANGLE
			elif wet:
				_bin(liquid,triangle)
				triangle.append(key)
				flats.append(triangle)
			else: _bin(ground,triangle)
			i += TerrainContourMesher.TRIANGLE
	var walls := {}
	_bin_walls(walls,data.steps)
	_bin_walls(walls,data.walls)
	var judged := Vector2i.ZERO
	for triangle: Array in flats:
		for corner in range(TerrainContourMesher.TRIANGLE):
			var a: Vector3 = triangle[corner]
			var b: Vector3 = triangle[(corner+1)%TerrainContourMesher.TRIANGLE]
			var c: Vector3 = triangle[(corner+2)%TerrainContourMesher.TRIANGLE]
			var middle := (a+b)*0.5
			var at := Vector2(middle.x,middle.z)
			var along := Vector2(b.x-a.x,b.z-a.z)
			if along.length_squared()<TerrainContourMesher.EPSILON: continue
			var out := Vector2(-along.y,along.x).normalized()
			var across := out.dot(Vector2(c.x,c.z)-at)
			if absf(across)<HAIRLINE: continue
			if across>0.0: out = -out
			var probe := at+out*PROBE+along.normalized()*NUDGE
			if not area.has_point(probe): continue
			# The liquid beyond the edge: a triangle on the same edge, or a
			# surface that meets the edge at its height.
			var beyond := _read(liquid,probe,at)
			if _shared(liquid,triangle,a,b) or _reaches(beyond,middle.y-SAME,middle.y+SAME): continue
			judged.x += 1
			var floors := _read(ground,probe,probe)
			var top := -INF
			for height: float in floors: top = maxf(top,height)
			# The ground under the edge: a film that has run out lies on it.
			var under := -INF
			for height: float in _read(ground,at-out*PROBE+along.normalized()*NUDGE,at): under = maxf(under,height)
			if top>=middle.y-BANK or middle.y-under<=BANK or _banked(walls,middle) or _covered(sheets,middle): continue
			var kind := "bare" if floors.is_empty() else ("step" if _reaches(beyond,-INF,middle.y) else ("flush" if middle.y-top<=BED else "drop"))
			_fault(faults,kind,triangle[TerrainContourMesher.TRIANGLE],middle,middle.y-top)
	for sheet: Array in sheets:
		if (sheet[0] as Vector3).distance_to(sheet[1])<MIN_SHEET: continue
		var middle: Vector3 = ((sheet[0] as Vector3)+(sheet[1] as Vector3))*0.5
		var at := Vector2(middle.x,middle.z)
		var out: Vector2 = sheet[3]
		var behind := at-out*LIP
		var front := at+out*PROBE
		if not area.has_point(behind) or not area.has_point(front): continue
		judged.y += 1
		if _doubled(sheets,sheet):
			_fault(faults,"double",sheet[4],middle,0.0)
			continue
		# Its own liquid, liquid falling onto its lip from higher up, or a
		# sheet above landing there.
		var fed := false
		for reach: float in REACHES:
			var lip := at-out*(TerrainContourStream.SHEET_OFFSET+PROBE*reach)
			fed = fed or _reaches(_read(liquid,lip,lip),middle.y-SAME,INF)
		if not fed and not _joins(sheets,sheet,middle,true):
			_fault(faults,"source",sheet[4],middle,0.0)
			continue
		var foot := float(sheet[2])
		var at_foot := Vector3(middle.x,foot,middle.z)
		var wet := _read(liquid,front,front)
		var dry := -INF
		for height: float in _read(ground,front,front): dry = maxf(dry,height)
		var landing := dry
		for height: float in wet: landing = maxf(landing,height)
		# A sheet in a slot (ground as high as its top right in front) is
		# not seen; one that ends in liquid lying over the ground is right.
		if dry>=middle.y-FOOT or (landing>dry and landing>=foot-FOOT): continue
		if foot-landing>FOOT:
			# On a ledge thinner than the probe, from which a sheet runs on.
			if not _joins(sheets,sheet,at_foot,false): _fault(faults,"hang",sheet[4],at_foot,foot-landing)
		elif dry-foot>CUT: _fault(faults,"cut",sheet[4],at_foot,foot-dry)
		elif not _near(liquid,at,foot-LEDGE_DROP,foot+FOOT) and not _joins(sheets,sheet,at_foot,false): _fault(faults,"lost",sheet[4],at_foot,0.0)
	return judged

## Notes a fault of `kind` at `at`: its liquid's surface key and how far
## the liquid stands above what lies beyond it (m).
static func _fault(faults: Dictionary, kind: String, liquid: String, at: Vector3, below: float) -> void:
	if not faults.has(kind): faults[kind] = []
	(faults[kind] as Array).append({"liquid":liquid,"at":at,"below":below})

## A falling sheet from its two triangles (the six vertices from `first`
## on): [top a, top b (the highest vertex at each of its two ends), foot
## height, facing (ground direction), liquid key]; [] for anything else.
static func _sheet(vertices: PackedVector3Array, first: int, normal: Vector3, key: String) -> Array:
	var facing := Vector2(normal.x,normal.z)
	if first+2*TerrainContourMesher.TRIANGLE>vertices.size() or facing.length_squared()<TerrainContourMesher.EPSILON: return []
	var a := vertices[first]
	var b: Variant = null
	var foot := a.y
	for index in range(first,first+2*TerrainContourMesher.TRIANGLE):
		var corner := vertices[index]
		foot = minf(foot,corner.y)
		if Vector2(corner.x-a.x,corner.z-a.z).length()<WELD:
			if corner.y>a.y: a = corner
		elif b==null or corner.y>(b as Vector3).y: b = corner
	if b==null: return []
	return [a,b,foot,facing.normalized(),key]

## Whether another sheet lands at a sheet's top (`above`) or runs on from
## its foot: its foot, or its top edge, lies at `at`'s height within ONWARD.
static func _joins(sheets: Array, own: Array, at: Vector3, above: bool) -> bool:
	for other: Array in sheets:
		if is_same(other,own): continue
		var middle: Vector3 = ((other[0] as Vector3)+(other[1] as Vector3))*0.5
		var height := float(other[2]) if above else middle.y
		if absf(height-at.y)<=FOOT and Vector2(middle.x-at.x,middle.z-at.z).length()<=ONWARD: return true
	return false

## Whether a surface of `bins` between `low` and `high` lies within LANDING
## of a ground point.
static func _near(bins: Dictionary, at: Vector2, low: float, high: float) -> bool:
	for ring in range(1,RINGS+1):
		for index in range(RING_POINTS):
			var point := at+Vector2.from_angle(TAU*float(index)/float(RING_POINTS))*LANDING*float(ring)/float(RINGS)
			if _reaches(_read(bins,point,point),low,high): return true
	return false

## Sorts the walls of a collision array (two triangles each) into every bin
## they touch, as [end, end (ground points), bottom, top].
static func _bin_walls(bins: Dictionary, faces: PackedVector3Array) -> void:
	var count := 2*TerrainContourMesher.TRIANGLE
	for first in range(0,faces.size()-count+1,count):
		var a := Vector2(faces[first].x,faces[first].z)
		var b := a
		var bottom := faces[first].y
		var top := bottom
		for index in range(first,first+count):
			var corner := faces[index]
			bottom = minf(bottom,corner.y)
			top = maxf(top,corner.y)
			var at := Vector2(corner.x,corner.z)
			if at.distance_to(a)>WELD: b = at
		var wall := [a,b,bottom,top]
		var low := Vector2i(floori(minf(a.x,b.x)/BIN),floori(minf(a.y,b.y)/BIN))
		var high := Vector2i(floori(maxf(a.x,b.x)/BIN),floori(maxf(a.y,b.y)/BIN))
		for y in range(low.y,high.y+1):
			for x in range(low.x,high.x+1):
				var key := Vector2i(x,y)
				if not bins.has(key): bins[key] = []
				(bins[key] as Array).append(wall)

## Whether a wall rises from an edge's middle past its liquid: it runs
## through the middle (within HAIRLINE), from the liquid's height or below
## up to a bank's height.
static func _banked(walls: Dictionary, middle: Vector3) -> bool:
	var at := Vector2(middle.x,middle.z)
	for wall: Array in walls.get(Vector2i(floori(at.x/BIN),floori(at.y/BIN)),[]):
		if float(wall[2])>middle.y or float(wall[3])<middle.y-BANK: continue
		if Geometry2D.get_closest_point_to_segment(at,wall[0],wall[1]).distance_to(at)<=HAIRLINE: return true
	return false

## Whether another binned triangle lies on the edge a-b of `own` (both of
## its ends are corners of it).
static func _shared(bins: Dictionary, own: Array, a: Vector3, b: Vector3) -> bool:
	var middle := (a+b)*0.5
	for other: Array in bins.get(Vector2i(floori(middle.x/BIN),floori(middle.z/BIN)),[]):
		if is_same(other,own): continue
		var ends := 0
		for index in range(TerrainContourMesher.TRIANGLE):
			var corner: Vector3 = other[index]
			if corner.distance_to(a)<=WELD or corner.distance_to(b)<=WELD: ends += 1
		if ends==2: return true
	return false

## Whether one of `heights` lies in [low, high].
static func _reaches(heights: PackedFloat32Array, low: float, high: float) -> bool:
	for height: float in heights:
		if height>=low and height<=high: return true
	return false

## Sorts a flat triangle into every bin its bounds touch.
static func _bin(bins: Dictionary, triangle: Array) -> void:
	var a: Vector3 = triangle[0]
	var b: Vector3 = triangle[1]
	var c: Vector3 = triangle[2]
	var low := Vector2i(floori(minf(a.x,minf(b.x,c.x))/BIN),floori(minf(a.z,minf(b.z,c.z))/BIN))
	var high := Vector2i(floori(maxf(a.x,maxf(b.x,c.x))/BIN),floori(maxf(a.z,maxf(b.z,c.z))/BIN))
	for y in range(low.y,high.y+1):
		for x in range(low.x,high.x+1):
			var key := Vector2i(x,y)
			if not bins.has(key): bins[key] = []
			(bins[key] as Array).append(triangle)

## The heights at `at` of the binned triangles over a ground point (their
## planes: a surface is read where it meets an edge); beside the point
## (SHIFTS) where it lies in none, on a triangle's own edge.
static func _read(bins: Dictionary, point: Vector2, at: Vector2) -> PackedFloat32Array:
	var result := _heights(bins,point,at)
	for shift: Vector2 in SHIFTS:
		if not result.is_empty(): break
		result = _heights(bins,point+shift,at)
	return result

static func _heights(bins: Dictionary, point: Vector2, at: Vector2) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	for triangle: Array in bins.get(Vector2i(floori(point.x/BIN),floori(point.y/BIN)),[]):
		var a: Vector3 = triangle[0]
		var b: Vector3 = triangle[1]
		var c: Vector3 = triangle[2]
		var origin := Vector2(a.x,a.z)
		var u := Vector2(b.x,b.z)-origin
		var v := Vector2(c.x,c.z)-origin
		if not Geometry2D.point_is_inside_triangle(point,origin,origin+u,origin+v): continue
		var span := u.cross(v)
		var offset := at-origin
		result.append(a.y if is_zero_approx(span) else a.y+(offset.cross(v)*(b.y-a.y)+u.cross(offset)*(c.y-a.y))/span)
	return result

## Whether a falling sheet hangs at an edge's middle: its top edge runs
## within COVER of it, at its height there.
static func _covered(sheets: Array, middle: Vector3) -> bool:
	var at := Vector2(middle.x,middle.z)
	for sheet: Array in sheets:
		var a: Vector3 = sheet[0]
		var b: Vector3 = sheet[1]
		var from := Vector2(a.x,a.z)
		var to := Vector2(b.x,b.z)
		var nearest := Geometry2D.get_closest_point_to_segment(at,from,to)
		if nearest.distance_to(at)>COVER: continue
		var span := from.distance_to(to)
		var height := a.y if span<TerrainContourMesher.EPSILON else lerpf(a.y,b.y,nearest.distance_to(from)/span)
		if absf(height-middle.y)<=SAME: return true
	return false

## Whether another sheet's top edge lies on a sheet's (both ends within
## DOUBLE): two sheets at one place.
static func _doubled(sheets: Array, own: Array) -> bool:
	var a: Vector3 = own[0]
	var b: Vector3 = own[1]
	for other: Array in sheets:
		if is_same(other,own): continue
		var c: Vector3 = other[0]
		var d: Vector3 = other[1]
		if (a.distance_to(c)<=DOUBLE and b.distance_to(d)<=DOUBLE) or (a.distance_to(d)<=DOUBLE and b.distance_to(c)<=DOUBLE): return true
	return false
