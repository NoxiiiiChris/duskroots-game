extends SceneTree
## The work Graben (A4.8 tunnels, package 3; rift-tool.md §4.2 row
## "Graben"), headless on the generator, the terrain edit authority, WorldUndo
## and the tool's planning parts (no scene, no world):
##   * the wheel: Graben is the third work, its idle layers are skipped;
##   * a corridor's cells: 1.0 / 1.5 / 2.0 m wide across its axis, from the
##     aimed column toward the cursor in any direction, its floor following
##     the slope; a closed loop is a chamber on the start's floor; the
##     preview's frames stand every metre;
##   * a stroke started on open ground starts with the steepest slope down,
##     one on a wall keeps the slope; width and slope are kept;
##   * cost: the removed volume (2.5 m a column) on the surface, at most 2 m
##     a column in a cave, for Graben and Dissolve alike;
##   * props: one standing where the ground breaks through is dissolved with
##     the stroke (its yield counted), one on a column whose roof holds stays,
##     a break-through under a prop the intent does not name is skipped; undo
##     brings the prop back;
##   * the hollow intent takes props and refuses a material.

const SEED := "1"
const ACTOR := "digger"
## Free flat dry ground searched (columns square) and how far out (chunks).
const SITE := 16
const SEARCH := 6
const CORNER := 4
const STEP := TerrainEdits.STEP_METRES
const COLUMN := TerrainEdits.COLUMN_METRES
const HEIGHT := TerrainHollows.HEIGHT
const ROOF := TerrainHollows.ROOF
## The gates' clock steps this far (ms) per intent: no rate limit in a test.
const TICK := 100
## A corridor drawn 10 columns long.
const LENGTH := 10

var checks := 0
var failures := 0
var generator: TerracedWorldGenerator
var natural: TerrainNaturalField
var _clock := 0
var _ids := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	generator = TerracedWorldGenerator.create(WorldSeed.create(SEED),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)
	natural = TerrainNaturalField.create(generator)
	_wheel()
	_plans()
	_fills()
	var origin := _site()
	check(origin!=Vector2i.MAX,"Seed %s: flat dry ground for the digging" % SEED)
	if origin!=Vector2i.MAX:
		_cost(origin)
		_props(origin)
		_aims(origin)
		_cuts(origin)
	print("TUNNEL DIG TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _site() -> Vector2i:
	for ring in range(SEARCH+1):
		for cy in range(-ring,ring+1):
			for cx in range(-ring,ring+1):
				if maxi(absi(cx),absi(cy))!=ring: continue
				var corner := Vector2i(cx,cy)*TerrainEdits.CHUNK_COLUMNS+Vector2i(CORNER,CORNER)
				if _flat(corner): return corner
	return Vector2i.MAX

func _flat(corner: Vector2i) -> bool:
	var level := natural.column(corner).x
	for dy in range(SITE):
		for dx in range(SITE):
			var value := natural.column(corner+Vector2i(dx,dy))
			if value.x!=level or value.y!=TerrainEdits.NO_WATER: return false
	return true

func _tick() -> int:
	_clock += TICK
	return _clock

func _world(origin: Vector2i) -> Dictionary:
	var edits := TerrainEdits.new()
	var authority := TerrainEditAuthority.create(edits,TerrainNaturalField.create(generator))
	var feet := Vector3((origin.x+SITE*0.5)*COLUMN,0.0,(origin.y+SITE*0.5)*COLUMN)
	authority.actor_position = func(_actor: String) -> Variant: return feet
	authority.gate.clock = _tick
	var builds := StructureAuthority.create(StructureLayer.new(),authority)
	var undo := WorldUndo.create(builds)
	undo.gate.clock = _tick
	return {"edits":edits,"authority":authority,"undo":undo}

## A structure authority and its parts hold each other: let them go.
static func _release(world: Dictionary) -> void:
	var builds: StructureAuthority = (world.undo as WorldUndo).builds
	builds.plate_ops.auth = null
	builds.supply.auth = null

func _intent(authority: TerrainEditAuthority, op: String, targets: Array, extra: Dictionary = {}) -> Dictionary:
	_ids += 1
	var intent := {"intent_id":"t%d" % _ids,"actor":ACTOR,"op":op,"center":[targets[0][0],targets[0][1]],"size":1,"style":"hard",
		"base_revision":authority.revision(),"targets":targets}
	intent.merge(extra)
	return intent

func _wheel() -> void:
	var wheel := ModeWheel.new()
	wheel.lists = {ModeWheel.WORK:ModeWheel.WORKS,ModeWheel.TEMPLATE:["free"],ModeWheel.MATERIAL:["earth"],ModeWheel.BUILDS:["core"],ModeWheel.FURNISH:["bed"],ModeWheel.FORM:ModeWheel.FORMS}
	check(ModeWheel.WORKS==[ModeWheel.SHAPE,ModeWheel.DISSOLVE,ModeWheel.DIG],"Graben is the third work on the layer Werk")
	wheel.choose(ModeWheel.WORK,ModeWheel.DIG)
	check(wheel.action()==ModeWheel.DIG,"Choosing it makes the use button dig")
	check(not wheel.usable(ModeWheel.TEMPLATE) and not wheel.usable(ModeWheel.MATERIAL) and not wheel.usable(ModeWheel.BUILDS) and not wheel.usable(ModeWheel.FURNISH),"Its idle layers are skipped")
	wheel.switch_layer(1)
	check(wheel.list()==ModeWheel.WORK,"The layer switch stays on Werk while digging")
	wheel.choose(ModeWheel.WORK,ModeWheel.SHAPE)
	check(wheel.usable(ModeWheel.TEMPLATE) and wheel.usable(ModeWheel.MATERIAL),"Choosing Formen again brings the other layers back")
	wheel.from_dict({"mode":ModeWheel.BUILD,"chosen":{ModeWheel.WORK:"unknown"}})
	check(wheel.action()==ModeWheel.SHAPE,"An unknown work fails closed to Formen")

## The tool's planning parts on their own (no app, no world).
func _tool() -> RiftTool:
	var tool := RiftTool.new()
	tool.strokes.tool = tool
	tool.digger.tool = tool
	return tool

func _plans() -> void:
	var tool := _tool()
	var digger := tool.digger
	var start := Vector2i(100,40)
	# A west-facing wall: the corridor runs east into it.
	digger.aim = {"column":start,"floor":20,"point":Vector3((start.x)*COLUMN,5.5,(start.y+0.5)*COLUMN),"normal":Vector3.LEFT,"wall":true,"open":false}
	for index in range(RiftToolDig.WIDTHS.size()):
		digger.width = index
		var cells := digger.plan()
		check(cells.size()==RiftToolDig.WIDTHS[index],"A click digs the width's cross-section (%d columns)" % RiftToolDig.WIDTHS[index])
		check(cells.all(func(entry: Array) -> bool: return entry[0]==start.x and entry[2]==20),"... in the wall's column, on the floor in front of it")
	digger.width = RiftToolDig.DEFAULT_WIDTH
	check(digger.columns()==3 and RiftToolDig.new().width==RiftToolDig.DEFAULT_WIDTH,"The default width is 1.5 m")
	digger.slope = RiftToolDig.LEVEL
	digger.begin()
	check(digger.slope==RiftToolDig.LEVEL,"A stroke on a wall keeps its slope")
	tool.using = true
	tool.path.clear()
	for step in range(LENGTH+1): tool.path.append(start+Vector2i(step,0))
	digger.slope = 0
	var corridor := digger.plan()
	check(corridor.size()==(LENGTH+1)*3,"A straight corridor of %d columns, 1.5 m wide" % (LENGTH+1))
	var far := corridor.filter(func(entry: Array) -> bool: return entry[0]==start.x+LENGTH)
	check(not far.is_empty() and far.all(func(entry: Array) -> bool: return entry[2]==20+LENGTH*RiftToolDig.SLOPES[0]),"Its floor falls 0.5 m per 0.5 m at the steepest slope down")
	check(digger.frames().size()==LENGTH/RiftToolDig.FRAME_COLUMNS+1,"The preview has a frame every metre")
	check(is_equal_approx(digger.length_metres(),(LENGTH+1)*COLUMN),"Its length is shown in metres")
	# Any direction: a diagonal corridor stays in reach of its line, without doubles.
	tool.path.clear()
	for step in range(LENGTH+1): tool.path.append(start+Vector2i(step,step))
	digger.slope = RiftToolDig.LEVEL
	var diagonal := digger.plan()
	var seen := {}
	var near := true
	for entry: Array in diagonal:
		seen[Vector2i(entry[0],entry[1])] = true
		var offset := Vector2(entry[0]-start.x,entry[1]-start.y)
		if absf(offset.dot(Vector2(-1,1).normalized()))>1.5+0.01: near = false
	check(seen.size()==diagonal.size() and near and diagonal.size()>=(LENGTH+1)*3,"A diagonal corridor is a band along its line")
	# A closed loop is a chamber on the start's floor.
	tool.path.clear()
	for step in range(6): tool.path.append(start+Vector2i(step,0))
	for step in range(1,6): tool.path.append(start+Vector2i(5,step))
	for step in range(4,-1,-1): tool.path.append(start+Vector2i(step,5))
	for step in range(4,0,-1): tool.path.append(start+Vector2i(0,step))
	check(digger.chamber(),"A closed loop is a chamber")
	var chamber := digger.plan()
	check(chamber.size()==36 and chamber.all(func(entry: Array) -> bool: return entry[2]==20),"The chamber fills its loop on the start's floor")
	# Regression (Codex): a piece or the pillar chosen on the idle layers does not shrink the chamber.
	tool.build = "door"
	tool.template = RiftTool.TEMPLATES.find("pillar")
	check(digger.plan().size()==36,"The chamber ignores the idle layers' choice")
	tool.build = ""
	tool.template = 0
	check(digger.frames().is_empty(),"A chamber has no corridor frames")
	tool.using = false
	# Open ground: the stroke starts down.
	digger.aim = {"column":start,"floor":30,"point":Vector3.ZERO,"normal":Vector3.UP,"wall":false,"open":true}
	digger.slope = RiftToolDig.LEVEL
	digger.begin()
	check(digger.slope==RiftToolDig.STEEPEST_DOWN,"A stroke on open ground starts with the steepest slope down")
	digger.adjust_slope(1)
	check(digger.slope==1 and digger.slope_steps()==-1,"The wheel sets the slope in steps")
	digger.adjust_slope(9)
	check(digger.slope==RiftToolDig.SLOPES.size()-1,"... up to the steepest up")
	digger.adjust_width(-9)
	check(digger.columns()==RiftToolDig.WIDTHS[0],"The size keys set the width down to 1.0 m")
	tool.free()

## The cost: the removed volume, capped per column in a cave.
func _cost(origin: Vector2i) -> void:
	var level := natural.column(origin).x
	for cap: int in [0,TerrainEditAuthority.CAVE_YIELD_STEPS]:
		var world := _world(origin)
		var authority: TerrainEditAuthority = world.authority
		authority.yield_cap = cap
		var seen := []
		authority.cost_check = func(_intent: Dictionary, _planned: Dictionary, matter: Dictionary) -> String:
			seen.append(int(matter.removed_steps))
			return ""
		var deep := level-HEIGHT-2*ROOF
		var dug := authority.submit(_intent(authority,TerrainHollowOps.OP,[[origin.x+2,origin.y+2,deep]]))
		var want := HEIGHT if cap==0 else cap
		check(dug.ok and seen.size()==1 and seen[0]==want,"A hollow column costs %d steps %s" % [want,"on the surface" if cap==0 else "in a cave"])
		var cut := authority.submit(_intent(authority,"set",[[origin.x+6,origin.y+6,level-16]],{"fit":"cut"}))
		want = 16 if cap==0 else cap
		check(cut.ok and seen.size()==2 and seen[1]==want,"Dissolving 4 m of a column costs %d steps %s" % [want,"on the surface" if cap==0 else "in a cave"])
		_release(world)

## Props where the ground breaks through, and where it holds.
func _props(origin: Vector2i) -> void:
	var world := _world(origin)
	var authority: TerrainEditAuthority = world.authority
	var edits: TerrainEdits = world.edits
	var undo: WorldUndo = world.undo
	var level := natural.column(origin).x
	var opened := origin+Vector2i(3,3)
	var holding := origin+Vector2i(8,3)
	var props := {"p_open":opened,"p_hold":holding}
	authority.prop_info = func(key: String) -> Dictionary:
		if not props.has(key): return {}
		var column: Vector2i = props[key]
		var chunk := TerrainEdits.chunk_of(column)
		if edits.is_removed(chunk,key): return {}
		return {"key":key,"chunk":chunk,"position":Vector3((column.x+0.5)*COLUMN,float(level)*STEP,(column.y+0.5)*COLUMN),
			"columns":[column],"yield":{"wood":2},"find":{}}
	authority.blocked = func(column: Vector2i) -> bool:
		for key: String in props:
			if props[key]==column and not edits.is_removed(TerrainEdits.chunk_of(column),key): return true
		return false
	authority.prop_keys = func(column: Vector2i) -> Array:
		return props.keys().filter(func(key: String) -> bool: return props[key]==column)
	# A lambda's locals are copies: the summaries go into a shared array.
	var summaries := []
	authority.cost_check = func(_intent: Dictionary, _planned: Dictionary, summary: Dictionary) -> String:
		summaries.append(summary)
		return ""
	# Too thin a roof over `opened` (one step), a full one over `holding`.
	var thin := level-HEIGHT-1
	var thick := level-HEIGHT-ROOF
	var unnamed := authority.submit(_intent(authority,TerrainHollowOps.OP,[[opened.x,opened.y,thin]]))
	check(not unnamed.ok and str(unnamed.reason)=="blocked_prop","A break-through under a prop the intent does not name is skipped")
	check(authority.submit(_intent(authority,TerrainHollowOps.OP,[[opened.x,opened.y,thin]],{"material":"earth"})).reason=="invalid","A hollow intent refuses a material")
	check(authority.submit(_intent(authority,TerrainHollowOps.OP,[[opened.x,opened.y,level]])).reason==TerrainHollowOps.NOTHING,"A floor in the air digs nothing, told as such")
	var far_prop := origin+Vector2i(SITE*3,0)
	props["p_far"] = far_prop
	check(authority.submit(_intent(authority,TerrainHollowOps.OP,[[opened.x,opened.y,thin]],{"props":["p_far"]})).reason=="range","A named prop out of reach refuses the stroke")
	props.erase("p_far")
	undo.begin(ACTOR)
	var dug := authority.submit(_intent(authority,TerrainHollowOps.OP,[[opened.x,opened.y,thin],[holding.x,holding.y,thick]],{"props":["p_open","p_hold"]}))
	check(dug.ok and undo.end(),"A stroke naming its props digs (one undo step)")
	var removed: Array = dug.get("removed_props",[])
	check(removed.size()==1 and str(removed[0])=="p_open","Only the prop over the break-through is dissolved")
	check(edits.is_removed(TerrainEdits.chunk_of(opened),"p_open") and not edits.is_removed(TerrainEdits.chunk_of(holding),"p_hold"),"The other prop stands on the intact roof")
	check(authority.height(opened)==thin and authority.hollows.spans(opened).is_empty(),"The ground broke through to the hollow's floor")
	check(authority.hollows.spans(holding)==PackedInt32Array([thick,thick+HEIGHT]) and authority.height(holding)==level,"The hollow under the other prop holds its roof")
	var matter: Dictionary = summaries[-1] if not summaries.is_empty() else {}
	check(int((matter.get("dissolved",{}) as Dictionary).get("wood",0))==2 and (matter.get("props",[]) as Array).size()==1,"The dissolved prop's yield is counted")
	_ids += 1
	var back := undo.submit({"intent_id":"u%d" % _ids,"actor":ACTOR,"op":"undo"})
	check(back.ok and not edits.is_removed(TerrainEdits.chunk_of(opened),"p_open") and authority.height(opened)==level,"Undo brings the prop and the ground back")
	_release(world)

## Where Graben starts on each face of a tunnel, and the columns Shape and
## Dissolve leave alone on a level inside one (regressions of Codex's read).
func _aims(origin: Vector2i) -> void:
	var world := _world(origin)
	var authority: TerrainEditAuthority = world.authority
	var level := natural.column(origin).x
	var column := origin+Vector2i(10,10)
	var floor := level-HEIGHT-ROOF
	check(authority.submit(_intent(authority,TerrainHollowOps.OP,[[column.x,column.y,floor]])).ok,"A hollow to aim at")
	var middle := (Vector2(column)+Vector2(0.5,0.5))*COLUMN
	check(RiftToolDig.aim_floor(authority,Vector3(middle.x,float(floor+HEIGHT)*STEP,middle.y),Vector3.DOWN)==floor,"Aimed at a tunnel's ceiling, Graben starts on its floor")
	check(RiftToolDig.aim_floor(authority,Vector3(middle.x,float(floor)*STEP,middle.y),Vector3.UP)==floor,"Aimed at its floor, on that floor")
	var east := Vector3((column.x+1)*COLUMN,float(floor+4)*STEP,middle.y)
	check(RiftToolDig.aim_floor(authority,east,Vector3.LEFT)==floor,"Aimed at its end wall, on the floor in front of it")
	var outside := origin+Vector2i(3,3)
	var face := Vector3((outside.x+1)*COLUMN,float(level+4)*STEP,(outside.y+0.5)*COLUMN)
	check(RiftToolDig.aim_floor(authority,face,Vector3.LEFT)==level,"Aimed at a wall in the open, on the ground in front of it")
	var cells: Array[Vector2i] = [column,outside]
	var open := RiftToolStroke.open_cells(cells,authority.hollows,floor)
	check(open.size()==1 and open[0]==outside,"A stroke level inside a tunnel leaves that column out")
	check(RiftToolStroke.open_cells(cells,authority.hollows,level).size()==2,"A stroke on the land above takes both")
	_release(world)

## The lasso's fill row by row (RiftToolStroke.loop_fill, 2026-10-16) gives
## the cells the old test of every cell against every edge gave, in the same
## order and with the same cap.
const FILL_LOOPS := 60
const FILL_BOX := 40
const FILL_SEED := 1016
const FILL_FAR := 16777216+3

func _fills() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = FILL_SEED
	var same := true
	for loop in range(FILL_LOOPS):
		# Every third loop lies beyond 2^24, where a Vector2 rounds.
		var shift := Vector2i(FILL_FAR,FILL_FAR) if loop%3==0 else Vector2i.ZERO
		var path: Array[Vector2i] = []
		for point in range(random.randi_range(3,48)): path.append(shift+Vector2i(random.randi_range(0,FILL_BOX),random.randi_range(0,FILL_BOX)))
		var into: Array[Vector2i] = []
		var new_cells := RiftToolStroke.loop_fill(path,{},into,FILL_BOX*FILL_BOX*2)
		var old_cells := _old_fill(path,FILL_BOX*FILL_BOX*2)
		if new_cells!=old_cells:
			if same: print("Fill differs: loop %d shift %s new %d old %d path %s" % [loop,shift,new_cells.size(),old_cells.size(),path])
			same = false
	check(same,"The row fill matches the old even-odd test on %d random loops" % FILL_LOOPS)
	var circle: Array[Vector2i] = []
	for index in range(240):
		var angle := TAU*index/240.0
		var cell := Vector2i(roundi(cos(angle)*19.0),roundi(sin(angle)*19.0))
		if circle.is_empty() or (circle[-1]!=cell and circle[0]!=cell): circle.append(cell)
	var into: Array[Vector2i] = []
	var capped := RiftToolStroke.loop_fill(circle,{},into,TerrainEditAuthority.MAX_AREA)
	check(capped.size()==TerrainEditAuthority.MAX_AREA and capped==_old_fill(circle,TerrainEditAuthority.MAX_AREA),"A large lasso is cut at the same cell as before")

## The fill as it was before 2026-10-16: every cell of the box against every edge.
static func _old_fill(path: Array[Vector2i], limit: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var low := path[0]
	var high := path[0]
	for cell: Vector2i in path:
		low = Vector2i(mini(low.x,cell.x),mini(low.y,cell.y))
		high = Vector2i(maxi(high.x,cell.x),maxi(high.y,cell.y))
	for y in range(low.y,high.y+1):
		for x in range(low.x,high.x+1):
			var inside := false
			var count := path.size()
			for i in range(count):
				var a := Vector2(path[i])
				var b := Vector2(path[(i+1)%count])
				var point := Vector2(x,y)
				if (a.y>point.y)!=(b.y>point.y) and point.x<(b.x-a.x)*(point.y-a.y)/(b.y-a.y)+a.x: inside = not inside
			if inside:
				result.append(Vector2i(x,y))
				if result.size()>=limit: return result
	return result

## The materials a cut removes (TerrainEditAuthority._cut_materials, made
## faster 2026-10-16) are the old walk's, level by level: over built layers,
## hollows and natural ground, with and without a level they stop above.
func _cuts(origin: Vector2i) -> void:
	var world := _world(origin)
	var authority: TerrainEditAuthority = world.authority
	var level := natural.column(origin).x
	var built := origin+Vector2i(2,12)
	# Two built materials on top, then a hollow under the built ground.
	_ids += 1
	check(authority.submit(_intent(authority,"set",[[built.x,built.y,level+6]],{"fit":"fill","material":"stone"})).ok,"Stone built on a column")
	check(authority.submit(_intent(authority,"set",[[built.x,built.y,level+9]],{"fit":"fill","material":"wood"})).ok,"Wood built on it")
	var deep := level-HEIGHT-ROOF-4
	check(authority.submit(_intent(authority,TerrainHollowOps.OP,[[built.x,built.y,deep],[built.x+1,built.y,deep]])).ok,"A hollow under both")
	var same := true
	for column: Vector2i in [built,built+Vector2i(1,0),origin+Vector2i(9,9)]:
		var top := authority.height(column)
		for target: int in [top-1,top-5,deep,deep-6,TerrainEdits.MIN_HEIGHT]:
			for below: int in [TerrainEdits.MAX_HEIGHT,top,top-3,deep+HEIGHT,deep+2,deep-2,target-1]:
				if TerrainMatter.cut_materials(authority,column,top,target,below)!=_old_cut(authority,column,top,target,below): same = false
	check(same,"The cut's materials match the old level by level walk")
	_release(world)

## _cut_materials as it was before 2026-10-16.
static func _old_cut(authority: TerrainEditAuthority, column: Vector2i, now: int, target: int, below: int) -> Array[String]:
	var result: Array[String] = []
	var runs := authority.edits.layers(column)
	var index := runs.size()-2
	var left := int(runs[index+1]) if index>=0 else 0
	var step := now
	while step>target:
		var solid := step<=below and not authority.hollows.inside(column,step)
		if index>=0:
			if solid: result.append(MaterialRegistry.id_of(runs[index]))
			left -= 1
			if left<=0:
				index -= 2
				if index>=0: left = int(runs[index+1])
		elif solid:
			var biome := authority.natural.biome(column)
			result.append(MaterialRegistry.natural(biome,authority.natural.column(column).x,step))
			if MaterialRegistry.natural_essence(biome,column,step): result.append("essence")
		step -= 1
	return result
