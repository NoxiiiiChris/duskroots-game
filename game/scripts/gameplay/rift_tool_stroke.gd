class_name RiftToolStroke
extends RefCounted
## The rift tool's stroke (split out of RiftTool in A4.5; its extending and
## its finish since 2026-10-24): the drawn cells (a closed loop fills its
## inside), their target heights per template, and every world intent the
## stroke, a placement or a removal becomes: terrain
## columns to the TerrainEditAuthority, plate tops and cuts, material swaps,
## pieces, fences, lids and removals to the StructureAuthority.

var tool: RiftTool

## Width and depth (columns) of the drawn stroke's bounding box (HUD).
func stroke_extent() -> Vector2i:
	if tool.path.is_empty(): return Vector2i.ZERO
	var low: Vector2i = tool.path[0]
	var high: Vector2i = tool.path[0]
	for cell: Vector2i in tool.path:
		low = Vector2i(mini(low.x,cell.x),mini(low.y,cell.y))
		high = Vector2i(maxi(high.x,cell.x),maxi(high.y,cell.y))
	return high-low+Vector2i.ONE

## Extends the stroke to `column` along a grid line (no gaps between cells).
func extend(column: Vector2i) -> void:
	var path := tool.path
	if path.is_empty() or path[-1]==column or path.size()>=RiftTool.MAX_CELLS: return
	var from: Vector2i = path[-1]
	var delta := column-from
	var count := maxi(absi(delta.x),absi(delta.y))
	for i in range(1,count+1):
		var cell := from+Vector2i(roundi(float(delta.x)*i/count),roundi(float(delta.y)*i/count))
		if cell!=path[-1]: path.append(cell)

## Submits the drawn stroke, placement or removal (one undo step: RiftTool
## opens and closes it around this).
func finish() -> void:
	if tool.digging():
		tool.digger.submit()
		return
	var mode := tool.current_mode()
	if mode=="shape" and tool.build!="" and not tool.path.is_empty():
		submit_build()
		return
	if mode=="dissolve" and not tool.removing.is_empty():
		if tool.removing==tool.target_structure: submit_removal(tool.removing)
		return
	if tool.swapping() and not tool.path.is_empty():
		submit_swap(stroke_cells())
		return
	if tool.path.is_empty(): return
	var targets := plan()
	if targets.is_empty(): return
	var template := tool.current_template()
	var fit := "level" if template=="level" else ("fill" if mode=="shape" else "cut")
	var look := tool.style
	if template=="ramp": look = "soft"
	elif template in ["stairs","wall","pillar"]: look = "hard"
	var cells := stroke_cells()
	var keys: Array[String] = []
	if mode=="dissolve": keys = tool.world.prop_field.props_on(cells)
	submit_stroke(targets,fit,look,keys)
	if tool.last_result.get("ok",false) and mode=="shape" and template=="free": tool.ledger.discover(cells)

## A stroke is closed when it ends next to where it started.
func closed() -> bool:
	if tool.path.size()<6: return false
	var gap: Vector2i = tool.path[-1]-tool.path[0]
	return maxi(absi(gap.x),absi(gap.y))<=1

## Cells the stroke covers: the line, plus its inside when it is closed.
## A column whose stroke level lies inside a tunnel (the level lock) is left
## out: Shape and Dissolve would change the ground above it unseen (A4.8
## tunnels; every template, swap and the props the stroke takes).
func stroke_cells() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if tool.path.is_empty(): return result
	if tool.build in RiftTool.PIECES or tool.build in RiftTool.FURNISH: result.append(tool.path[-1])
	elif tool.build=="" and tool.current_template()=="pillar": result.append(tool.path[0])
	else: result = lasso_cells(tool.build=="fence" or (tool.build=="" and tool.current_template()=="wall"))
	if tool.world==null or tool.world.authority==null: return result
	return open_cells(result,tool.world.authority.hollows,tool.base_level)

## `cells` without the columns whose `level` lies inside one of their hollows.
static func open_cells(cells: Array[Vector2i], hollows: TerrainHollows, level: int) -> Array[Vector2i]:
	if hollows.is_empty(): return cells
	return cells.filter(func(cell: Vector2i) -> bool: return hollows.span_at(cell,level).is_empty())

## The drawn line's cells, plus the inside of a closed loop unless
## `line_only` (Graben's chamber takes it whatever the other layers hold).
func lasso_cells(line_only: bool = false) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if tool.path.is_empty(): return result
	var seen := {}
	for cell: Vector2i in tool.path:
		if not seen.has(cell):
			seen[cell] = true
			result.append(cell)
	if line_only or not closed(): return result
	return loop_fill(tool.path,seen,result,RiftTool.MAX_CELLS)

## Adds the cells inside the closed loop `path` to `result` (row by row, left
## to right; cells in `seen` are skipped and marked) until `limit` cells are
## held. A cell is inside by the even-odd rule: the loop's edges crossing its
## row to its right are odd in number. Each edge is filed under the rows it
## crosses and each row's crossings are sorted once (a lasso of 1024 cells
## tested every cell against every edge before, 2026-10-16); the rule, the
## order and the rounding (the query point as a Vector2) are the old ones.
## Rows an edge is filed under beyond its ends (see loop_fill).
const FILE_MARGIN := 2

static func loop_fill(path: Array[Vector2i], seen: Dictionary, result: Array[Vector2i], limit: int) -> Array[Vector2i]:
	var low := path[0]
	var high := path[0]
	for cell: Vector2i in path:
		low = Vector2i(mini(low.x,cell.x),mini(low.y,cell.y))
		high = Vector2i(maxi(high.x,cell.x),maxi(high.y,cell.y))
	var count := path.size()
	# An edge crosses the rows from its lower end up to, not with, its upper
	# end. A Vector2 rounds far out (beyond 2^24 columns) by a column, the
	# row as well as the ends, so it is filed FILE_MARGIN rows wider each way;
	# the test below decides, in the old rounding.
	var rows: Array[PackedInt32Array] = []
	rows.resize(high.y-low.y+1)
	for i in range(count):
		var from := maxi(mini(path[i].y,path[(i+1)%count].y)-FILE_MARGIN,low.y)
		var to := mini(maxi(path[i].y,path[(i+1)%count].y)+FILE_MARGIN,high.y)
		for y in range(from,to+1): rows[y-low.y].append(i)
	for y in range(low.y,high.y+1):
		var edges: PackedInt32Array = rows[y-low.y]
		if edges.is_empty(): continue
		var row := Vector2(0,y).y
		var crossings := PackedFloat64Array()
		for i: int in edges:
			var a := Vector2(path[i])
			var b := Vector2(path[(i+1)%count])
			if (a.y>row)!=(b.y>row): crossings.append((b.x-a.x)*(row-a.y)/(b.y-a.y)+a.x)
		crossings.sort()
		# Crossings at or left of x: the cell is inside while the rest is odd.
		var passed := 0
		for x in range(low.x,high.x+1):
			var at := Vector2(x,0).x
			while passed<crossings.size() and crossings[passed]<=at: passed += 1
			if (crossings.size()-passed)%2==0: continue
			var cell := Vector2i(x,y)
			if seen.has(cell): continue
			seen[cell] = true
			result.append(cell)
			if result.size()>=limit: return result
	return result

## Target heights of the stroke: [[x, z, height], ...].
func plan() -> Array:
	var cells := stroke_cells()
	var sign := 1 if tool.current_mode()=="shape" else -1
	var targets := []
	if tool.current_template() in ["stairs","ramp"]:
		# Rises from where the stroke started toward its farthest cell.
		var start := Vector2(tool.path[0])
		var far := start
		for cell: Vector2i in cells:
			if Vector2(cell).distance_squared_to(start)>far.distance_squared_to(start): far = Vector2(cell)
		var axis := far-start
		var length := maxf(axis.length(),1.0)
		for cell: Vector2i in cells:
			var t := clampf((Vector2(cell)-start).dot(axis)/(length*length),0.0,1.0)
			var rise := roundi(t*tool.steps) if tool.current_template()=="ramp" else floori(t*(tool.steps+0.999))
			targets.append([cell.x,cell.y,tool.base_level+sign*clampi(rise,0,tool.steps)])
		return targets
	if tool.swapping():
		# Down to the lowest swapped step of what each column shows.
		for cell: Vector2i in cells: targets.append([cell.x,cell.y,now_at(cell)-tool.steps])
		return targets
	var top := tool.base_level+sign*tool.steps
	for cell: Vector2i in cells: targets.append([cell.x,cell.y,top])
	return targets

## A4.5: splits a stroke's targets per column by what stands there (see
## _route) and submits the terrain part, the new plates and the plate cuts.
## last_result is the first accepted part (or the last refusal).
func submit_stroke(targets: Array, fit: String, look: String, keys: Array[String]) -> void:
	var routed := _route(targets,fit)
	var terrain: Array = routed.terrain
	if terrain.is_empty() and not keys.is_empty():
		# Only props to dissolve: a target that keeps its column as it is.
		var first := Vector2i(int(targets[0][0]),int(targets[0][1]))
		terrain = [[first.x,first.y,tool.world.authority.height(first)]]
	var results: Array[Dictionary] = []
	if not terrain.is_empty():
		_submit(terrain,fit,look,keys)
		results.append(tool.last_result)
	if not (routed.cuts as Array).is_empty():
		var cut := tool.world.submit_structure(_structure_intent("cut",{"cells":(routed.cuts as Array).slice(0,StructureAuthority.MAX_CELLS)}))
		if cut.ok: tool.ledger.build_effects(cut)
		results.append(cut)
	if not (routed.plates as Array).is_empty():
		var built := tool.world.submit_structure(_structure_intent("plates",{"cells":(routed.plates as Array).slice(0,StructureAuthority.MAX_CELLS),
			"material":tool.material,"style":look}))
		if built.ok:
			tool.ledger.build_effects(built)
			if str(built.get("skipped",""))!="": tool.say(tool.reason_text(str(built.skipped)))
		results.append(built)
	if results.is_empty(): return
	tool.last_result = results[-1]
	for result: Dictionary in results:
		if result.ok:
			tool.last_result = result
			return
	tool.say(tool.reason_text(str(tool.last_result.reason)))

## Per column of a stroke on base_level (A4.5): the surface the stroke meets
## there (StructureAuthority.surface). Filling from a terrain surface raises
## the terrain; from a plate top, or over a gap on the locked level, it adds
## a plate (up to the next solid above). Cutting takes the terrain part of
## the run through the terrain and its plate steps through "cut".
## {terrain: [[x, z, h]], plates: [[x, z, bottom, thickness]], cuts: [[x, z, low, high]]}
func _route(targets: Array, fit: String) -> Dictionary:
	var builds := tool.world.builds
	var terrain := []
	var plates := []
	var cuts := []
	for entry: Array in targets:
		var column := Vector2i(int(entry[0]),int(entry[1]))
		var goal := int(entry[2])
		var at := builds.surface(column,tool.base_level)
		var top: int = at.top
		var from := _from(at)
		if fit!="fill" and bool(at.terrain) and tool.world.authority.water(column)!=TerrainEdits.NO_WATER:
			# Lake water is scooped by the terrain authority (A3).
			terrain.append([column.x,column.y,goal])
		elif goal>from and fit!="cut":
			if from==top and bool(at.terrain): terrain.append([column.x,column.y,goal])
			else:
				var thickness := mini(mini(goal,int(at.ceiling))-from,StructureLayer.MAX_THICKNESS)
				if thickness>0: plates.append([column.x,column.y,from,thickness])
		elif goal<top and fit!="fill":
			var run: Vector2i = at.run
			var ground := builds.terrain.height(column)
			if run.x<=ground-1 and ground>goal: terrain.append([column.x,column.y,goal])
			for bottom: int in builds.layer.plate_levels(column):
				if bottom<top and bottom+builds.layer.plate(column,bottom).y>goal and bottom>=run.x:
					cuts.append([column.x,column.y,goal,top])
					break
	return {"terrain":terrain,"plates":plates,"cuts":cuts}

## The level a fill starts from on a column: the surface's top, or the
## locked level over a gap.
func _from(at: Dictionary) -> int:
	return tool.base_level if bool(at.gap) and tool.level_lock else int(at.top)

## The current height a stroke column shows in the preview (A4.5 surfaces).
func now_at(column: Vector2i) -> int:
	var at := tool.world.builds.surface(column,tool.base_level)
	return _from(at) if tool.current_mode()=="shape" and not tool.swapping() else int(at.top)

## A4.5 QOL swap stroke: terrain tops go to the terrain authority ("swap"),
## plate tops to the structure authority ("swap"), as one undo step.
func submit_swap(cells: Array[Vector2i]) -> void:
	var terrain := []
	var plates := []
	for cell: Vector2i in cells:
		var at := tool.world.builds.surface(cell,tool.base_level)
		var top := int(at.top)
		if bool(at.terrain): terrain.append([cell.x,cell.y,top])
		else: plates.append([cell.x,cell.y,top-tool.steps,top])
	var results: Array[Dictionary] = []
	if not terrain.is_empty():
		results.append(tool.world.submit_edit({"intent_id":tool.intent_id("swap"),"actor":tool.actor(),"op":"swap",
			"center":[int(terrain[0][0]),int(terrain[0][1])],"size":1,"style":tool.style,"base_revision":tool.world.authority.revision(),
			"targets":terrain.slice(0,RiftTool.MAX_CELLS),"material":tool.material,"steps":tool.steps}))
		if results[-1].ok: tool.ledger.effects(results[-1],"fill")
	if not plates.is_empty():
		results.append(tool.world.submit_structure(_structure_intent("swap",{"cells":plates.slice(0,StructureAuthority.MAX_CELLS),"material":tool.material})))
		if results[-1].ok:
			tool.ledger.build_effects(results[-1])
			if str(results[-1].get("skipped",""))!="": tool.say(tool.reason_text(str(results[-1].skipped)))
	if results.is_empty(): return
	tool.last_result = results[-1]
	for result: Dictionary in results:
		if result.ok:
			tool.last_result = result
			return
	tool.say(tool.reason_text(str(tool.last_result.reason)))

func _submit(targets: Array, fit: String, look: String, keys: Array[String] = []) -> void:
	var first: Array = targets[0]
	var intent := {"intent_id":tool.intent_id("tool"),"actor":tool.actor(),"op":"set",
		"center":[int(first[0]),int(first[1])],"size":1,"style":look,"base_revision":tool.world.authority.revision(),
		"targets":targets,"fit":fit}
	if fit!="cut": intent["material"] = tool.material
	if not keys.is_empty(): intent["props"] = keys.slice(0,TerrainEditAuthority.MAX_PROPS)
	tool.ledger.fx_props = []
	tool.last_result = tool.world.submit_edit(intent)
	if not tool.last_result.ok: tool.say(tool.reason_text(str(tool.last_result.reason)))
	else: tool.ledger.effects(tool.last_result,fit)

func _structure_intent(op: String, fields: Dictionary) -> Dictionary:
	var intent := {"intent_id":tool.intent_id("build"),"actor":tool.actor(),"op":op,
		"base_revision":tool.world.builds.revision()}
	intent.merge(fields)
	return intent

## Places the chosen piece (click), the fence line or the lid of the stroke.
func submit_build() -> void:
	var intent := {}
	# Pieces stand on the aimed surface (A4.5: terrain or a plate top).
	if tool.build in RiftTool.PIECES or tool.build in RiftTool.FURNISH:
		var at: Vector2i = tool.path[-1]
		intent = _structure_intent("place",{"kind":tool.build,"column":[at.x,at.y],"rot":tool.build_rot,"level":tool.base_level})
		# Stairs/ladder: the tool's height is the fallback where nothing is reached.
		if tool.build in RiftTool.RISING: intent["rise"] = tool.steps
	elif tool.build=="fence":
		var cells := []
		for cell: Vector2i in stroke_cells(): cells.append([cell.x,cell.y])
		intent = _structure_intent("place",{"kind":"fence","cells":cells.slice(0,StructureAuthority.MAX_CELLS),"rot":0,"level":tool.base_level})
	else:
		var cells := lid_cells()
		if cells.is_empty(): return
		intent = _structure_intent("plates",{"cells":cells,"material":tool.material})
	tool.last_result = tool.world.submit_structure(intent)
	if not tool.last_result.ok:
		tool.say(tool.reason_text(str(tool.last_result.reason)))
		return
	if str(tool.last_result.get("skipped",""))!="": tool.say(tool.reason_text(str(tool.last_result.skipped)))
	tool.ledger.build_effects(tool.last_result)

## Dissolves a piece, a plate's whole group or an echo (everything returns).
func submit_removal(target: Dictionary) -> void:
	var fields := {}
	if target.has("piece"): fields["ids"] = [target.piece]
	else:
		var keys := []
		var home := Vector2i((target.plate as Vector3i).x,(target.plate as Vector3i).z)
		for key: Vector3i in tool.world.structures.plate_group(home,int(target.group)): keys.append([key.x,key.y,key.z])
		fields["plates"] = keys.slice(0,StructureAuthority.MAX_CELLS)
	tool.last_result = tool.world.submit_structure(_structure_intent("remove",fields))
	if not tool.last_result.ok:
		tool.say(tool.reason_text(str(tool.last_result.reason)))
		return
	var notes: Array[String] = []
	for id: String in tool.last_result.refund:
		notes.append("+%d %s" % [int(tool.last_result.refund[id]),DuskrootLocale.t("MAT_"+id.to_upper())])
	if not notes.is_empty(): tool.say(" · ".join(notes.slice(0,3)))
	tool.ledger.build_effects(tool.last_result)

## Lid cells of the stroke: [[x, z, bottom, thickness], ...]. The lid lies
## on the start level plus the chosen height; a gable steps up by one per
## column toward its ridge across the shorter side (R turns the ridge), a
## hip toward the middle from every side.
func lid_cells() -> Array:
	var cells := stroke_cells()
	var bottom := tool.base_level+tool.steps-RiftTool.MIN_STEPS
	var own := {}
	for cell: Vector2i in cells: own[cell] = true
	var depth := {}
	if tool.build=="roof_hip":
		depth = _inset(own,[Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)])
	elif tool.build=="roof_gable":
		var low := cells[0]
		var high := cells[0]
		for cell: Vector2i in cells:
			low = Vector2i(mini(low.x,cell.x),mini(low.y,cell.y))
			high = Vector2i(maxi(high.x,cell.x),maxi(high.y,cell.y))
		var span := high-low
		# The ridge runs along the longer side; R swaps it.
		var across_z := (span.x>=span.y)!=(tool.build_rot%2==1)
		depth = _inset(own,[Vector2i(0,1),Vector2i(0,-1)] if across_z else [Vector2i(1,0),Vector2i(-1,0)])
	var result := []
	for cell: Vector2i in cells:
		var thickness := clampi(1+int(depth.get(cell,0)),1,StructureLayer.MAX_THICKNESS)
		result.append([cell.x,cell.y,bottom,thickness])
	return result

## Distance (columns) of every cell to the outside, stepping only along `steps`.
static func _inset(own: Dictionary, steps: Array) -> Dictionary:
	var depth := {}
	var queue: Array[Vector2i] = []
	for cell: Vector2i in own:
		for step: Vector2i in steps:
			if not own.has(cell+step):
				depth[cell] = 0
				queue.append(cell)
				break
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		for step: Vector2i in steps:
			var next: Vector2i = cell+step
			if own.has(next) and not depth.has(next):
				depth[next] = int(depth[cell])+1
				queue.append(next)
	return depth

## What the current Bauten choice costs at the cursor or for the stroke.
func build_cost() -> Dictionary:
	if tool.build in RiftTool.FURNISH: return StructureAuthority.piece_cost(tool.build)
	if tool.build in RiftTool.RISING and tool.target_column!=null:
		return StructureAuthority.piece_cost(tool.build,{"rise":maxi(1,rise_at(tool.target_column))})
	if tool.build in RiftTool.PIECES: return StructureAuthority.COSTS.get(tool.build,{})
	if tool.build=="fence": return {"wood":maxi(1,stroke_cells().size()) if tool.using else 1}
	var total := 0
	if tool.using:
		for entry: Array in lid_cells(): total += int(entry[3])
	return {tool.material:maxi(total,1)}

## The rise stairs or a ladder would get at `at` (as the authority finds it).
func rise_at(at: Vector2i) -> int:
	var level := int(tool.world.builds.surface(at,tool.target_level).top)
	return tool.world.builds.rise_for(tool.build,at,level,tool.build_rot,tool.steps)
