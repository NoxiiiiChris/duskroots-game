class_name GroundCoverTrail
extends RefCounted
## Lasting prints in a ground layer (snow, user 2026-09-29: tracks that stay
## for a while; user 2026-11-01: every ground pixel a real cell, after
## Noita): a map of cells round the focus that every step, landing or blow
## presses into. A cell is a texel of the tops' own grid; what a print does
## to the cells and how they come to rest is GroundCoverTrailCells' (a rim
## thrown up, walls that slide). The layer's shader (ground_layer.gdshader)
## draws them.
##
## The map is cut into tiles of TILE cells, TILES x TILES of them wrapping
## round the focus (toroidal, as before): a tile's slot is a world tile's
## only while the table holds that tile's wrap. Only a touched tile holds
## cells, and only a changed one is written to the renderer (a layer of an
## array), UPLOADS_PER_FRAME of them a frame at most.
##
## There are two sets of array and table (TrailSet), written in turn: the
## layer draws from one (`cells`, `table`) while the changed tiles go to the
## other, which is drawn once it holds them; then the first one catches up.
## A texture the renderer draws from is never written: in play such a write
## waited for the renderer (28 usec a tile in the mean and up to 4.1 ms,
## against 6 usec and at most 0.06 ms into an array nothing draws: 446
## tiles each, capture_cover_mobs.gd in a window, 2026-11-09; LiquidRipples
## met the same).
##
## The cells are stepped on the world's beat (TICK_MSEC), a tick at a time
## on a worker (GroundCoverTrailTick.run). The worker keeps the tiles it
## works on between its ticks; flush() hands it the stamps that came since
## and takes its result when it is done, never waiting for it: the tiles it
## changed, as this thread's own pictures for the renderer and for cell().
## Prints lie only where a quadrant's layer does: GroundCoverQueue tells
## the trail each quadrant's layers as its cover is built (ground), and the
## cells there learn it anew.
## Left alone, a print closes again in its matter's time (close_in): the
## ticks go on while a tile holds cells, a few tiles swept in each, and a
## tile at rest again is given up.
## Presentation only: nothing is saved or sent.

## A tile's side (cells) and the map's tiles along each axis.
const TILE := GroundCoverTrailCells.TILE
const TILES := 32
const SLOTS := TILES*TILES
## The map holds the cells this far round the focus along each axis: a tile
## less than it has, so no two tiles in reach share a slot (and more than
## GroundCoverField.ACTIVE_METRES along both).
const REACH := (TILES-1)*TILE/2
## The cells are stepped on the world's beat (ms).
const TICK_MSEC := 100
## Cells the regions of one tick may hold: stamps always go, what still
## slides beyond that waits its turn (bench_cover_cells.gd has the readings).
const CELL_BUDGET := 120000
## Stamps waiting for a tick or out with one at most; more are refused and
## counted. Rectangles of cells still sliding kept at most: past that a
## tick's newest are let go (those cells just stay as they lie) and counted.
const MAX_WAITING := 256
const MAX_SLIDING := 2048
## Tiles whose prints close in one tick (the worker sweeps them in turn).
const SWEEP_TILES := 8
## A quadrant's layers are forgotten this far from the focus (m): its cover
## tells them again when it is built there once more.
const GROUND_METRES := 128.0
## A frame's tile writes count as slow past this (usec; stats.upload_slow).
const SLOW_UPLOAD_USEC := 1000
## Tiles written to the renderer in one frame at most, the nearest to the
## focus first (a dense field changes about a hundred tiles a tick,
## bench_cover_cells.gd). The rest follow in the next frames, each with
## what its cells are by then.
const UPLOADS_PER_FRAME := 8
## The set drawn until a moment ago is left alone this many frames: the
## frames still on their way to the screen read it.
const REST_FRAMES := 3
## A print's full depth in a layer (m) unless its style says another
## "dent_metres".
const DENT_METRES := 0.16
## A print without a heading faces this way.
const MIN_HEADING := 0.001
const DEFAULT_HEADING := Vector2(0.0,1.0)
## A table texel holds its tile's wrap along u (low byte, high byte) and
## along v, each raised by WRAP_BIAS; all zero: no tile (a wrap no world
## reaches).
const WRAP_BIAS := 32768
const NO_TILE := Vector2i(2147483647,2147483647)

## One of the two sets the tiles are written to in turn: the tiles' cells,
## a layer a slot, and the table of the tiles they hold.
class TrailSet extends RefCounted:
	var cells: Texture2DArray
	var table: ImageTexture
	var table_image: Image
	var table_dirty := false
	## Slot -> the tile the table names for it (NO_TILE: none).
	var named: Array[Vector2i] = []
	## Slot -> true: the slot's cells changed since this set was written.
	var lacking: Dictionary = {}

	func _init() -> void:
		var layers: Array[Image] = []
		layers.resize(SLOTS)
		layers.fill(GroundCoverTrailCells.blank(TILE,TILE))
		cells = Texture2DArray.new()
		cells.create_from_images(layers)
		table_image = Image.create_empty(TILES,TILES,false,Image.FORMAT_RGBA8)
		table = ImageTexture.create_from_image(table_image)
		named.resize(SLOTS)
		named.fill(NO_TILE)

	## Names `address` as a slot's tile in the table (NO_TILE: none), so
	## the shader draws the slot's cells there and nowhere else.
	func show(slot: int, address: Vector2i) -> void:
		if named[slot]==address: return
		named[slot] = address
		var texel := Color(0,0,0,0)
		if address!=NO_TILE:
			var wrap_u := floori(float(address.x)/TILES)+WRAP_BIAS
			var wrap_v := floori(float(address.y)/TILES)+WRAP_BIAS
			texel = Color(GroundCoverTrailCells.byte(wrap_u & 0xFF),GroundCoverTrailCells.byte(wrap_u >> 8),GroundCoverTrailCells.byte(wrap_v & 0xFF),GroundCoverTrailCells.byte(wrap_v >> 8))
		table_image.set_pixel(slot%TILES,slot/TILES,texel)
		table_dirty = true

	func flush_table() -> void:
		if table_dirty: table.update(table_image)
		table_dirty = false

## The set the layer draws from now (GroundCoverField hands them to the
## layers' materials every frame).
var cells: Texture2DArray
var table: ImageTexture
## Counts since the start (the bench and the tests read them): stamps taken
## and refused, ticks taken and dropped, their regions and cells and the
## tiles they changed, sliding let go past MAX_SLIDING (stilled), tiles
## written to the renderer (uploads) and the sets' turns (swaps), and the time (usec) this thread spent starting
## ticks (plan), taking them (commit) and writing tiles (upload, in the
## frames of upload_frames: the first of them upload_first_usec, the longest
## after it upload_longest_usec, upload_slow of them over SLOW_UPLOAD_USEC)
## and the worker running them.
var stats := {"stamps":0,"refused":0,"ticks":0,"dropped":0,"regions":0,"cells":0,"tiles":0,"stilled":0,"uploads":0,"swaps":0,"upload_frames":0,
	"plan_usec":0,"commit_usec":0,"upload_usec":0,"upload_first_usec":0,"upload_longest_usec":0,"upload_slow":0,"run_usec":0}
var _sets: Array[TrailSet] = [TrailSet.new(),TrailSet.new()]
var _drawn := 0
## The slots being written to the set not drawn, the nearest first; whether
## they bring it ahead of the drawn one; the frames it still rests.
var _round: Array[int] = []
var _ahead := false
var _rest := 0
var _addresses: Array[Vector2i] = []     # slot -> the tile it holds (NO_TILE: none)
var _images: Array[Image] = []           # slot -> its cells as last taken (null: none)
## What the next tick has to do, the oldest first: {stamp} a print to
## press, {rect} cells that still slide, {ground} the cells of a quadrant
## whose cover was built anew; the stamps among them, and the stamps out
## with the tick on a worker.
var _queue: Array[Dictionary] = []
var _waiting := 0
var _flying := 0
## The worker's tiles between its ticks (tile -> bytes), when it swept
## each last (tile -> msec) and where its sweep ended. While a tick is out
## they are the worker's alone.
var _kept: Dictionary = {}
var _swept: Dictionary = {}
var _cursor := 0
## Units a second a print closes by, per GroundCoverTrailCells.Matter (0:
## it stays), and the slots that hold a tile.
var _rates := PackedFloat32Array()
var _held := 0
## Where the layers lie: quadrant -> its layers as told (ground), a
## quadrant's side (m), and what the worker reads of it ({} until the first
## quadrant was told; made anew whenever a quadrant is told, so the worker's
## copy never changes under it). The worker's own: tile -> its layer mask.
var _ground: Dictionary = {}
var _ground_metres := 0.0
var _ground_told: Dictionary = {}
var _ground_changed := false
var _masks: Dictionary = {}
var _focus_metres := Vector2.ZERO
## The tick on a worker, {} without one: {epoch, task, work, out}.
var _job: Dictionary = {}
var _epoch := 0
var _focus := Vector2i.ZERO
var _ticked := 0
var _flip := false

func _init() -> void:
	cells = _sets[_drawn].cells
	table = _sets[_drawn].table
	_addresses.resize(SLOTS)
	_addresses.fill(NO_TILE)
	_images.resize(SLOTS)
	_rates.resize(GroundCoverTrailCells.Matter.size())

## A print `depth` m deep in `matter` closes in `seconds` when left alone
## (0: it stays): shallower ones sooner, a rim with it.
func close_in(matter: int, seconds: float, depth: float) -> void:
	_rates[matter] = depth*GroundCoverTrailCells.UNITS_PER_METRE/seconds if seconds>0.0 else 0.0

## The layers of the quadrant whose corner lies at `origin` (`metres` a
## side), as its cover was just built: each {origin, span, depths} of a
## GroundCoverLayer.surface, none where no layer lies. From the first call
## on prints lie only where a told quadrant's layer does, and the cells of
## this one learn it at the next tick: what the layer left is cleared.
func ground(origin: Vector2, metres: float, layers: Array[Dictionary]) -> void:
	var key := Vector2i(floori(origin.x/metres),floori(origin.y/metres))
	if layers.is_empty(): _ground.erase(key)
	else: _ground[key] = layers
	_ground_metres = metres
	_ground_changed = true
	var cells_round := Rect2i()
	for corner: Vector2 in [origin,origin+Vector2(metres,0.0),origin+Vector2(0.0,metres),origin+Vector2(metres,metres)]:
		cells_round = GroundCoverTrailCells.join(cells_round,Rect2i(GroundCoverTrailCells.cell_of(corner.x,corner.y),Vector2i.ONE))
	_queue.append({"ground":cells_round})

## Presses an oval print (half axes `across` sideways and `along` the way
## walked, `heading`) `depth` m deep at world (x, z) into `matter`
## (GroundCoverTrailCells.Matter), at the next tick. A deeper print there is
## kept.
func stamp(x: float, z: float, across: float, along: float, heading: Vector2, depth: float, matter: int) -> void:
	var units := roundi(depth*GroundCoverTrailCells.UNITS_PER_METRE)
	if matter==GroundCoverTrailCells.Matter.NONE or across<=0.0 or along<=0.0 or units<=0: return
	if _waiting+_flying>=MAX_WAITING:
		stats.refused += 1
		return
	var dir := heading.normalized() if heading.length()>MIN_HEADING else DEFAULT_HEADING
	_queue.append({"stamp":{"x":x,"z":z,"across":across,"along":along,"dir":dir,"units":units,"matter":matter}})
	_waiting += 1
	stats.stamps += 1

## Once a frame (GroundCoverField), the map centred on world (focus_x,
## focus_z): takes the finished tick, starts the next one on the beat when
## something moves, and writes the changed tiles to the renderer.
func flush(focus_x: float, focus_z: float) -> void:
	_focus = GroundCoverTrailCells.cell_of(focus_x,focus_z)
	_focus_metres = Vector2(focus_x,focus_z)
	if not _job.is_empty() and WorkerThreadPool.is_task_completed(_job.task): settle()
	var now := Time.get_ticks_msec()
	if _job.is_empty() and now-_ticked>=TICK_MSEC and has_work():
		_ticked = now
		var job := _plan(now)
		job.task = WorkerThreadPool.add_task(GroundCoverTrailTick.run.bind(job.work,job.out))
		_job = job
	_upload()

## One whole tick on this thread, at once (the tests and the bench; in play
## flush spreads it over a worker), at `now` msec (the clock's without).
func step(focus_x: float, focus_z: float, now: int = -1) -> void:
	_focus = GroundCoverTrailCells.cell_of(focus_x,focus_z)
	_focus_metres = Vector2(focus_x,focus_z)
	settle()
	if not has_work(): return
	var job := _plan(now if now>=0 else Time.get_ticks_msec())
	GroundCoverTrailTick.run(job.work,job.out)
	_commit(job)
	_upload()

## Waits for the tick on a worker and takes its result (before the map is
## left behind; a task is always waited for).
func settle() -> void:
	if _job.is_empty(): return
	WorkerThreadPool.wait_for_task_completion(_job.task)
	var job := _job
	_job = {}
	_commit(job)

## Whether a stamp waits, cells still slide or a held print closes.
func has_work() -> bool:
	if not _queue.is_empty(): return true
	if _held==0: return false
	for rate: float in _rates:
		if rate>0.0: return true
	return false

## The stamps waiting and the rectangles of cells still sliding: what the
## next ticks have to do (a count that keeps growing says the ticks fall
## behind).
func backlog() -> int:
	return _queue.size()

## Forgets every print (another world space); the tick on a worker is
## dropped when it comes back.
func reset() -> void:
	_epoch += 1
	_kept = {}
	_swept = {}
	_masks = {}
	_ground = {}
	_ground_told = {}
	_ground_changed = false
	_cursor = 0
	_held = 0
	_queue = []
	_waiting = 0
	_flying = 0
	_round.clear()
	_addresses.fill(NO_TILE)
	_images.fill(null)
	# No print of the space left may show for a frame: both tables are
	# cleared at once, the drawn one too (the one write to a drawn texture,
	# at a change of world).
	for tiles: TrailSet in _sets:
		tiles.lacking.clear()
		for slot in range(SLOTS): tiles.show(slot,NO_TILE)
		tiles.flush_table()

## A cell as the map holds it now: (its height byte, its state).
func cell(at: Vector2i) -> Vector2i:
	var address := GroundCoverTrailCells.tile_of(at)
	var slot := _slot_of(address)
	if _addresses[slot]!=address or _images[slot]==null: return Vector2i(GroundCoverTrailCells.REST,0)
	var texel := _images[slot].get_pixelv(at-address*TILE)
	return Vector2i(roundi(texel.r*255.0),roundi(texel.g*255.0))

## How far the layer's surface stands over (below: negative) its rest at
## world (x, z) (m).
func height_at(x: float, z: float) -> float:
	return float(cell(GroundCoverTrailCells.cell_of(x,z)).x-GroundCoverTrailCells.REST)/GroundCoverTrailCells.UNITS_PER_METRE

## The next tick, at `now` msec, as a job: the queue and the worker's tiles
## go out with it.
func _plan(now: int) -> Dictionary:
	var began := Time.get_ticks_usec()
	_flip = not _flip
	var window := Rect2i(_focus-Vector2i(REACH,REACH),Vector2i(REACH,REACH)*2)
	if _ground_changed:
		_ground_changed = false
		for key: Vector2i in _ground.keys():
			if ((Vector2(key)+Vector2(0.5,0.5))*_ground_metres).distance_to(_focus_metres)>GROUND_METRES: _ground.erase(key)
		_ground_told = {"metres":_ground_metres,"layers":_ground.duplicate()}
	var work := {"tiles":_kept,"queue":_queue,"window":window,"flip":_flip,"budget":CELL_BUDGET,"most":MAX_SLIDING,
		"ground":_ground_told,"masks":_masks,"rates":_rates.duplicate(),"now":now,"sweep":SWEEP_TILES,"swept":_swept,"cursor":_cursor}
	_queue = []
	_flying = _waiting
	_waiting = 0
	stats.plan_usec += Time.get_ticks_usec()-began
	return {"epoch":_epoch,"work":work,"out":{}}

## Takes a tick's result: what waits goes back to the head of the queue,
## the tiles the worker gave up are dropped, and each tile it changed
## becomes its slot's cells, which both sets lack from now. A tick started
## before a reset is dropped.
func _commit(job: Dictionary) -> void:
	var began := Time.get_ticks_usec()
	var out: Dictionary = job.out
	stats.run_usec += int(out.usec)
	if int(job.epoch)!=_epoch:
		stats.dropped += 1
		return
	_flying = 0
	_cursor = int(out.cursor)
	stats.ticks += 1
	stats.regions += int(out.regions)
	stats.cells += int(out.cells)
	stats.refused += int(out.refused)
	stats.stilled += int(out.stilled)
	var later: Array[Dictionary] = out.later
	later.append_array(_queue)
	_queue = later
	_waiting += int(out.waiting)
	for address: Vector2i in out.gone:
		var slot := _slot_of(address)
		if _addresses[slot]==address: _drop(slot)
	var written: Dictionary = out.written
	stats.tiles += written.size()
	for address: Vector2i in written:
		var slot := _slot_of(address)
		if _addresses[slot]!=address:
			# Another tile's cells there lie a whole map away: given up.
			_drop(slot)
			_addresses[slot] = address
			_held += 1
		_images[slot] = Image.create_from_data(TILE,TILE,false,Image.FORMAT_RG8,written[address])
		for tiles: TrailSet in _sets: tiles.lacking[slot] = true
	stats.commit_usec += Time.get_ticks_usec()-began

## Writes changed tiles to the set not drawn, UPLOADS_PER_FRAME at most
## and the nearest to the focus first. A round takes the slots that set
## lacks when it starts; once they are written it is drawn where that
## brought it ahead (a round that only caught up changes nothing on
## screen), and the set drawn until then rests REST_FRAMES before its own
## round.
func _upload() -> void:
	if _rest>0:
		_rest -= 1
		return
	var spare := _sets[1-_drawn]
	if _round.is_empty():
		if spare.lacking.is_empty(): return
		_round.assign(spare.lacking.keys())
		if _round.size()>UPLOADS_PER_FRAME:
			var middle := GroundCoverTrailCells.tile_of(_focus)
			_round.sort_custom(func(a: int, b: int) -> bool: return _far(a,middle)<_far(b,middle))
		_ahead = false
	var began := Time.get_ticks_usec()
	for index in range(mini(_round.size(),UPLOADS_PER_FRAME)):
		var slot: int = _round.pop_front()
		if _images[slot]!=null: spare.cells.update_layer(_images[slot],slot)
		spare.show(slot,_addresses[slot] if _images[slot]!=null else NO_TILE)
		spare.lacking.erase(slot)
		_ahead = _ahead or _sets[_drawn].lacking.has(slot)
		stats.uploads += 1
	if _round.is_empty():
		spare.flush_table()
		if _ahead:
			_drawn = 1-_drawn
			cells = spare.cells
			table = spare.table
			_rest = REST_FRAMES
			stats.swaps += 1
	var spent := Time.get_ticks_usec()-began
	stats.upload_frames += 1
	stats.upload_usec += spent
	if int(stats.upload_frames)==1: stats.upload_first_usec = spent
	else: stats.upload_longest_usec = maxi(int(stats.upload_longest_usec),spent)
	if spent>SLOW_UPLOAD_USEC: stats.upload_slow += 1

## A slot holds no tile any more: both sets lack that.
func _drop(slot: int) -> void:
	if _addresses[slot]!=NO_TILE: _held -= 1
	_addresses[slot] = NO_TILE
	_images[slot] = null
	for tiles: TrailSet in _sets: tiles.lacking[slot] = true

## How far a slot's tile lies from tile `middle` (squared; a slot without
## a tile first: it only clears its table entry).
func _far(slot: int, middle: Vector2i) -> int:
	return 0 if _addresses[slot]==NO_TILE else (_addresses[slot]-middle).length_squared()

static func _slot_of(address: Vector2i) -> int:
	return posmod(address.x,TILES)+posmod(address.y,TILES)*TILES
