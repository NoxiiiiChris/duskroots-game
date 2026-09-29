class_name StructureCutaway
extends Node3D
## Housing cutaway of the structure layer (A4, per floor A4.5 3A; split out
## of StructurePresenter): the room it opens, the shader globals of
## cutaway.gdshaderinc, the cut caps as real geometry, and what it hides
## (plates are drawn up to cut_top, doors and windows clip).

const COLUMN := TerrainEdits.COLUMN_METRES
const STEP := TerrainEdits.STEP_METRES

var view: StructurePresenter
## The home room's bounding box {low, high, floor, ceiling, cellar, depth} or {}.
var cut := {}
var _caps: MeshInstance3D

## Highest step the cutaway leaves visible on a column (2147483647: all).
func cut_top(column: Vector2i) -> int:
	if cut.is_empty(): return 2147483647
	var low: Vector2i = cut.low
	var high: Vector2i = cut.high
	var result := 2147483647
	if column.x>=low.x-1 and column.x<=high.x+1 and column.y>=low.y-1 and column.y<=high.y+1: result = int(cut.ceiling)
	if not cut.cellar and _in_cut(column,low,high): result = mini(result,int(cut.floor)+CUT_STEPS)
	return result

## Columns cut at floor + 1 m: the room, its camera-side walls, and the two
## corners where a far wall meets a camera-side wall (they belong to the
## camera-side wall, user 2026-09-29: no lone full-height column).
static func _in_cut(column: Vector2i, low: Vector2i, high: Vector2i) -> bool:
	if column.x>=low.x and column.x<=high.x+1 and column.y>=low.y and column.y<=high.y+1: return true
	return column==Vector2i(low.x-1,high.y+1) or column==Vector2i(high.x+1,low.y-1)

## Visible height (m above `base`) of a door or window in the cut
## camera-side walls of the home room (INF elsewhere); collision stays.
func clip(value: Dictionary, base: Vector3) -> float:
	if cut.is_empty(): return INF
	var low: Vector2i = cut.low
	var high: Vector2i = cut.high
	var column: Vector2i = value.column
	var near := (column.x==high.x+1 and column.y>=low.y-1 and column.y<=high.y+1) or (column.y==high.y+1 and column.x>=low.x-1 and column.x<=high.x+1)
	if near and not cut.cellar: return float(cut.floor)*STEP+1.0-base.y
	# Above the ceiling of the player's floor: gone (3A).
	return float(cut_top(column))*STEP-base.y

## The cut surfaces of the home cutaway as real geometry (A4, user
## 2026-09-28: no dark holes, no see-through faces): a crown at the cut
## height on every column that rose above it inside the cut rect (the
## material's top look with outline and lip toward open air), and a vertical
## face where masonry outside the rect meets a cut column (its side look).
## Lit and shadowed like any terrain.
func _build_caps(low: Vector2i, high: Vector2i, floor: int) -> void:
	_drop_caps()
	var authority := view.world.authority
	var level := floor+CUT_STEPS
	var top := float(level)*STEP-0.002
	var inside := func(column: Vector2i) -> bool: return _in_cut(column,low,high)
	var surfaces := {}
	for z in range(low.y-1,high.y+2):
		for x in range(low.x-1,high.x+2):
			var column := Vector2i(x,z)
			if not inside.call(column) or authority.height(column)<=level: continue
			var material := authority.material_at(column,level+1)
			var crown: SurfaceTool = _cap_surface(surfaces,"mtop:"+material)
			var open := []
			for side: Vector2i in [Vector2i(-1,0),Vector2i(1,0),Vector2i(0,-1),Vector2i(0,1)]:
				var other := column+side
				# Outline and lip only toward open air (not toward masonry).
				open.append(authority.height(other)<=level)
				# Masonry outside the rect that stays: its face toward the cut.
				if inside.call(other) or authority.height(other)<=level: continue
				var face_top := float(mini(authority.height(other),authority.height(column)))*STEP
				var face_material := authority.material_at(other,level+1)
				_cap_face(_cap_surface(surfaces,"mside:"+face_material),column,side,top,face_top)
			_cap_crown(crown,column,top,open)
	if surfaces.is_empty(): return
	var mesh := ArrayMesh.new()
	for key: String in surfaces:
		(surfaces[key] as SurfaceTool).commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count()-1,MaterialLooks.material(key))
	_caps = MeshInstance3D.new()
	_caps.name = "CutCaps"
	_caps.mesh = mesh
	add_child(_caps)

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
	# Sides in _build_caps order: -x, +x, -z, +z -> corner pairs.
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

## Home cutaway (A4, user decision "roof hidden + cutaway"): `room` from
## HousingRooms ({} = off). Terrain shaders hide everything above 1 m over
## the room and its camera-side walls including the two far corners
## (`_in_cut`; global uniforms); roof plates above
## the room are left out of the chunk meshes.
## A4.5 (3A per floor): everything above the ceiling of the player's floor
## over the room and all its walls goes too (`cutaway_outer`). A cellar (the
## ground outside its camera-side walls stands a storey above its floor) is
## not cut: the camera-side terrain in front of it is dithered to half
## (`cutaway_fade`), because a 1 m cut hides a deep cellar's floor.
func set_room(room: Dictionary) -> void:
	var next := {}
	if not room.is_empty():
		var low: Vector2i = room.low
		var high: Vector2i = room.high
		var floor := int(room.floor)
		var middle := Vector2i((low.x+high.x)>>1,(low.y+high.y)>>1)
		var outside := mini(view.world.authority.height(Vector2i(high.x+2,middle.y)),view.world.authority.height(Vector2i(middle.x,high.y+2)))
		next = {"low":low,"high":high,"floor":floor,"ceiling":int(room.get("ceiling",floor+HousingRooms.HEADROOM)),
			"cellar":outside>=floor+HousingRooms.WALL,"depth":maxi(0,outside-floor)}
	if next==cut: return
	var touched := {}
	for area: Dictionary in [cut,next]:
		if area.is_empty(): continue
		for chunk: Vector2i in [StructureLayer.chunk_of(area.low-Vector2i.ONE),StructureLayer.chunk_of(area.high+Vector2i.ONE)]:
			for dy in range(-1,2):
				for dx in range(-1,2): touched[chunk+Vector2i(dx,dy)] = true
	cut = next
	if next.is_empty():
		for name: String in ["cutaway_rect","cutaway_outer","cutaway_fade","cutaway_near_row","cutaway_near_col"]: RenderingServer.global_shader_parameter_set(name,Vector4.ZERO)
		_drop_caps()
	else:
		# The camera looks from +x/+z: the walls at the high sides face it.
		var low: Vector2i = next.low
		var high: Vector2i = next.high
		# Wall faces lie on the column edges: the rect starts just inside the
		# room (the far walls' inner faces stay) and ends just beyond the
		# near walls' outer faces (they are cut).
		var near := Vector4(low.x*COLUMN+EDGE,low.y*COLUMN+EDGE,(high.x+2)*COLUMN+EDGE,(high.y+2)*COLUMN+EDGE)
		RenderingServer.global_shader_parameter_set("cutaway_rect",Vector4.ZERO if next.cellar else near)
		# The camera-side wall strips out to the far corners (_in_cut): the
		# row along x at z = high.y+1, the column along z at x = high.x+1.
		var row := Vector4((low.x-1)*COLUMN,(high.y+1)*COLUMN+EDGE,near.z,near.w)
		var col := Vector4((high.x+1)*COLUMN+EDGE,(low.y-1)*COLUMN,near.z,near.w)
		RenderingServer.global_shader_parameter_set("cutaway_near_row",Vector4.ZERO if next.cellar else row)
		RenderingServer.global_shader_parameter_set("cutaway_near_col",Vector4.ZERO if next.cellar else col)
		RenderingServer.global_shader_parameter_set("cutaway_floor",float(next.floor)*STEP)
		RenderingServer.global_shader_parameter_set("cutaway_outer",Vector4((low.x-1)*COLUMN,(low.y-1)*COLUMN,(high.x+2)*COLUMN,(high.y+2)*COLUMN))
		RenderingServer.global_shader_parameter_set("cutaway_ceiling",float(next.ceiling)*STEP-0.001)
		if next.cellar:
			# The terrain in front of the cellar out to where the view ray from
			# its floor meets the ground (depth x 1.4 toward the camera).
			var reach := ceili(float(next.depth)*STEP*1.4/COLUMN)
			RenderingServer.global_shader_parameter_set("cutaway_fade",Vector4(low.x*COLUMN+EDGE,low.y*COLUMN+EDGE,(high.x+2+reach)*COLUMN,(high.y+2+reach)*COLUMN))
			_drop_caps()
		else:
			RenderingServer.global_shader_parameter_set("cutaway_fade",Vector4.ZERO)
			_build_caps(low,high,int(next.floor))
	for chunk: Vector2i in touched: view.rebuild_if_resident(chunk)

## True when the housing cutaway hides a world point (cutaway.gdshaderinc
## and cut_top; the dithered terrain in front of a cellar counts as hidden).
## The rift tool's rays pass through what the player cannot see (A4.5).
func hides(point: Vector3, _structure: bool = false) -> bool:
	if cut.is_empty(): return false
	var column := TerrainEdits.column_at(point.x,point.z)
	if point.y>float(cut_top(column))*STEP-0.001: return true
	if not cut.cellar: return false
	var low: Vector2i = cut.low
	var high: Vector2i = cut.high
	var reach := ceili(float(cut.depth)*STEP*1.4/COLUMN)
	return column.x>=low.x and column.y>=low.y and column.x<=high.x+1+reach and column.y<=high.y+1+reach and point.y>float(cut.floor)*STEP+1.0
