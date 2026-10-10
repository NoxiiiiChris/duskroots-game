class_name TerrainShadowMesh
extends RefCounted
## The sun shadow of a terrain chunk from a mesh of its own (2026-10-10).
## The ground mesh is finely cut for its looks (some 50,000 vertices a chunk,
## two thirds of them in the flat tops) and cost about half the frame as a
## shadow caster. In a wall mode a chunk casts from plain walls instead:
## one two-sided wall under every rim of its flat tops, down below its
## lowest ground. A terrace is a closed solid, so its walls alone throw its
## whole shadow; the cliffs' rock relief is not in them (their shadow's edge
## is the rim's line). The ground mesh then casts nothing.
##
## `efficient` is a setting of this device's picture (graphics/terrain_shadows),
## never part of the world's state.

const NODE := "ShadowMesh"
const SETTING := "graphics/terrain_shadows"
## The setting's steps: the ground mesh casts; walls under every rim edge;
## walls under the rims drawn with fewer, longer edges.
const FULL := "full"
const EFFICIENT := "efficient"
const FAST := "fast"
const MODES := [FULL,EFFICIENT,FAST]
## A rim's drawn line leaves the true one by at most this (m; about a
## pixel of the nearest view): -1 for the ground mesh itself.
const TOLERANCE := {FULL:-1.0,EFFICIENT:0.0,FAST:0.03}
## Surfaces of the mesher's output that are flat tops (their keys' start).
const TOP_PREFIX := "top"
## Vertices are matched on this grid (units per metre).
const SNAP := 1000.0
## The walls reach this far (m) below the chunk's lowest top: lower ground
## of a neighbour chunk at the seam still lies in their shadow.
const DROP_METRES := 6.0

static var mode := FULL
static var _material: StandardMaterial3D

static func tolerance() -> float:
	return float(TOLERANCE[mode])

## The wall triangles of a chunk's mesher `surfaces` (pure data: runs on a
## worker). A top's edge that no second triangle of its level shares is a
## rim; each rim carries a wall. With a `slack` above zero a run of rim
## edges is drawn with fewer, never further than `slack` (m) from it.
static func walls(surfaces: Dictionary, slack: float = 0.0) -> PackedVector3Array:
	var levels := {}   # snapped y -> {edge (Vector4i, ends in order) -> [a, b] or null once shared}
	var lowest := INF
	for key: String in surfaces:
		if not key.begins_with(TOP_PREFIX): continue
		var points: PackedVector3Array = surfaces[key].vertices
		for index in range(0,points.size()-2,3):
			var a := points[index]
			var b := points[index+1]
			var c := points[index+2]
			var level := roundi(a.y*SNAP)
			# Only flat faces carry a rim (the tops are flat by construction).
			if roundi(b.y*SNAP)!=level or roundi(c.y*SNAP)!=level: continue
			lowest = minf(lowest,a.y)
			if not levels.has(level): levels[level] = {}
			var edges: Dictionary = levels[level]
			_edge(edges,a,b)
			_edge(edges,b,c)
			_edge(edges,c,a)
	var result := PackedVector3Array()
	if lowest==INF: return result
	var foot := lowest-DROP_METRES
	for level: int in levels:
		var rims: Array = (levels[level] as Dictionary).values().filter(func(ends: Variant) -> bool: return ends!=null)
		if slack<=0.0:
			for ends: Array in rims: _wall(result,ends[0],ends[1],foot)
			continue
		for run: PackedVector3Array in _runs(rims):
			var kept := _thinned(run,slack)
			for index in range(kept.size()-1): _wall(result,kept[index],kept[index+1],foot)
	return result

static func _edge(edges: Dictionary, a: Vector3, b: Vector3) -> void:
	var from := _snapped(a)
	var to := _snapped(b)
	if from==to: return
	var key := Vector4i(from.x,from.y,to.x,to.y) if from<to else Vector4i(to.x,to.y,from.x,from.y)
	edges[key] = null if edges.has(key) else [a,b]

static func _snapped(point: Vector3) -> Vector2i:
	return Vector2i(roundi(point.x*SNAP),roundi(point.z*SNAP))

static func _wall(result: PackedVector3Array, a: Vector3, b: Vector3, foot: float) -> void:
	var a_foot := Vector3(a.x,foot,a.z)
	var b_foot := Vector3(b.x,foot,b.z)
	result.append_array(PackedVector3Array([a,b,b_foot,a,b_foot,a_foot]))

## The rim edges of one level as runs of points: a run ends where rims fork
## or stop (those points always stay), a closed rim is one run back to its
## start.
static func _runs(rims: Array) -> Array[PackedVector3Array]:
	var at := {}   # snapped point -> [rim index]
	for index in range(rims.size()):
		for end: Vector3 in rims[index]:
			var key := _snapped(end)
			if not at.has(key): at[key] = []
			(at[key] as Array).append(index)
	var used := PackedByteArray()
	used.resize(rims.size())
	var runs: Array[PackedVector3Array] = []
	# Runs from forks and loose ends first, then what is left: closed rims.
	for forked: bool in [true,false]:
		for index in range(rims.size()):
			if used[index]: continue
			for end in range(2):
				if used[index]: break
				var start: Vector3 = rims[index][end]
				if forked and (at[_snapped(start)] as Array).size()==2: continue
				var run := PackedVector3Array([start])
				var edge := index
				var here := start
				while true:
					used[edge] = 1
					var ends: Array = rims[edge]
					here = ends[1] if _snapped(ends[0])==_snapped(here) else ends[0]
					run.append(here)
					var meeting: Array = at[_snapped(here)]
					if meeting.size()!=2: break
					var next: int = meeting[0] if meeting[1]==edge else meeting[1]
					if used[next]: break
					edge = next
				runs.append(run)
	return runs

## A run with the points left out that lie within `slack` of the line
## between the ones kept (its ends always stay).
static func _thinned(run: PackedVector3Array, slack: float) -> PackedVector3Array:
	if run.size()<3: return run
	var keep := PackedByteArray()
	keep.resize(run.size())
	keep[0] = 1
	keep[run.size()-1] = 1
	var spans: Array[Vector2i] = [Vector2i(0,run.size()-1)]
	while not spans.is_empty():
		var span: Vector2i = spans.pop_back()
		var from := Vector2(run[span.x].x,run[span.x].z)
		var to := Vector2(run[span.y].x,run[span.y].z)
		var worst := slack
		var far := -1
		for index in range(span.x+1,span.y):
			var point := Vector2(run[index].x,run[index].z)
			var distance := point.distance_to(from) if from.is_equal_approx(to) else point.distance_to(Geometry2D.get_closest_point_to_segment(point,from,to))
			if distance>worst:
				worst = distance
				far = index
		if far<0: continue
		keep[far] = 1
		spans.append(Vector2i(span.x,far))
		spans.append(Vector2i(far,span.y))
	var result := PackedVector3Array()
	for index in range(run.size()):
		if keep[index]: result.append(run[index])
	return result

## Sets how the chunk `body` casts: from the walls of its mesh data
## (`shadow`, built for `shadow_slack`) in a wall mode, else, and while a
## fresh mesh has no walls of this mode yet (an edit's swap, a changed
## setting), from its ground mesh. False when the walls are wanted and
## missing.
static func attach(body: StaticBody3D) -> bool:
	var ground := body.get_node_or_null("GroundMesh") as MeshInstance3D
	if ground==null: return true
	var data: Dictionary = body.get_meta("mesh_data",{})
	var built := mode!=FULL and fits(data)
	var faces: PackedVector3Array = data.shadow if built else PackedVector3Array()
	var proxy := body.get_node_or_null(NODE) as MeshInstance3D
	if faces.is_empty():
		ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if proxy!=null: proxy.visible = false
		return mode==FULL or built
	if proxy==null:
		proxy = MeshInstance3D.new()
		proxy.name = NODE
		proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		proxy.material_override = _wall_material()
		body.add_child(proxy)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	proxy.mesh = mesh
	proxy.visible = true
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return true

## Whether mesh `data` holds what the current step casts from: nothing more
## in the full step, else the walls built for this step's slack.
static func fits(data: Dictionary) -> bool:
	return mode==FULL or (data.has("shadow") and is_equal_approx(float(data.get("shadow_slack",-1.0)),tolerance()))

static func _wall_material() -> StandardMaterial3D:
	if _material==null:
		_material = StandardMaterial3D.new()
		_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _material
