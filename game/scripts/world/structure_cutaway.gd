class_name StructureCutaway
extends Node3D
## Housing cutaway of the structure layer (A4; split out of
## StructurePresenter): the room it opens, the shader globals of
## cutaway.gdshaderinc, the cut caps as real geometry, and what it hides
## (roof plates over the room, doors and windows in its cut walls clip).

const COLUMN := TerrainEdits.COLUMN_METRES
const STEP := TerrainEdits.STEP_METRES

var view: StructurePresenter
## The home room's bounding box {low, high, floor} or {}.
var cut := {}
var _caps: MeshInstance3D

## True for a plate above 1 m over the home room and its walls (hidden
## while the player is inside; collision stays).
func hides_plate(key: Vector3i) -> bool:
	if cut.is_empty(): return false
	var low: Vector2i = cut.low
	var high: Vector2i = cut.high
	return key.x>=low.x-1 and key.x<=high.x+1 and key.z>=low.y-1 and key.z<=high.y+1 and key.y>=int(cut.floor)+CUT_STEPS

## Visible height (m above `base`) of a door or window in the cut
## camera-side walls of the home room (INF elsewhere); collision stays.
func clip(value: Dictionary, base: Vector3) -> float:
	if cut.is_empty(): return INF
	var low: Vector2i = cut.low
	var high: Vector2i = cut.high
	var column: Vector2i = value.column
	var near := (column.x==high.x+1 and column.y>=low.y-1 and column.y<=high.y+1) or (column.y==high.y+1 and column.x>=low.x-1 and column.x<=high.x+1)
	return float(cut.floor)*STEP+1.0-base.y if near else INF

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
	var inside := func(column: Vector2i) -> bool: return column.x>=low.x and column.x<=high.x+1 and column.y>=low.y and column.y<=high.y+1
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

## A vertical face on `side` of a cut column, from the cut up to `top_y`.
static func _cap_face(st: SurfaceTool, column: Vector2i, side: Vector2i, bottom: float, top_y: float) -> void:
	if top_y<=bottom: return
	var x0 := column.x*COLUMN
	var z0 := column.y*COLUMN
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

## Home cutaway (A4, user decision "roof hidden + cutaway"): `room` from
## HousingRooms ({} = off). Terrain shaders hide everything above 1 m over
## the room and its camera-side walls (global uniforms); roof plates above
## the room are left out of the chunk meshes.
func set_room(room: Dictionary) -> void:
	var next := {} if room.is_empty() else {"low":room.low,"high":room.high,"floor":int(room.floor)}
	if next==cut: return
	var touched := {}
	for area: Dictionary in [cut,next]:
		if area.is_empty(): continue
		for chunk: Vector2i in [StructureLayer.chunk_of(area.low-Vector2i.ONE),StructureLayer.chunk_of(area.high+Vector2i.ONE)]:
			for dy in range(-1,2):
				for dx in range(-1,2): touched[chunk+Vector2i(dx,dy)] = true
	cut = next
	if next.is_empty():
		RenderingServer.global_shader_parameter_set("cutaway_rect",Vector4.ZERO)
		_drop_caps()
	else:
		# The camera looks from +x/+z: the walls at the high sides face it.
		var low: Vector2i = next.low
		var high: Vector2i = next.high
		# Wall faces lie on the column edges: the rect starts just inside the
		# room (the far walls' inner faces stay) and ends just beyond the
		# near walls' outer faces (they are cut).
		RenderingServer.global_shader_parameter_set("cutaway_rect",Vector4(low.x*COLUMN+EDGE,low.y*COLUMN+EDGE,(high.x+2)*COLUMN+EDGE,(high.y+2)*COLUMN+EDGE))
		RenderingServer.global_shader_parameter_set("cutaway_floor",float(next.floor)*STEP)
		_build_caps(low,high,int(next.floor))
	for chunk: Vector2i in touched: view.rebuild_if_resident(chunk)
