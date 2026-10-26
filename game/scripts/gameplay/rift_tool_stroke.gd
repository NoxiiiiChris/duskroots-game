class_name RiftToolStroke
extends RefCounted
## The rift tool's stroke (split out of RiftTool in A4.5; its extending and
## its finish since 2026-10-24): the cells a held left button passes, and the
## world intent they become. Since A4.8 part 8 (build-rework.md §2.4) a block
## or shape of the band is placed on the face aimed at the press, and a drag
## paints a row at that start band: one `plates` intent with cells
## [x, z, bottom, thickness, shape, dir], one undo step. Pieces and furniture
## stand on the aimed face's air cell, a fence is a dragged row; all of it
## goes through the StructureAuthority. Graben's corridor and chamber
## (RiftToolDig) keep the lasso fill.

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
	extend_path(tool.path,column)

## Extends `path` to `column` along a grid line (a stroke, a row being
## broken), up to RiftTool.MAX_CELLS cells.
static func extend_path(path: Array[Vector2i], column: Vector2i) -> void:
	if path.is_empty() or path[-1]==column or path.size()>=RiftTool.MAX_CELLS: return
	var from: Vector2i = path[-1]
	var delta := column-from
	var count := maxi(absi(delta.x),absi(delta.y))
	for i in range(1,count+1):
		var cell := from+Vector2i(roundi(float(delta.x)*i/count),roundi(float(delta.y)*i/count))
		if cell!=path[-1]: path.append(cell)

## Submits the drawn row, placement or Graben's stroke (one undo step:
## RiftTool opens and closes it around this).
func finish() -> void:
	if tool.digging():
		tool.digger.submit()
		return
	if tool.path.is_empty() or tool.start==null: return
	if BuildCatalogue.is_cell(tool.entry): submit_cells()
	elif tool.build!="": submit_build()

## A stroke is closed when it ends next to where it started.
func closed() -> bool:
	if tool.path.size()<6: return false
	var gap: Vector2i = tool.path[-1]-tool.path[0]
	return maxi(absi(gap.x),absi(gap.y))<=1

## The stroke's cells in drawing order, each once.
func row() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var seen := {}
	for cell: Vector2i in tool.path:
		if seen.has(cell): continue
		seen[cell] = true
		result.append(cell)
	return result

## The drawn line's cells, plus the inside of a closed loop unless
## `line_only` (Graben's chamber).
func lasso_cells(line_only: bool = false) -> Array[Vector2i]:
	var result := row()
	var seen := {}
	for cell: Vector2i in result: seen[cell] = true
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
		var line := Vector2(0,y).y
		var crossings := PackedFloat64Array()
		for i: int in edges:
			var a := Vector2(path[i])
			var b := Vector2(path[(i+1)%count])
			if (a.y>line)!=(b.y>line): crossings.append((b.x-a.x)*(line-a.y)/(b.y-a.y)+a.x)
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

## The plate cells of the row of a block or shape: [x, z, bottom, thickness,
## shape, dir] at the start band (the press's face, RiftTool.base_level);
## a stair step or slope rises away from the figure, fixed at the press.
func row_cells() -> Array:
	var result := []
	if not BuildCatalogue.is_cell(tool.entry): return result
	var form := BuildCatalogue.form(tool.entry)
	for cell: Vector2i in row().slice(0,StructureAuthority.MAX_CELLS):
		result.append([cell.x,cell.y,tool.base_level,form.x,form.y,tool.shape_dir if form.y!=StructureLayer.SHAPE_NONE else 0])
	return result

## Places the row of blocks or shapes (as much as the memory and the feeding
## chests hold, in drawing order; StructurePlateOps.plates).
func submit_cells() -> void:
	var cells := row_cells()
	if cells.is_empty(): return
	tool.last_result = tool.world.submit_structure(structure_intent("plates",{"cells":cells,"material":tool.material}))
	if not tool.last_result.ok:
		tool.say(tool.reason_text(str(tool.last_result.reason)))
		return
	if str(tool.last_result.get("skipped",""))!="": tool.say(tool.reason_text(str(tool.last_result.skipped)))
	tool.ledger.build_effects(tool.last_result)

func structure_intent(op: String, fields: Dictionary) -> Dictionary:
	var intent := {"intent_id":tool.intent_id("build"),"actor":tool.actor(),"op":op,
		"base_revision":tool.world.builds.revision()}
	intent.merge(fields)
	return intent

## Places the chosen piece or furniture on the press's air cell (the
## authority finds the surface under it), or the fence along the row.
func submit_build() -> void:
	var intent := {}
	if tool.build in RiftTool.PIECES or tool.build in RiftTool.FURNISH:
		var at: Vector2i = tool.start.air_column
		# Stairs and a ladder find their own rise; with nothing to reach they
		# are refused (user 2026-10-25: the size keys serve Graben only).
		intent = structure_intent("place",{"kind":tool.build,"column":[at.x,at.y],"rot":tool.build_rot,"level":tool.base_level})
	elif tool.build=="fence":
		var cells := []
		for cell: Vector2i in row(): cells.append([cell.x,cell.y])
		intent = structure_intent("place",{"kind":"fence","cells":cells.slice(0,StructureAuthority.MAX_CELLS),"rot":0,"level":tool.base_level})
	else: return
	tool.last_result = tool.world.submit_structure(intent)
	if not tool.last_result.ok:
		tool.say(tool.reason_text(str(tool.last_result.reason)))
		return
	if str(tool.last_result.get("skipped",""))!="": tool.say(tool.reason_text(str(tool.last_result.skipped)))
	tool.ledger.build_effects(tool.last_result)

## What the band's entry costs at the cursor or for the row.
func build_cost() -> Dictionary:
	if BuildCatalogue.is_cell(tool.entry):
		var cells := maxi(1,row().size()) if tool.using else 1
		return {tool.material:BuildCatalogue.form(tool.entry).x*cells}
	if tool.build in RiftTool.FURNISH: return StructureAuthority.piece_cost(tool.build)
	if tool.build in RiftTool.RISING and tool.target_column!=null:
		return StructureAuthority.piece_cost(tool.build,{"rise":maxi(1,rise_at(tool.target_column))})
	if tool.build in RiftTool.PIECES: return StructureAuthority.COSTS.get(tool.build,{})
	if tool.build=="fence": return {"wood":maxi(1,row().size()) if tool.using else 1}
	return {}

## The rise stairs or a ladder would get at `at` (as the authority finds it;
## 0 where nothing is reached).
func rise_at(at: Vector2i) -> int:
	var level := int(tool.world.builds.surface(at,tool.target_level).top)
	return tool.world.builds.rise_for(tool.build,at,level,tool.build_rot)
