extends SceneTree
## Water model review (A4.8 review tool, not a test): the real game on a
## developer seed, edits sent through the real edit authority as the rift
## tool sends them, shots before and after each:
##   divert   a trench cuts a bend of the nearest stream short: the water
##            takes it, the old bed of the bend dries
##   undo     the trench undone: the stream is back in its bed
##   pit      a 1 m pit dug into the bed further down: it fills, the water
##            flows on
##   fill     the bed filled a step above its banks: the water takes the
##            next way round or ends before it (no damming)
##   channel  a trench dug from the nearest lake shore inland below the
##            lake's level: the lake fills it
##   outflow  a channel dug through the rim of the nearest closed mountain
##            lake: its water runs down the slope as a stream
##   lava     a pit dug into the bed of the nearest lava stream (it fills
##            with lava), then the stream diverted above it like the water
##   snow     the nearest stream bend in the snow diverted: the course in a
##            cover layer, and its dried bed there
##   sand     the same in the desert
##   meet     a trench leads the nearest lava stream into water
##            (WaterScenes.lava_meet): the lava ends on it, cooled to a
##            crust, and steam rises
## After each edit the fill animation (WaterFill) is held and shot at
## FILL_SHOTS seconds, then it runs out before the "after" shot.
## Prints the water model's courses per edit (TerrainWater state).
## Usage: Godot --path game --script res://tests/capture_water_edits.gd -- [seed] [--only=step,step]
## Writes artifacts/water-edits/seed_<seed>_<step>_<before|fill<n>|after>.png (1280x800).

const CaptureStart := preload("res://tests/capture_start.gd")

const DEFAULT_SEED := "1"
## --only=<step,step>: divert (with undo, pit and fill), channel, outflow,
## lava, snow, sand, meet.
const STEPS := ["divert","channel","outflow","lava","snow","sand","meet"]
## Stream regions searched for a bend in the snow (it lies high up) and in
## the desert.
const SNOW_REGIONS := 14
const SAND_REGIONS := 14
## The fill animation's shots (s into it) and the frames each gets.
const FILL_SHOTS := [0.2,0.5,0.9,1.3]
const FILL_FRAMES := 6
## The meet trench is dug in stretches of this length (m), within an edit's
## reach of the player.
const MEET_STRETCH := 5.0
const HOP_METRES := 10.0
const HOP_LIFT := 2.0
const HOP_FRAMES := 30
const SETTLE_FRAMES := 300
const IDLE_FRAMES := 1200
const ZOOM := 18.0
const NOON := 720
const DIG_MATERIAL := "earth"
const MATTER := 4000
const REGIONS := 4
## A bend: a trace stretch of BEND_CELLS.x to .y cells whose ends lie at
## most BEND_SHARE of its length apart; the trench is TRENCH_HALF columns to
## each side of the straight line and starts TRENCH_DROP steps below the bed.
const BEND_CELLS := Vector2i(4,9)
const BEND_SHARE := 0.75
const TRENCH_HALF := 2
const TRENCH_DROP := 1
## A bend's bed may fall this many steps at most (a fall hides the trench).
const BEND_DROP := Vector2i(2,6)
## Pit: its half size (columns) and depth (steps), this many cells below the
## bend; fill: steps above the banks.
const PIT_HALF := 2
const PIT_STEPS := 4
const PIT_OFFSET := 3
const FILL_STEPS := 1
## Channel from a lake: length (m) inland and its floor (steps below the
## lake's level).
const CHANNEL_METRES := 8.0
const CHANNEL_STEPS := 4
## Outflow channel: its floor below the lake's level (steps) and how far past
## the rim it runs (m).
const OUTFLOW_STEPS := 1
const OUTFLOW_PAST := 6.0
## Depth-form regions searched for a closed mountain lake.
const LAKE_REGIONS := 5
## The player stands this far (m) from the edit, toward the camera, and
## this far before an undo (off the trench).
const STAND_OFF := 2.5
const UNDO_STAND := 7.0

var app: Node
var world: GeneratedWorld
var serial := 0
var directory := ""
var prefix := ""
## The fill animations of the last edit, held for their shots.
var _fills: Array = []

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var seed_text := DEFAULT_SEED
	var steps: Array = STEPS
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--only="): steps = argument.trim_prefix("--only=").split(",")
		elif not argument.begins_with("--"): seed_text = argument
	root.size = Vector2i(1280,800)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	directory = ProjectSettings.globalize_path("res://../artifacts/water-edits")
	DirAccess.make_dir_recursive_absolute(directory)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	node_added.connect(_hold)
	await process_frame
	app.developer_seed = seed_text
	app.open_world(null)
	await CaptureStart.wait_ready(self,app)
	app.begin()
	app.session.time_frozen = true
	app.session.world.state.minute = NOON
	world = app.world_root
	if world.status=="FAILED_FALLBACK":
		print("world fell back: ",world.failure)
		quit(1)
		return
	app.session.world.credit_matter("local",{DIG_MATERIAL:MATTER})
	prefix = "%s/seed_%s" % [directory,seed_text]
	var generator: TerracedWorldGenerator = world.runtime.generator
	var bend: Variant = _bend(generator,false) if steps.has("divert") else null
	if bend!=null:
		await _divert(bend)
		await _pit(bend)
		await _fill(bend)
	elif steps.has("divert"): print("no bend found")
	var shore: Variant = _shore(generator) if steps.has("channel") else null
	if shore!=null: await _channel(shore)
	elif steps.has("channel"): print("no lake shore found")
	var lake: Variant = _mountain_lake(generator) if steps.has("outflow") else null
	if lake!=null: await _outflow(lake)
	elif steps.has("outflow"): print("no closed mountain lake found")
	var lava: Variant = _bend(generator,true) if steps.has("lava") else null
	if lava!=null:
		await _pit(lava,"lava_pit")
		await _divert(lava,"lava")
	elif steps.has("lava"): print("no lava bend found")
	var snow: Variant = _bend(generator,false,"snow",SNOW_REGIONS) if steps.has("snow") else null
	if snow!=null: await _divert(snow,"snow")
	elif steps.has("snow"): print("no stream bend in the snow found")
	var sand: Variant = _bend(generator,false,"desert",SAND_REGIONS) if steps.has("sand") else null
	if sand!=null: await _divert(sand,"sand")
	elif steps.has("sand"): print("no stream bend in the desert found")
	if steps.has("meet"): await _meet(seed_text)
	quit(0)

# --- steps --------------------------------------------------------------------

func _divert(bend: Dictionary, name: String = "divert") -> void:
	var cells: Array = bend.cells
	var start: Vector2i = cells[0]
	var end: Vector2i = cells[-1]
	var high := int(bend.beds[0])-TRENCH_DROP
	var low := mini(int(bend.beds[-1])-1,high)
	var targets := []
	var a := (Vector2(start)+Vector2(0.5,0.5))*TerrainPresenter.CELL_METRES
	var b := (Vector2(end)+Vector2(0.5,0.5))*TerrainPresenter.CELL_METRES
	for column: Vector2i in _line_columns(a,b,TRENCH_HALF):
		var centre := (Vector2(column)+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES
		var t := clampf((centre-a).dot(b-a)/maxf((b-a).length_squared(),0.001),0.0,1.0)
		targets.append([column.x,column.y,roundi(lerpf(float(high),float(low),t))])
	await _stand((a+b)*0.5)
	await _shot(name+"_before")
	var result := _edit(targets,"cut")
	await _settle()
	_report(name,result)
	await _fill_shots(name)
	await _shot(name+"_after")
	if name=="divert":
		# Out of the trench first: an undo never fills ground into the player.
		await _stand((a+b)*0.5,UNDO_STAND)
		var undone := world.submit_undo({"intent_id":_id(),"actor":"local","op":"undo"})
		await _settle()
		_report("undo",undone)
		await _fill_shots("undo")
		await _shot("undo_after")

func _pit(bend: Dictionary, name: String = "pit") -> void:
	var cells: Array = bend.after
	if cells.size()<=PIT_OFFSET: return
	var cell: Vector2i = cells[PIT_OFFSET]
	var centre := cell*TerrainContourMesher.CELL_COLUMNS+Vector2i(2,2)
	var level := world.authority.height(centre)-PIT_STEPS
	var targets := []
	for dy in range(-PIT_HALF,PIT_HALF):
		for dx in range(-PIT_HALF,PIT_HALF): targets.append([centre.x+dx,centre.y+dy,level])
	await _stand((Vector2(cell)+Vector2(0.5,0.5))*TerrainPresenter.CELL_METRES)
	await _shot(name+"_before")
	var result := _edit(targets,"cut")
	await _settle()
	_report(name,result)
	await _fill_shots(name)
	await _shot(name+"_after")

## A trench leads the nearest lava stream into water (the scene of the
## water tests): shots from the meeting point.
func _meet(seed_text: String) -> void:
	var scenes := WaterScenes.create(seed_text)
	var meet: Variant = scenes.lava_meet()
	if meet==null:
		print("no lava stream near water found")
		return
	var plan := scenes.meet_plan(meet)
	print("meet: lava %s into water %s" % [meet.from,meet.to])
	var from := (Vector2(meet.from as Vector2i)+Vector2(0.5,0.5))*TerrainPresenter.CELL_METRES
	var to := (Vector2(meet.to as Vector2i)+Vector2(0.5,0.5))*TerrainPresenter.CELL_METRES
	await _stand(to)
	await _shot("meet_before")
	# The trench is longer than an edit reaches: dug in stretches from the
	# water's end up to the lava, the player beside each.
	var stretches := ceili(from.distance_to(to)/MEET_STRETCH)
	var result := {}
	for index in range(stretches):
		var targets := []
		for column: Vector2i in plan:
			var centre := (Vector2(column)+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES
			var along := clampf((centre-to).dot(from-to)/(from-to).length_squared(),0.0,0.9999)
			if floori(along*stretches)==index: targets.append([column.x,column.y,int(plan[column])])
		if targets.is_empty(): continue
		await _stand(to.lerp(from,(float(index)+0.5)/float(stretches)),0.0)
		result = _edit(targets,"cut")
		await _settle()
	await _stand(to)
	_report("meet",result)
	print("meet: meeting points ",world.water.meets)
	await _fill_shots("meet")
	await _shot("meet_after")

func _fill(bend: Dictionary) -> void:
	var cells: Array = bend.after
	if cells.size()<=PIT_OFFSET+2: return
	var targets := []
	for k in range(PIT_OFFSET+1,PIT_OFFSET+3):
		var cell: Vector2i = cells[k]
		var bank := TerracedWorldGenerator.ANY_LEVEL
		for dy in range(-1,2):
			for dx in range(-1,2): bank = maxi(bank,world.authority.height((cell+Vector2i(dx,dy))*TerrainContourMesher.CELL_COLUMNS+Vector2i(2,2)))
		for y in range(TerrainContourMesher.CELL_COLUMNS):
			for x in range(TerrainContourMesher.CELL_COLUMNS):
				var column := cell*TerrainContourMesher.CELL_COLUMNS+Vector2i(x,y)
				targets.append([column.x,column.y,bank+FILL_STEPS])
	var cell: Vector2i = cells[PIT_OFFSET+1]
	await _stand((Vector2(cell)+Vector2(0.5,0.5))*TerrainPresenter.CELL_METRES)
	await _shot("fill_before")
	var result := _edit(targets,"fill")
	await _settle()
	_report("fill",result)
	await _fill_shots("fill")
	await _shot("fill_after")

func _channel(shore: Dictionary) -> void:
	var from: Vector2 = shore.at
	var inland: Vector2 = shore.inland
	var targets := []
	for column: Vector2i in _line_columns(from-inland*1.0,from+inland*CHANNEL_METRES,TRENCH_HALF):
		targets.append([column.x,column.y,int(shore.level)-CHANNEL_STEPS])
	await _stand(from+inland*CHANNEL_METRES*0.5)
	await _shot("channel_before")
	var result := _edit(targets,"cut")
	await _settle()
	_report("channel",result)
	await _fill_shots("channel")
	await _shot("channel_after")

func _outflow(lake: Dictionary) -> void:
	var centre: Vector2 = lake.centre
	var way: Vector2 = lake.way
	var radius: float = lake.radius
	var targets := []
	var level := int(lake.level)
	for column: Vector2i in _line_columns(centre+way*float(lake.inner)*0.8,centre+way*(radius+TerrainDepthRound.LAKE_RIM+OUTFLOW_PAST),TRENCH_HALF):
		targets.append([column.x,column.y,level-OUTFLOW_STEPS])
	await _stand(centre+way*(radius+TerrainDepthRound.LAKE_RIM))
	await _shot("outflow_before")
	var result := _edit(targets,"cut")
	await _settle()
	_report("outflow",result)
	await _fill_shots("outflow")
	await _shot("outflow_after")

# --- finding spots ---------------------------------------------------------------

## The nearest stream (or lava) bend on dry ground (all of it in `climate`
## when given, searched `regions` stream regions round the spawn): {cells (the bend), beds
## (their bed levels), after (the trace's cells below it)}, or null.
func _bend(generator: TerracedWorldGenerator, lava: bool, climate: String = "", regions: int = REGIONS) -> Variant:
	var field := TerracedWorldGenerator.Field.new(generator)
	var spawn := Vector2(world.spawn_anchor.x,world.spawn_anchor.z)
	var home := Vector2i(floori(spawn.x/2.0/TerrainStreams.REGION_CELLS),floori(spawn.y/2.0/TerrainStreams.REGION_CELLS))
	var best: Variant = null
	var best_distance := INF
	for ry in range(-regions,regions+1):
		for rx in range(-regions,regions+1):
			var cells := generator.stream_network().trace(generator,home+Vector2i(rx,ry),lava)
			for k in range(1,cells.size()):
				for m in range(BEND_CELLS.x,BEND_CELLS.y+1):
					if k+m+PIT_OFFSET+4>=cells.size(): break
					var part := cells.slice(k,k+m+1)
					var span := Vector2(part[-1]-part[0]).length()
					if span>float(m)*BEND_SHARE or span<2.0: continue
					var distance := ((Vector2(part[0])+Vector2(0.5,0.5))*2.0).distance_to(spawn)
					if distance>=best_distance: continue
					var dry := true
					for cell: Vector2i in cells.slice(k-1,k+m+PIT_OFFSET+4):
						if field.holds_lake(cell.x,cell.y) or (not climate.is_empty() and field.climate(cell.x,cell.y)!=climate): dry = false
					if not dry: continue
					var beds := []
					for cell: Vector2i in part: beds.append(field.level(cell.x,cell.y))
					var drop := int(beds[0])-int(beds[-1])
					# Lava sinks deeper and runs flatter: any fall of a few steps.
					if drop<(1 if lava else BEND_DROP.x) or drop>BEND_DROP.y: continue
					best_distance = distance
					best = {"cells":part,"beds":beds,"after":cells.slice(k+m+1)}
	if best!=null: print("%s bend at %s (%.0f m), beds %s" % ["lava" if lava else "stream",best.cells,best_distance,best.beds])
	return best

## The nearest lake shore with dry ground inland: {at (m), inland (unit),
## level}, or null.
func _shore(generator: TerracedWorldGenerator) -> Variant:
	var field := TerracedWorldGenerator.Field.new(generator)
	var spawn := Vector2i(floori(world.spawn_anchor.x/2.0),floori(world.spawn_anchor.z/2.0))
	for ring in range(1,200):
		for dy in range(-ring,ring+1):
			for dx in range(-ring,ring+1):
				if maxi(absi(dx),absi(dy))!=ring: continue
				var at := spawn+Vector2i(dx,dy)
				if not field.lake_ground(at.x,at.y): continue
				for step: Vector2i in TerracedWorldGenerator.DIRS.values():
					var land := at+step
					var far := at+step*5
					if field.is_water(land.x,land.y) or field.is_water(far.x,far.y) or field.cell(land.x,land.y).has("stream"): continue
					if field.level(far.x,far.y)>field.level(land.x,land.y)+2: continue
					return {"at":(Vector2(at)+Vector2(0.5,0.5)+Vector2(step)*0.5)*2.0,"inland":Vector2(step),"level":field.water_table(at.x,at.y)}
	return null

## The nearest closed mountain lake: {centre, radius (its outline's farthest
## point), inner (its nearest), level, way (toward the lowest ground
## outside)}, or null.
func _mountain_lake(generator: TerracedWorldGenerator) -> Variant:
	var depths := generator.depth_sites()
	var field := TerracedWorldGenerator.Field.new(generator)
	var spawn := Vector2(world.spawn_anchor.x,world.spawn_anchor.z)
	var best: Variant = null
	for ry in range(-LAKE_REGIONS,LAKE_REGIONS+1):
		for rx in range(-LAKE_REGIONS,LAKE_REGIONS+1):
			var site := depths.site(generator,Vector2i(rx,ry))
			if int(site.kind)!=TerrainDepths.LAKE or site.outflow!=Vector2.ZERO: continue
			# Frozen lakes (snow) hide their stream under ice: others first.
			var frozen := str(site.climate)=="snow"
			if best!=null and (frozen and not bool(best.frozen) or (frozen==bool(best.frozen) and (site.centre as Vector2).distance_to(spawn)>=(best.centre as Vector2).distance_to(spawn))): continue
			var way := Vector2.ZERO
			var lowest := 2147483647
			for i in range(TerrainDepthRound.OUTFLOW_DIRECTIONS):
				var dir := Vector2.from_angle(TAU*float(i)/float(TerrainDepthRound.OUTFLOW_DIRECTIONS))
				var probe: Vector2 = (site.centre as Vector2)+dir*(float(site.extent)+TerrainDepthRound.LAKE_RIM+TerrainDepthRound.OUTFLOW_PROBE)
				var ground := field.level(floori(probe.x/2.0),floori(probe.y/2.0))
				if ground<lowest:
					lowest = ground
					way = dir
			best = {"centre":site.centre,"radius":float(site.extent),"inner":float(site.inner),"level":int(site.level),"way":way,"frozen":frozen}
	if best!=null: print("mountain lake at %s level %d" % [best.centre,best.level])
	return best

# --- helpers --------------------------------------------------------------------

## Columns within `half` columns of the segment a..b (m).
static func _line_columns(a: Vector2, b: Vector2, half: int) -> Array:
	var result := {}
	var steps := ceili(a.distance_to(b)/TerrainEdits.COLUMN_METRES)+1
	for i in range(steps+1):
		var point := a.lerp(b,float(i)/float(steps))
		var column := TerrainEdits.column_at(point.x,point.y)
		for dy in range(-half,half+1):
			for dx in range(-half,half+1): result[column+Vector2i(dx,dy)] = true
	var sorted := result.keys()
	sorted.sort()
	return sorted

func _edit(targets: Array, fit: String) -> Dictionary:
	app.session.world.player_vitals("local").rift_energy = 100.0
	var intent := {"intent_id":_id(),"actor":"local","op":"set","center":[targets[0][0],targets[0][1]],"size":1,"style":"hard",
		"base_revision":world.authority.revision(),"targets":targets,"fit":fit}
	if fit!="cut": intent["material"] = DIG_MATERIAL
	world.undo.begin("local")
	var result := world.submit_edit(intent)
	world.undo.end()
	return result

func _report(name: String, result: Dictionary) -> void:
	var pools := 0
	var flowing := 0
	var lava := 0
	for column: Vector2i in world.water.columns:
		var value: Vector4i = world.water.columns[column]
		if value.z&TerrainWater.FLAG_LAVA: lava += 1
		elif value.z&TerrainWater.FLAG_POOL: pools += 1
		else: flowing += 1
	print("%s: %s %s, %d columns; water: %d flowing, %d pool, %d lava columns, %d dry stream cells, courses end %s" % [name,result.get("ok"),result.get("reason",""),
		(result.get("changed",[]) as Array).size(),flowing,pools,lava,world.water.dry.size(),str(world.water.ends())])

func _stand(point: Vector2, off: float = STAND_OFF) -> void:
	var toward3 := CardinalFacing.screen_to_world(Vector2.DOWN)
	var spot := point+Vector2(toward3.x,toward3.z).normalized()*off
	var column := TerrainEdits.column_at(spot.x,spot.y)
	await _go(Vector3(spot.x,float(world.authority.height(column))*TerrainEdits.STEP_METRES,spot.y))
	app.zoom_target = ZOOM
	app.camera.size = ZOOM

func _settle() -> void:
	for i in range(IDLE_FRAMES):
		await _frame()
		if world.edits_settled(): break
	for i in range(SETTLE_FRAMES): await _frame()

## One frame with the player's health kept full (lava steps must not send
## the player back to the spawn).
func _frame() -> void:
	var vitals: PlayerVitalsState = app.session.world.player_vitals("local")
	vitals.health = vitals.health_max
	await process_frame

func _shot(name: String, frames: int = SETTLE_FRAMES) -> void:
	for i in range(frames): await _frame()
	await RenderingServer.frame_post_draw
	var path := "%s_%s.png" % [prefix,name]
	root.get_texture().get_image().save_png(path)
	print("Captured ",path)

## Holds every fill animation that starts (the edits' swaps come over
## several frames) until _fill_shots has shot it.
func _hold(node: Node) -> void:
	var fill := node as WaterFill
	if fill==null: return
	# After its _ready (that switches its processing on).
	fill.set_process.call_deferred(false)
	fill.seek.call_deferred(0.0)
	_fills.append(fill)

## Shoots the held fill animations at FILL_SHOTS, then lets them run out.
func _fill_shots(name: String) -> void:
	var held := []
	for fill: Variant in _fills:
		if is_instance_valid(fill): held.append(fill)
	_fills.clear()
	if held.is_empty():
		print("%s: no fill animation" % name)
		return
	# A later swap of its chunk ends a held animation (WaterFill.stop).
	for index in range(FILL_SHOTS.size()):
		for fill: Variant in held:
			if is_instance_valid(fill): (fill as WaterFill).seek(FILL_SHOTS[index])
		await _shot("%s_fill%d" % [name,index+1],FILL_FRAMES)
	for fill: Variant in held:
		if is_instance_valid(fill): (fill as WaterFill).set_process(true)

func _id() -> String:
	serial += 1
	return "water-review-%d" % serial

## Hops the player there (as CoverSpot.go, but every frame keeps the
## player's health full: _frame).
func _go(target: Vector3) -> void:
	while Vector2(app.player.position.x-target.x,app.player.position.z-target.z).length()>0.5:
		var next: Vector3 = app.player.position.move_toward(Vector3(target.x,app.player.position.y,target.z),HOP_METRES)
		next.y = maxf(target.y,app.player.position.y)+HOP_LIFT
		app.player.position = next
		app.player.velocity = Vector3.ZERO
		app.last_safe_position = next
		app.focus = next
		for i in range(HOP_FRAMES): await _frame()
	for i in range(HOP_FRAMES): await _frame()
