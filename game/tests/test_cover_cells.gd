extends SceneTree
## The trail's cells (GroundCoverTrail, GroundCoverTrailCells; user
## 2026-11-01: every ground pixel a real cell), on data without a world:
##   * a cell is the tops' texel, and the grid's steps are TerrainTexel's;
##   * a print presses its floor to its depth and keeps a deeper one, lays
##     the rim's share of what it pressed out round it to the unit and
##     throws the rest: the cells' sum says so;
##   * sliding loses no unit, between full and empty cells too, and comes
##     to rest;
##   * a print across four tiles below zero reads cell for cell like the
##     same print pressed into one buffer, it slides on across the tiles'
##     borders without losing a unit, and a tick on a worker leaves what a
##     tick at once leaves;
##   * a stamp out of the map's reach is refused; a tile a whole map away
##     takes the slot, and the cells it held are gone;
##   * a tick planned before a reset is dropped;
##   * the stamps out with a tick count against the most that may wait;
##   * a print left alone closes in its matter's time, cell by cell, and
##     its tile is given up; without a time it stays; a fresh print in a
##     tile that waited long for its turn lies at its full depth;
##   * a world entering the tree (another world, the overworld back from a
##     cave) starts without the prints of the one before;
##   * ground without a layer takes no print, no rim and nothing that
##     slides; a quadrant told with half a layer keeps its bare half
##     untouched, one never told takes no print, a cover built anew without
##     its layer clears the prints it held, and with it back takes them;
##   * back from a cave (its world out of the tree and in again) a quadrant
##     built before still takes prints after a neighbour's cover was built
##     anew.

const Cells := preload("res://scripts/world/cover/ground_cover_trail_cells.gd")
const Tick := preload("res://scripts/world/cover/ground_cover_trail_tick.gd")
## A region for the pure checks (cells) and a stamp like a heavy foot's.
const REGION := Rect2i(-40,-30,80,60)
const FOOT_ACROSS := 0.14
const FOOT_ALONG := 0.2
const FOOT_UNITS := 18
const HEADING := Vector2(0.6,0.8)
## _tiles: what slid may lie this many cells past the stamp's own.
const SPREAD := 12
## Passes a region may slide before it must be at rest.
const REST_PASSES := 400
const TICKS := 4
## _closing: a print's time to close (s), and the clock's start (msec).
const CLOSE_SECONDS := 2.0
const CLOCK_START := 5000
## _ground: a quadrant's side (m), its layer's depth (m), the ticks a print
## gets to come to rest, and how far from the layer's edge a cell is surely
## on one side of it (the layer is read COARSE cells apart).
const QUADRANT := GroundCoverField.QUADRANT_METRES
const LAYER_DEPTH := 0.3
const REST_TICKS := 40
const EDGE_SLACK := 0.3
## _closing: an older print this many cells beside the fresh one, in its tile.
const BESIDE_CELLS := 30
const EPSILON := 0.00001

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	_grid()
	_press()
	_furrow()
	_slide()
	_full_cells()
	_tiles()
	_worker()
	_reach()
	_reset()
	_waiting()
	_closing()
	_worlds()
	_bare_cells()
	_ground()
	_cave_return()
	print("COVER CELLS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

## Untouched cells over `rect`.
static func _region(rect: Rect2i) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(rect.get_area()*Cells.BYTES)
	for at in range(0,bytes.size(),Cells.BYTES): bytes[at] = Cells.REST
	return bytes

## The middle of cell `at` on the ground.
static func _middle(at: Vector2i) -> Vector2:
	return TerrainTexel.centre(Vector2(at))

static func _stamp(at: Vector2, units: int, matter: int) -> Dictionary:
	return {"x":at.x,"z":at.y,"across":FOOT_ACROSS,"along":FOOT_ALONG,"dir":HEADING.normalized(),"units":units,"matter":matter}

## The cells lying `units` under their rest.
static func _at_depth(bytes: PackedByteArray, units: int) -> int:
	var count := 0
	for at in range(0,bytes.size(),Cells.BYTES):
		if bytes[at]==Cells.REST-units: count += 1
	return count

static func _height(bytes: PackedByteArray, rect: Rect2i, at: Vector2i) -> int:
	return bytes[((at.y-rect.position.y)*rect.size.x+at.x-rect.position.x)*Cells.BYTES]

func _grid() -> void:
	var same := true
	var steps := true
	for at: Vector2i in [Vector2i(0,0),Vector2i(-1,-1),Vector2i(517,-2043),Vector2i(-90211,3777)]:
		var middle := _middle(at)
		same = same and Cells.cell_of(middle.x,middle.y)==at
		var folded := Vector2(Cells.U_METRES*(at.x+0.5)+Cells.V_METRES*(at.y+0.5),Cells.V_METRES*(at.y+0.5)-Cells.U_METRES*(at.x+0.5))
		steps = steps and folded.distance_to(middle)<EPSILON*maxf(1.0,middle.length())
	check(same,"a cell is the tops' texel under its middle")
	check(steps,"the grid's steps unfold as TerrainTexel.centre does")

func _press() -> void:
	for matter: int in Cells.RULES:
		var bytes := _region(REGION)
		var stamp := _stamp(_middle(Vector2i.ZERO),FOOT_UNITS,matter)
		check(REGION.encloses(Cells.stamp_rect(stamp)),"matter %d: the region holds the stamp" % matter)
		var first := Cells.press(bytes,REGION,stamp)
		check(_height(bytes,REGION,Vector2i.ZERO)==Cells.REST-FOOT_UNITS,"matter %d: the floor lies at the print's depth" % matter)
		check(int(first.removed)>0 and int(first.laid)==int(first.removed)*int(Cells.RULES[matter].rim)/Cells.SHARES,"matter %d: the rim's share is laid to the unit" % matter)
		check(Cells.volume(bytes)==int(first.laid)-int(first.removed),"matter %d: the cells hold what was laid less what was pressed out" % matter)
		var again := Cells.press(bytes,REGION,_stamp(_middle(Vector2i.ZERO),FOOT_UNITS/3,matter))
		check(_height(bytes,REGION,Vector2i.ZERO)==Cells.REST-FOOT_UNITS,"matter %d: a deeper print is kept" % matter)
		check(int(again.removed)==0,"matter %d: a shallow step in a deep print presses nothing out" % matter)

## A print that overlaps an older one lays no rim into it: a row of them is
## a clean furrow, its rim along its sides and before it.
func _furrow() -> void:
	for matter: int in Cells.RULES:
		var bytes := _region(REGION)
		Cells.press(bytes,REGION,_stamp(_middle(Vector2i.ZERO),FOOT_UNITS,matter))
		var first := bytes.duplicate()
		var ahead := _middle(Vector2i.ZERO)+HEADING.normalized()*FOOT_ALONG
		var second := Cells.press(bytes,REGION,_stamp(ahead,FOOT_UNITS,matter))
		var raised := 0
		for at in range(0,bytes.size(),Cells.BYTES):
			if first[at]<Cells.REST and bytes[at]>first[at]: raised += 1
		check(raised==0,"matter %d: a print's rim is not laid into the print behind it" % matter)
		check(int(second.removed)>0 and int(second.laid)==int(second.removed)*int(Cells.RULES[matter].rim)/Cells.SHARES,"matter %d: its rim's share lies round the two all the same" % matter)

func _slide() -> void:
	for matter: int in Cells.RULES:
		var bytes := _region(REGION)
		Cells.press(bytes,REGION,_stamp(_middle(Vector2i.ZERO),FOOT_UNITS,matter))
		var held := Cells.volume(bytes)
		var kept := true
		var passes := 0
		while passes<REST_PASSES and not Cells.relax(bytes,REGION.size.x,REGION.size.y,passes%2==1).is_empty():
			kept = kept and Cells.volume(bytes)==held
			passes += 1
		check(kept,"matter %d: sliding loses no unit" % matter)
		check(passes<REST_PASSES,"matter %d: the print comes to rest" % matter)
	# Sand holds no wall that steep: once it rests less of the print's
	# floor lies at its full depth.
	var sand := _region(REGION)
	Cells.press(sand,REGION,_stamp(_middle(Vector2i.ZERO),FOOT_UNITS,Cells.Matter.SAND))
	var pressed := _at_depth(sand,FOOT_UNITS)
	for pass_index in range(REST_PASSES): Cells.relax(sand,REGION.size.x,REGION.size.y,pass_index%2==1)
	check(pressed>0 and _at_depth(sand,FOOT_UNITS)<pressed,"sand: the walls slump into the print")

## Full and empty cells side by side: nothing wraps, nothing is lost.
func _full_cells() -> void:
	var rect := Rect2i(0,0,24,24)
	var bytes := _region(rect)
	var loose := Cells.Matter.SAND | (Cells.Grain.LOOSE<<Cells.GRAIN_SHIFT)
	for v in range(rect.size.y):
		for u in range(rect.size.x):
			var at := (v*rect.size.x+u)*Cells.BYTES
			bytes[at] = Cells.TOP if (u/4+v/4)%2==0 else 0
			bytes[at+1] = loose
	var held := Cells.volume(bytes)
	var kept := true
	var passes := 0
	while passes<REST_PASSES and not Cells.relax(bytes,rect.size.x,rect.size.y,passes%2==1).is_empty():
		kept = kept and Cells.volume(bytes)==held
		passes += 1
	check(kept,"full and empty cells: no unit is lost")
	check(passes>0 and passes<REST_PASSES,"full and empty cells: they slide and come to rest")

## A print over the corner of four tiles, below zero.
func _tiles() -> void:
	var corner := Vector2i(-3*GroundCoverTrail.TILE,-2*GroundCoverTrail.TILE)
	var at := _middle(corner)
	var trail := GroundCoverTrail.new()
	trail.stamp(at.x,at.y,FOOT_ACROSS,FOOT_ALONG,HEADING,float(FOOT_UNITS)/Cells.UNITS_PER_METRE,Cells.Matter.SAND)
	var stamp := _stamp(at,FOOT_UNITS,Cells.Matter.SAND)
	var rect := Cells.stamp_rect(stamp).grow(Tick.WAKE)
	var bytes := _region(rect)
	Cells.press(bytes,rect,stamp)
	# The trail's first tick slides the stamp's own rectangle, backwards.
	Cells.relax(bytes,rect.size.x,rect.size.y,true)
	trail.step(at.x,at.y)
	var same := true
	for v in range(rect.position.y,rect.end.y):
		for u in range(rect.position.x,rect.end.x):
			var held := trail.cell(Vector2i(u,v))
			var index := ((v-rect.position.y)*rect.size.x+u-rect.position.x)*Cells.BYTES
			same = same and held.x==bytes[index] and held.y==bytes[index+1]
	check(same,"a print over four tiles reads like one buffer's")
	check(trail.has_work(),"the sand print still slides after its first tick")
	var kept := true
	for tick in range(TICKS):
		trail.step(at.x,at.y)
		var sum := 0
		var wide := rect.grow(SPREAD)
		for v in range(wide.position.y,wide.end.y):
			for u in range(wide.position.x,wide.end.x): sum += trail.cell(Vector2i(u,v)).x-Cells.REST
		kept = kept and sum==Cells.volume(bytes)
	check(kept,"sliding across the tiles' borders loses no unit")
	check(trail.cell(corner).x<Cells.REST and trail.cell(corner-Vector2i.ONE).x<Cells.REST,"the print lies on both sides of the tiles' corner")
	check(is_equal_approx(trail.height_at(at.x,at.y),float(trail.cell(corner).x-Cells.REST)/Cells.UNITS_PER_METRE),"height_at reads the cell under a point")

## A tick on a worker (flush) leaves the cells a tick at once (step) leaves.
func _worker() -> void:
	var at := _middle(Vector2i(900,-700))
	var at_once := GroundCoverTrail.new()
	var on_worker := GroundCoverTrail.new()
	for trail: GroundCoverTrail in [at_once,on_worker]: trail.stamp(at.x,at.y,FOOT_ACROSS,FOOT_ALONG,Vector2.ZERO,float(FOOT_UNITS)/Cells.UNITS_PER_METRE,Cells.Matter.SNOW)
	at_once.step(at.x,at.y)
	on_worker.flush(at.x,at.y)
	on_worker.settle()
	var rect := Cells.stamp_rect(_stamp(at,FOOT_UNITS,Cells.Matter.SNOW))
	var same := true
	for v in range(rect.position.y,rect.end.y):
		for u in range(rect.position.x,rect.end.x): same = same and at_once.cell(Vector2i(u,v))==on_worker.cell(Vector2i(u,v))
	check(same and on_worker.cell(Cells.cell_of(at.x,at.y)).x==Cells.REST-FOOT_UNITS,"a tick on a worker leaves the cells a tick at once leaves")
	check(int(on_worker.stats.ticks)==1 and int(on_worker.stats.dropped)==0,"the worker's tick was taken")

func _reach() -> void:
	var trail := GroundCoverTrail.new()
	var here := Vector2i(40,40)
	var at := _middle(here)
	var depth := float(FOOT_UNITS)/Cells.UNITS_PER_METRE
	# Past the map's reach round the focus: refused, nothing held.
	var far := _middle(here+Vector2i(GroundCoverTrail.REACH+GroundCoverTrail.TILE,0))
	trail.stamp(far.x,far.y,FOOT_ACROSS,FOOT_ALONG,Vector2.ZERO,depth,Cells.Matter.SNOW)
	trail.step(at.x,at.y)
	check(int(trail.stats.refused)==1 and not trail.has_work(),"a stamp out of the map's reach is refused")
	trail.stamp(at.x,at.y,FOOT_ACROSS,FOOT_ALONG,Vector2.ZERO,depth,Cells.Matter.SNOW)
	trail.step(at.x,at.y)
	check(trail.cell(here).x==Cells.REST-FOOT_UNITS,"a print lies where it was pressed")
	# A whole map along u the next tile takes the same slot.
	var beyond := here+Vector2i(GroundCoverTrail.TILES*GroundCoverTrail.TILE,0)
	var there := _middle(beyond)
	trail.stamp(there.x,there.y,FOOT_ACROSS,FOOT_ALONG,Vector2.ZERO,depth,Cells.Matter.SNOW)
	trail.step(there.x,there.y)
	check(trail.cell(beyond).x==Cells.REST-FOOT_UNITS,"a tile a whole map away holds its print")
	check(trail.cell(here).x==Cells.REST,"the tile that held the slot before is gone")

func _reset() -> void:
	var trail := GroundCoverTrail.new()
	var here := Vector2i(-300,220)
	var at := _middle(here)
	trail.stamp(at.x,at.y,FOOT_ACROSS,FOOT_ALONG,Vector2.ZERO,float(FOOT_UNITS)/Cells.UNITS_PER_METRE,Cells.Matter.ASH)
	trail.flush(at.x,at.y)
	trail.reset()
	trail.settle()
	check(int(trail.stats.dropped)==1,"a tick planned before a reset is dropped")
	check(trail.cell(here).x==Cells.REST and not trail.has_work(),"after a reset no print is left")

## The stamps handed to a tick still count while it is out.
func _waiting() -> void:
	var trail := GroundCoverTrail.new()
	var at := _middle(Vector2i(10,10))
	var depth := float(FOOT_UNITS)/Cells.UNITS_PER_METRE
	for index in range(GroundCoverTrail.MAX_WAITING): trail.stamp(at.x+index*0.01,at.y,FOOT_ACROSS,FOOT_ALONG,Vector2.ZERO,depth,Cells.Matter.SNOW)
	trail.flush(at.x,at.y)
	trail.stamp(at.x,at.y,FOOT_ACROSS,FOOT_ALONG,Vector2.ZERO,depth,Cells.Matter.SNOW)
	check(int(trail.stats.refused)==1,"a stamp past the most that may wait is refused while the tick is out")
	trail.settle()
	trail.stamp(at.x,at.y,FOOT_ACROSS,FOOT_ALONG,Vector2.ZERO,depth,Cells.Matter.SNOW)
	check(int(trail.stats.refused)==1 and int(trail.stats.stamps)==GroundCoverTrail.MAX_WAITING+1,"once the tick is taken a stamp is taken again")

## The one trail of every world forgets its prints when a world's cover
## field enters the tree.
func _worlds() -> void:
	var trail := GroundCover.trail()
	var here := Vector2i(77,-41)
	var at := _middle(here)
	trail.stamp(at.x,at.y,FOOT_ACROSS,FOOT_ALONG,Vector2.ZERO,float(FOOT_UNITS)/Cells.UNITS_PER_METRE,Cells.Matter.SNOW)
	trail.step(at.x,at.y)
	check(trail.cell(here).x<Cells.REST,"a print lies in the trail of every world")
	var field := GroundCoverField.new()
	root.add_child(field)
	check(trail.cell(here).x==Cells.REST and not trail.has_work(),"a world entering the tree starts without the prints before it")
	root.remove_child(field)
	field.free()

## A print nobody steps into again closes with time (user 2026-09-29).
func _closing() -> void:
	var here := Vector2i(5,9)
	var at := _middle(here)
	var depth := float(FOOT_UNITS)/Cells.UNITS_PER_METRE
	var trail := GroundCoverTrail.new()
	trail.close_in(Cells.Matter.SNOW,CLOSE_SECONDS,depth)
	trail.stamp(at.x,at.y,FOOT_ACROSS,FOOT_ALONG,Vector2.ZERO,depth,Cells.Matter.SNOW)
	var clock := CLOCK_START
	trail.step(at.x,at.y,clock)
	check(trail.cell(here).x==Cells.REST-FOOT_UNITS and trail.has_work(),"a fresh print lies at its depth and waits to close")
	var half := roundi(CLOSE_SECONDS*0.5*Tick.MSEC_PER_SECOND/GroundCoverTrail.TICK_MSEC)
	for tick in range(half):
		clock += GroundCoverTrail.TICK_MSEC
		trail.step(at.x,at.y,clock)
	var midway := trail.cell(here).x
	check(midway>Cells.REST-FOOT_UNITS and midway<Cells.REST,"half its time on, a print has closed in part")
	for tick in range(half*2):
		clock += GroundCoverTrail.TICK_MSEC
		trail.step(at.x,at.y,clock)
	check(trail.cell(here).x==Cells.REST,"after its time a print left alone is gone")
	check(not trail.has_work() and trail.backlog()==0,"and with it its tile: nothing is left to tick for")
	# Without a time a print stays.
	var lasting := GroundCoverTrail.new()
	lasting.stamp(at.x,at.y,FOOT_ACROSS,FOOT_ALONG,Vector2.ZERO,depth,Cells.Matter.SNOW)
	lasting.step(at.x,at.y,CLOCK_START)
	lasting.step(at.x,at.y,CLOCK_START+roundi(CLOSE_SECONDS*4.0*Tick.MSEC_PER_SECOND))
	check(lasting.cell(here).x==Cells.REST-FOOT_UNITS,"a print in a matter without a closing time stays")
	# A step into a tile whose last turn lies a whole closing time back: the
	# old print beside it is gone, the fresh one does not age by that wait.
	var waited := GroundCoverTrail.new()
	waited.close_in(Cells.Matter.SNOW,CLOSE_SECONDS,depth)
	var beside := here+Vector2i(BESIDE_CELLS,0)
	var old_at := _middle(beside)
	waited.stamp(old_at.x,old_at.y,FOOT_ACROSS,FOOT_ALONG,Vector2.ZERO,depth,Cells.Matter.SNOW)
	waited.step(at.x,at.y,CLOCK_START)
	check(waited.cell(beside).x==Cells.REST-FOOT_UNITS,"the old print lies in the tile")
	waited.stamp(at.x,at.y,FOOT_ACROSS,FOOT_ALONG,Vector2.ZERO,depth,Cells.Matter.SNOW)
	waited.step(at.x,at.y,CLOCK_START+roundi(CLOSE_SECONDS*Tick.MSEC_PER_SECOND))
	check(waited.cell(here).x==Cells.REST-FOOT_UNITS,"a fresh print in a tile that waited lies at its full depth")
	check(waited.cell(beside).x==Cells.REST,"and the old print beside it has closed by that time")

## Cells of ground without a layer beside a print: nothing reaches them.
func _bare_cells() -> void:
	var bytes := _region(REGION)
	# No layer on the cells left of the region's middle.
	for v in range(REGION.size.y):
		for u in range(REGION.size.x/2): bytes[(v*REGION.size.x+u)*Cells.BYTES+1] = Cells.OFF
	var pressed := Cells.press(bytes,REGION,_stamp(_middle(Vector2i.ZERO),FOOT_UNITS,Cells.Matter.SAND))
	check(int(pressed.removed)>0 and Cells.volume(bytes)==int(pressed.laid)-int(pressed.removed),"a print half on bare ground keeps its count")
	var held := Cells.volume(bytes)
	var passes := 0
	while passes<REST_PASSES and not Cells.relax(bytes,REGION.size.x,REGION.size.y,passes%2==1).is_empty(): passes += 1
	var untouched := true
	for v in range(REGION.size.y):
		for u in range(REGION.size.x/2):
			var at := (v*REGION.size.x+u)*Cells.BYTES
			untouched = untouched and bytes[at]==Cells.REST and bytes[at+1]==Cells.OFF
	check(untouched,"bare ground takes no print, no rim and nothing that slides")
	check(Cells.volume(bytes)==held and passes<REST_PASSES,"beside bare ground sliding loses no unit and comes to rest")

## A layer over one quadrant, `depth_of` (x, z) m deep, as GroundCoverTrail
## is told it.
static func _layer(origin: Vector2, depth_of: Callable) -> Dictionary:
	var pad := GroundCoverLayer.VERTEX_PAD
	var span := int(QUADRANT/GroundCoverLayer.STEP)+1+2*pad
	var depths := PackedFloat32Array()
	for j in range(span):
		for i in range(span): depths.append(float(depth_of.call(origin.x+(i-pad)*GroundCoverLayer.STEP,origin.y+(j-pad)*GroundCoverLayer.STEP)))
	return {"origin":origin,"span":span,"depths":depths}

## [cells of a print round world `at` pressed under their rest, whether
## every cell surely on bare ground (x under `edge`) is untouched and OFF].
func _print_round(trail: GroundCoverTrail, at: Vector2, edge: float) -> Array:
	var rect := Cells.stamp_rect(_stamp(at,FOOT_UNITS,Cells.Matter.SAND)).grow(SPREAD)
	var pressed := 0
	var bare := true
	for v in range(rect.position.y,rect.end.y):
		for u in range(rect.position.x,rect.end.x):
			var held := trail.cell(Vector2i(u,v))
			if held.x<Cells.REST: pressed += 1
			if _middle(Vector2i(u,v)).x<edge-EDGE_SLACK: bare = bare and held==Vector2i(Cells.REST,Cells.OFF)
	return [pressed,bare]

## Prints lie only where a told quadrant's layer does.
func _ground() -> void:
	var trail := GroundCoverTrail.new()
	var depth := float(FOOT_UNITS)/Cells.UNITS_PER_METRE
	var middle := Vector2(QUADRANT,QUADRANT)*0.5
	# The quadrant at the origin: a layer on its half toward +x.
	var half: Array[Dictionary] = [_layer(Vector2.ZERO,func(x: float, _z: float) -> float: return LAYER_DEPTH if x>=middle.x else 0.0)]
	trail.ground(Vector2.ZERO,QUADRANT,half)
	trail.stamp(middle.x,middle.y,FOOT_ACROSS,FOOT_ALONG,HEADING,depth,Cells.Matter.SAND)
	for tick in range(REST_TICKS): trail.step(middle.x,middle.y)
	var on_edge := _print_round(trail,middle,middle.x)
	check(int(on_edge[0])>0,"a print on a layer's edge is pressed where the layer lies")
	check(bool(on_edge[1]),"and the bare half beside it stays untouched, sliding and all")
	# The quadrant beside it was never told: no layer there.
	var untold := middle+Vector2(QUADRANT,0.0)
	trail.stamp(untold.x,untold.y,FOOT_ACROSS,FOOT_ALONG,HEADING,depth,Cells.Matter.SAND)
	for tick in range(REST_TICKS): trail.step(middle.x,middle.y)
	check(int(_print_round(trail,untold,INF)[0])==0,"a quadrant never told takes no print")
	# Its cover built anew without the layer: the prints it held are gone.
	var none: Array[Dictionary] = []
	trail.ground(Vector2.ZERO,QUADRANT,none)
	trail.step(middle.x,middle.y)
	# (Its tiles, at rest again, are given up: no cell says OFF any more.)
	check(int(_print_round(trail,middle,-INF)[0])==0,"a cover built anew without its layer clears the prints it held")
	# And with a layer all over it: its cells take prints again.
	var whole: Array[Dictionary] = [_layer(Vector2.ZERO,func(_x: float, _z: float) -> float: return LAYER_DEPTH)]
	trail.ground(Vector2.ZERO,QUADRANT,whole)
	var inside := middle-Vector2(QUADRANT*0.25,0.0)
	trail.stamp(inside.x,inside.y,FOOT_ACROSS,FOOT_ALONG,HEADING,depth,Cells.Matter.SAND)
	for tick in range(REST_TICKS): trail.step(middle.x,middle.y)
	check(int(_print_round(trail,inside,-INF)[0])>0,"the layer back, its cells take prints again")

## The overworld parked for a cave and back: its quadrants are not built
## again, so the cover's queue tells the trail their layers anew.
func _cave_return() -> void:
	var field := GroundCoverField.new()
	root.add_child(field)
	var builds: GroundCoverQueue = field._builds
	var beside_origin := Vector2(QUADRANT,0.0)
	var deep := func(_x: float, _z: float) -> float: return LAYER_DEPTH
	var first: Array[Dictionary] = [_layer(Vector2.ZERO,deep)]
	var beside: Array[Dictionary] = [_layer(beside_origin,deep)]
	builds.built("chunk|0",Vector2.ZERO,first)
	builds.built("chunk|1",beside_origin,beside)
	root.remove_child(field)
	root.add_child(field)
	# One quadrant's cover is built anew; its neighbour's is as it was.
	builds.built("chunk|0",Vector2.ZERO,first)
	var trail := GroundCover.trail()
	var at := beside_origin+Vector2(QUADRANT,QUADRANT)*0.5
	trail.stamp(at.x,at.y,FOOT_ACROSS,FOOT_ALONG,HEADING,float(FOOT_UNITS)/Cells.UNITS_PER_METRE,Cells.Matter.SAND)
	for tick in range(REST_TICKS): trail.step(at.x,at.y)
	check(int(_print_round(trail,at,-INF)[0])>0,"back from a cave, a quadrant built before still takes prints after its neighbour's cover was built anew")
	root.remove_child(field)
	field.free()
	trail.reset()
