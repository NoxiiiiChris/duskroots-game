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
## The chamber: the lasso's radius round the figure's feet (m), inside the
## tool's reach with room for a column's half diagonal; the disc it draws
## holds more than MAX_AREA columns, so the lasso's cap decides its size.
const CHAMBER_METRES := 9.6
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
## Steps below the lowest ground the deepest stroke (the chamber) reaches,
## kept above the dig limit (TerrainEdits.MIN_HEIGHT).
const DEEPEST := 2*TerrainHollows.HEIGHT+3*TerrainHollows.ROOF+2*CLEARANCE
## The break-through is laid over a prop: the cells round the figure searched
## for one (columns), clear of the corridor's rows.
const PROP_SEARCH := 14
## The chamber shrinks by this much (m) until every prop its cells name
## stands within the tool's reach.
const CHAMBER_SHRINK := 0.25
const ENERGY := 1.0e9
## The world's job that brings a re-meshed chunk in (TerrainRebuilds.collect).
const SWAP_JOB := "swap"

var _app: Node
var _strokes: Array[String] = ["corridor","chamber","break"]
var _stroke := -1
var _began_ms := -1
var _next_ms := 0
## The stroke under way: its click row and its result.
var _click_row := -1
var _result := {}
## The last row of the stroke whose world step's slowest job was a swap.
var _last_swap := -1
## The figure's feet when the stroke was laid out.
var _feet_at := Vector3.ZERO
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
			if value.y!=TerrainEdits.NO_WATER or value.x-DEEPEST<TerrainEdits.MIN_HEIGHT: return false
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
		var row := _frame_ms.size()-1
		if row>=_click_row and _job_names[row]==SWAP_JOB: _last_swap = row
		if row>=_click_row and world.edits_settled() and world.jobs_idle():
			_report(maxi(_last_swap,_click_row),row)
			_click_row = -1
			_last_swap = -1
			_next_ms = now+int(REST_SECONDS*1000.0)
		return
	if not _laid.is_empty():
		# measure_play's yardstick runs after this call on every
		# YARDSTICK_EVERY-th row and starts the next row after it: a click
		# there would fall out of its row's time.
		if (_frame_ms.size())%YARDSTICK_EVERY==0: return
		_click(app)
		return
	if now<_next_ms or _stroke+1>=_strokes.size(): return
	_stroke += 1
	_lay(app,player,_strokes[_stroke])

## The stroke's path, floor and aim, worked out the frame before its click.
func _lay(app: Node, player: CharacterBody3D, kind: String) -> void:
	var world: GeneratedWorld = app.world_root
	_feet_at = player.global_position
	var feet := TerrainEdits.column_at(player.global_position.x,player.global_position.z)
	var path: Array[Vector2i] = []
	var floor := 0
	var start := feet
	var cells := 0
	match kind:
		"corridor":
			start = feet+Vector2i(-CORRIDOR_COLUMNS/2,CORRIDOR_ROW)
			for step in range(CORRIDOR_COLUMNS): path.append(start+Vector2i(step,0))
			# Its ground over all its rows, the lowest: no column breaks through.
			floor = _ground(world,_band(path),true)-TerrainHollows.HEIGHT-TerrainHollows.ROOF-CLEARANCE
			cells = _band(path).size()
		"chamber":
			var metres := CHAMBER_METRES
			var inside := _disc(player.global_position,metres)
			# A prop the chamber's cells name must stand in reach, or the stroke is refused.
			while metres>CHAMBER_SHRINK and not _props_in_reach(world,inside,player.global_position):
				metres -= CHAMBER_SHRINK
				inside = _disc(player.global_position,metres)
			path = _circle(player.global_position,metres)
			start = path[0]
			cells = mini(inside.size(),TerrainEditAuthority.MAX_AREA)
			# Under the corridor, with ground between.
			floor = _ground(world,inside,true)-DEEPEST
		"break":
			start = _prop_spot(world,feet)-Vector2i(BREAK_COLUMNS/2,0)
			for step in range(BREAK_COLUMNS): path.append(start+Vector2i(step,0))
			# Too thin a roof over the highest of all its columns: every one opens.
			floor = _ground(world,_band(path),false)-TerrainHollows.HEIGHT-TerrainHollows.ROOF+BREAK_SHORT
			cells = _band(path).size()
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

## The cells a corridor along `path` (left to right) digs: its rows across
## at the default width (RiftToolDig.plan's band for an axis along +x).
static func _band(path: Array[Vector2i]) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var width: int = RiftToolDig.WIDTHS[RiftToolDig.DEFAULT_WIDTH]
	var lean := 1 if width%2==0 else 0
	for cell: Vector2i in path:
		for side in range(-width/2,-width/2+width): result.append(cell+Vector2i(0,side+lean))
	return result

## True when every prop standing on `cells` has its place within the tool's
## reach of `feet` (TerrainEditAuthority.free_props refuses the stroke else).
static func _props_in_reach(world: GeneratedWorld, cells: Array[Vector2i], feet: Vector3) -> bool:
	for key: String in world.prop_field.props_on(cells):
		var info := world.prop_field.prop_info(key)
		if info.is_empty(): continue
		var at: Vector3 = info.position
		if Vector2(feet.x,feet.z).distance_to(Vector2(at.x,at.z))>TerrainEditAuthority.REACH_METRES: return false
	return true

## A column near the figure that a dissolvable prop stands on, clear of the
## corridor's rows and with the break-through's row in reach; the figure's
## own BREAK_ROW when none is found (the run then says no prop dissolved).
func _prop_spot(world: GeneratedWorld, feet: Vector2i) -> Vector2i:
	for ring in range(1,PROP_SEARCH+1):
		for dy in range(-ring,ring+1):
			for dx in range(-ring,ring+1):
				if maxi(absi(dx),absi(dy))!=ring or absi(dy-CORRIDOR_ROW)<=2: continue
				var cell := feet+Vector2i(dx,dy)
				var keys := world.prop_field.props_on([cell])
				if keys.is_empty() or world.prop_field.prop_info(keys[0]).is_empty(): continue
				var reach := true
				for step in range(-BREAK_COLUMNS/2-1,BREAK_COLUMNS/2+1):
					if _from_feet(_feet_at,cell+Vector2i(step,0))>TerrainEditAuthority.REACH_METRES-1.0: reach = false
				if reach: return cell
	return feet+Vector2i(0,BREAK_ROW)

## The lowest (or the highest) ground over `cells`.
static func _ground(world: GeneratedWorld, cells: Array[Vector2i], lowest: bool) -> int:
	var found := 2147483647 if lowest else -2147483648
	for cell: Vector2i in cells:
		var height := world.authority.height(cell)
		found = mini(found,height) if lowest else maxi(found,height)
	return found

## The cells whose middle lies within `metres` of `feet`.
static func _disc(feet: Vector3, metres: float) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var centre := TerrainEdits.column_at(feet.x,feet.z)
	var reach := ceili(metres/TerrainEdits.COLUMN_METRES)+1
	for dy in range(-reach,reach+1):
		for dx in range(-reach,reach+1):
			var cell := centre+Vector2i(dx,dy)
			if _from_feet(feet,cell)<=metres: result.append(cell)
	return result

## A closed lasso round `feet`: the cells of a circle of `metres` in order,
## each cell's middle within `metres` of the feet.
static func _circle(feet: Vector3, metres: float) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var steps := ceili(TAU*metres/TerrainEdits.COLUMN_METRES*2.0)
	for index in range(steps):
		var angle := TAU*index/steps
		var cell := TerrainEdits.column_at(feet.x+cos(angle)*metres,feet.z+sin(angle)*metres)
		# A cell whose middle lies beyond the circle is pulled one column in.
		if _from_feet(feet,cell)>metres: cell -= Vector2i(signi(roundi(cos(angle)*2.0)),signi(roundi(sin(angle)*2.0)))
		if result.is_empty() or (result[-1]!=cell and result[0]!=cell): result.append(cell)
	return result

## Metres from the feet to a column's middle (the authority's reach test).
static func _from_feet(feet: Vector3, cell: Vector2i) -> float:
	return Vector2(feet.x,feet.z).distance_to((Vector2(cell)+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES)

## The stroke's rows from its click to the frame its last swap job ran in
## (`last_row`; a frame whose slowest job was a swap), and the row the world
## was idle again in (its cover and other follow-up jobs done).
func _report(last_row: int, idle_row: int) -> void:
	var kind := _strokes[_stroke]
	var parts: PackedStringArray = []
	var swaps := 0
	for row in range(_click_row,last_row+1):
		var phases: PackedStringArray = []
		for index in range(_phase_count):
			phases.append("%s %.2f" % [FramePhases.PHASES[index],_phase_ms[row*_phase_count+index]])
		if _job_names[row]==SWAP_JOB: swaps += 1
		parts.append("row %d: %.2f ms (%s; world step %.2f ms, slowest job %s %.2f ms)" % [row,_frame_ms[row],", ".join(phases),_step_ms[row],_job_names[row],_job_ms[row]])
	var laid: Dictionary = _result.get("laid",{})
	print("DIG %s: %d columns drawn, floor step %d; result %s %s, hollowed %d, ground changed %d, props dissolved %d" % [kind,int(laid.get("cells",0)),int(laid.get("floor",0)),
		str(_result.get("ok")),str(_result.get("reason","")),(_result.get("hollowed",[]) as Array).size(),(_result.get("changed",[]) as Array).size(),
		(_result.get("removed_props",[]) as Array).size()])
	print("DIG %s: %d frames from the click to the last swap (rows %d to %d), %d rows with a swap as their slowest job; the world idle again at row %d" % [kind,last_row-_click_row+1,_click_row,last_row,swaps,idle_row])
	if kind=="break" and (_result.get("removed_props",[]) as Array).is_empty(): print("DIG break: NO prop was dissolved (none found near the figure)")
	for line: String in parts: print("DIG %s %s" % [kind,line])
