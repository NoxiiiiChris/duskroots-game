extends SceneTree
## The stream network's shared caches are computed once and hold what they
## always held (performance package 6c, 2026-10-11): the traces and region
## cells round the spawn are those of the code before the single flight
## (GOLDEN, taken from it), whatever the order of the asking and from
## however many threads at once, and no trace or region is computed twice.
## A computation that broke off is not kept and holds nobody up (a real
## script error inside a claimed region was tried by hand in the debug and
## the release build; a test may not raise one).

## Seed -> the fingerprint of the regions' cells and traces (first 16 hex).
const GOLDEN := {"1":"26eb0b0abcfa9ef5","7":"f22ae509a2228b85"}
## The regions fingerprinted, round the spawn's region.
const REACH := 2
## Threads asking at once.
const THREADS := 8
## How long the test gives a waiting thread to reach its flight, and to get
## through once the flight is over (ms).
const SETTLE_MSEC := 100
const RELEASE_MSEC := 5000

var checks := 0
var failures := 0
var _generator: TerracedWorldGenerator
var _regions: Array[Vector2i] = []

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	var spawn := Vector2i(floori(WorldRoot.SPAWN.x/TerrainPresenter.CELL_METRES),floori(WorldRoot.SPAWN.z/TerrainPresenter.CELL_METRES))
	var home := TerrainStreams.region_of(spawn)
	for dy in range(-REACH,REACH+1):
		for dx in range(-REACH,REACH+1): _regions.append(home+Vector2i(dx,dy))
	for seed_text: String in GOLDEN:
		# Asked one after the other, row by row.
		_generator = _create(seed_text)
		for index in range(_regions.size()): _ask(index)
		var serial := _fingerprint(_generator)
		var computed := _generator.stream_network().computed
		check(serial==GOLDEN[seed_text],"seed %s: the regions and traces are the unchanged code's (%s)" % [seed_text,serial])
		# Asked backwards.
		_generator = _create(seed_text)
		for index in range(_regions.size()-1,-1,-1): _ask(index)
		check(_fingerprint(_generator)==serial,"seed %s: asked backwards, the same" % seed_text)
		check(_generator.stream_network().computed==computed,"seed %s: asked backwards, as many computed (%d, %d)" % [seed_text,_generator.stream_network().computed,computed])
		# Asked by many threads at once.
		_generator = _create(seed_text)
		var group := WorkerThreadPool.add_group_task(_ask,_regions.size(),THREADS,true)
		WorkerThreadPool.wait_for_group_task_completion(group)
		check(_fingerprint(_generator)==serial,"seed %s: asked from %d threads at once, the same" % [seed_text,THREADS])
		check(_generator.stream_network().computed==computed,"seed %s: no trace or region computed twice (%d, %d alone)" % [seed_text,_generator.stream_network().computed,computed])
		print("seed %s: %s, %d traces and regions computed" % [seed_text,serial,computed])
	if not _failure_path():
		# A thread still waits on its flight: the pool cannot end.
		print("STREAM CACHE TESTS: %d checks, %d failures" % [checks,failures])
		OS.kill(OS.get_process_id())
		return
	print("STREAM CACHE TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

## The single flight's failure path, on a network of its own: the first
## asker's computation breaks off (it hands back what a broken-off function
## does: nothing, or a dictionary that was never made read-only), the key is
## free again, and a thread that waited for it computes the value itself.
## False when that thread never got through.
func _failure_path() -> bool:
	var streams := TerrainStreams.create(0)
	var memo: Dictionary = streams._regions
	var nothing := Vector2i(3,3)
	check(streams._claim(memo,nothing)==null,"a free key is claimed")
	streams._publish(memo,nothing,null)
	check(streams._claim(memo,nothing)==null,"a key whose computation gave nothing is free again")
	streams._publish(memo,nothing,null)
	var key := Vector2i(7,7)
	check(streams._claim(memo,key)==null,"a second free key is claimed")
	var claimed := []
	var task := WorkerThreadPool.add_task(_wait_and_compute.bind(streams,key,claimed),true)
	OS.delay_msec(SETTLE_MSEC)
	check(not WorkerThreadPool.is_task_completed(task),"a second asker waits for the first")
	streams._publish(memo,key,{})
	var waited := Time.get_ticks_msec()
	while not WorkerThreadPool.is_task_completed(task) and Time.get_ticks_msec()-waited<RELEASE_MSEC: OS.delay_msec(1)
	var through := WorkerThreadPool.is_task_completed(task)
	check(through,"the waiting asker gets through once the first one's computation broke off")
	if not through: return false
	WorkerThreadPool.wait_for_task_completion(task)
	check(claimed==[true],"the unfinished result was not kept: the waiting asker claimed the key")
	var kept: Variant = streams._claim(memo,key)
	check(kept is Dictionary and kept.get("by")=="waiter","the waiting asker's finished result is kept")
	return true

## Asks for a key and, when it falls to this thread, computes and publishes it.
static func _wait_and_compute(streams: TerrainStreams, key: Vector2i, claimed: Array) -> void:
	var cached: Variant = streams._claim(streams._regions,key)
	claimed.append(cached==null)
	if cached!=null: return
	var value := {"by":"waiter"}
	value.make_read_only()
	streams._publish(streams._regions,key,value)

static func _create(seed_text: String) -> TerracedWorldGenerator:
	return TerracedWorldGenerator.create(WorldSeed.create(seed_text),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)

func _ask(index: int) -> void:
	_generator.stream_network().region_cells(_generator,_regions[index]*TerrainStreams.REGION_CELLS)

## Every region's cells and the traces round it, in the regions' order.
func _fingerprint(generator: TerracedWorldGenerator) -> String:
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	for region: Vector2i in _regions:
		var at := region*TerrainStreams.REGION_CELLS
		hashing.update(_canon(generator.stream_network().region_cells(generator,at)).to_utf8_buffer())
		hashing.update(_canon(generator.stream_network().traces_around(generator,at)).to_utf8_buffer())
	return hashing.finish().hex_encode().substr(0,16)

## A value as text, a dictionary's keys in a fixed order.
static func _canon(value: Variant) -> String:
	if value is Dictionary:
		var parts := []
		for key: Variant in value: parts.append(var_to_str(key)+":"+_canon(value[key]))
		parts.sort()
		return "{"+",".join(parts)+"}"
	if value is Array:
		var parts := []
		for item: Variant in value: parts.append(_canon(item))
		return "["+",".join(parts)+"]"
	return var_to_str(value)
