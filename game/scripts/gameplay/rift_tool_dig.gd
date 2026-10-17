class_name RiftToolDig
extends RefCounted
## The rift tool's work Graben (A4.8 tunnels, package 3; rift-tool.md §4.2
## row "Graben", world.md §3.2 row "Tunnels"). It aims INTO the ground: at a
## wall face (a cliff, a cave wall, a tunnel's end), at a tunnel's floor or
## ceiling, or at open ground (a way down). A straight drag is a corridor
## from the aimed spot toward the cursor in any direction, `WIDTHS` wide,
## its floor rising or falling by the slope per 0.5 m; a closed loop is a
## chamber whose floor lies on the start's floor. Every cell becomes one
## target of the authority's intent op "hollow" (TerrainHollowOps: 2.5 m of
## air per column, break-throughs where the roof would be too thin, the
## props on a broken-through column dissolved), one stroke one undo step.
## Size keys (`[` `]`, pad LB + d-pad up / down) set the width before the
## drag, the mouse wheel sets the slope while it is dragged; both are kept
## for the next stroke (user 2026-10-15). A stroke started on open ground
## starts with the steepest slope down (user 2026-10-15: a level corridor
## there would dig nothing). The crystal sits on the aimed wall face, turned
## to it (user 2026-10-11).

## Corridor widths in 0.5 m columns (1.0 / 1.5 / 2.0 m) and the default.
const WIDTHS: Array[int] = [2,3,4]
const DEFAULT_WIDTH := 1
## Slopes in 0.25 m steps per 0.5 m column (down steep .. up steep) and the
## level one.
const SLOPES: Array[int] = [-2,-1,0,1,2]
const LEVEL := 2
const STEEPEST_DOWN := 0
## Metres the crystal floats off an aimed wall face.
const WALL_OFF := 0.4
## Ends of a corridor cell's projection along its axis (columns): the start
## column belongs to it, the next column past the cursor's does not.
const AXIS_FROM := -0.01
const AXIS_PAST := 0.49
## The preview's frames stand every this many columns (1 m).
const FRAME_COLUMNS := 2
## A hit whose normal rises less than this is a wall face.
const WALL_NORMAL_Y := 0.7
## A drag shorter than this (columns) has no direction of its own.
const MIN_LENGTH := 0.5
## A corridor reaches at most this far from its start (columns): the
## authority refuses anything beyond the tool's reach round the figure, so a
## longer drag would only cost scanning (twice the reach covers any start).
const MAX_LENGTH := 2.0*TerrainEditAuthority.REACH_METRES/TerrainEdits.COLUMN_METRES

var tool: RiftTool
var width := DEFAULT_WIDTH
var slope := LEVEL
## The aimed spot ({} = none): column (the first column to dig), floor
## (step), point and normal of the hit, wall (a side face), open (the floor
## lies under the open sky: a way down).
var aim := {}
## The spot the stroke started on (the aim at the press).
var start := {}

func columns() -> int:
	return WIDTHS[width]

func slope_steps() -> int:
	return SLOPES[slope]

## Size keys before the drag: the next or previous width.
func adjust_width(amount: int) -> void:
	width = clampi(width+amount,0,WIDTHS.size()-1)
	tool.say(width_text())
	tool.changed.emit()

## The mouse wheel while dragging: the next slope up or down.
func adjust_slope(amount: int) -> void:
	slope = clampi(slope+amount,0,SLOPES.size()-1)
	tool.say(slope_text())
	tool.changed.emit()

## The slope as a shown text ("level", or the rise per 0.5 m).
func slope_text() -> String:
	if slope_steps()==0: return DuskrootLocale.t("TOOL_DIG_LEVEL")
	return DuskrootLocale.t("TOOL_DIG_UP" if slope_steps()>0 else "TOOL_DIG_DOWN") % DuskrootLocale.decimal(absi(slope_steps())*TerrainEdits.STEP_METRES,2)

## The width as a shown text.
func width_text() -> String:
	return DuskrootLocale.t("TOOL_DIG_WIDTH") % DuskrootLocale.decimal(columns()*TerrainEdits.COLUMN_METRES,1)

## The aim on a ray hit of the ground layer (RiftToolAim._aim_hit): the
## column to dig first and the floor it starts on.
func aim_hit(point: Vector3, normal: Vector3) -> void:
	var inside := point-normal*RiftTool.AIM_INSET
	var column := TerrainEdits.column_at(inside.x,inside.z)
	var floor := aim_floor(tool.world.authority,point,normal)
	var wall := absf(normal.y)<=WALL_NORMAL_Y
	aim = {"column":column,"floor":floor,"point":point,"normal":normal,"wall":wall,
		"open":not wall and normal.y>0.0 and not tool.world.ground.roofed(point+normal*RiftTool.AIM_INSET)}
	tool.target_point = point
	tool.target_column = column
	tool.target_level = floor

## The floor a hit on the ground layer starts Graben on (steps): a side face
## the floor in front of it under the hit (the ground, a cave's or a
## tunnel's floor), a floor its own height, a tunnel's ceiling the floor of
## the hollow under it (found from the air side of the face).
static func aim_floor(authority: TerrainEditAuthority, point: Vector3, normal: Vector3) -> int:
	var step := TerrainEdits.STEP_METRES
	var air := point+normal*RiftTool.AIM_INSET
	if absf(normal.y)<=WALL_NORMAL_Y:
		var front := TerrainEdits.column_at(air.x,air.z)
		return TerrainHollows.ground_below(authority.hollows.spans(front),authority.height(front),floori(point.y/step))
	if normal.y>0.0: return roundi(point.y/step)
	var inside := point-normal*RiftTool.AIM_INSET
	var column := TerrainEdits.column_at(inside.x,inside.z)
	return TerrainHollows.ground_below(authority.hollows.spans(column),authority.height(column),floori(air.y/step))

func clear() -> void:
	aim = {}

## The press: the stroke starts on the aimed spot; on open ground with a
## level slope it starts down (see the class notes).
func begin() -> void:
	start = aim.duplicate()
	if bool(start.get("open",false)) and slope_steps()>=0: slope = STEEPEST_DOWN

## The direction a corridor runs in before the cursor left its start: into
## the wall, else away from the player.
func _default_axis(spot: Dictionary) -> Vector2:
	var normal: Vector3 = spot.get("normal",Vector3.UP)
	if bool(spot.get("wall",false)): return -Vector2(normal.x,normal.z).normalized()
	if tool.app==null or tool.app.player==null: return Vector2.RIGHT
	var feet: Vector3 = tool.app.player.global_position
	var away := (Vector2(spot.column)+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES-Vector2(feet.x,feet.z)
	return away.normalized() if away.length()>0.01 else Vector2.RIGHT

## True while the drawn stroke is a closed loop (a chamber).
func chamber() -> bool:
	return tool.using and tool.strokes.closed()

## The stroke's hollow targets: [[x, z, floor], ...]. Without a stroke the
## cross-section at the aim (what a click digs).
func plan() -> Array[Array]:
	var spot := _spot()
	var targets: Array[Array] = []
	if spot.is_empty(): return targets
	var base := int(spot.floor)
	if chamber():
		for cell: Vector2i in tool.strokes.lasso_cells(): targets.append([cell.x,cell.y,base])
		return targets
	var line := _line(spot)
	var axis: Vector2 = line.axis
	var across: Vector2 = line.across
	var length: float = line.length
	var half := columns()*0.5
	# Only the corridor's bounding box is scanned.
	var far := axis*length
	var pad := half+1.0
	for dy in range(floori(minf(0.0,far.y)-pad),ceili(maxf(0.0,far.y)+pad)+1):
		for dx in range(floori(minf(0.0,far.x)-pad),ceili(maxf(0.0,far.x)+pad)+1):
			var offset := Vector2(dx,dy)
			var along := offset.dot(axis)
			var side := offset.dot(across)+float(line.lean)
			if along<AXIS_FROM or along>length+AXIS_PAST or side< -half or side>=half: continue
			var cell: Vector2i = spot.column+Vector2i(dx,dy)
			targets.append([cell.x,cell.y,base+roundi(maxf(along,0.0)*slope_steps())])
			if targets.size()>=TerrainEditAuthority.MAX_AREA: return targets
	return targets

## The corridor's frames for the preview, every FRAME_COLUMNS along it:
## [[left foot, right foot] (metres, on its floor), ...]; none for a chamber.
func frames() -> Array[Array]:
	var result: Array[Array] = []
	var spot := _spot()
	if spot.is_empty() or chamber(): return result
	var line := _line(spot)
	var axis: Vector2 = line.axis
	var across: Vector2 = line.across
	var half := columns()*0.5
	var size := TerrainEdits.COLUMN_METRES
	var middle := Vector2(spot.column)+Vector2(0.5,0.5)
	for k in range(0,floori(float(line.length))+1,FRAME_COLUMNS):
		var at := middle+axis*k
		var left := (at+across*(-half-float(line.lean)))*size
		var right := (at+across*(half-float(line.lean)))*size
		var y := float(int(spot.floor)+roundi(k*slope_steps()))*TerrainEdits.STEP_METRES+RiftToolPreview.DIG_LIFT
		result.append([Vector3(left.x,y,left.y),Vector3(right.x,y,right.y)])
	return result

## The corridor's length from its start column to the cursor's (metres).
func length_metres() -> float:
	var spot := _spot()
	if spot.is_empty(): return 0.0
	return (float(_line(spot).length)+1.0)*TerrainEdits.COLUMN_METRES

## The spot a plan starts from: the stroke's start while drawing, else the aim.
func _spot() -> Dictionary:
	return start if tool.using else aim

## A corridor's line from the spot toward the cursor (columns): its axis,
## the axis across it, its length and the lean of an even width (it has no
## middle column, so it lies half a column aside).
func _line(spot: Dictionary) -> Dictionary:
	var origin := Vector2(spot.column)
	var end: Vector2 = Vector2(tool.path[-1]) if tool.using and not tool.path.is_empty() else origin
	var axis := end-origin
	var length := axis.length()
	if length<MIN_LENGTH:
		axis = _default_axis(spot)
		length = 0.0
	else:
		axis /= length
		length = minf(length,MAX_LENGTH)
	return {"axis":axis,"across":Vector2(-axis.y,axis.x),"length":length,"lean":0.5 if columns()%2==0 else 0.0}

## Submits the stroke as one hollow intent (one undo step, RiftTool._end).
func submit() -> void:
	var targets := plan()
	if targets.is_empty(): return
	var cells: Array[Vector2i] = []
	for entry: Array in targets: cells.append(Vector2i(entry[0],entry[1]))
	var first: Vector2i = start.column
	var intent := {"intent_id":tool.intent_id("dig"),"actor":tool.actor(),"op":TerrainHollowOps.OP,
		"center":[first.x,first.y],"size":1,"style":"hard","base_revision":tool.world.authority.revision(),"targets":targets}
	var keys := tool.world.prop_field.props_on(cells)
	if not keys.is_empty(): intent["props"] = keys.slice(0,TerrainEditAuthority.MAX_PROPS)
	tool.ledger.fx_props = []
	tool.last_result = tool.world.submit_edit(intent)
	if not tool.last_result.ok:
		tool.say(tool.reason_text(str(tool.last_result.reason)))
		return
	# The new hollows burst on their floors, the broken-through ground on its top.
	var floors := {}
	for column: Vector2i in tool.last_result.get("hollowed",[]):
		var held := tool.world.authority.hollows.spans(column)
		if not held.is_empty(): floors[column] = held[0]
	tool.ledger.effects(tool.last_result,"cut",floors)

## The crystal: on an aimed wall face, off it and turned to it (its tip into
## the face); elsewhere it floats over the aimed cell's floor. `lift` is the
## bob of the frame.
func place_focus(focus: Node3D, lift: float) -> void:
	var spot := start if tool.using and not start.is_empty() else aim
	if spot.is_empty() or not bool(spot.wall):
		focus.basis = Basis.from_scale(Vector3.ONE*RiftFx.FOCUS_SCALE)
		var cell: Vector2i = tool.target_column
		focus.global_position = Vector3((cell.x+0.5)*TerrainEdits.COLUMN_METRES,float(tool.target_level)*TerrainEdits.STEP_METRES+RiftTool.FOCUS_HOVER+lift,
			(cell.y+0.5)*TerrainEdits.COLUMN_METRES)
		return
	var normal: Vector3 = spot.normal
	var face := Vector3(normal.x,0.0,normal.z).normalized()
	# The crystal's own up (its tip) points into the face.
	var up := -face
	var side := up.cross(Vector3.UP).normalized()
	focus.basis = Basis(side,up,side.cross(up)).scaled(Vector3.ONE*RiftFx.FOCUS_SCALE)
	focus.global_position = (spot.point as Vector3)+face*(WALL_OFF+lift)
