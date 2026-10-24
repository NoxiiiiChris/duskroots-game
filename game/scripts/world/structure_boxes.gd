class_name StructureBoxes
extends RefCounted
## Box mesh builder of the structure layer (split out of StructurePresenter
## in A4.5): faces grouped per StructureLooks material key, UVs from world
## position (one pattern tile per 0.5 m), plus navy outline strips.

const COLUMN := TerrainEdits.COLUMN_METRES
const SIDES := [[Vector2i(0,-1),Vector2(0,0),Vector2(1,0)],[Vector2i(1,0),Vector2(1,0),Vector2(1,1)],
	[Vector2i(0,1),Vector2(1,1),Vector2(0,1)],[Vector2i(-1,0),Vector2(0,1),Vector2(0,0)]]
var surfaces := {}

func _tool(key: String) -> SurfaceTool:
	if not surfaces.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		surfaces[key] = st
	return surfaces[key]

func _quad(key: String, points: Array, normal: Vector3, uvs: Array) -> void:
	var st := _tool(key)
	st.set_normal(normal)
	for index: int in [0,1,2,0,2,3]:
		st.set_uv(uvs[index])
		st.add_vertex(points[index])

func box(low: Vector3, high: Vector3, top: String, side: String) -> void:
	var tile := 1.0/COLUMN
	var c := [Vector3(low.x,low.y,low.z),Vector3(high.x,low.y,low.z),Vector3(high.x,low.y,high.z),Vector3(low.x,low.y,high.z),
		Vector3(low.x,high.y,low.z),Vector3(high.x,high.y,low.z),Vector3(high.x,high.y,high.z),Vector3(low.x,high.y,high.z)]
	var xz := func(p: Vector3) -> Vector2: return Vector2(p.x,p.z)*tile
	var xy := func(p: Vector3) -> Vector2: return Vector2(p.x,-p.y)*tile
	var zy := func(p: Vector3) -> Vector2: return Vector2(p.z,-p.y)*tile
	var top_points := [c[4],c[5],c[6],c[7]]
	_quad(top,top_points,Vector3.UP,top_points.map(xz))
	var bottom_points := [c[0],c[3],c[2],c[1]]
	_quad(side,bottom_points,Vector3.DOWN,bottom_points.map(xz))
	for face: Array in [[[c[0],c[4],c[5],c[1]],Vector3.FORWARD,xy],[[c[2],c[6],c[7],c[3]],Vector3.BACK,xy],
			[[c[3],c[7],c[4],c[0]],Vector3.LEFT,zy],[[c[1],c[5],c[6],c[2]],Vector3.RIGHT,zy]]:
		_quad(side,face[0],face[1],(face[0] as Array).map(face[2]))

## A flat polygon (convex, fanned from its first point) at height `y`.
func polygon(key: String, ring: Array[Vector2], y: float, normal: Vector3) -> void:
	var st := _tool(key)
	var tile := 1.0/COLUMN
	st.set_normal(normal)
	for index in range(1,ring.size()-1):
		for point: Vector2 in [ring[0],ring[index],ring[index+1]]:
			st.set_uv(point*tile)
			st.add_vertex(Vector3(point.x,y,point.y))

## A flat convex face through `points` (fanned from the first) facing
## `normal` (A4.8 part 8, a slope's faces): a face turned up takes the cell
## pattern by x and z, an upright one by the run along it and the height,
## as `polygon` and `wall` do.
func face(key: String, points: Array[Vector3], normal: Vector3) -> void:
	var st := _tool(key)
	var tile := 1.0/COLUMN
	var flat := absf(normal.y)>=0.5
	st.set_normal(normal)
	for index in range(1,points.size()-1):
		for point: Vector3 in [points[0],points[index],points[index+1]]:
			st.set_uv(Vector2(point.x,point.z)*tile if flat else Vector2((point.x+point.z)*tile,-point.y*tile))
			st.add_vertex(point)

## An upright face along a-b from `low` to `high`, facing away from `inside`.
func wall(key: String, a: Vector2, b: Vector2, low: float, high: float, inside: Vector2) -> void:
	if high-low<0.001 or a.distance_to(b)<0.0001: return
	var tile := 1.0/COLUMN
	var middle := (a+b)*0.5
	var out := Vector2(b.y-a.y,a.x-b.x).normalized()
	if out.dot(middle-inside)<0.0: out = -out
	var u := func(p: Vector2) -> float: return (p.x+p.y)*tile
	_quad(key,[Vector3(a.x,low,a.y),Vector3(a.x,high,a.y),Vector3(b.x,high,b.y),Vector3(b.x,low,b.y)],Vector3(out.x,0,out.y),
		[Vector2(u.call(a),-low*tile),Vector2(u.call(a),-high*tile),Vector2(u.call(b),-high*tile),Vector2(u.call(b),-low*tile)])

## A navy strip along a top edge a-b, reaching `width` toward `inside`.
func strip(a: Vector2, b: Vector2, y: float, width: float, inside: Vector2) -> void:
	var inward := Vector2(b.y-a.y,a.x-b.x).normalized()
	if inward.dot(inside-(a+b)*0.5)<0.0: inward = -inward
	var points := [Vector3(a.x,y,a.y),Vector3(b.x,y,b.y),Vector3(b.x+inward.x*width,y,b.y+inward.y*width),Vector3(a.x+inward.x*width,y,a.y+inward.y*width)]
	_quad("outline",points,Vector3.UP,[Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO])

## A navy strip along one top edge of the 0.5 m cell whose low corner is `low`.
func edge(low: Vector3, side: Array, size: float, y: float, width: float) -> void:
	var origin := Vector2(low.x,low.z)
	var a: Vector2 = origin+(side[1] as Vector2)*size
	var b: Vector2 = origin+(side[2] as Vector2)*size
	var inward := Vector2(-(side[0] as Vector2i).x,-(side[0] as Vector2i).y)*width
	var points := [Vector3(a.x,y,a.y),Vector3(b.x,y,b.y),Vector3(b.x+inward.x,y,b.y+inward.y),Vector3(a.x+inward.x,y,a.y+inward.y)]
	_quad("outline",points,Vector3.UP,[Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO])

func commit() -> ArrayMesh:
	if surfaces.is_empty(): return null
	var mesh := ArrayMesh.new()
	for key: String in surfaces: commit_into(mesh,key)
	return mesh

## Commits the faces of one material key into `mesh` as a surface of its
## own (a chunk's merged mesh comes one surface per step, StructureChunkBuild).
func commit_into(mesh: ArrayMesh, key: String) -> void:
	(surfaces[key] as SurfaceTool).commit(mesh)
	mesh.surface_set_material(mesh.get_surface_count()-1,StructureLooks.material(key))

## A box collision shape from `low` to `high` on `body`.
static func collide(body: StaticBody3D, low: Vector3, high: Vector3) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = high-low
	shape.shape = box
	shape.position = (low+high)*0.5
	body.add_child(shape)
	return shape

## A convex collision hull through `points` on `body` (a slope's wedge).
static func collide_hull(body: StaticBody3D, points: PackedVector3Array) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()
	hull.points = points
	shape.shape = hull
	body.add_child(shape)
	return shape
