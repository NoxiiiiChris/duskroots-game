extends SceneTree
## The stream network's shared caches are computed once and hold what they
## always held (performance package 6c, 2026-10-11): the traces and region
## cells round the spawn are those of the code before the single flight
## (GOLDEN, taken from it), whatever the order of the asking and from
## however many threads at once, and no trace or region is computed twice.

## Seed -> the fingerprint of the regions' cells and traces (first 16 hex).
const GOLDEN := {"1":"26eb0b0abcfa9ef5","7":"f22ae509a2228b85"}
## The regions fingerprinted, round the spawn's region.
const REACH := 2
## Threads asking at once.
const THREADS := 8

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
	print("STREAM CACHE TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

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
