extends SceneTree
## Block shapes (A4.8 part 8, build-rework.md §2.3, §2.9), headless on the
## structure layer, its region codec, the structure authority and PlateLook's
## pure geometry (no scene):
##   * a plate carries a shape (stair step, slope) and the direction it rises
##     toward; only a hard, built block of two steps may;
##   * the region codec writes version 3 and reads versions 1 to 3, each with
##     the flag bits it was written with: shapes round-trip in version 3, a
##     version 2 file with shape bits and a bad shape in version 3 are refused,
##     a plain version 2 file still loads;
##   * the plates op takes a shape per cell (schema: six numbers, hard, two
##     steps) and stores it; a cut through part of a shaped block leaves plain
##     plates, a swap of the whole block keeps its shape;
##   * a stair step is two boxes (the low half one step, the high half the
##     block), a slope a wedge rising toward its direction whose faces are
##     wound as Godot's front faces round outward normals, in all four
##     directions (Codex 2026-10-18).

const ACTOR := "builder"
const SEED := "1"
const REGION := Vector2i(0,0)
const TICK := 100
const NEAR := 0.0001

var checks := 0
var failures := 0
var _clock := 0
var _ids := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	_flags()
	_codec()
	_ops()
	_geometry()
	print("BUILD SHAPE TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _tick() -> int:
	_clock += TICK
	return _clock

static func _stone() -> int:
	return MaterialRegistry.index_of("stone")

func _flags() -> void:
	var stair := StructureLayer.make_plate(_stone(),2,1,false,StructureLayer.SHAPE_STAIR,3)
	check(StructureLayer.shape_of(stair)==StructureLayer.SHAPE_STAIR and StructureLayer.dir_of(stair)==3,"A stair step keeps its shape and direction")
	check(StructureLayer.valid_shape(stair) and not StructureLayer.is_soft(stair),"A hard stair step of two steps is well formed")
	var plain := StructureLayer.unshaped(stair)
	check(StructureLayer.shape_of(plain)==StructureLayer.SHAPE_NONE and StructureLayer.dir_of(plain)==0 and plain.x==stair.x and plain.y==stair.y,
		"Unshaped: the same plate without shape and direction")
	check(not StructureLayer.valid_shape(StructureLayer.make_plate(_stone(),1,1,false,StructureLayer.SHAPE_SLOPE,0)),"A shape needs two steps")
	check(not StructureLayer.valid_shape(StructureLayer.make_plate(_stone(),2,1,true,StructureLayer.SHAPE_SLOPE,0)),"A shape is never soft")
	check(not StructureLayer.valid_shape(Vector4i(_stone(),2,1,3<<StructureLayer.SHAPE_SHIFT)),"An unknown shape is refused")
	check(not StructureLayer.valid_shape(Vector4i(_stone(),2,1,1<<StructureLayer.DIR_SHIFT)),"No direction without a shape")
	check(StructureLayer.make_plate(_stone(),3,1)==Vector4i(_stone(),3,1,0),"A plain plate is what it was")

## The bytes of a region file of `version` with `payload` (as encode writes them).
static func _bytes(version: int, payload: Array) -> PackedByteArray:
	var buffer := StreamPeerBuffer.new()
	buffer.big_endian = false
	buffer.put_data(StructureRegionCodec.MAGIC.to_ascii_buffer())
	buffer.put_u16(version)
	buffer.put_32(REGION.x)
	buffer.put_32(REGION.y)
	buffer.put_data(var_to_bytes(payload))
	var data := buffer.data_array
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	hashing.update(data)
	data.append_array(hashing.finish())
	return data

static func _payload(plate: Vector4i) -> Array:
	return [[Vector2i(0,0),1,[],[[Vector3i(1,4,1),plate]],false]]

func _codec() -> void:
	check(StructureRegionCodec.VERSION==3 and 3 in StructureRegionCodec.VERSIONS and 2 in StructureRegionCodec.VERSIONS,"The codec writes version 3 and reads the older ones")
	var slope := StructureLayer.make_plate(_stone(),2,1,false,StructureLayer.SHAPE_SLOPE,1)
	var owned := {Vector2i(0,0):{"revision":1,"pieces":{},"plates":{Vector3i(1,4,1):slope},"natural":false}}
	var decoded := StructureRegionCodec.decode(StructureRegionCodec.encode(REGION,owned))
	check(not decoded.is_empty() and (decoded.chunks[Vector2i(0,0)].plates as Dictionary).get(Vector3i(1,4,1))==slope,"A slope round-trips in version 3")
	check(StructureRegionCodec.decode(_bytes(2,_payload(slope))).is_empty(),"A version 2 file never carries a shape")
	var plain := StructureLayer.make_plate(_stone(),3,1,true)
	var old := StructureRegionCodec.decode(_bytes(2,_payload(plain)))
	check(not old.is_empty() and (old.chunks[Vector2i(0,0)].plates as Dictionary).get(Vector3i(1,4,1))==plain,"A plain version 2 file still loads")
	check(StructureRegionCodec.decode(_bytes(3,_payload(Vector4i(_stone(),2,1,3<<StructureLayer.SHAPE_SHIFT)))).is_empty(),"An unknown shape fails the file")
	check(StructureRegionCodec.decode(_bytes(3,_payload(StructureLayer.make_plate(_stone(),1,1,false,StructureLayer.SHAPE_STAIR,0)))).is_empty(),
		"A shape of one step fails the file")
	check(StructureRegionCodec.allowed_flags(1)==0 and StructureRegionCodec.allowed_flags(2)==StructureLayer.FLAGS,"Versions 1 and 2 keep their flag bits")

func _intent(builds: StructureAuthority, op: String, fields: Dictionary) -> Dictionary:
	_ids += 1
	var intent := {"intent_id":"i%d" % _ids,"actor":ACTOR,"op":op,"base_revision":builds.revision()}
	intent.merge(fields)
	return builds.submit(intent)

func _ops() -> void:
	var generator := TerracedWorldGenerator.create(WorldSeed.create(SEED),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)
	var authority := TerrainEditAuthority.create(TerrainEdits.new(),TerrainNaturalField.create(generator))
	authority.actor_position = func(_actor: String) -> Variant: return Vector3.ZERO
	authority.gate.clock = _tick
	var builds := StructureAuthority.create(StructureLayer.new(),authority)
	builds.gate.clock = _tick
	var column := Vector2i(2,2)
	var top := authority.height(column)
	var placed := _intent(builds,"plates",{"cells":[[column.x,column.y,top,2,StructureLayer.SHAPE_STAIR,2]],"material":"stone"})
	check(placed.ok,"A stair step is built: %s" % [placed.reason])
	var value := builds.layer.plate(column,top)
	check(StructureLayer.shape_of(value)==StructureLayer.SHAPE_STAIR and StructureLayer.dir_of(value)==2 and value.y==2,"It is stored with its shape and direction")
	var other := Vector2i(4,2)
	var other_top := authority.height(other)
	check(_intent(builds,"plates",{"cells":[[other.x,other.y,other_top,2,StructureLayer.SHAPE_SLOPE,0]],"material":"stone","style":"soft"}).reason=="invalid",
		"A soft shape is refused")
	check(_intent(builds,"plates",{"cells":[[other.x,other.y,other_top,1,StructureLayer.SHAPE_SLOPE,0]],"material":"stone"}).reason=="invalid",
		"A shape of one step is refused")
	check(_intent(builds,"plates",{"cells":[[other.x,other.y,other_top,2,StructureLayer.SHAPE_SLOPE,4]],"material":"stone"}).reason=="invalid",
		"A direction beyond the four is refused")
	# A swap of the whole block keeps its shape; a cut through one step leaves a plain plate.
	var swapped := _intent(builds,"swap",{"cells":[[column.x,column.y,top,top+2]],"material":"cobblestone"})
	var turned := builds.layer.plate(column,top)
	check(swapped.ok and MaterialRegistry.id_of(turned.x)=="cobblestone" and StructureLayer.shape_of(turned)==StructureLayer.SHAPE_STAIR,
		"A swap of the whole block keeps its shape: %s" % [swapped.reason])
	var cut := _intent(builds,"cut",{"cells":[[column.x,column.y,top+1,top+2]]})
	var rest := builds.layer.plate(column,top)
	check(cut.ok and rest.y==1 and StructureLayer.shape_of(rest)==StructureLayer.SHAPE_NONE,"A cut through one step leaves a plain half: %s" % [cut.reason])
	builds.release()

func _geometry() -> void:
	var key := Vector3i(4,8,6)
	var corner := Vector3(key.x*TerrainEdits.COLUMN_METRES,key.y*TerrainEdits.STEP_METRES,key.z*TerrainEdits.COLUMN_METRES)
	var block := StructureLayer.SHAPE_THICKNESS*TerrainEdits.STEP_METRES
	var half := TerrainEdits.COLUMN_METRES*0.5
	# Rising toward +x: the low half on the -x side, the high half on the +x side.
	var boxes := PlateLook.stair_boxes(key,StructureLayer.make_plate(_stone(),2,1,false,StructureLayer.SHAPE_STAIR,0))
	check(boxes.size()==2,"A stair step is two boxes")
	if boxes.size()==2:
		var low: AABB = boxes[0]
		var high: AABB = boxes[1]
		check(absf(low.size.y-block*0.5)<NEAR and absf(high.size.y-block)<NEAR,"Its halves are one step and the whole block high")
		check(absf(low.position.x-corner.x)<NEAR and absf(high.position.x-(corner.x+half))<NEAR,"The high half lies toward the rise")
	var turned := PlateLook.stair_boxes(key,StructureLayer.make_plate(_stone(),2,1,false,StructureLayer.SHAPE_STAIR,3))
	if turned.size()==2:
		check(absf((turned[1] as AABB).position.z-corner.z)<NEAR and absf((turned[0] as AABB).position.z-(corner.z+half))<NEAR,
			"Rising toward -z the high half lies on the -z side")
	var wedge := PlateLook.slope_points(key,StructureLayer.make_plate(_stone(),2,1,false,StructureLayer.SHAPE_SLOPE,1))
	check(wedge.size()==6,"A slope is a wedge of six corners")
	var top_y := -INF
	var top_z := INF
	for point: Vector3 in wedge:
		if point.y>top_y+NEAR:
			top_y = point.y
			top_z = point.z
		elif absf(point.y-top_y)<NEAR: top_z = minf(top_z,point.z)
	check(absf(top_y-(corner.y+block))<NEAR and absf(top_z-(corner.z+TerrainEdits.COLUMN_METRES))<NEAR,"Rising toward +z its top edge lies on the +z side")
	for rise in range(StructureLayer.DIRS.size()):
		var value := StructureLayer.make_plate(_stone(),2,1,false,StructureLayer.SHAPE_SLOPE,rise)
		var centre := Vector3.ZERO
		for point: Vector3 in PlateLook.slope_points(key,value): centre += point/6.0
		var faces := PlateLook.slope_faces(key,value)
		var front := faces.size()==5
		for face: Array in faces:
			var points: Array = face[0]
			var normal: Vector3 = face[1]
			var middle := Vector3.ZERO
			for point: Vector3 in points: middle += point/float(points.size())
			if absf(normal.length()-1.0)>NEAR or (middle-centre).dot(normal)<=0.0: front = false
			# Godot's front faces turn clockwise seen from outside: their
			# right-hand normal points inward.
			for i in range(1,points.size()-1):
				var p0: Vector3 = points[0]
				var p1: Vector3 = points[i]
				var p2: Vector3 = points[i+1]
				if (p1-p0).cross(p2-p0).dot(normal)>=0.0: front = false
		check(front,"Every face of a slope rising toward direction %d is a front face round its outward normal" % rise)
