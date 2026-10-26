extends SceneTree
## The build band (A4.8 part 8 package 6a, build-rework.md §2.1, §2.2, §2.4,
## §2.5), headless:
##   * BuildCatalogue: the band's ids in the concept's order, what is valid,
##     each entry's form, material, piece, name and disc;
##   * FaceAnchor on a BuildSpace: a top, a side face's bands counted up from
##     the face's bottom with the top band whole, a one-step top band, a
##     ceiling a block hangs from, a hollow's floor, a plate's side, a stair's
##     riser as its cell's top, a piece, the contour slack and a hit too far
##     off the column's run; the direction a shape rises away from the figure;
##   * a row: its plate cells at the start band (a block, a half block, a
##     stair step with its direction) and what the authority builds of it on
##     uneven ground;
##   * breaking: the plan per owner (echo, piece, plate band, the ground's top
##     band, under water, a niche, a ceiling) and what the terrain authority
##     makes of it (the top lowered, a niche, a thin roof broken through).

const SEED := "1"
const ACTOR := "solo"
const STEP := TerrainEdits.STEP_METRES
const SIZE := TerrainEdits.COLUMN_METRES
## The flat test ground's top (steps) and the pillar's.
const GROUND := 8
const PILLAR := 12

var checks := 0
var failures := 0
var _ids := 0
var _clock := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	DuskrootLocale.forced = "en"
	DuskrootLocale.apply("en")
	_catalogue()
	_anchors()
	_rows()
	_breaks()
	print("BUILD BAND TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

func _tick() -> int:
	_clock += 1000
	return _clock

func _catalogue() -> void:
	var band := BuildCatalogue.entries(["earth","stone"] as Array[String])
	var expected: Array[String] = ["block:earth","block:stone","shape:half","shape:stair","shape:slope",
		"piece:core","piece:door","piece:window","piece:fence","piece:chest","piece:stairs","piece:ladder"]
	for kind: String in StructureLayer.FURNITURE: expected.append("furn:"+kind)
	expected.append(BuildCatalogue.DIG)
	check(band==expected,"the band holds the blocks, the shapes, the pieces, the furniture and Graben, in that order (%s)" % str(band))
	for id: String in ["block:earth","shape:slope","piece:ladder","furn:bed","tool:dig"]: check(BuildCatalogue.valid(id),"%s is an entry" % id)
	for id: String in ["block:nonsense","block:water","piece:plate","piece:roof_gable","piece:roof_hip","shape:cube","tool:hammer","dig",":earth","earth:block",""]:
		check(not BuildCatalogue.valid(id),"%s is no entry" % id)
	check(BuildCatalogue.form("block:stone")==Vector2i(2,StructureLayer.SHAPE_NONE) and BuildCatalogue.form("shape:half")==Vector2i(1,StructureLayer.SHAPE_NONE)
		and BuildCatalogue.form("shape:stair")==Vector2i(2,StructureLayer.SHAPE_STAIR) and BuildCatalogue.form("shape:slope")==Vector2i(2,StructureLayer.SHAPE_SLOPE),
		"a block is two steps, a half block one, the stair step and the slope two with their shape")
	check(BuildCatalogue.is_cell("block:stone") and BuildCatalogue.is_cell("shape:half") and not BuildCatalogue.is_cell("piece:door") and not BuildCatalogue.is_cell(BuildCatalogue.DIG),
		"blocks and shapes are placed as cells, pieces and Graben are not")
	check(BuildCatalogue.material_of("block:stone")=="stone" and BuildCatalogue.material_of("shape:stair").is_empty(),"a block names its material, a shape takes the last block's")
	check(BuildCatalogue.build_of("piece:door")=="door" and BuildCatalogue.build_of("furn:bed")=="bed" and BuildCatalogue.build_of("block:stone").is_empty(),"pieces and furniture name their kind")
	check(BuildCatalogue.of_build("door")=="piece:door" and BuildCatalogue.of_build("bed")=="furn:bed" and BuildCatalogue.of_build("plate").is_empty(),"a kind finds its entry; the plate has none")
	check(BuildCatalogue.cell_cost("block:stone","stone")=={"stone":2} and BuildCatalogue.cell_cost("shape:half","wood")=={"wood":1} and BuildCatalogue.cell_cost("piece:door","wood").is_empty(),
		"a cell costs a unit of its material per step")
	for id: String in band:
		var title := BuildCatalogue.label(id)
		check(not title.is_empty() and title!=title.to_upper(),"%s has a name (%s)" % [id,title])
		check(AbilityIcons.has(BuildCatalogue.disc(id)),"%s has a disc (%s)" % [id,BuildCatalogue.disc(id)])

## A test ground: flat at GROUND round the origin, a pillar at (2, 2), a
## column one step higher at (3, 3), a hollow [4, 6) under (4, 4), a block on
## (5, 1), a stair step on (5, 5) rising toward +x, a chest on (0, 4).
func _space() -> BuildSpace:
	var generator := TerracedWorldGenerator.create(WorldSeed.create(SEED),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)
	var authority := TerrainEditAuthority.create(TerrainEdits.new(),TerrainNaturalField.create(generator))
	var space := BuildSpace.of(StructureLayer.new(),authority).prospect()
	for z in range(-2,9):
		for x in range(-2,9):
			space.override_height(Vector2i(x,z),GROUND)
			space.override_spans(Vector2i(x,z),PackedInt32Array())
	space.override_height(Vector2i(2,2),PILLAR)
	space.override_height(Vector2i(3,3),GROUND+1)
	space.override_spans(Vector2i(4,4),PackedInt32Array([4,6]))
	space.override_plate(Vector2i(5,1),GROUND,StructureLayer.make_plate(MaterialRegistry.index_of("stone"),2,1))
	space.override_plate(Vector2i(5,5),GROUND,StructureLayer.make_plate(MaterialRegistry.index_of("stone"),2,2,false,StructureLayer.SHAPE_STAIR,0))
	space.override_piece("chest:0:8:4",{"id":"chest:0:8:4","kind":"chest","column":Vector2i(0,4),"level":GROUND,"rot":0,"owner":ACTOR,"data":{}})
	return space

## A point on column `column` (x, z offsets inside it, 0..1) at step height `steps`.
static func _at(column: Vector2i, along: Vector2, steps: float) -> Vector3:
	return Vector3((column.x+along.x)*SIZE,steps*STEP,(column.y+along.y)*SIZE)

func _anchors() -> void:
	var space := _space()
	var top := FaceAnchor.of_hit(space,_at(Vector2i(1,1),Vector2(0.5,0.5),GROUND),Vector3.UP,FaceAnchor.GROUND)
	check(top!=null and top.face==FaceAnchor.Face.UP and top.column==Vector2i(1,1) and top.band==Vector2i(GROUND-2,GROUND)
		and top.air_column==Vector2i(1,1) and top.place_bottom(2)==GROUND and top.top_band(),"a top places on it and breaks its top band")
	# The pillar's west face: its air side is (1, 2) on the ground at GROUND.
	var high := FaceAnchor.of_hit(space,_at(Vector2i(2,2),Vector2(0.0,0.5),GROUND+2.4),Vector3.LEFT,FaceAnchor.GROUND)
	check(high!=null and high.face==FaceAnchor.Face.SIDE and high.side==2 and high.column==Vector2i(2,2) and high.air_column==Vector2i(1,2)
		and high.band==Vector2i(GROUND+2,PILLAR) and high.place_bottom(2)==GROUND+2 and high.top_band(),"a side face's upper band reaches the pillar's top")
	var low := FaceAnchor.of_hit(space,_at(Vector2i(2,2),Vector2(0.0,0.5),GROUND+0.4),Vector3.LEFT,FaceAnchor.GROUND)
	check(low!=null and low.band==Vector2i(GROUND,GROUND+2) and low.place_bottom(2)==GROUND and not low.top_band(),"its lower band counts up from the face's bottom: a niche, a block beside it on the ground")
	# One step above its neighbour: the band is that step.
	var step := FaceAnchor.of_hit(space,_at(Vector2i(3,3),Vector2(0.5,0.0),GROUND+0.5),Vector3.FORWARD,FaceAnchor.GROUND)
	check(step!=null and step.side==3 and step.air_column==Vector2i(3,2) and step.band==Vector2i(GROUND,GROUND+1) and step.top_band(),"a face one step high is one band of one step")
	# The hollow under (4, 4): its ceiling and its floor.
	var ceiling := FaceAnchor.of_hit(space,_at(Vector2i(4,4),Vector2(0.5,0.5),6),Vector3.DOWN,FaceAnchor.GROUND)
	check(ceiling!=null and ceiling.face==FaceAnchor.Face.DOWN and ceiling.band==Vector2i(6,8) and ceiling.place_bottom(2)==4 and not ceiling.top_band(),
		"a ceiling breaks upward from its bottom and a block hangs from it")
	var floor := FaceAnchor.of_hit(space,_at(Vector2i(4,4),Vector2(0.5,0.5),4),Vector3.UP,FaceAnchor.GROUND)
	check(floor!=null and floor.band==Vector2i(2,4) and floor.place_bottom(2)==4 and not floor.top_band(),"a hollow's floor is no top band")
	# The block on (5, 1): its west face places beside it on the ground.
	var block := FaceAnchor.of_hit(space,_at(Vector2i(5,1),Vector2(0.0,0.5),GROUND+1.0),Vector3.LEFT,FaceAnchor.PLATE)
	check(block!=null and block.owner==FaceAnchor.PLATE and block.plate==Vector3i(5,GROUND,1) and block.band==Vector2i(GROUND,GROUND+2)
		and block.air_column==Vector2i(4,1) and block.place_bottom(2)==GROUND,"a plate's side names the plate and places beside it")
	# The stair step's riser faces its own lower tread: that cell's top.
	var riser := FaceAnchor.of_hit(space,_at(Vector2i(5,5),Vector2(0.5,0.5),GROUND+1.6),Vector3.LEFT,FaceAnchor.PLATE)
	check(riser!=null and riser.face==FaceAnchor.Face.UP and riser.air_column==Vector2i(5,5) and riser.place_bottom(2)==GROUND+2,"a stair's riser is its cell's top")
	var chest := FaceAnchor.of_hit(space,_at(Vector2i(0,4),Vector2(0.5,0.5),GROUND+1.6),Vector3.UP,FaceAnchor.PIECE)
	check(chest!=null and chest.owner==FaceAnchor.PIECE and chest.piece=="chest:0:8:4" and chest.place_bottom(2)==GROUND+2,"a piece is found by its span")
	var nothing := FaceAnchor.of_hit(space,_at(Vector2i(1,0),Vector2(0.5,0.5),GROUND+1.6),Vector3.UP,FaceAnchor.PIECE)
	check(nothing==null,"a piece hit where no piece stands has no anchor")
	# The contour: a hit a step above the stored top still finds it, one far off none.
	var contour := FaceAnchor.of_hit(space,_at(Vector2i(1,1),Vector2(0.5,0.5),GROUND+1.2),Vector3.UP,FaceAnchor.GROUND)
	check(contour!=null and contour.band==Vector2i(GROUND-2,GROUND),"a ground hit within the contour's slack takes its column's top")
	check(FaceAnchor.of_hit(space,_at(Vector2i(1,1),Vector2(0.5,0.5),GROUND+6.0),Vector3.UP,FaceAnchor.GROUND)==null,"a hit far off every run has no anchor")
	# A stair step or slope rises away from the figure.
	check(FaceAnchor.away(Vector3.ZERO,Vector2i(4,0))==0 and FaceAnchor.away(Vector3.ZERO,Vector2i(0,4))==1 and FaceAnchor.away(Vector3.ZERO,Vector2i(-4,0))==2
		and FaceAnchor.away(Vector3.ZERO,Vector2i(0,-4))==3,"a shape rises away from the figure along the dominant axis")

## A bare tool (no app, no world) holding a row.
func _tool(entry: String, path: Array[Vector2i], bottom: int, dir: int) -> RiftTool:
	var tool := RiftTool.new()
	tool.strokes.tool = tool
	tool.entry = entry
	tool.path = path
	tool.base_level = bottom
	tool.shape_dir = dir
	return tool

func _rows() -> void:
	var path: Array[Vector2i] = [Vector2i(1,6),Vector2i(2,6),Vector2i(2,6),Vector2i(3,6),Vector2i(4,6)]
	var blocks := _tool("block:stone",path,GROUND,2)
	check(blocks.strokes.row_cells()==[[1,6,GROUND,2,0,0],[2,6,GROUND,2,0,0],[3,6,GROUND,2,0,0],[4,6,GROUND,2,0,0]],"a row of blocks holds every cell passed once, at the start band")
	var halves := _tool("shape:half",path,GROUND,2)
	check(halves.strokes.row_cells()[0]==[1,6,GROUND,1,0,0],"a half block is one step")
	var stairs := _tool("shape:stair",path,GROUND,2)
	check(stairs.strokes.row_cells()[0]==[1,6,GROUND,2,StructureLayer.SHAPE_STAIR,2],"a stair step carries its direction")
	var door := _tool("piece:door",path,GROUND,2)
	check(door.strokes.row_cells().is_empty(),"a piece is no row of cells")
	for tool: RiftTool in [blocks,halves,stairs,door]: tool.free()
	# On uneven ground: a column higher than the band is skipped, a lower one
	# holds beside it.
	var generator := TerracedWorldGenerator.create(WorldSeed.create(SEED),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)
	var authority := TerrainEditAuthority.create(TerrainEdits.new(),TerrainNaturalField.create(generator))
	authority.actor_position = func(_actor: String) -> Variant: return Vector3.ZERO
	authority.gate.clock = _tick
	var builds := StructureAuthority.create(StructureLayer.new(),authority)
	builds.gate.clock = _tick
	for entry: Array in [[1,GROUND],[2,PILLAR],[3,GROUND-2],[4,GROUND]]:
		authority.edits.set_column(Vector2i(int(entry[0]),6),Vector3i(int(entry[1]),TerrainEdits.HARD,TerrainEdits.NO_WATER),1)
	authority.edits.revision = maxi(authority.edits.revision,1)
	var row := _tool("block:stone",path,GROUND,0)
	var result := _structure(builds,"plates",{"cells":row.strokes.row_cells(),"material":"stone"})
	row.free()
	check(result.ok and (result.plates as Array).size()==3 and str(result.skipped)=="occupied_structure",
		"the row builds where it lies in air and skips the higher column: %s %s" % [result.reason,str(result.get("plates",[]))])
	check(builds.layer.plate(Vector2i(3,6),GROUND).y==2 and builds.layer.plate_levels(Vector2i(2,6)).is_empty(),"the cell over the lower column floats at the band, held beside the pillar")
	builds.release()

func _structure(builds: StructureAuthority, op: String, fields: Dictionary) -> Dictionary:
	_ids += 1
	var intent := {"intent_id":"b%d" % _ids,"actor":ACTOR,"op":op,"base_revision":builds.revision()}
	intent.merge(fields)
	return builds.submit(intent)

func _terrain(authority: TerrainEditAuthority, fields: Dictionary) -> Dictionary:
	_ids += 1
	var target: Array = fields.targets[0]
	var intent := {"intent_id":"t%d" % _ids,"actor":ACTOR,"center":[target[0],target[1]],"size":1,"style":"hard","base_revision":authority.revision()}
	intent.merge(fields)
	return authority.submit(intent)

func _breaks() -> void:
	var space := _space()
	var top := FaceAnchor.of_hit(space,_at(Vector2i(1,1),Vector2(0.5,0.5),GROUND),Vector3.UP,FaceAnchor.GROUND)
	check(RiftToolBreak.plan(top,"echo:1",false,GROUND)=={RiftToolBreak.STRUCTURE:{"op":"remove","ids":["echo:1"]}},"an echo by the aimed top is taken first")
	check(RiftToolBreak.plan(top,"",false,GROUND)=={RiftToolBreak.TERRAIN:{"op":"set","fit":"cut","targets":[[1,1,GROUND-2]]}},"the top band lowers the column")
	check(RiftToolBreak.plan(top,"",true,GROUND)=={RiftToolBreak.TERRAIN:{"op":"set","fit":"cut","targets":[[1,1,GROUND]]}},"under water the click scoops and the bed stays")
	var low := FaceAnchor.of_hit(space,_at(Vector2i(2,2),Vector2(0.0,0.5),GROUND+0.4),Vector3.LEFT,FaceAnchor.GROUND)
	check(RiftToolBreak.plan(low,"",false,PILLAR)=={RiftToolBreak.TERRAIN:{"op":TerrainHollowOps.OP,"targets":[[2,2,GROUND,GROUND+2]]}},"a band under the top is a niche")
	var ceiling := FaceAnchor.of_hit(space,_at(Vector2i(4,4),Vector2(0.5,0.5),6),Vector3.DOWN,FaceAnchor.GROUND)
	check(RiftToolBreak.plan(ceiling,"",false,GROUND)=={RiftToolBreak.TERRAIN:{"op":TerrainHollowOps.OP,"targets":[[4,4,6,8]]}},"a ceiling is carved upward")
	var block := FaceAnchor.of_hit(space,_at(Vector2i(5,1),Vector2(0.0,0.5),GROUND+1.0),Vector3.LEFT,FaceAnchor.PLATE)
	check(RiftToolBreak.plan(block,"",false,GROUND)=={RiftToolBreak.STRUCTURE:{"op":"cut","cells":[[5,1,GROUND,GROUND+2]]}},"a plate's band is cut")
	var chest := FaceAnchor.of_hit(space,_at(Vector2i(0,4),Vector2(0.5,0.5),GROUND+1.6),Vector3.UP,FaceAnchor.PIECE)
	check(RiftToolBreak.plan(chest,"",false,GROUND)=={RiftToolBreak.STRUCTURE:{"op":"remove","ids":["chest:0:8:4"]}},"a piece is removed")
	# What the terrain authority makes of the plans.
	var generator := TerracedWorldGenerator.create(WorldSeed.create(SEED),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)
	var authority := TerrainEditAuthority.create(TerrainEdits.new(),TerrainNaturalField.create(generator))
	authority.actor_position = func(_actor: String) -> Variant: return Vector3.ZERO
	authority.gate.clock = _tick
	var column := Vector2i(1,1)
	authority.edits.set_column(column,Vector3i(PILLAR,TerrainEdits.HARD,TerrainEdits.NO_WATER),1)
	authority.edits.revision = maxi(authority.edits.revision,1)
	var lowered := _terrain(authority,{"op":"set","fit":"cut","targets":[[column.x,column.y,PILLAR-2]]})
	check(lowered.ok and authority.height(column)==PILLAR-2,"breaking the top band lowers the top by a block: %s" % lowered.reason)
	var niche := _terrain(authority,{"op":TerrainHollowOps.OP,"targets":[[column.x,column.y,4,6]]})
	check(niche.ok and authority.hollows.spans(column)==PackedInt32Array([4,6]) and authority.height(column)==PILLAR-2,"a niche opens a span of its band and keeps the top: %s" % niche.reason)
	# Lowered to less than TerrainHollows.ROOF over the niche, the roof falls.
	var through := _terrain(authority,{"op":"set","fit":"cut","targets":[[column.x,column.y,6+TerrainHollows.ROOF-1]]})
	check(through.ok and authority.height(column)==4 and authority.hollows.spans(column).is_empty(),"a top broken down to a thin roof breaks through into the niche: %d %s" % [authority.height(column),str(authority.hollows.spans(column))])
