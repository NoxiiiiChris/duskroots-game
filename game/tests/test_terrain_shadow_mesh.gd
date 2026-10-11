extends SceneTree
## The terrain's shadow walls (TerrainShadowMesh, 2026-10-10), on data only:
## a flat top carries one wall under each rim edge and none under an edge two
## triangles share, tops of different levels each keep their rims, the walls
## reach below the lowest top, and a real chunk's walls are far fewer
## vertices than its ground mesh.

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func _square(x: float, z: float, y: float, size: float) -> PackedVector3Array:
	var a := Vector3(x,y,z)
	var b := Vector3(x+size,y,z)
	var c := Vector3(x+size,y,z+size)
	var d := Vector3(x,y,z+size)
	return PackedVector3Array([a,b,c,a,c,d])

func run() -> void:
	var one := {"top:blend":{"vertices":_square(0.0,0.0,2.0,2.0)}}
	var walls := TerrainShadowMesh.walls(one)
	check(walls.size()==4*6,"a square top carries four walls (its diagonal none)")
	var lowest := INF
	for point: Vector3 in walls: lowest = minf(lowest,point.y)
	check(is_equal_approx(lowest,2.0-TerrainShadowMesh.DROP_METRES),"the walls reach below the top")
	var joined := _square(0.0,0.0,2.0,2.0)
	joined.append_array(_square(2.0,0.0,2.0,2.0))
	check(TerrainShadowMesh.walls({"top:blend":{"vertices":joined}}).size()==6*6,"two squares of one level share an edge: six walls")
	var stepped := _square(0.0,0.0,2.0,2.0)
	stepped.append_array(_square(2.0,0.0,3.0,2.0))
	check(TerrainShadowMesh.walls({"top:blend":{"vertices":stepped}}).size()==8*6,"two levels keep all their rims: eight walls")
	check(TerrainShadowMesh.walls({"cliff":{"vertices":_square(0.0,0.0,2.0,2.0)}}).is_empty(),"only tops carry walls")
	check(TerrainShadowMesh.walls({}).is_empty(),"no surfaces, no walls")
	# A real chunk: far fewer vertices than its ground, and every wall upright.
	var generator := TerracedWorldGenerator.create(WorldSeed.create("1"),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)
	var coord := ChunkCoord.create(0,0)
	var mesh := TerrainContourMesher.mesh(generator.cells_around(coord,3),coord.x*8,coord.y*8,generator.edge_seed())
	var ground := 0
	var keys := PackedStringArray()
	for key: String in mesh.surfaces:
		ground += (mesh.surfaces[key].vertices as PackedVector3Array).size()
		keys.append("%s %d" % [key,(mesh.surfaces[key].vertices as PackedVector3Array).size()])
	print("surfaces: ",", ".join(keys))
	var real := TerrainShadowMesh.walls(mesh.surfaces)
	check(not real.is_empty() and real.size()<ground,"a chunk's walls are fewer vertices than its ground mesh (%d of %d)" % [real.size(),ground])
	var upright := true
	for index in range(0,real.size(),6):
		upright = upright and real[index].x==real[index+5].x and real[index].z==real[index+5].z and real[index+1].x==real[index+2].x
	check(upright,"every wall stands upright under its rim")
	# Thinned rims: fewer walls, every true rim point within the slack of one.
	var slack := float(TerrainShadowMesh.TOLERANCE[TerrainShadowMesh.FAST])
	var thin := TerrainShadowMesh.walls(mesh.surfaces,slack)
	check(not thin.is_empty() and thin.size()*2<real.size(),"thinned rims carry under half the walls (%d of %d)" % [thin.size(),real.size()])
	var by_level := {}
	for index in range(0,thin.size(),6):
		var level := roundi(thin[index].y*TerrainShadowMesh.SNAP)
		if not by_level.has(level): by_level[level] = []
		(by_level[level] as Array).append([Vector2(thin[index].x,thin[index].z),Vector2(thin[index+1].x,thin[index+1].z)])
	var furthest := 0.0
	for index in range(0,real.size(),6):
		for point: Vector3 in [real[index],real[index+1]]:
			var at := Vector2(point.x,point.z)
			var nearest := INF
			for wall: Array in by_level.get(roundi(point.y*TerrainShadowMesh.SNAP),[]):
				nearest = minf(nearest,at.distance_to(Geometry2D.get_closest_point_to_segment(at,wall[0],wall[1])))
			furthest = maxf(furthest,nearest)
	check(furthest<=slack+0.001,"no rim point lies further than the slack from its thinned wall (%.4f m)" % furthest)
	var ring := PackedVector3Array()
	for step in range(64): ring.append(Vector3(cos(TAU*step/64.0)*4.0,1.0,sin(TAU*step/64.0)*4.0))
	var fan := PackedVector3Array()
	for step in range(64): fan.append_array(PackedVector3Array([Vector3(0.0,1.0,0.0),ring[step],ring[(step+1)%64]]))
	var round := TerrainShadowMesh.walls({"top:blend":{"vertices":fan}},0.05)
	check(round.size()>=3*6 and round.size()<64*6,"a round top keeps a closed, thinner rim (%d walls)" % (round.size()/6))
	# Which mesh data a step casts from (attach, TerrainShadowField.admitted).
	var step := TerrainShadowMesh.mode
	TerrainShadowMesh.mode = TerrainShadowMesh.FULL
	check(TerrainShadowMesh.fits({}),"the full step needs no walls")
	TerrainShadowMesh.mode = TerrainShadowMesh.EFFICIENT
	var exact := float(TerrainShadowMesh.TOLERANCE[TerrainShadowMesh.EFFICIENT])
	check(not TerrainShadowMesh.fits({}) and TerrainShadowMesh.fits({"shadow":real,"shadow_slack":exact}),"a wall step fits the walls built for its slack only")
	TerrainShadowMesh.mode = TerrainShadowMesh.FAST
	check(not TerrainShadowMesh.fits({"shadow":real,"shadow_slack":exact}),"another step's walls do not fit")
	TerrainShadowMesh.mode = step
	print("TERRAIN SHADOW MESH: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)
