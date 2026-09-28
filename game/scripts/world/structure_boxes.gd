class_name StructureBoxes
extends RefCounted
## Box mesh builder of the structure layer (split out of StructurePresenter):
## faces grouped per StructureLooks material key, UVs from world position
## (one pattern tile per 0.5 m), plus navy outline strips.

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
	for key: String in surfaces:
		(surfaces[key] as SurfaceTool).commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count()-1,StructureLooks.material(key))
	return mesh

## A box collision shape from `low` to `high` on `body`.
static func collide(body: StaticBody3D, low: Vector3, high: Vector3) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = high-low
	shape.shape = box
	shape.position = (low+high)*0.5
	body.add_child(shape)
	return shape
