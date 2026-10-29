extends SceneTree
## Rays through the edges of the ground's collision (the build look sweep
## of 2026-10-27, user 2026-10-29), headless on the generator, the mesher
## and the presenter's floor collision. Godot Physics tests a ray against
## each face of a concave shape with exact bounds, so a ray through an edge
## two floor faces share could miss both; the iso camera's ray meets every
## 0.25 m level on such an edge again and then met no ground at all. The
## floor's faces overlap their neighbours (TerrainContourTops.floor_face):
##   * a face grows outward by FLOOR_OVERLAP in xz, a corner by at most
##     FLOOR_MITRE times that; a degenerate face stays as it is;
##   * the sweep's ray of 2026-10-27 at the cliff foot meets both faces of
##     the edge it crosses (it missed one, and in some runs both);
##   * on the floor collision of the lakeside chunk of the water look stage
##     every iso ray and every vertical ray through a point on the 0.25 m
##     grid's lines meets the ground (single points let them through).

const SEED := "1"
## The lakeside chunk (grass start) and the grid lines scanned: lines of
## constant z and of constant x, counted in FINE steps from its corner, and
## the points along each (SAMPLES, SPACING apart from OFFSET on).
const CHUNK := Vector2i(3,4)
const Z_LINES: Array[int] = [0,1,2,3]
const X_LINES: Array[int] = [7,57]
const SAMPLES := 1600
const SPACING := 0.01
const OFFSET := 0.005
const FINE := 0.25
const CHUNK_METRES := 16.0
## The camera's ray (RiftToolAim: the iso view) and how far each ray runs
## each way past its point (m).
const ISO := Vector3(-0.57735,-0.57735,-0.57735)
const REACH := 0.5
## The sweep's ray at the cliff foot (wall stage, stone start) and the two
## floor faces of the edge it crosses there (the mesher's, 2026-10-29).
const SWEEP_FROM := Vector3(-503.1688,26.79127,85.79126)
const SWEEP_LENGTH := 200.0
const EDGE_FACES := [[Vector3(-525.5,4.25,63.0),Vector3(-525.5,4.25,63.25),Vector3(-525.75,4.25,63.25)],
	[Vector3(-525.75,4.25,63.25),Vector3(-525.5,4.25,63.25),Vector3(-525.5,4.25,63.5)]]
## Physics frames until a new body collides.
const PHYSICS_FRAMES := 3
const NEAR := 1e-5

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
	_faces()
	await _chunk()
	print("FLOOR EDGE RAY TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _faces() -> void:
	var overlap := TerrainContourTops.FLOOR_OVERLAP
	var faces := PackedVector3Array()
	TerrainContourTops.floor_face(faces,Vector3(0,1,0),Vector3(2,1,0),Vector3(0,1,2))
	check(faces.size()==3 and faces[0].y==1.0 and faces[1].y==1.0 and faces[2].y==1.0,"a grown face keeps its height")
	# Each edge of the right triangle lies FLOOR_OVERLAP further out.
	var square := Vector2(faces[0].x,faces[0].z)
	check(square.distance_to(Vector2(-overlap,-overlap))<NEAR,"the right corner moves out from both its edges: %s" % square)
	check(absf(faces[1].z+overlap)<NEAR and absf(faces[2].x+overlap)<NEAR,"the other corners move out from the legs: %s %s" % [faces[1],faces[2]])
	var mitre := overlap*TerrainContourTops.FLOOR_MITRE
	var sharp := PackedVector3Array()
	TerrainContourTops.floor_face(sharp,Vector3(0,0,0),Vector3(10,0,0),Vector3(10,0,0.01))
	check(Vector2(sharp[0].x,sharp[0].z).length()<=mitre+NEAR,"a sharp corner moves at most FLOOR_MITRE times as far: %s" % sharp[0])
	var flat := PackedVector3Array()
	TerrainContourTops.floor_face(flat,Vector3(1,0,1),Vector3(1,0,1),Vector3(2,0,2))
	check(flat==PackedVector3Array([Vector3(1,0,1),Vector3(1,0,1),Vector3(2,0,2)]),"a degenerate face stays as it is")
	var reversed := PackedVector3Array()
	TerrainContourTops.floor_face(reversed,Vector3(0,1,0),Vector3(0,1,2),Vector3(2,1,0))
	check(Vector2(reversed[0].x,reversed[0].z).distance_to(Vector2(-overlap,-overlap))<NEAR,"a face wound the other way grows outward too")
	# The sweep's ray crosses the edge of the two faces: it meets both.
	for index in range(EDGE_FACES.size()):
		var grown := PackedVector3Array()
		var face: Array = EDGE_FACES[index]
		TerrainContourTops.floor_face(grown,face[0],face[1],face[2])
		check(Geometry3D.segment_intersects_triangle(SWEEP_FROM,SWEEP_FROM+ISO*SWEEP_LENGTH,grown[0],grown[1],grown[2])!=null,"the sweep's ray at the cliff foot meets face %d of the edge" % index)

## The lakeside chunk's floor collision, as the presenter attaches it.
func _chunk() -> void:
	var generator := TerracedWorldGenerator.create(WorldSeed.create(SEED),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)
	var ring := generator.cells_around(ChunkCoord.create(CHUNK.x,CHUNK.y),3)
	var mesh := TerrainContourMesher.mesh(ring,CHUNK.x*8,CHUNK.y*8,generator.edge_seed())
	var body := StaticBody3D.new()
	body.collision_layer = PhysicsLayers.GROUND
	body.set_meta("mesh_data",mesh)
	for part in range(TerrainPresenter.FLOOR_PARTS): TerrainPresenter.attach_floor(body,part)
	root.add_child(body)
	for i in range(PHYSICS_FRAMES): await physics_frame
	var space := root.get_world_3d().direct_space_state
	var floor: PackedVector3Array = mesh.floor
	var index := _index(floor)
	var corner := Vector2(CHUNK)*CHUNK_METRES
	var rays := 0
	var iso := []
	var down := []
	for axis in range(2):
		for line: int in (Z_LINES if axis==0 else X_LINES):
			for i in range(SAMPLES):
				var along := OFFSET+float(i)*SPACING
				var at := corner+(Vector2(along,float(line)*FINE) if axis==0 else Vector2(float(line)*FINE,along))
				var y := _top(floor,index,at)
				if is_inf(y): continue
				var point := Vector3(at.x,y,at.y)
				rays += 1
				if space.intersect_ray(PhysicsRayQueryParameters3D.create(point-ISO*REACH,point+ISO*REACH,PhysicsLayers.GROUND)).is_empty(): iso.append(point)
				if space.intersect_ray(PhysicsRayQueryParameters3D.create(point+Vector3.UP*REACH,point+Vector3.DOWN*REACH,PhysicsLayers.GROUND)).is_empty(): down.append(point)
	check(rays==(Z_LINES.size()+X_LINES.size())*SAMPLES,"every point scanned lies on the floor: %d" % rays)
	check(iso.is_empty(),"iso rays through the grid's lines meet the ground: %d of %d missed, first %s" % [iso.size(),rays,iso.slice(0,4)])
	check(down.is_empty(),"vertical rays through them do too: %d missed, first %s" % [down.size(),down.slice(0,4)])
	root.remove_child(body)
	body.free()

## Fine square -> the floor faces whose box overlaps it.
func _index(floor: PackedVector3Array) -> Dictionary:
	var result := {}
	for face in range(floor.size()/3):
		var a := floor[face*3]
		var b := floor[face*3+1]
		var c := floor[face*3+2]
		var low := Vector2i(floori(minf(a.x,minf(b.x,c.x))/FINE),floori(minf(a.z,minf(b.z,c.z))/FINE))
		var high := Vector2i(floori(maxf(a.x,maxf(b.x,c.x))/FINE),floori(maxf(a.z,maxf(b.z,c.z))/FINE))
		for y in range(low.y,high.y+1):
			for x in range(low.x,high.x+1):
				var key := Vector2i(x,y)
				if not result.has(key): result[key] = []
				(result[key] as Array).append(face)
	return result

## The highest floor face over a point (exact test in double precision),
## -INF where none is.
func _top(floor: PackedVector3Array, index: Dictionary, at: Vector2) -> float:
	var result := -INF
	for face: int in index.get(Vector2i(floori(at.x/FINE),floori(at.y/FINE)),[]):
		var a := floor[face*3]
		var b := floor[face*3+1]
		var c := floor[face*3+2]
		if absf((b.x-a.x)*(c.z-a.z)-(c.x-a.x)*(b.z-a.z))<TerrainContourTops.FLOOR_DEGENERATE: continue
		var d1 := (b.x-a.x)*(at.y-a.z)-(b.z-a.z)*(at.x-a.x)
		var d2 := (c.x-b.x)*(at.y-b.z)-(c.z-b.z)*(at.x-b.x)
		var d3 := (a.x-c.x)*(at.y-c.z)-(a.z-c.z)*(at.x-c.x)
		if (d1<0.0 or d2<0.0 or d3<0.0) and (d1>0.0 or d2>0.0 or d3>0.0): continue
		result = maxf(result,a.y)
	return result
