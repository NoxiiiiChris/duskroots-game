extends SceneTree
## What the trail's cells cost (performance review tool, not a test; ground
## cover cells package P0, user 2026-11-01): GroundCoverTrail on data without
## a world, a tick at once on this thread (GroundCoverTrail.step: the plan,
## the worker's run, the commit and the tiles handed to the renderer, each
## timed on its own).
##   * "field": `--actors` walkers cross the ground round the focus for
##     `--seconds`, each pressing its prints as GroundCoverPrints does by
##     the BODY way (a print a step of its size, left and right in turn)
##     and, in a matter whose layer names one, its furrow;
##   * "blow": one round print of `--blow` m radius (a heavy blow's scar),
##     stepped until it rests;
##   * "print": one foot's print of the player's size, stepped until it
##     rests (its ticks say how long a print slides).
## Per matter: the ticks, a tick's regions, cells and changed tiles, the
## main thread's plan and commit and the worker's run (mean and longest, ms),
## and the backlog over the run and at its highest.
## A headless run times the bytes' way only: its renderer is a dummy, so a
## tile's write costs nothing there (run it in a window for that).
## Usage: Godot --path game --headless --script res://tests/bench_cover_cells.gd -- [--actors=<n>] [--seconds=<s>] [--blow=<m>]

const Cells := preload("res://scripts/world/cover/ground_cover_trail_cells.gd")
const DEFAULT_ACTORS := 60
const DEFAULT_SECONDS := 30.0
const DEFAULT_BLOW := 4.0
const SEED := 20261109
## The walkers keep within this radius of the focus (GroundCoverField's
## ACTIVE_METRES), walk this fast (m/s) and turn at most this much a tick.
const FIELD_METRES := 28.0
const SPEEDS := Vector2(1.2,3.2)
const TURN := 0.35
## A walker's size as a share of the player's (its push ratio).
const RATIOS := Vector2(0.5,1.6)
## The backlog is printed at this many points of a run.
const BACKLOG_POINTS := 5
## A blow rests when nothing slides, at the latest after this many ticks.
const BLOW_TICKS := 600
## A matter's print depth (m): GroundCover.STYLES print_depth x dent_metres.
const DEPTHS := {Cells.Matter.SNOW:0.9*0.16,Cells.Matter.SAND:0.9*0.03,Cells.Matter.ASH:0.9*0.03}
const NAMES := {Cells.Matter.SNOW:"snow",Cells.Matter.SAND:"sand",Cells.Matter.ASH:"ash"}

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var actors := DEFAULT_ACTORS
	var seconds := DEFAULT_SECONDS
	var blow := DEFAULT_BLOW
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--actors="): actors = int(argument.trim_prefix("--actors="))
		elif argument.begins_with("--seconds="): seconds = float(argument.trim_prefix("--seconds="))
		elif argument.begins_with("--blow="): blow = float(argument.trim_prefix("--blow="))
	print("BENCH COVER CELLS: %d walkers for %.0f s, a blow of %.1f m; a tick is %d ms" % [actors,seconds,blow,GroundCoverTrail.TICK_MSEC])
	for matter: int in DEPTHS:
		_report("field %s" % NAMES[matter],_field(matter,actors,seconds))
		_report("blow  %s" % NAMES[matter],_blow(matter,blow,blow))
		var plain: Dictionary = GroundCoverPrints.FORMS[GroundCoverPrints.PLAIN_FORM]
		_report("print %s" % NAMES[matter],_blow(matter,float(plain.across),float(plain.along)))
	quit(0)

## Walkers pressing their prints for `seconds`: the readings of every tick.
func _field(matter: int, count: int, seconds: float) -> Dictionary:
	var random := RandomNumberGenerator.new()
	random.seed = SEED
	var trail := GroundCoverTrail.new()
	var places: Array[Vector2] = []
	var headings := PackedFloat32Array()
	var speeds := PackedFloat32Array()
	var ratios := PackedFloat32Array()
	var walked := PackedFloat32Array()
	var ploughed := PackedFloat32Array()
	var sides := PackedInt32Array()
	var plain: Dictionary = GroundCoverPrints.FORMS[GroundCoverPrints.PLAIN_FORM]
	var furrow := _furrow_share(matter)
	for index in range(count):
		places.append(Vector2.from_angle(random.randf()*TAU)*sqrt(random.randf())*FIELD_METRES)
		headings.append(random.randf()*TAU)
		speeds.append(random.randf_range(SPEEDS.x,SPEEDS.y))
		ratios.append(random.randf_range(RATIOS.x,RATIOS.y))
		walked.append(0.0)
		ploughed.append(0.0)
		sides.append(index%2)
	var tick := GroundCoverTrail.TICK_MSEC/1000.0
	var readings := _readings()
	for step_index in range(roundi(seconds/tick)):
		for index in range(count):
			headings[index] += random.randf_range(-TURN,TURN)
			var way := Vector2.from_angle(headings[index])
			places[index] += way*speeds[index]*tick
			# Back toward the focus at the field's edge.
			if places[index].length()>FIELD_METRES: headings[index] = (-places[index]).angle()
			walked[index] += speeds[index]*tick
			var ratio := ratios[index]
			# Its furrow where the matter's layer names one (GroundCoverPrints._plough).
			ploughed[index] += speeds[index]*tick
			var half := GroundCoverField.PUSH_METRES*ratio*GroundCoverPrints.FURROW_WIDTH
			if furrow>0.0 and ploughed[index]>=half*GroundCoverPrints.FURROW_STEP:
				ploughed[index] = 0.0
				trail.stamp(places[index].x,places[index].y,half,half*GroundCoverPrints.FURROW_ALONG,way,float(DEPTHS[matter])*furrow,matter)
			if walked[index]<float(plain.step)*ratio: continue
			walked[index] = 0.0
			sides[index] = 1-sides[index]
			var aside := Vector2(-way.y,way.x)*float(plain.offset)*ratio*(1.0 if sides[index]==0 else -1.0)
			trail.stamp(places[index].x+aside.x,places[index].y+aside.y,float(plain.across)*ratio,float(plain.along)*ratio,way,float(DEPTHS[matter]),matter)
		_tick(trail,readings)
	return readings

## The furrow's share of a print's depth in the layered style of `matter`
## (GroundCover.STYLES "furrow_depth"), 0 without one.
static func _furrow_share(matter: int) -> float:
	for texture_set: String in GroundCover.STYLES:
		var style := GroundCover.style_of(texture_set)
		if GroundCover.has_layer(texture_set) and GroundCoverField.matter_of(style)==matter: return float(style.get("furrow_depth",0.0))
	return 0.0

## One print of `across` x `along` m half axes, stepped until it rests.
func _blow(matter: int, across: float, along: float) -> Dictionary:
	var trail := GroundCoverTrail.new()
	var readings := _readings()
	trail.stamp(0.0,0.0,across,along,Vector2.ZERO,float(DEPTHS[matter]),matter)
	var ticks := 0
	while trail.has_work() and ticks<BLOW_TICKS:
		_tick(trail,readings)
		ticks += 1
	return readings

func _readings() -> Dictionary:
	return {"plan":PackedFloat32Array(),"run":PackedFloat32Array(),"commit":PackedFloat32Array(),"cells":PackedFloat32Array(),
		"regions":PackedFloat32Array(),"tiles":PackedFloat32Array(),"backlog":PackedFloat32Array(),"stamps":0,"refused":0}

## One tick of `trail`, what it cost added to `readings`.
func _tick(trail: GroundCoverTrail, readings: Dictionary) -> void:
	var before := trail.stats.duplicate()
	trail.step(0.0,0.0)
	var stats := trail.stats
	readings.plan.append((int(stats.plan_usec)-int(before.plan_usec))/1000.0)
	readings.run.append((int(stats.run_usec)-int(before.run_usec))/1000.0)
	readings.commit.append((int(stats.commit_usec)-int(before.commit_usec))/1000.0)
	readings.cells.append(float(int(stats.cells)-int(before.cells)))
	readings.regions.append(float(int(stats.regions)-int(before.regions)))
	readings.tiles.append(float(int(stats.tiles)-int(before.tiles)))
	readings.backlog.append(float(trail.backlog()))
	readings.stamps = int(stats.stamps)
	readings.refused = int(stats.refused)

func _report(title: String, readings: Dictionary) -> void:
	var backlog: PackedFloat32Array = readings.backlog
	print("%s: %d ticks, %d stamps (%d refused)" % [title,backlog.size(),int(readings.stamps),int(readings.refused)])
	print("    a tick: regions %s, cells %s, tiles changed %s" % [_spread(readings.regions,"%.1f"),_spread(readings.cells,"%.0f"),_spread(readings.tiles,"%.1f")])
	print("    ms a tick: plan %s, run %s, commit %s" % [_spread(readings.plan,"%.3f"),_spread(readings.run,"%.2f"),_spread(readings.commit,"%.3f")])
	# The backlog at each fifth of the run: rising to the end, the ticks fall behind.
	var fifths: Array[String] = []
	for fifth in range(1,BACKLOG_POINTS+1): fifths.append(str(int(backlog[maxi(backlog.size()*fifth/BACKLOG_POINTS-1,0)])) if backlog.size()>0 else "0")
	print("    backlog over the run: %s; %d at its highest" % [", ".join(fifths),int(_highest(backlog))])

## "mean / longest" of a row of readings.
func _spread(values: PackedFloat32Array, form: String) -> String:
	if values.is_empty(): return "none"
	var sum := 0.0
	for value: float in values: sum += value
	return (form+" / "+form) % [sum/values.size(),_highest(values)]

func _highest(values: PackedFloat32Array) -> float:
	var highest := 0.0
	for value: float in values: highest = maxf(highest,value)
	return highest
