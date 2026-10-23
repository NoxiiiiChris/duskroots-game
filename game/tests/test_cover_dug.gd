extends SceneTree
## The ground cover follows dug terrain (2026-10-23: snow and sand floated
## over dug columns, the height grid's 1 m nodes ran over them), on data
## without a world: level ground with dug and raised 0.5 m columns under
## snow and under desert sand.
##   * No layer triangle lies over a dug or raised column; the layer's
##     vertices on its edge are bare and stand on the ground beside it, not
##     on the hole's floor; the layer still lies round it.
##   * A dug column on the border of two quadrants: both build the same
##     shared edge (heights and depths).
##   * Tufts beside a dug column root on the ground they stand on, and
##     tufts at a quadrant's edge never read the grid's rim (it changes with
##     every neighbour that arrives and is no part of the signature).

const SIZE := 8.0
const GROUND := 1.0
## Dug and raised columns (steps of TerrainEdits.STEP_METRES): a deep hole,
## a shallow one (one step, below MAX_RISE), a raised column, and holes on
## both sides of the quadrant border at x = SIZE.
const EDITS := {
	Vector2i(6,6):-4,
	Vector2i(9,4):-1,
	Vector2i(4,11):2,
	Vector2i(15,8):-4,
	Vector2i(16,3):-1,
}
const LAYERED := ["snow","desert"]
const EPSILON := 0.0001

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	for texture_set: String in LAYERED:
		check(GroundCover.has_layer(texture_set),"%s lies as a layer" % texture_set)
		_layer_follows(texture_set,Vector2.ZERO)
		_layer_follows(texture_set,Vector2(SIZE,0.0))
		_shared_edge(texture_set)
	_tufts_root()
	_rim_unread()
	print("COVER DUG: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

## The terrain's height at a column (edited ones raised or lowered).
static func _column_height(column: Vector2i) -> float:
	return GROUND+int(EDITS.get(column,0))*TerrainEdits.STEP_METRES

## The quadrant's height grid as GroundCover.heights samples it.
static func _ground(origin: Vector2) -> Dictionary:
	var nodes := GroundCover.grid_nodes(SIZE)
	var first := origin-Vector2.ONE*GroundCover.GRID_PAD
	var heights := PackedFloat32Array()
	heights.resize(nodes*nodes)
	for j in range(nodes):
		for i in range(nodes): heights[j*nodes+i] = _column_height(TerrainEdits.column_at(first.x+i*GroundCover.GRID_STEP,first.y+j*GroundCover.GRID_STEP))
	return {"heights":heights,"nodes":nodes,"first":first,"step":GroundCover.GRID_STEP}

## The layer's columns round the quadrant (GroundCover._layer_columns):
## every one but the edited.
static func _covered(origin: Vector2) -> Dictionary:
	var first := TerrainEdits.column_at(origin.x-GroundCover.GRID_PAD,origin.y-GroundCover.GRID_PAD)
	var last := TerrainEdits.column_at(origin.x+SIZE+GroundCover.GRID_PAD,origin.y+SIZE+GroundCover.GRID_PAD)
	var result := {}
	for cz in range(first.y,last.y+1):
		for cx in range(first.x,last.x+1):
			if not EDITS.has(Vector2i(cx,cz)): result[Vector2i(cx,cz)] = true
	return result

static func _surface(texture_set: String, origin: Vector2) -> Variant:
	return GroundCoverLayer.surface(GroundCover.style_of(texture_set),origin,SIZE,_ground(origin),_covered(origin),Callable())

## True when world (x, z) lies on the outline of an edited column (`inside`
## false) or strictly inside one (true).
static func _on_edit(x: float, z: float, inside: bool) -> bool:
	for column: Vector2i in EDITS:
		var low := Vector2(column)*TerrainEdits.COLUMN_METRES
		var high := low+Vector2.ONE*TerrainEdits.COLUMN_METRES
		var within := x>low.x+EPSILON and x<high.x-EPSILON and z>low.y+EPSILON and z<high.y-EPSILON
		if inside and within: return true
		if not inside and not within and x>=low.x-EPSILON and x<=high.x+EPSILON and z>=low.y-EPSILON and z<=high.y+EPSILON: return true
	return false

## The layer grid's vertices of the quadrant on an edited column's outline.
static func _outline_vertices(origin: Vector2) -> int:
	var count := int(SIZE/GroundCoverLayer.STEP)+1
	var result := 0
	for j in range(count):
		for i in range(count):
			var x := origin.x+i*GroundCoverLayer.STEP
			var z := origin.y+j*GroundCoverLayer.STEP
			if _on_edit(x,z,false) and not _on_edit(x,z,true): result += 1
	return result

func _layer_follows(texture_set: String, origin: Vector2) -> void:
	var label := "%s at %s" % [texture_set,origin]
	var layer: Variant = _surface(texture_set,origin)
	check(layer!=null,"%s: a layer lies on the ground" % label)
	if layer==null: return
	var buckets := GroundCoverProps.buckets(origin,SIZE,[],[],[])
	var node := GroundCoverLayer.build(texture_set,layer,SIZE,Vector3.ZERO,buckets)
	check(node!=null,"%s: the layer has a mesh" % label)
	if node==null: return
	var arrays := node.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var over := 0
	for k in range(0,indices.size(),3):
		var centre := (vertices[indices[k]]+vertices[indices[k+1]]+vertices[indices[k+2]])/3.0
		if EDITS.has(TerrainEdits.column_at(centre.x,centre.z)): over += 1
	check(over==0,"%s: no layer triangle over an edited column (%d)" % [label,over])
	var edge := 0
	var wrong := 0
	var deep := 0
	for index in range(vertices.size()):
		var at := vertices[index]
		if uvs[index].x>0.0: deep += 1
		if _on_edit(at.x,at.z,true): wrong += 1
		if not _on_edit(at.x,at.z,false): continue
		edge += 1
		if uvs[index].x!=0.0 or absf(at.y-GROUND)>EPSILON: wrong += 1
	var outline := _outline_vertices(origin)
	check(edge==outline,"%s: every vertex on an edited column's outline is in the mesh (%d of %d)" % [label,edge,outline])
	check(wrong==0,"%s: the layer's edge round an edited column is bare and on the ground beside it, none inside it (%d wrong)" % [label,wrong])
	check(deep>vertices.size()/2,"%s: the layer still lies round the edits (%d of %d vertices)" % [label,deep,vertices.size()])
	node.free()

## Quadrants at x 0 and SIZE meet on x = SIZE, holes on both sides of it.
func _shared_edge(texture_set: String) -> void:
	var left: Variant = _surface(texture_set,Vector2.ZERO)
	var right: Variant = _surface(texture_set,Vector2(SIZE,0.0))
	if left==null or right==null: return
	var count: int = left.count
	var span: int = left.span
	var pad := GroundCoverLayer.VERTEX_PAD
	var differ := 0
	for j in range(count):
		var a := (j+pad)*span+count-1+pad
		var b := (j+pad)*span+pad
		var top_a: float = left.heights[a]+left.depths[a]
		var top_b: float = right.heights[b]+right.depths[b]
		if is_nan(top_a)!=is_nan(top_b) or (not is_nan(top_a) and absf(top_a-top_b)>EPSILON): differ += 1
	check(differ==0,"%s: neighbouring quadrants build the same shared edge (%d vertices differ)" % [texture_set,differ])

## A tuft right beside a dug or raised column stands on its own ground.
func _tufts_root() -> void:
	var ground := _ground(Vector2.ZERO)
	var support := GroundCover.node_support(ground,func(column: Vector2i) -> bool: return not EDITS.has(column))
	var off := 0
	for column: Vector2i in EDITS:
		var low := Vector2(column)*TerrainEdits.COLUMN_METRES
		if low.x>=SIZE: continue
		for point: Vector2 in [low+Vector2(-0.1,0.25),low+Vector2(0.25,-0.1),low+Vector2(0.6,0.25),low+Vector2(0.25,0.6)]:
			if point.x<0.0 or point.x>=SIZE or EDITS.has(TerrainEdits.column_at(point.x,point.y)): continue
			var y := GroundCover.height_in(ground,Vector2.ZERO,SIZE,point.x,point.y,support)
			if is_nan(y) or absf(y-GROUND)>EPSILON: off += 1
	check(off==0,"tufts beside an edited column root on the ground they stand on (%d off)" % off)

## Tufts along every edge of a quadrant stand at the same height whatever
## the nodes past it hold (none hit, or other ground).
func _rim_unread() -> void:
	var ground := _ground(Vector2.ZERO)
	var nodes: int = ground.nodes
	var inner := GroundCover.inner_nodes(SIZE)
	var points: Array[Vector2] = []
	for along: float in [0.1,3.9,7.9]:
		for edge: float in [0.01,0.2,7.8,7.99]:
			points.append(Vector2(along,edge))
			points.append(Vector2(edge,along))
	var support := GroundCover.node_support(ground,func(column: Vector2i) -> bool: return not EDITS.has(column))
	for rim: float in [NAN,GROUND+2.0]:
		var other := ground.duplicate()
		var heights: PackedFloat32Array = (ground.heights as PackedFloat32Array).duplicate()
		for j in range(nodes):
			for i in range(nodes):
				if i<inner.x or j<inner.x or i>=inner.x+inner.y or j>=inner.x+inner.y: heights[j*nodes+i] = rim
		other["heights"] = heights
		var moved := 0
		for point: Vector2 in points:
			for marks: PackedByteArray in [support,PackedByteArray()]:
				var here := GroundCover.height_in(ground,Vector2.ZERO,SIZE,point.x,point.y,marks)
				var there := GroundCover.height_in(other,Vector2.ZERO,SIZE,point.x,point.y,marks)
				if is_nan(here)!=is_nan(there) or (not is_nan(here) and absf(here-there)>EPSILON): moved += 1
		check(moved==0,"tufts at the quadrant's edges never read the rim (rim %s: %d moved)" % [rim,moved])
