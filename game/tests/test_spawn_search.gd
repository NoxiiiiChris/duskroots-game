extends SceneTree
## The spawn anchor found on a worker is the anchor (performance package 6b,
## 2026-10-11): a world that enters the tree searches off the main thread,
## streams nothing until it has its anchor, and the anchor is the one the
## search always gave (GOLDEN, taken from the code before the change, and
## TerrainSpots.near asked directly).

## Seed -> the spawn anchor.
const GOLDEN := {"1":Vector3(-3.0,0.0,69.0),"7":Vector3(-1.0,5.5,-29.0),"4242":Vector3(-33.0,0.0,-29.0)}
## Frames a search may take (it is a second's work on a worker).
const WAIT_FRAMES := 3600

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
	for seed_text: String in GOLDEN:
		var world := GeneratedWorld.new()
		world.seed_text = seed_text
		var found := [0]
		world.spawn_anchor_found.connect(func() -> void: found[0] += 1)
		root.add_child(world)
		check(world.spawn_search.also("probe",func(_generator: TerracedWorldGenerator, anchor: Vector3) -> Vector3: return anchor+Vector3.ONE),
			"seed %s: a search that hangs on the anchor is taken" % seed_text)
		check(world.spawn_anchor==WorldRoot.SPAWN and found[0]==0,"seed %s: entering the tree does not search" % seed_text)
		check(world.runtime.jobs.is_empty(),"seed %s: no chunk is asked for before the anchor" % seed_text)
		var frames := 0
		while found[0]==0 and frames<WAIT_FRAMES:
			await process_frame
			frames += 1
		check(found[0]==1,"seed %s: the anchor arrives once (%d)" % [seed_text,found[0]])
		check(world.spawn_anchor==GOLDEN[seed_text],"seed %s: the anchor is the unchanged code's (%s)" % [seed_text,var_to_str(world.spawn_anchor)])
		check(world.spawn_anchor==TerrainSpots.near(world.runtime.generator,WorldRoot.SPAWN),"seed %s: the anchor is the search's own" % seed_text)
		check(world.spawn_found.get("probe")==world.spawn_anchor+Vector3.ONE,"seed %s: the added search got the anchor" % seed_text)
		check(not world.spawn_search.also("late",Callable()),"seed %s: no search is added once the anchor is found" % seed_text)
		check(world.focus==world.spawn_anchor,"seed %s: the world streams round its anchor" % seed_text)
		print("seed %s: anchor %s after %d frames" % [seed_text,var_to_str(world.spawn_anchor),frames])
		world.queue_free()
		await process_frame
		await process_frame
	print("SPAWN SEARCH TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)
