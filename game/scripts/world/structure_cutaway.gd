class_name StructureCutaway
extends Node3D
## Housing cutaway of the structure layer (A4, per floor A4.5 3A; split out
## of StructurePresenter): the room it opens, the shader globals of
## cutaway.gdshaderinc, the cut caps as real geometry, and what it hides
## (plates are drawn up to cut_top, doors and windows clip).

const COLUMN := TerrainEdits.COLUMN_METRES
const STEP := TerrainEdits.STEP_METRES

var view: StructurePresenter
## The home room's bounding box {low, high, floor, ceiling, reach} or {}:
## `reach` columns of ground in front of a cellar are cut with it (0 for a
## room, set_room).
var cut := {}
var _caps: MeshInstance3D

## Highest step the cutaway leaves visible on a column (2147483647: all).
func cut_top(column: Vector2i) -> int:
	if cut.is_empty(): return 2147483647
	var low: Vector2i = cut.low
	var high: Vector2i = cut.high
	var result := 2147483647
	if column.x>=low.x-1 and column.x<=high.x+1 and column.y>=low.y-1 and column.y<=high.y+1: result = int(cut.ceiling)
	if _in_cut(column,cut): result = mini(result,int(cut.floor)+CUT_STEPS)
	return result

## Columns cut at floor + 1 m: the room, its camera-side walls, and the two
## corners where a far wall meets a camera-side wall (they belong to the
## camera-side wall, user 2026-09-29: no lone full-height column); for a
## cellar also the ground in front of it, `reach` columns beyond its
## camera-side walls.
static func _in_cut(column: Vector2i, area: Dictionary) -> bool:
	var low: Vector2i = area.low
	var high: Vector2i = area.high
	var far := _far(area)
	if column.x>=low.x and column.x<=far.x and column.y>=low.y and column.y<=far.y: return true
	return column==Vector2i(low.x-1,high.y+1) or column==Vector2i(high.x+1,low.y-1)

## The last column of an area's cut on both axes (its camera-side walls,
## or the end of the ground cut in front of a cellar).
static func _far(area: Dictionary) -> Vector2i:
	return (area.high as Vector2i)+Vector2i.ONE*(1+int(area.get("reach",0)))

## Visible height (m above `base`) of a door or window in the cut
## camera-side walls of the home room (INF elsewhere); collision stays.
func clip(value: Dictionary, base: Vector3) -> float:
	if cut.is_empty(): return INF
	var low: Vector2i = cut.low
	var high: Vector2i = cut.high
	var column: Vector2i = value.column
	var near := (column.x==high.x+1 and column.y>=low.y-1 and column.y<=high.y+1) or (column.y==high.y+1 and column.x>=low.x-1 and column.x<=high.x+1)
	if near: return float(cut.floor)*STEP+1.0-base.y
	# Above the ceiling of the player's floor: gone (3A).
	return float(cut_top(column))*STEP-base.y

## The cut surfaces of the home cutaway as real geometry (A4, user
## 2026-09-28: no dark holes, no see-through faces), as caps_of plans them:
## crowns in the material's top look with outline and lip toward open air,
## faces in the outer column's side look. Lit and shadowed like any terrain.
func _build_caps(area: Dictionary) -> void:
	_drop_caps()
	var authority := view.world.authority
	var level := int(area.floor)+CUT_STEPS
	var top := float(level)*STEP-0.002
	var plan := caps_of(area,view.world.builds.space)
	var surfaces := {}
	for crown: Dictionary in plan.crowns:
		var column: Vector2i = crown.column
		_cap_crown(_cap_surface(surfaces,"mtop:"+authority.material_at(column,level+1)),column,top,crown.open)
	for face: Dictionary in plan.faces:
		var column: Vector2i = face.column
		var side: Vector2i = face.side
		var bottom := top if int(face.bottom)==level else float(face.bottom)*STEP
		_cap_face(_cap_surface(surfaces,"mside:"+authority.material_at(column+side,int(face.bottom)+1)),column,side,bottom,float(face.top)*STEP)
	if surfaces.is_empty(): return
	var mesh := ArrayMesh.new()
	for key: String in surfaces:
		(surfaces[key] as SurfaceTool).commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count()-1,MaterialLooks.material(key))
	_caps = MeshInstance3D.new()
	_caps.name = "CutCaps"
	_caps.mesh = mesh
	add_child(_caps)

## The caps of `area`'s cut over the ground of `space` (the terrain with its
## hollows cut out, BuildSpace.ground_runs): a crown on every column of the
## cut whose ground is solid across the cut height (`open`: toward which of
## CAP_SIDES it meets air there), and a face on a cut column's side toward a
## column outside the cut wherever both columns' ground is solid above the
## cut height (no mesher face stands there; over a tunnel room the rock
## above its hollow too). A tunnel room's cut lies in its hollow's air, so no
## crown closes it (Codex 2026-10-21). {crowns: [{column, open}], faces:
## [{column, side, bottom, top}]} (steps).
static func caps_of(area: Dictionary, space: BuildSpace) -> Dictionary:
	var crowns: Array[Dictionary] = []
	var faces: Array[Dictionary] = []
	var level := int(area.floor)+CUT_STEPS
	var low: Vector2i = area.low
	var far := _far(area)
	var runs := {}
	for z in range(low.y-1,far.y+1):
		for x in range(low.x-1,far.x+1):
			var column := Vector2i(x,z)
			if not _in_cut(column,area): continue
			var own := _runs_of(space,column,runs)
			var open: Array[bool] = []
			for side: Vector2i in CAP_SIDES:
				var other := column+side
				var theirs := _runs_of(space,other,runs)
				open.append(not BuildSpace.covers(theirs,level))
				if _in_cut(other,area): continue
				for part: Vector2i in BuildSpace.common(own,theirs,level):
					faces.append({"column":column,"side":side,"bottom":part.x,"top":part.y})
			if BuildSpace.covers(own,level): crowns.append({"column":column,"open":open})
	return {"crowns":crowns,"faces":faces}

## A column's ground runs, read once per plan (`memo`: column -> runs; a
## column is asked up to five times, as itself and as each neighbour's).
static func _runs_of(space: BuildSpace, column: Vector2i, memo: Dictionary) -> Array[Vector2i]:
	if not memo.has(column): memo[column] = space.ground_runs(column)
	return memo[column]

func _drop_caps() -> void:
	if _caps!=null and is_instance_valid(_caps): _caps.queue_free()
	_caps = null

static func _cap_surface(surfaces: Dictionary, key: String) -> SurfaceTool:
	if not surfaces.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		surfaces[key] = st
	return surfaces[key]

## A crown quad as four triangles around the column centre: toward an open
## side the edge distance (UV2.y) runs 0 -> 0.25 m (outline and lip of the
## top shader), toward a cut neighbour it stays 0.25 (no edge).
static func _cap_crown(st: SurfaceTool, column: Vector2i, y: float, open: Array) -> void:
	var x0 := column.x*COLUMN
	var z0 := column.y*COLUMN
	var centre := Vector3(x0+COLUMN*0.5,y,z0+COLUMN*0.5)
	var corners := [Vector3(x0,y,z0),Vector3(x0+COLUMN,y,z0),Vector3(x0+COLUMN,y,z0+COLUMN),Vector3(x0,y,z0+COLUMN)]
	# Sides in CAP_SIDES order: -x, +x, -z, +z -> corner pairs.
	var pairs := [[3,0],[1,2],[0,1],[2,3]]
	for index in range(4):
		var edge := 0.0 if open[index] else COLUMN*0.5
		for vertex: Array in [[centre,COLUMN*0.5],[corners[pairs[index][0]],edge],[corners[pairs[index][1]],edge]]:
			st.set_normal(Vector3.UP)
			st.set_color(Color(1,1,1,10.0))
			st.set_uv2(Vector2(0,float(vertex[1])))
			st.add_vertex(vertex[0])

## A vertical face on `side` of a cut column, from the cut up to `top_y`,
## CAP_NUDGE toward the neighbour: the corner strips (_in_cut) start right
## on the column edge, with no EDGE margin to keep a face there.
static func _cap_face(st: SurfaceTool, column: Vector2i, side: Vector2i, bottom: float, top_y: float) -> void:
	if top_y<=bottom: return
	var x0 := column.x*COLUMN+side.x*CAP_NUDGE
	var z0 := column.y*COLUMN+side.y*CAP_NUDGE
	var a: Vector3
	var b: Vector3
	match side:
		Vector2i(-1,0): a = Vector3(x0,0,z0+COLUMN); b = Vector3(x0,0,z0)
		Vector2i(1,0): a = Vector3(x0+COLUMN,0,z0); b = Vector3(x0+COLUMN,0,z0+COLUMN)
		Vector2i(0,-1): a = Vector3(x0,0,z0); b = Vector3(x0+COLUMN,0,z0)
		_: a = Vector3(x0+COLUMN,0,z0+COLUMN); b = Vector3(x0,0,z0+COLUMN)
	var normal := -Vector3(side.x,0,side.y)
	# Wall UVs run 1 per 2 m like the mesher's.
	var along := func(p: Vector3) -> float: return (p.x+p.z)*0.5
	var quad := [[a,bottom],[b,bottom],[b,top_y],[a,bottom],[b,top_y],[a,top_y]]
	for vertex: Array in quad:
		var p: Vector3 = vertex[0]
		var y: float = vertex[1]
		st.set_normal(normal)
		st.set_color(Color.WHITE)
		st.set_uv(Vector2(along.call(p),-y*0.5))
		st.add_vertex(Vector3(p.x,y,p.z))

## Cut height above the room floor in steps (1 m), as in cutaway.gdshaderinc.
const CUT_STEPS := 4

## Cutaway rect margin past the column edges (m), see set_room.
const EDGE := 0.05
## Cap faces sit this far off their column edge (m), see _cap_face.
const CAP_NUDGE := 0.01
## A crown's sides in the order _cap_crown pairs its corners: -x, +x, -z, +z.
const CAP_SIDES: Array[Vector2i] = [Vector2i(-1,0),Vector2i(1,0),Vector2i(0,-1),Vector2i(0,1)]
## The ground cut in front of a cellar reaches at most as far as the depth
## view looks out of a depression (DepthCutaway.MAX_RISE; columns per axis).
const CELLAR_REACH_MAX := int(DepthCutaway.MAX_RISE/COLUMN)

## Home cutaway (A4, user decision "roof hidden + cutaway"): `room` from
## HousingRooms ({} = off). Terrain shaders hide everything above 1 m over
## the room and its camera-side walls including the two far corners
## (`_in_cut`; global uniforms); roof plates above
## the room are left out of the chunk meshes.
## A4.5 (3A per floor): everything above the ceiling of the player's floor
## over the room and all its walls goes too (`cutaway_outer`). A cellar (the
## ground outside its camera-side walls stands a storey above its floor) is
## cut the same way, its cut reaching over the ground in front of it out to
## where the view ray from its floor meets the ground, with caps like a
## room's (user 2026-10-21: no raster; a 1 m cut of its walls alone would
## leave the ground in front hiding its floor).
func set_room(room: Dictionary) -> void:
	var next := {}
	if not room.is_empty():
		var low: Vector2i = room.low
		var high: Vector2i = room.high
		var floor := int(room.floor)
		var middle := Vector2i((low.x+high.x)>>1,(low.y+high.y)>>1)
		var outside := mini(view.world.authority.height(Vector2i(high.x+2,middle.y)),view.world.authority.height(Vector2i(middle.x,high.y+2)))
		var cellar := outside>=floor+HousingRooms.WALL
		next = {"low":low,"high":high,"floor":floor,"ceiling":int(room.get("ceiling",floor+HousingRooms.HEADROOM)),
			"reach":cellar_reach(outside-floor) if cellar else 0}
	if next==cut: return
	var touched := {}
	for area: Dictionary in [cut,next]:
		for chunk: Vector2i in chunks_of(area): touched[chunk] = true
	cut = next
	var globals := globals_of(next)
	for name: StringName in globals: CutawayGlobals.put(name,globals[name])
	if next.is_empty(): _drop_caps()
	else: _build_caps(next)
	for chunk: Vector2i in touched: view.rebuild_if_resident(chunk)

## The terrain swapped in new ground for the structure chunk `chunk` (an
## edit, an undo, its hollows): the caps follow the ground under the cut,
## rebuilt with the chunk's new mesh (Codex 2026-10-23: a pit dug in front
## of an open cellar left its crown standing in the air).
func ground_swapped(chunk: Vector2i) -> void:
	if cut.is_empty() or not chunks_of(cut).has(chunk): return
	_build_caps(cut)

## Columns of ground cut in front of a cellar `depth` steps deep, on each
## axis: as far as the view ray from its floor runs toward the camera while
## rising so high (it rises one column per column across and along), at most
## CELLAR_REACH_MAX.
static func cellar_reach(depth: int) -> int:
	return mini(ceili(float(depth)*STEP/COLUMN),CELLAR_REACH_MAX)

## The structure chunks whose plates and pieces a cut area clips (its
## columns and their neighbours, one chunk round them: fences join across a
## chunk's edge), none for {}.
static func chunks_of(area: Dictionary) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if area.is_empty(): return result
	var first := StructureLayer.chunk_of((area.low as Vector2i)-Vector2i.ONE)
	var last := StructureLayer.chunk_of(_far(area))
	for cy in range(first.y-1,last.y+2):
		for cx in range(first.x-1,last.x+2): result.append(Vector2i(cx,cy))
	return result

## The shader globals of a cut area (cutaway.gdshaderinc); its rects off
## for {}.
static func globals_of(area: Dictionary) -> Dictionary:
	if area.is_empty(): return {&"cutaway_rect":Vector4.ZERO,&"cutaway_outer":Vector4.ZERO,&"cutaway_near_row":Vector4.ZERO,&"cutaway_near_col":Vector4.ZERO}
	# The camera looks from +x/+z: the walls at the high sides face it.
	var low: Vector2i = area.low
	var high: Vector2i = area.high
	var far := _far(area)
	# Wall faces lie on the column edges: the rect starts just inside the
	# room (the far walls' inner faces stay) and ends just beyond the near
	# walls' outer faces (they are cut), for a cellar beyond the ground cut
	# in front of it. The camera-side wall strips out to the far corners
	# (_in_cut): the row along x at z = high.y+1, the column along z at
	# x = high.x+1.
	var walls := Vector2((high.x+2)*COLUMN+EDGE,(high.y+2)*COLUMN+EDGE)
	return {
		&"cutaway_rect":Vector4(low.x*COLUMN+EDGE,low.y*COLUMN+EDGE,(far.x+1)*COLUMN+EDGE,(far.y+1)*COLUMN+EDGE),
		&"cutaway_near_row":Vector4((low.x-1)*COLUMN,(high.y+1)*COLUMN+EDGE,walls.x,walls.y),
		&"cutaway_near_col":Vector4((high.x+1)*COLUMN+EDGE,(low.y-1)*COLUMN,walls.x,walls.y),
		&"cutaway_floor":float(area.floor)*STEP,
		&"cutaway_outer":Vector4((low.x-1)*COLUMN,(low.y-1)*COLUMN,(high.x+2)*COLUMN,(high.y+2)*COLUMN),
		&"cutaway_ceiling":float(area.ceiling)*STEP-0.001,
	}

## True when the housing cutaway hides a world point (cutaway.gdshaderinc
## and cut_top). The rift tool's rays pass through what the player cannot
## see (A4.5).
func hides(point: Vector3, _structure: bool = false) -> bool:
	if cut.is_empty(): return false
	var column := TerrainEdits.column_at(point.x,point.z)
	return point.y>float(cut_top(column))*STEP-0.001
