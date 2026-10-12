extends SceneTree
## The generation contract is checked once and then sealed (performance,
## 2026-10-12: `get_value` ran every check on every read, in the generators'
## loops): a valid config answers as before, an invalid one is still refused
## at the boundary, and a sealed config's data can no longer be changed, so
## the single check stays true.

const READS := 10000
## A sealed read against one full check, in the same run (the machine's speed
## varies too much for a limit in milliseconds): measured 4.5 ms against
## 66 ms for 10,000 of each, so a read that checks again fails this clearly.
const READS_PER_CHECK := 4.0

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
	var defaults := WorldGenerationConfig.new()
	check(defaults.valid(),"the defaults are valid")
	check(defaults.get_value("chunk_cells")==WorldGenerationConfig.DEFAULTS.chunk_cells,"a default is read")
	check(defaults.get_value("unknown")==null,"an unknown key reads null")
	var profile := WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE)
	check(profile!=null and profile.valid(),"the runtime profile is valid")
	for key: String in ChunkRuntimeCoordinator.PROFILE:
		check(profile.get_value(key)==ChunkRuntimeCoordinator.PROFILE[key],"the profile's %s is read" % key)
	check(WorldGenerationConfig.from_data(profile.as_data()).identity()==profile.identity(),"a copy has the same identity")
	# Refused at the boundary, as before.
	check(WorldGenerationConfig.from_data("text")==null,"no dictionary is refused")
	check(WorldGenerationConfig.from_data({"unknown":1})==null,"an unknown key is refused")
	for bad: Dictionary in [{"chunk_cells":24},{"chunk_cells":128},{"chunk_cells":"32"},{"cell_metres":0.3},
			{"active_radius":0},{"unload_radius":2,"active_radius":2},{"max_live_chunks":8},{"jobs_per_frame":9},
			{"version":2},{"local_cell_limit":4096.0}]:
		check(WorldGenerationConfig.from_data(bad)==null,"refused: %s" % str(bad))
	# Sealed: the data that was checked is the data that is read.
	check(profile._data.is_read_only(),"a valid config's data is read-only")
	var copy: Dictionary = profile.as_data()
	copy["chunk_cells"] = 8
	check(profile.get_value("chunk_cells")==ChunkRuntimeCoordinator.PROFILE.chunk_cells,"a changed copy changes nothing")
	var began := Time.get_ticks_usec()
	var sum := 0
	for index in range(READS): sum += profile.get_value("chunk_cells")
	var reads_usec := Time.get_ticks_usec()-began
	began = Time.get_ticks_usec()
	var passed := 0
	for index in range(READS):
		if profile._checked(): passed += 1
	var checks_usec := Time.get_ticks_usec()-began
	check(sum==READS*int(ChunkRuntimeCoordinator.PROFILE.chunk_cells),"the reads are right")
	check(passed==READS,"the full check still passes on sealed data")
	check(float(reads_usec)*READS_PER_CHECK<float(checks_usec),"%d reads took %d us, as many full checks %d us" % [READS,reads_usec,checks_usec])
	print("WORLD GENERATION CONFIG TESTS: %d checks, %d failures (%d reads in %.1f ms, as many full checks in %.1f ms)" % [checks,failures,READS,reads_usec/1000.0,checks_usec/1000.0])
	quit(1 if failures>0 else 0)
