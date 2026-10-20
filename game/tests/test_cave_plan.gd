extends SceneTree
## The cave plan on a worker (A4.8, user 2026-10-20), headless on the data:
##   * a plan made on the worker pool is the plan the main thread makes for
##     the same seed and rift: layout, waters, finds, the warden's chamber
##     and the spawns, equal and in the same order, for every tier and the
##     elements with rules of their own, with all workers and the main
##     thread planning at once (the measured rift r.-2.4 of seed 1, flame,
##     tier 2, among them);
##   * the job's plan was made off the main thread;
##   * arguments no cave can be made of are refused before a worker starts
##     (CaveLayout.can_create) and a worker given them hands back no plan;
##   * a job shut while its worker runs is waited for and ends.

const SEEDS := ["1","7"]
const ELEMENTS := ["","flame","water","frost","earth"]
## The rift the performance contact measured the entry frame on.
const MEASURED := {"seed":"1","id":"r.-2.4","tier":2,"element":"flame"}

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
	var cases: Array[Dictionary] = [MEASURED]
	for text: String in SEEDS:
		for tier in range(CaveLayout.TIER_COUNT):
			for index in range(ELEMENTS.size()):
				cases.append({"seed":text,"id":"r.%d.%d" % [index*2-3,index+1],"tier":tier,"element":ELEMENTS[index]})
	# Every worker starts before the main thread plans, so they plan at once.
	var jobs: Array = []
	for entry: Dictionary in cases: jobs.append(CavePlan.Job.start(WorldSeed.create(entry.seed),entry.id,entry.tier,entry.element,_origin(entry)))
	var planned: Array[CavePlan] = []
	for entry: Dictionary in cases: planned.append(CavePlan.make(WorldSeed.create(entry.seed),entry.id,entry.tier,entry.element,_origin(entry)))
	for index in range(cases.size()):
		var entry := cases[index]
		var label := "seed %s rift %s tier %d '%s'" % [entry.seed,entry.id,entry.tier,entry.element]
		var on_main := planned[index]
		var job: CavePlan.Job = jobs[index]
		var on_worker := job.take()
		check(job.done(),label+": the job ends once its plan is taken")
		check(on_main!=null and on_worker!=null,label+": both threads make a plan")
		if on_main==null or on_worker==null: continue
		check(on_worker.on_worker and not on_main.on_worker,label+": the job's plan was made off the main thread")
		var expected := _summary(on_main)
		var got := _summary(on_worker)
		check(expected.hash()==got.hash() and expected==got,label+": the worker's plan is the main thread's")
		check(on_worker.layout.origin==_origin(entry) and on_worker.finds.layout==on_worker.layout,label+": the finds stand in the plan's own layout at the rift")
	_refused()
	_shut()
	print("CAVE PLAN TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _refused() -> void:
	var seed := WorldSeed.create("1")
	check(not CaveLayout.can_create(seed,"r.1.1",CaveLayout.TIER_COUNT) and not CaveLayout.can_create(seed,"",0) and not CaveLayout.can_create(null,"r.1.1",0),"no tier beyond the last, no rift without an id, no plan without a seed")
	check(CaveLayout.can_create(seed,"r.1.1",0),"a rift with an id and a tier makes a cave")
	check(CavePlan.make(seed,"",0,"",Vector2.ZERO)==null,"no plan of a rift without an id")
	check(CavePlan.Job.start(seed,"r.1.1",-1,"",Vector2.ZERO).take()==null,"a worker given a tier below the first hands back no plan")

func _shut() -> void:
	var job := CavePlan.Job.start(WorldSeed.create("3"),"r.4.-2",2,"flame",Vector2.ZERO)
	job.shut()
	check(job.done(),"a job shut while its worker runs is waited for and ends")

## A rift's ground point that differs per case (the plan carries it).
static func _origin(entry: Dictionary) -> Vector2:
	return Vector2(float(entry.tier)*31.5-12.0,str(entry.id).length()*7.25)

## Everything a plan holds as plain data, in order (not who made it).
static func _summary(plan: CavePlan) -> Array:
	var layout := plan.layout
	var waters := layout.waters
	return [layout.id,layout.tier,layout.element,layout.origin,layout.attempt,layout.rooms,layout.floors(),layout.arrival,layout.exit_centre,layout.exit_along,layout.bounds,
		waters.element,waters.lakes,waters.traces,waters.pools,waters.lake_water,waters.lake_beds,waters.lava_zone,waters.water_zone,waters.ash_ring,waters.behind,
		plan.finds.finds,plan.finds.walls,plan.finds.threads,plan.chamber,plan.spawns]
