extends SceneTree
## Faces on real walls (A4.8 part 8 package 8, user 2026-10-27: building and
## breaking into walls at the surface did not work), headless on a developer
## seed's chunk meshes and its natural ground as a BuildSpace (no scene):
##   * every natural cliff wall and climbable step face of the chunks round
##     the spawn, hit low, in the middle and high: the anchor is a side face,
##     its column's ground holds the hit, its band holds the hit's step, and
##     beside an axis-facing wall the air cell in front is air. Walls drawn
##     inside a column (off its edges) are counted and must be there: they
##     read as the column's top before 2026-10-27 (FaceAnchor's same-column
##     rule), so placing and breaking jumped onto the wall's crown;
##   * a hollow's side wall hit from inside the hollow;
##   * a top hit on its column's edge, beside a lower column: the top's
##     column (it named nothing, found by the look sweep 2026-10-27);
##   * a slanted wall's corner with one side open: the open side is the face,
##     not the diagonal cell (it touched the rock only at an edge and was
##     refused as unsupported, found by the look sweep 2026-10-27);
##   * the break such a wall anchor sends carves its band inside the wall and
##     leaves the wall's top where it was.
## Edge-aligned faces, plates, pieces and the stair's riser are
## test_build_band.gd's.

const SEED := "1"
## Chunks round the spawn's searched for walls (a square of this radius).
const CHUNK_RADIUS := 4
const CHUNK_CELLS := 8
## The mesher's ring of cells round a chunk.
const RING := 3
## Heights of a wall a hit is tried at (shares of its span), and the least
## off-edge hits the seed must give (else the test proves nothing).
const HEIGHTS := [0.2,0.5,0.8]
const MIN_OFF_EDGE := 20
## At most one hit in RESIDUAL_SHARE may take a contour fallback beyond the
## slack (a top farther than FaceAnchor.CONTOUR_SLACK from the hit, or no
## anchor): the contour's smoothing draws a stored step of more than the
## slack as several small risers, and a hit on a middle one lies beyond the
## slack of every stored top and run near it (53 of 368,925 hits on
## 2026-10-27; 250,642 read as the wall's crown before the fix). Every other
## fault counts alone, and so does a fallback where a rock round the hit
## holds it with air toward the ray (`_rock_near`).
const RESIDUAL_SHARE := 5000
## A wall faces along an axis when its normal's dominant part reaches this.
const AXIS_FACING := 0.9
## How far beside a wall the ground is read to find its low side (m),
## nearest first; a wall with the same ground at each is not judged.
const SIDE_PROBES := [0.3,0.6,1.0]
## Corners of one wall quad (two triangles) in the mesher's face lists.
const QUAD := 6
const MATCH := 0.001
const STEP := TerrainEdits.STEP_METRES
const SIZE := TerrainEdits.COLUMN_METRES
const ACTOR := "digger"
const TICK := 100

var checks := 0
var failures := 0
var _clock := 0
var _stand := Vector3.ZERO

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	var generator := _generator()
	var natural := TerrainNaturalField.create(generator)
	var space := BuildSpace.of(StructureLayer.new(),TerrainEditAuthority.create(TerrainEdits.new(),natural))
	var walls := _walls(generator)
	check(walls.size()>0,"Seed %s: walls round the spawn (%d)" % [SEED,walls.size()])
	var sample: Variant = _natural_walls(space,walls)
	_hollow_wall()
	_slanted_corner()
	_edge_top()
	if sample!=null: _carve(natural,sample)
	print("FACE ANCHOR TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

## Every wall and step face of the chunks round the spawn: [a, b, bottom,
## top] (ground points and heights).
func _walls(generator: TerracedWorldGenerator) -> Array:
	var home := ChunkRuntimeCoordinator.coord_for_position(TerracedWorldGenerator.SPAWN)
	var result := []
	for cy in range(home.y-CHUNK_RADIUS,home.y+CHUNK_RADIUS+1):
		for cx in range(home.x-CHUNK_RADIUS,home.x+CHUNK_RADIUS+1):
			var coord := ChunkCoord.create(cx,cy)
			var data := TerrainContourMesher.mesh(generator.cells_around(coord,RING),cx*CHUNK_CELLS,cy*CHUNK_CELLS,generator.edge_seed())
			for key: String in ["walls","steps"]:
				for quad: Array in _quads(data[key]): result.append(quad+[key])
	return result

## [[a, b, bottom, top], ...] of a face list of wall quads.
static func _quads(faces: PackedVector3Array) -> Array:
	var result := []
	for first in range(0,faces.size()-QUAD+1,QUAD):
		var a := Vector2(faces[first].x,faces[first].z)
		var b := a
		var bottom := faces[first].y
		var top := bottom
		for index in range(first,first+QUAD):
			var corner := faces[index]
			bottom = minf(bottom,corner.y)
			top = maxf(top,corner.y)
			var at := Vector2(corner.x,corner.z)
			if at.distance_to(a)>MATCH: b = at
		if a.distance_to(b)>MATCH and top-bottom>MATCH: result.append([a,b,bottom,top])
	return result

## The natural walls hit as the aim meets them, from their low side. Returns
## one off-edge, axis-facing hit [point, normal] for the carve check (null
## without one).
func _natural_walls(space: BuildSpace, walls: Array) -> Variant:
	var hits := 0
	var off_edge := 0
	var sides := 0
	var unsided := 0
	var faulty: Array[String] = []
	var residual: Array[String] = []
	var sample: Variant = null
	for wall: Array in walls:
		var a: Vector2 = wall[0]
		var b: Vector2 = wall[1]
		var middle := (a+b)*0.5
		var across := (b-a).normalized().orthogonal()
		# The normal points to the low side, where the ray comes from (the
		# aim turns every normal toward the ray, RiftToolAim.facing): the
		# side the stored ground lies lower on, nearest first.
		var held := 0
		for probe: float in SIDE_PROBES:
			held = space.height(_column(middle-across*probe))-space.height(_column(middle+across*probe))
			if held!=0: break
		if held==0:
			unsided += 1
			continue
		if held<0:
			across = -across
			held = -held
		var normal := Vector3(across.x,0.0,across.y)
		var axis := maxf(absf(across.x),absf(across.y))>=AXIS_FACING
		for share: float in HEIGHTS:
			var point := Vector3(middle.x,lerpf(float(wall[2]),float(wall[3]),share),middle.y)
			var step := floori(point.y/STEP)
			var anchor := FaceAnchor.of_hit(space,point,normal,FaceAnchor.GROUND)
			hits += 1
			var inside := _off_edge(point,across)
			if inside: off_edge += 1
			var where := "%s %.2f m %s %s" % [wall[4],float(wall[3])-float(wall[2]),point,across]
			# The contour's two fallbacks: no rock fits (no anchor), or the top
			# nearest the hit lies beyond the slack. Only these count as the
			# bounded residual; every other fault counts alone.
			var fallback := ""
			if anchor==null: fallback = "no anchor"
			elif anchor.face==FaceAnchor.Face.UP:
				var off := anchor.band.y-roundi(point.y/STEP)
				if absi(off)>FaceAnchor.CONTOUR_SLACK: fallback = "a wall of %d steps read as a top %d steps off" % [held,off]
			if not fallback.is_empty():
				# Read apart from the anchor: a rock column that holds the hit
				# with air beside it toward the ray was there to be found.
				var rock: Variant = _rock_near(space,point,across)
				if rock!=null: faulty.append(where+": %s although %s holds it" % [fallback,rock])
				else: residual.append(where+": "+fallback)
				continue
			if anchor.face==FaceAnchor.Face.UP: continue
			# The drawn contour lies up to CONTOUR_SLACK steps off the stored
			# runs: the hit's step clamped into its column's nearest run.
			var run := _nearest(space.ground_runs(anchor.column),step)
			var at := clampi(step,run.x,run.y-1)
			var wrong := ""
			if anchor.face!=FaceAnchor.Face.SIDE: wrong = "face %d" % anchor.face
			elif run==FaceAnchor.NO_RUN or maxi(run.x-step,step-(run.y-1))>FaceAnchor.CONTOUR_SLACK: wrong = "column %s holds no run near step %d" % [anchor.column,step]
			elif at<anchor.band.x or at>=anchor.band.y: wrong = "band %s misses step %d" % [anchor.band,at]
			elif not space.air(anchor.air_column,anchor.air_bottom,anchor.air_bottom+1): wrong = "air cell %s at %d is solid" % [anchor.air_column,anchor.air_bottom]
			if not wrong.is_empty():
				faulty.append(where+": "+wrong)
				continue
			sides += 1
			if inside and axis and sample==null and anchor.band.y+TerrainHollows.ROOF<=space.height(anchor.column): sample = [point,normal]
	check(off_edge>=MIN_OFF_EDGE,"Walls drawn inside their columns are hit (%d of %d hits)" % [off_edge,hits])
	check(faulty.is_empty(),"A natural wall's side face lies on the column holding it, its band holds the hit and the cell in front is air (%d of %d hits wrong, %d sides, %d walls without a lower side: %s)" % [faulty.size(),hits,sides,unsided,", ".join(faulty.slice(0,4))])
	check(residual.size()*RESIDUAL_SHARE<=hits,"At most one hit in %d reads beyond the contour's slack or without an anchor (%d of %d: %s)" % [RESIDUAL_SHARE,residual.size(),hits,", ".join(residual.slice(0,3))])
	return sample

## A hollow under (4, 4) of a flat ground: its side wall toward (5, 4), hit
## from inside the hollow, belongs to (5, 4) and places into the hollow.
func _hollow_wall() -> void:
	var generator := _generator()
	var space := BuildSpace.of(StructureLayer.new(),TerrainEditAuthority.create(TerrainEdits.new(),TerrainNaturalField.create(generator))).prospect()
	for z in range(2,7):
		for x in range(2,7):
			space.override_height(Vector2i(x,z),12)
			space.override_spans(Vector2i(x,z),PackedInt32Array())
	space.override_spans(Vector2i(4,4),PackedInt32Array([4,8]))
	var point := Vector3(5.0*SIZE,5.4*STEP,4.5*SIZE)
	var anchor := FaceAnchor.of_hit(space,point,Vector3.LEFT,FaceAnchor.GROUND)
	check(anchor!=null and anchor.face==FaceAnchor.Face.SIDE and anchor.column==Vector2i(5,4) and anchor.air_column==Vector2i(4,4)
		and anchor.band==Vector2i(4,6) and anchor.place_bottom(2)==4,"A hollow's side wall belongs to the rock beside it and places into the hollow (%s)" % ("none" if anchor==null else anchor.key()))

## A rock pair (4, 4) and (4, 5) on low ground, hit at (4, 4)'s corner
## toward +x +z by a slanted face: (5, 4) is open, so the face looks along
## +x into it and the block placed there is held by the rock it touches.
func _slanted_corner() -> void:
	var generator := _generator()
	var space := BuildSpace.of(StructureLayer.new(),TerrainEditAuthority.create(TerrainEdits.new(),TerrainNaturalField.create(generator))).prospect()
	for z in range(1,9):
		for x in range(1,9):
			space.override_height(Vector2i(x,z),4)
			space.override_spans(Vector2i(x,z),PackedInt32Array())
	space.override_height(Vector2i(4,4),12)
	space.override_height(Vector2i(4,5),12)
	var point := Vector3(4.95*SIZE,8.4*STEP,4.9*SIZE)
	var anchor := FaceAnchor.of_hit(space,point,Vector3(1.0,0.0,1.0).normalized(),FaceAnchor.GROUND)
	check(anchor!=null and anchor.face==FaceAnchor.Face.SIDE and anchor.column==Vector2i(4,4) and anchor.air_column==Vector2i(5,4)
		and anchor.side==FaceAnchor.dir_of(Vector2(1,0)),"A slanted corner with an open side faces into that side, not the diagonal cell (%s)" % ("none" if anchor==null else anchor.key()))

## A column (4, 4) raised over low ground, its top hit right on its +x edge:
## the anchor is that top, not the low column (5, 4) the edge reads as.
func _edge_top() -> void:
	var generator := _generator()
	var space := BuildSpace.of(StructureLayer.new(),TerrainEditAuthority.create(TerrainEdits.new(),TerrainNaturalField.create(generator))).prospect()
	for z in range(1,9):
		for x in range(1,9):
			space.override_height(Vector2i(x,z),4)
			space.override_spans(Vector2i(x,z),PackedInt32Array())
	space.override_height(Vector2i(4,4),12)
	var anchor := FaceAnchor.of_hit(space,Vector3(5.0*SIZE,12.0*STEP,4.5*SIZE),Vector3.UP,FaceAnchor.GROUND)
	check(anchor!=null and anchor.face==FaceAnchor.Face.UP and anchor.column==Vector2i(4,4) and anchor.band==Vector2i(10,12),
		"A top hit on its column's edge names that top (%s)" % ("none" if anchor==null else anchor.key()))

## The break a wall anchor sends carves its band inside the wall: a niche,
## the wall's top stays.
func _carve(natural: TerrainNaturalField, sample: Array) -> void:
	var edits := TerrainEdits.new()
	var authority := TerrainEditAuthority.create(edits,natural)
	authority.actor_position = func(_actor: String) -> Variant: return _stand
	authority.gate.clock = _tick
	var space := BuildSpace.of(StructureLayer.new(),authority)
	var anchor := FaceAnchor.of_hit(space,sample[0],sample[1],FaceAnchor.GROUND)
	var top := authority.height(anchor.column)
	_stand = (sample[0] as Vector3)+(sample[1] as Vector3)
	var fields: Dictionary = RiftToolBreak.plan(anchor,"")[RiftToolBreak.TERRAIN]
	var intent := {"intent_id":"f1","actor":ACTOR,"center":[anchor.column.x,anchor.column.y],"size":1,"style":"hard","base_revision":authority.revision()}
	intent.merge(fields)
	var result := authority.submit(intent)
	check(bool(result.ok),"Breaking a wall's band is not refused (%s)" % str(result.get("reason","")))
	if not bool(result.ok): return
	var runs := space.ground_runs(anchor.column)
	check(authority.height(anchor.column)==top and not BuildSpace.covers(runs,anchor.band.x) and not BuildSpace.covers(runs,anchor.band.y-1),
		"It carves the band %s inside the wall and keeps the wall's top %d (runs %s)" % [anchor.band,top,runs])

## Whether `point` lies inside its column along `across` (off the column
## edge by more than the aim's inset): the same-column case.
static func _off_edge(point: Vector3, across: Vector2) -> bool:
	var along := point.x if absf(across.x)>=absf(across.y) else point.z
	var into := fposmod(along,SIZE)
	return minf(into,SIZE-into)>RiftTool.AIM_INSET

## A column within one of the hit's (its 3 x 3) whose ground holds the hit's
## step and that has an air cell beside it (8 neighbours) on the side the
## ray comes from at that step: a rock the anchor could name. Null for none.
static func _rock_near(space: BuildSpace, point: Vector3, across: Vector2) -> Variant:
	var inside := point-Vector3(across.x,0.0,across.y)*RiftTool.AIM_INSET
	var home := TerrainEdits.column_at(inside.x,inside.z)
	var step := floori(inside.y/STEP)
	for dz in range(-1,2):
		for dx in range(-1,2):
			var rock := home+Vector2i(dx,dz)
			if not BuildSpace.covers(space.ground_runs(rock),step): continue
			for ez in range(-1,2):
				for ex in range(-1,2):
					var beside := Vector2i(ex,ez)
					if beside==Vector2i.ZERO or Vector2(beside).dot(across)<=0.0: continue
					if space.air(rock+beside,step,step+1): return rock
	return null

## The run of `runs` nearest step `at` (FaceAnchor.NO_RUN for none).
static func _nearest(runs: Array[Vector2i], at: int) -> Vector2i:
	var best := FaceAnchor.NO_RUN
	var miss := 1<<30
	for run: Vector2i in runs:
		var off := maxi(0,maxi(run.x-at,at-(run.y-1)))
		if off<miss:
			miss = off
			best = run
	return best

static func _generator() -> TerracedWorldGenerator:
	return TerracedWorldGenerator.create(WorldSeed.create(SEED),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)

static func _column(at: Vector2) -> Vector2i:
	return TerrainEdits.column_at(at.x,at.y)

func _tick() -> int:
	_clock += TICK
	return _clock
