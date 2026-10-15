extends "res://tests/measure_play.gd"
## The apply frame of the tool Graben (a tool, not a test; A4.8 tunnels,
## package 3, its acceptance in Documentation/plan/performance.md section 8):
## measure_play.gd's reading (the game's own camera, HUD and window, the
## frame's phases, the world's step with its slowest job, the CSV rows) with
## three Graben strokes made through the tool itself (RiftTool._begin and
## _end, RiftToolDig.submit: the authority's intent, the props dropped, the
## re-mesh through the world's jobs) in place of the walk:
##   1. a corridor 10 m long and 1.5 m wide across a chunk border,
##   2. the largest lasso chamber the tool accepts round the figure (its
##      cells capped at TerrainEditAuthority.MAX_AREA by the lasso), across
##      the chunks that meet at the start,
##   3. a break-through: a short corridor whose roof is too thin, so its
##      ground opens and the props on it dissolve.
## Between them the reading rests REST_SECONDS. The start is the nearest
## chunk corner with dry, even natural ground round it (unless --start names
## one). The aim is set where the pointer would have put it (a wall face for
## the corridors, the chamber's floor under the figure): the press, the drawn
## path and the release run the tool's own code. Each stroke prints its
## click row and every row up to the frame its last swap job ran in, with the
## phases, the world's step and its slowest job, and the frame count; the
## reading's own lines follow (ActorContact.placed_late, the creature
## libraries built on the main thread). Rift energy is filled before every
## stroke (the measured strokes cost more than one pool).
## Usage: Godot --path game --script res://tests/measure_dig.gd -- --input --seconds=40 [measure_play options]
## (--input: without it measure_play slides the body instead of calling this.)

const DIG_FIRST_SECONDS := 4.0
const REST_SECONDS := 4.0
## The corridor: columns long, rows beside the figure, its first column
## before the chunk border (half its length).
const CORRIDOR_COLUMNS := 20
const CORRIDOR_ROW := 4
## The chamber: the lasso's radius round the figure (columns).
const CHAMBER_RADIUS := 19
## The break-through: columns long, rows before the figure, steps of roof
## it is short of (TerrainHollows.ROOF).
const BREAK_COLUMNS := 6
const BREAK_ROW := -8
const BREAK_SHORT := 1
## Steps of ground kept between the strokes' hollows.
const CLEARANCE := 2
## The start: chunk corners searched (rings of chunks) and the ground round
## one (columns) that must be dry and even within EVEN_STEPS.
const SITE_RINGS := 6
const SITE_COLUMNS := 22
const EVEN_STEPS := 8
const ENERGY := 1.0e9

var _app: Node
var _strokes: Array[String] = ["corridor","chamber","break"]
var _stroke := -1
var _began_ms := -1
var _next_ms := 0
## The stroke under way: its click row and its result.
var _click_row := -1
var _result := {}
## The stroke laid out for the next frame's click.
var _laid := {}

## The start: the nearest even, dry chunk corner unless --start names one.
func _option(name: String, fallback: String) -> String:
	var given := super._option(name,fallback)
	if name!="start" or given!=fallback: return given
	var app := _find_app()
	if app==null: return given
	var site := _site(app)
	if site==Vector2i.MAX:
		print("DIG: no dry, even chunk corner near the start; the strokes run where the figure stands")
		return given
	return "%f,%f" % [site.x*TerrainEdits.COLUMN_METRES,site.y*TerrainEdits.COLUMN_METRES]

func _find_app() -> Node:
	if _app==null:
		for child: Node in root.get_children():
			if child.get("world_root")!=null: _app = child
	return _app

func _site(app: Node) -> Vector2i:
	var world: GeneratedWorld = app.world_root
	var feet: Vector3 = app.player.global_position
	var home := TerrainEdits.chunk_of(TerrainEdits.column_at(feet.x,feet.z))
	for ring in range(SITE_RINGS+1):
		for dy in range(-ring,ring+1):
			for dx in range(-ring,ring+1):
				if maxi(absi(dx),absi(dy))!=ring: continue
				var corner := (home+Vector2i(dx,dy))*TerrainEdits.CHUNK_COLUMNS
				if _even(world.authority.natural,corner): return corner
	return Vector2i.MAX

func _even(natural: TerrainNaturalField, corner: Vector2i) -> bool:
	var low := 2147483647
	var high := -2147483648
	for y in range(-SITE_COLUMNS,SITE_COLUMNS):
		for x in range(-SITE_COLUMNS,SITE_COLUMNS):
			var value := natural.column(corner+Vector2i(x,y))
			if value.y!=TerrainEdits.NO_WATER: return false
			low = mini(low,value.x)
			high = maxi(high,value.x)
	return high-low<=EVEN_STEPS

## Called once a frame by the reading (--input): the strokes in place of the
## walk. A stroke is laid out in one frame and made in the next, so the click
## row holds the tool's work alone.
func _steer(player: CharacterBody3D) -> void:
	var app := _find_app()
	var now := Time.get_ticks_msec()
	if _began_ms<0:
		_began_ms = now
		_next_ms = now+int(DIG_FIRST_SECONDS*1000.0)
	var world: GeneratedWorld = app.world_root
	if _click_row>=0:
		if _frame_ms.size()-1>_click_row and world.edits_settled() and world.jobs_idle():
			_report(_frame_ms.size()-1)
			_click_row = -1
			_next_ms = now+int(REST_SECONDS*1000.0)
		return
	if not _laid.is_empty():
		_click(app)
		return
	if now<_next_ms or _stroke+1>=_strokes.size(): return
	_stroke += 1
	_lay(app,player,_strokes[_stroke])

## The stroke's path, floor and aim, worked out the frame before its click.
func _lay(app: Node, player: CharacterBody3D, kind: String) -> void:
	var world: GeneratedWorld = app.world_root
	var feet := TerrainEdits.column_at(player.global_position.x,player.global_position.z)
	var path: Array[Vector2i] = []
	var floor := 0
	var start := feet
	var cells := 0
	match kind:
		"corridor":
			start = feet+Vector2i(-CORRIDOR_COLUMNS/2,CORRIDOR_ROW)
			for step in range(CORRIDOR_COLUMNS): path.append(start+Vector2i(step,0))
			floor = _ground(world,path,true)-TerrainHollows.HEIGHT-TerrainHollows.ROOF-CLEARANCE
			cells = CORRIDOR_COLUMNS*RiftToolDig.WIDTHS[RiftToolDig.DEFAULT_WIDTH]
		"chamber":
			path = _circle(feet,CHAMBER_RADIUS)
			start = path[0]
			var inside := _disc(feet,CHAMBER_RADIUS)
			cells = mini(inside.size(),TerrainEditAuthority.MAX_AREA)
			# Under the corridor, with ground between.
			floor = _ground(world,inside,true)-2*TerrainHollows.HEIGHT-3*TerrainHollows.ROOF-2*CLEARANCE
		"break":
			start = feet+Vector2i(-BREAK_COLUMNS/2,BREAK_ROW)
			for step in range(BREAK_COLUMNS): path.append(start+Vector2i(step,0))
			# Too thin a roof over the highest of its columns: every one opens.
			floor = _ground(world,path,false)-TerrainHollows.HEIGHT-TerrainHollows.ROOF+BREAK_SHORT
			cells = BREAK_COLUMNS*RiftToolDig.WIDTHS[RiftToolDig.DEFAULT_WIDTH]
	# Where the pointer would have aimed: the start column's west face.
	var face := Vector3(start.x*TerrainEdits.COLUMN_METRES,float(floor+1)*TerrainEdits.STEP_METRES,(start.y+0.5)*TerrainEdits.COLUMN_METRES)
	_laid = {"kind":kind,"path":path,"floor":floor,"start":start,"face":face,"cells":cells}
	var tool: RiftTool = app.tool
	tool.set_action(ModeWheel.DIG)
	tool.digger.width = RiftToolDig.DEFAULT_WIDTH
	tool.digger.slope = RiftToolDig.LEVEL
	var vitals: PlayerVitalsState = app.session.world.player_vitals(app.session.actor_id)
	vitals.rift_energy = ENERGY

## The press, the drawn path and the release, through the tool.
func _click(app: Node) -> void:
	var tool: RiftTool = app.tool
	var floor: int = _laid.floor
	var start: Vector2i = _laid.start
	tool.digger.aim = {"column":start,"floor":floor,"point":_laid.face,"normal":Vector3.LEFT,"wall":true,"open":false}
	tool.target_column = start
	tool.target_level = floor
	tool.target_point = _laid.face
	_click_row = _frame_ms.size()
	tool._begin()
	tool.path = _laid.path
	tool._end()
	_result = tool.last_result.duplicate()
	_result["laid"] = _laid
	_laid = {}

## The lowest (or the highest) ground over `cells`.
static func _ground(world: GeneratedWorld, cells: Array[Vector2i], lowest: bool) -> int:
	var found := 2147483647 if lowest else -2147483648
	for cell: Vector2i in cells:
		var height := world.authority.height(cell)
		found = mini(found,height) if lowest else maxi(found,height)
	return found

## The cells within `radius` of `centre`.
static func _disc(centre: Vector2i, radius: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for dy in range(-radius,radius+1):
		for dx in range(-radius,radius+1):
			if dx*dx+dy*dy<=radius*radius: result.append(centre+Vector2i(dx,dy))
	return result

## A closed lasso round `centre`: the cells of a circle of `radius` in order.
static func _circle(centre: Vector2i, radius: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var steps := ceili(TAU*radius*2.0)
	for index in range(steps):
		var angle := TAU*index/steps
		var cell := centre+Vector2i(roundi(cos(angle)*radius),roundi(sin(angle)*radius))
		if result.is_empty() or (result[-1]!=cell and result[0]!=cell): result.append(cell)
	return result

## The stroke's rows from its click to the frame its last swap job ran in.
func _report(last_row: int) -> void:
	var kind := _strokes[_stroke]
	var parts: PackedStringArray = []
	var swaps := 0
	for row in range(_click_row,last_row+1):
		var phases: PackedStringArray = []
		for index in range(_phase_count):
			phases.append("%s %.2f" % [FramePhases.PHASES[index],_phase_ms[row*_phase_count+index]])
		if _job_names[row]=="swap": swaps += 1
		parts.append("row %d: %.2f ms (%s; world step %.2f ms, slowest job %s %.2f ms)" % [row,_frame_ms[row],", ".join(phases),_step_ms[row],_job_names[row],_job_ms[row]])
	var laid: Dictionary = _result.get("laid",{})
	print("DIG %s: %d columns drawn, floor step %d; result %s %s, hollowed %d, ground changed %d, props dissolved %d" % [kind,int(laid.get("cells",0)),int(laid.get("floor",0)),
		str(_result.get("ok")),str(_result.get("reason","")),(_result.get("hollowed",[]) as Array).size(),(_result.get("changed",[]) as Array).size(),
		(_result.get("removed_props",[]) as Array).size()])
	print("DIG %s: %d frames from the click to the last swap (rows %d to %d), %d rows with a swap as their slowest job" % [kind,last_row-_click_row+1,_click_row,last_row,swaps])
	for line: String in parts: print("DIG %s %s" % [kind,line])
