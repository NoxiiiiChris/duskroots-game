extends SceneTree
## The build band (A4.8 part 8 packages 6a, 4b, 6b and 6d, build-rework.md §2.1,
## §2.2, §2.4, §2.5), headless:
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
##   * breaking: the plan per owner (echo, piece, plate band, a band of the
##     ground) and the terrain op "break" (package 4b): the top lowered by a
##     block, a niche under it, a roof of ROOF holding and a thinner one
##     falling, the bed under water broken and its water scooped by the op
##     "scoop" (package 8), the locks by interval (a chest's band
##     stays, a band far under it breaks; a cut over a tunnel holding a chest),
##     one band per column;
##   * a held right click (package 8, RiftToolHold): the aimed cell at once,
##     then one each beat as the aim moves (up a column too), waiting while
##     the cell's chunk is rebuilt, a refusal said once and not sent again,
##     the gate's rate tried again, the water held and let go once; one
##     gesture is one undo step;
##   * the ghosts (package 6d): every preview layer draws with a ghost shader
##     that cuts per fragment, the StandardMaterial3D ghost looks are gone, a
##     stair step's and a slope's ghost has its shape, a fence's ghost takes
##     the aimed column while idle and the row while drawn; the aimed cell's
##     projection (package 8) draws on the rebuilt surface with the cuts, has
##     a colour per state and goes with the tool's visibility;
##   * the preview's verdict (package 8): the authorities' read-only checks
##     (a block without stock, out of reach, on an occupied cell, a protected
##     ground band), asked again when the stock, the figure or a revision
##     changes, changing nothing;
##   * the build sounds (audio check 2026-10-26): a block placed or broken
##     sounds in its own material, read from the edit's result, and the
##     copper, iron and silver blocks as metal.

const SEED := "1"
const ACTOR := "solo"
## A second player, for what happens between two steps of a gesture.
const OTHER := "other"
const STEP := TerrainEdits.STEP_METRES
const SIZE := TerrainEdits.COLUMN_METRES
## The flat test ground's top (steps) and the pillar's.
const GROUND := 8
const PILLAR := 12
## The lowest floor of a column filled with TerrainHollows.MAX_SPANS hollows.
const FULL_FLOOR := -60
## Chunk rings round the origin searched for an open pond.
const POND_RINGS := 12

## The sounds' world as test doubles: the app with its tool's chosen material
## (stone) and the audio that records what it plays.
class FakeTool extends RefCounted:
	var material := "stone"
class FakeAudio extends Node:
	var played: Array[StringName] = []
	func play(id: StringName, _at: Variant = null) -> void:
		played.append(id)
class FakeApp extends Node:
	var tool: FakeTool
	var audio: FakeAudio
	var player: Node3D = null

## The water model as a test double: counts its solves and the columns of each.
class CountingWater extends TerrainWater:
	var solves: Array[Array] = []
	func update(changed: Array) -> Array[Vector2i]:
		solves.append(changed.duplicate())
		var none: Array[Vector2i] = []
		return none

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
	_holds()
	_ghosts()
	_verdicts()
	_sounds()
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
		and top.air_column==Vector2i(1,1) and top.place_bottom(2)==GROUND,"a top places on it and breaks its top band")
	# The pillar's west face: its air side is (1, 2) on the ground at GROUND.
	var high := FaceAnchor.of_hit(space,_at(Vector2i(2,2),Vector2(0.0,0.5),GROUND+2.4),Vector3.LEFT,FaceAnchor.GROUND)
	check(high!=null and high.face==FaceAnchor.Face.SIDE and high.side==2 and high.column==Vector2i(2,2) and high.air_column==Vector2i(1,2)
		and high.band==Vector2i(GROUND+2,PILLAR) and high.place_bottom(2)==GROUND+2,"a side face's upper band reaches the pillar's top")
	var low := FaceAnchor.of_hit(space,_at(Vector2i(2,2),Vector2(0.0,0.5),GROUND+0.4),Vector3.LEFT,FaceAnchor.GROUND)
	check(low!=null and low.band==Vector2i(GROUND,GROUND+2) and low.place_bottom(2)==GROUND,"its lower band counts up from the face's bottom: a niche, a block beside it on the ground")
	# One step above its neighbour: the band is that step.
	var step := FaceAnchor.of_hit(space,_at(Vector2i(3,3),Vector2(0.5,0.0),GROUND+0.5),Vector3.FORWARD,FaceAnchor.GROUND)
	check(step!=null and step.side==3 and step.air_column==Vector2i(3,2) and step.band==Vector2i(GROUND,GROUND+1),"a face one step high is one band of one step")
	# The hollow under (4, 4): its ceiling and its floor.
	var ceiling := FaceAnchor.of_hit(space,_at(Vector2i(4,4),Vector2(0.5,0.5),6),Vector3.DOWN,FaceAnchor.GROUND)
	check(ceiling!=null and ceiling.face==FaceAnchor.Face.DOWN and ceiling.band==Vector2i(6,8) and ceiling.place_bottom(2)==4,
		"a ceiling breaks upward from its bottom and a block hangs from it")
	var floor := FaceAnchor.of_hit(space,_at(Vector2i(4,4),Vector2(0.5,0.5),4),Vector3.UP,FaceAnchor.GROUND)
	check(floor!=null and floor.band==Vector2i(2,4) and floor.place_bottom(2)==4,"a hollow's floor breaks downward and places on it")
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
	# A wall met from behind (its collision wound toward the rock, found in a
	# cave 2026-10-26) is read from the ray's side.
	check(RiftToolAim.facing(Vector3.RIGHT,Vector3(1.0,-0.5,0.2))==Vector3.LEFT and RiftToolAim.facing(Vector3.LEFT,Vector3(1.0,-0.5,0.2))==Vector3.LEFT
		and RiftToolAim.facing(Vector3.UP,Vector3.DOWN)==Vector3.UP,"a face met from behind turns its normal toward the ray")
	var behind := FaceAnchor.of_hit(space,_at(Vector2i(2,2),Vector2(0.0,0.5),GROUND+2.4),RiftToolAim.facing(Vector3.RIGHT,Vector3(1.0,-0.5,0.0)),FaceAnchor.GROUND)
	check(behind!=null and behind.column==Vector2i(2,2) and behind.air_column==Vector2i(1,2),"so the pillar's west face hit from behind still places beside it")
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

func _terrain(authority: TerrainEditAuthority, fields: Dictionary, actor: String = ACTOR) -> Dictionary:
	_ids += 1
	var target: Array = fields.targets[0]
	var intent := {"intent_id":"t%d" % _ids,"actor":actor,"center":[target[0],target[1]],"size":1,"style":"hard","base_revision":authority.revision()}
	intent.merge(fields)
	return authority.submit(intent)

func _breaks() -> void:
	var space := _space()
	var top := FaceAnchor.of_hit(space,_at(Vector2i(1,1),Vector2(0.5,0.5),GROUND),Vector3.UP,FaceAnchor.GROUND)
	check(RiftToolBreak.plan(top,"echo:1")=={RiftToolBreak.STRUCTURE:{"op":"remove","ids":["echo:1"]}},"an echo by the aimed top is taken first")
	check(RiftToolBreak.plan(top,"")=={RiftToolBreak.TERRAIN:{"op":TerrainHollowOps.BREAK,"targets":[[1,1,GROUND-2,GROUND]]}},"a band of the ground goes to the terrain's break")
	var low := FaceAnchor.of_hit(space,_at(Vector2i(2,2),Vector2(0.0,0.5),GROUND+0.4),Vector3.LEFT,FaceAnchor.GROUND)
	check(RiftToolBreak.plan(low,"")=={RiftToolBreak.TERRAIN:{"op":TerrainHollowOps.BREAK,"targets":[[2,2,GROUND,GROUND+2]]}},"so does a band under the top")
	var ceiling := FaceAnchor.of_hit(space,_at(Vector2i(4,4),Vector2(0.5,0.5),6),Vector3.DOWN,FaceAnchor.GROUND)
	check(RiftToolBreak.plan(ceiling,"")=={RiftToolBreak.TERRAIN:{"op":TerrainHollowOps.BREAK,"targets":[[4,4,6,8]]}},"and a hollow's ceiling")
	var block := FaceAnchor.of_hit(space,_at(Vector2i(5,1),Vector2(0.0,0.5),GROUND+1.0),Vector3.LEFT,FaceAnchor.PLATE)
	check(RiftToolBreak.plan(block,"")=={RiftToolBreak.STRUCTURE:{"op":"cut","cells":[[5,1,GROUND,GROUND+2]]}},"a plate's band is cut")
	var chest := FaceAnchor.of_hit(space,_at(Vector2i(0,4),Vector2(0.5,0.5),GROUND+1.6),Vector3.UP,FaceAnchor.PIECE)
	check(RiftToolBreak.plan(chest,"")=={RiftToolBreak.STRUCTURE:{"op":"remove","ids":["chest:0:8:4"]}},"a piece is removed")
	# The terrain authority's break (package 4b), its locks wired as a world wires them.
	var generator := TerracedWorldGenerator.create(WorldSeed.create(SEED),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)
	var authority := TerrainEditAuthority.create(TerrainEdits.new(),TerrainNaturalField.create(generator))
	authority.actor_position = func(_actor: String) -> Variant: return Vector3.ZERO
	authority.gate.clock = _tick
	var builds := StructureAuthority.create(StructureLayer.new(),authority)
	builds.gate.clock = _tick
	authority.locked = builds.terrain_locked
	authority.guarded = builds.terrain_guarded
	authority.bears = builds.terrain_bears
	var column := Vector2i(1,1)
	var wet := Vector2i(2,1)
	var under_chest := Vector2i(3,1)
	var tunnel := Vector2i(4,1)
	for entry: Array in [[column,PILLAR,TerrainEdits.NO_WATER],[wet,GROUND,GROUND+2],[under_chest,GROUND,TerrainEdits.NO_WATER],[tunnel,PILLAR,TerrainEdits.NO_WATER]]:
		authority.edits.set_column(entry[0],Vector3i(int(entry[1]),TerrainEdits.HARD,int(entry[2])),1)
	authority.hollows.set_spans(tunnel,PackedInt32Array([4,8]),1)
	authority.edits.revision = maxi(authority.edits.revision,1)
	builds.layer.put_piece(_chest(under_chest,GROUND),2)
	builds.layer.put_piece(_chest(tunnel,4),2)
	var lowered := _terrain(authority,{"op":TerrainHollowOps.BREAK,"targets":[[column.x,column.y,PILLAR-2,PILLAR]]})
	check(lowered.ok and authority.height(column)==PILLAR-2 and authority.hollows.spans(column).is_empty(),"breaking the top band lowers the top by a block: %s" % lowered.reason)
	var niche := _terrain(authority,{"op":TerrainHollowOps.BREAK,"targets":[[column.x,column.y,4,6]]})
	check(niche.ok and authority.hollows.spans(column)==PackedInt32Array([4,6]) and authority.height(column)==PILLAR-2,"a band under the top opens a niche and keeps the top: %s" % niche.reason)
	var keeps := _terrain(authority,{"op":TerrainHollowOps.BREAK,"targets":[[column.x,column.y,PILLAR-4,PILLAR-2]]})
	check(keeps.ok and authority.height(column)==PILLAR-4 and authority.hollows.spans(column)==PackedInt32Array([4,6]),"a roof of TerrainHollows.ROOF over the niche holds")
	var through := _terrain(authority,{"op":TerrainHollowOps.BREAK,"targets":[[column.x,column.y,PILLAR-6,PILLAR-4]]})
	check(through.ok and authority.height(column)==4 and authority.hollows.spans(column).is_empty(),"a top broken onto the niche's roof falls into it: %d %s" % [authority.height(column),str(authority.hollows.spans(column))])
	check((lowered.opened as Array).is_empty() and (niche.opened as Array).is_empty() and (keeps.opened as Array).is_empty() and through.opened==[column],
		"only the break that falls into the niche below reports its roof opened (the ground caving in, user 2026-10-29)")
	# Water (package 8, user 2026-10-27): a scoop gathers it and edits
	# nothing; a break under it takes the bed like any ground.
	var revision := authority.revision()
	var scoop := _terrain(authority,{"op":TerrainScoop.OP,"targets":[[wet.x,wet.y,GROUND]]})
	check(scoop.ok and authority.height(wet)==GROUND and authority.revision()==revision and int(scoop.matter.water)>0 and int((scoop.matter.dissolved as Dictionary).get("water",0))>0,
		"a scoop gathers the water standing over the bed and edits nothing: %s" % scoop.reason)
	check(_terrain(authority,{"op":TerrainScoop.OP,"targets":[[column.x,column.y,authority.height(column)]]}).reason==TerrainScoop.NO_WATER,"on dry ground there is nothing to scoop")
	check(_terrain(authority,{"op":TerrainScoop.OP,"targets":[[wet.x,wet.y,GROUND],[wet.x,wet.y,GROUND]]}).reason=="invalid","a scoop names one column")
	var dug_bed := _terrain(authority,{"op":TerrainHollowOps.BREAK,"targets":[[wet.x,wet.y,GROUND-2,GROUND]]})
	check(dug_bed.ok and authority.height(wet)==GROUND-2 and int(dug_bed.matter.water)==0,"under water the bed breaks like any ground: %s" % dug_bed.reason)
	# The water model's water and a tunnel's liquid are scooped too; lava is no water.
	var model := TerrainWater.new()
	authority.liquids = model
	var pond := Vector2i(5,3)
	model.columns[pond] = Vector4i(authority.height(pond)+2,authority.height(pond),TerrainWater.FLAG_POOL,0)
	model.below[Vector3i(tunnel.x,tunnel.y,4)] = Vector4i(6,4,TerrainWater.FLAG_POOL,0)
	var hot := Vector2i(6,3)
	model.columns[hot] = Vector4i(authority.height(hot)+2,authority.height(hot),TerrainWater.FLAG_POOL|TerrainWater.FLAG_LAVA,0)
	check(TerrainScoop.depth_at(authority,pond,authority.height(pond))==2 and TerrainScoop.depth_at(authority,tunnel,4)==2 and TerrainScoop.depth_at(authority,hot,authority.height(hot))<0,
		"the water model's pool and a tunnel's water are scooped, lava is not")
	# A tunnel's ceiling (Codex, H5): its anchor's air bottom is the hollow's
	# upper bound, rock; the scoop reads the step under it, so a lake over the
	# roof is not scooped through it and the cave's own water is.
	var roofed := Vector2i(6,1)
	authority.edits.set_column(roofed,Vector3i(PILLAR,TerrainEdits.HARD,PILLAR+2),1)
	authority.hollows.set_spans(roofed,PackedInt32Array([4,8]),1)
	var roof := FaceAnchor.of_hit(BuildSpace.of(builds.layer,authority),_at(roofed,Vector2(0.5,0.5),8),Vector3.DOWN,FaceAnchor.GROUND)
	check(roof!=null and roof.face==FaceAnchor.Face.DOWN and roof.air_bottom==8,"the tunnel's ceiling is a DOWN face over the hollow")
	var scoop_roof := RiftToolBreak.scoop_plan(roof) if roof!=null else {"targets":[[roofed.x,roofed.y,8]]}
	check(_terrain(authority,scoop_roof).reason==TerrainScoop.NO_WATER,"under a lake over the roof a dry cave's ceiling has nothing to scoop")
	model.below[Vector3i(roofed.x,roofed.y,4)] = Vector4i(8,4,TerrainWater.FLAG_POOL,0)
	var flooded := _terrain(authority,scoop_roof)
	check(flooded.ok and int(flooded.matter.water)>0,"a flooded cave's ceiling scoops the cave's water: %s" % flooded.reason)
	model.below[Vector3i(roofed.x,roofed.y,4)] = Vector4i(6,4,TerrainWater.FLAG_POOL,0)
	check(_terrain(authority,scoop_roof).reason==TerrainScoop.NO_WATER and TerrainScoop.depth_at(authority,roofed,4)==2,"over a low pool the ceiling is dry, the pool's floor is not")
	check(TerrainScoop.depth_at(authority,roofed,PILLAR)==2 and TerrainScoop.depth_at(authority,roofed,PILLAR+3)<0,"the lake over the roof stands at its top, not over its waterline")
	authority.liquids = null
	# An open pond (TerrainPools, a look on level ground; user 2026-10-27:
	# scooped like a lake), the dry ground beside it not.
	var pond_pool := _open_pond(generator)
	check(not pond_pool.is_empty(),"seed %s holds an open pond near the origin" % SEED)
	if not pond_pool.is_empty():
		var in_pond := TerrainEdits.column_at(float(pond_pool.x),float(pond_pool.z))
		var beside := TerrainEdits.column_at(float(pond_pool.x)+float(pond_pool.radius)*2.0,float(pond_pool.z))
		check(TerrainScoop.depth_at(authority,in_pond,authority.height(in_pond))>=0 and TerrainScoop.depth_at(authority,beside,authority.height(beside))<0,
			"an open pond's water is scooped, the ground beside it is dry (%s)" % in_pond)
	# The scoop's keys: the sprint key (Shift) with the right click, LB with
	# the pad's LT; the chord marks LB taken, so its release turns no piece.
	InputBindings.install()
	var keys := RiftToolInput.new(RiftTool.new())
	var trigger := InputEventJoypadMotion.new()
	trigger.axis = JOY_AXIS_TRIGGER_LEFT
	trigger.axis_value = 1.0
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	check(not keys._scooping(trigger) and not keys._scooping(right),"without the modifier the second button breaks")
	Input.action_press("tool_chord")
	Input.action_press("sprint")
	check(keys._scooping(trigger) and keys._scooping(right),"LB with LT and Shift with the right click scoop")
	Input.action_release("tool_chord")
	Input.action_release("sprint")
	keys.tool.free()
	check(_terrain(authority,{"op":TerrainHollowOps.BREAK,"targets":[[under_chest.x,under_chest.y,GROUND-2,GROUND]]}).reason=="protected","the band a chest stands on stays")
	var below := _terrain(authority,{"op":TerrainHollowOps.BREAK,"targets":[[under_chest.x,under_chest.y,2,4]]})
	check(below.ok and authority.hollows.spans(under_chest)==PackedInt32Array([2,4]),"a band far under it may be broken (locks by interval): %s" % below.reason)
	check(_terrain(authority,{"op":"set","fit":"cut","targets":[[under_chest.x,under_chest.y,GROUND-2]]}).reason=="protected","a cut keeps the top a chest stands on")
	var over := _terrain(authority,{"op":"set","fit":"cut","targets":[[tunnel.x,tunnel.y,PILLAR-2]]})
	check(over.ok and authority.height(tunnel)==PILLAR-2,"a cut may lower the ground over a tunnel that holds a chest: %s" % over.reason)
	# Regressions (Codex 2026-10-26): no cut or break takes the tunnel's floor
	# the chest stands on; a column with the most hollows still breaks its top.
	check(_terrain(authority,{"op":"set","fit":"cut","targets":[[tunnel.x,tunnel.y,2]]}).reason=="protected","a cut down through the floor a chest stands on is refused")
	check(_terrain(authority,{"op":TerrainHollowOps.BREAK,"targets":[[tunnel.x,tunnel.y,2,4]]}).reason=="protected","so is a break of the band under that floor")
	var full := Vector2i(6,1)
	var spans := PackedInt32Array()
	for i in range(TerrainHollows.MAX_SPANS):
		spans.append(FULL_FLOOR+4*i)
		spans.append(FULL_FLOOR+4*i+2)
	authority.edits.set_column(full,Vector3i(PILLAR,TerrainEdits.HARD,TerrainEdits.NO_WATER),authority.edits.revision+1)
	authority.hollows.set_spans(full,spans,authority.edits.revision+1)
	authority.edits.revision += 1
	var crowded := _terrain(authority,{"op":TerrainHollowOps.BREAK,"targets":[[full.x,full.y,PILLAR-2,PILLAR]]})
	check(crowded.ok and authority.height(full)==PILLAR-2 and authority.hollows.spans(full)==spans,"a column holding the most hollows breaks its top band: %s" % crowded.reason)
	# A gesture's parts hold the water back and solve it once (Codex
	# 2026-10-26: a plate cut out of a barrier lets no water onto the ground
	# the terrain part decides on); holds of two owners stack, and only an
	# owner ends its own (Codex 2026-10-27).
	var plate_column := Vector2i(1,3)
	var dry := Vector2i(2,3)
	builds.layer.put_plate(plate_column,authority.height(plate_column),StructureLayer.make_plate(MaterialRegistry.index_of("stone"),2,7),builds.revision()+1)
	var water := CountingWater.new()
	authority.liquids = water
	authority.hold_flow("gesture")
	authority.hold_flow("other")
	var cut := _structure(builds,"cut",{"cells":[[plate_column.x,plate_column.y,authority.height(plate_column),authority.height(plate_column)+2]]})
	var dug := _terrain(authority,{"op":TerrainHollowOps.BREAK,"targets":[[dry.x,dry.y,authority.height(dry)-2,authority.height(dry)]]})
	check(cut.ok and dug.ok and water.solves.is_empty(),"while held no part solves the water: %s %s" % [cut.reason,dug.reason])
	check(authority.release_flow("stranger").is_empty() and authority.release_flow("gesture").is_empty() and water.solves.is_empty() and authority.flow_held(),
		"a release by one who holds nothing, or while another still holds, solves nothing")
	authority.release_flow("other")
	check(not authority.flow_held() and water.solves.size()==1 and (water.solves[0] as Array).has(plate_column) and (water.solves[0] as Array).has(dry),"the release solves it once over both parts' columns (%s)" % str(water.solves))
	_terrain(authority,{"op":TerrainHollowOps.BREAK,"targets":[[dry.x,dry.y,authority.height(dry)-2,authority.height(dry)]]})
	check(water.solves.size()==2,"and the water moves with every edit again")
	authority.liquids = null
	check(_terrain(authority,{"op":TerrainHollowOps.BREAK,"targets":[[column.x,column.y,2,4,6]]}).reason=="invalid" and _terrain(authority,{"op":TerrainHollowOps.BREAK,"targets":[[column.x,column.y,2]]}).reason=="invalid",
		"a break names exactly one band per column")
	builds.release()

## The first open pond of the chunks round the origin, {} without one.
static func _open_pond(generator: TerracedWorldGenerator) -> Dictionary:
	for ring in range(POND_RINGS):
		for z in range(-ring,ring+1):
			for x in range(-ring,ring+1):
				if maxi(absi(x),absi(z))!=ring: continue
				for pool: Dictionary in TerrainPools.of(generator,ChunkCoord.create(x,z)):
					if TerrainPools.open_water(pool): return pool
	return {}

func _chest(column: Vector2i, level: int) -> Dictionary:
	return {"id":"chest:%d:%d:%d" % [column.x,level,column.y],"kind":"chest","column":column,"level":level,"rot":0,"owner":ACTOR,"data":{"matter":{}}}

## A held right click (package 8, user 2026-10-27, RiftToolHold): the aimed
## cell at once, then a cell each BREAK_INTERVAL_S as the aim moves, up the
## same column too; held still it waits while the cell's chunk is rebuilt; a
## refused cell is said once and not sent again, the gate's "rate" is tried
## again; its end lets the water go. Its steps join into one undo step
## (WorldUndo's gesture).
func _holds() -> void:
	var generator := TerracedWorldGenerator.create(WorldSeed.create(SEED),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)
	var authority := TerrainEditAuthority.create(TerrainEdits.new(),TerrainNaturalField.create(generator))
	var world := GeneratedWorld.new()
	world.authority = authority
	var tool := RiftTool.new()
	tool.world = world
	var hold := tool.hold
	hold.tool = tool
	var sent: Array[String] = []
	var answers := {}
	var rebuilt := {}
	hold.breaks = func(face: FaceAnchor) -> Dictionary:
		sent.append(face.key())
		return answers.get(face.key(),{"ok":true})
	hold.settling = func(column: Vector2i) -> bool: return rebuilt.has(column)
	var cues: Array[bool] = []
	hold.cue = func() -> void: cues.append(bool(tool.last_result.get("ok",false)))
	var low := _top(Vector2i(1,1))
	var up := _top(Vector2i(1,1))
	up.band = Vector2i(GROUND,GROUND+2)
	tool.anchor = low
	hold.begin()
	check(hold.active() and sent==[low.key()] and authority.flow_held(),"the press breaks the aimed cell at once and holds the water")
	tool.anchor = up
	hold.tick(RiftToolHold.BREAK_INTERVAL_S*0.5)
	check(sent.size()==1,"the next cell waits for the pace")
	hold.tick(RiftToolHold.BREAK_INTERVAL_S)
	check(sent==[low.key(),up.key()],"then breaks, up the same column too")
	check(cues==[true],"only the hold's first accepted cell confirms with the cue (user 2026-10-29)")
	rebuilt[Vector2i(1,1)] = true
	tool.anchor = _top(Vector2i(1,1))
	hold.tick(RiftToolHold.BREAK_INTERVAL_S*2.0)
	check(sent.size()==2,"held still, it waits while the cell's chunk is rebuilt")
	rebuilt.clear()
	var refused := _top(Vector2i(2,2))
	answers[refused.key()] = {"ok":false,"reason":"protected"}
	tool.anchor = refused
	hold.tick(RiftToolHold.BREAK_INTERVAL_S)
	hold.tick(RiftToolHold.BREAK_INTERVAL_S)
	hold.tick(RiftToolHold.BREAK_INTERVAL_S)
	check(sent.count(refused.key())==1 and tool.message==tool.reason_text("protected"),"a refused cell is said once and not sent again")
	check(cues==[true,false],"a refusal still knocks, once")
	var busy := _top(Vector2i(3,3))
	answers[busy.key()] = {"ok":false,"reason":"rate"}
	tool.anchor = busy
	hold.tick(RiftToolHold.BREAK_INTERVAL_S)
	hold.tick(RiftToolHold.BREAK_INTERVAL_S)
	check(sent.count(busy.key())==2,"the gate's rate is tried again a beat later")
	hold.finish()
	var count := sent.size()
	tool.anchor = _top(Vector2i(0,0))
	hold.tick(RiftToolHold.BREAK_INTERVAL_S)
	check(not hold.active() and not authority.flow_held() and sent.size()==count,"its end lets the water go and breaks no more")
	tool.free()
	world.free()
	# The steps of one gesture join into one undo step; another gesture's do not.
	var builds := StructureAuthority.create(StructureLayer.new(),authority)
	builds.gate.clock = _tick
	authority.actor_position = func(_actor: String) -> Variant: return Vector3.ZERO
	authority.gate.clock = _tick
	var undo := WorldUndo.create(builds)
	undo.gate.clock = _tick
	for x in range(3): authority.edits.set_column(Vector2i(x,5),Vector3i(GROUND,TerrainEdits.HARD,TerrainEdits.NO_WATER),authority.edits.revision+1)
	authority.edits.revision += 1
	for x in range(2):
		undo.begin(ACTOR,"g1")
		_terrain(authority,{"op":TerrainHollowOps.BREAK,"targets":[[x,5,GROUND-2,GROUND]]})
		undo.end()
	undo.begin(ACTOR,"g2")
	_terrain(authority,{"op":TerrainHollowOps.BREAK,"targets":[[2,5,GROUND-2,GROUND]]})
	undo.end()
	check((undo._undo[ACTOR] as Array).size()==2,"one gesture is one undo step, the next its own (%d steps)" % (undo._undo[ACTOR] as Array).size())
	for i in range(2): undo.submit({"intent_id":"u%d" % i,"actor":ACTOR,"op":"undo"})
	check(authority.height(Vector2i(0,5))==GROUND and authority.height(Vector2i(1,5))==GROUND and authority.height(Vector2i(2,5))==GROUND,"undone, every cell of both gestures is back")
	# Another actor's change between two steps of a gesture on the same
	# column keeps the later step apart (Codex 2026-10-27): undoing it takes
	# back only the gesture's own break.
	var shared := Vector2i(0,5)
	undo.begin(ACTOR,"g3")
	_terrain(authority,{"op":TerrainHollowOps.BREAK,"targets":[[shared.x,shared.y,GROUND-2,GROUND]]})
	undo.end()
	undo.begin(OTHER,"")
	_terrain(authority,{"op":TerrainHollowOps.BREAK,"targets":[[shared.x,shared.y,GROUND-4,GROUND-2]]},OTHER)
	undo.end()
	undo.begin(ACTOR,"g3")
	_terrain(authority,{"op":TerrainHollowOps.BREAK,"targets":[[shared.x,shared.y,GROUND-6,GROUND-4]]})
	undo.end()
	var steps := (undo._undo[ACTOR] as Array).size()
	undo.submit({"intent_id":"u-shared","actor":ACTOR,"op":"undo"})
	check(steps==2 and authority.height(shared)==GROUND-4,"a gesture's step after another actor's change on its column stays apart, and its undo keeps that change (%d steps, top %d)" % [steps,authority.height(shared)])
	builds.release()

func _ghosts() -> void:
	var tool := RiftTool.new()
	var preview := RiftToolPreview.new()
	preview.configure(tool)
	for layer: MeshInstance3D in [preview.body,preview.grid,preview.ring]:
		var look := layer.material_override as ShaderMaterial
		check(look!=null and look.shader in [RiftToolPreview.GHOST_SHADER,RiftToolPreview.GHOST_THROUGH_SHADER],"%s draws with a ghost shader" % layer.name)
	check((preview.body.material_override as ShaderMaterial).shader==RiftToolPreview.GHOST_SHADER and (preview.grid.material_override as ShaderMaterial).shader==RiftToolPreview.GHOST_THROUGH_SHADER,
		"the block ghost has its own shader, the grid is seen through")
	var include := FileAccess.get_file_as_string("res://art/shaders/world/dr_world_ghost.gdshaderinc")
	check(include.contains("cutaway_discards(world_position, FRAGCOORD.xy)") and RiftToolPreview.GHOST_SHADER.code.contains("dr_world_ghost.gdshaderinc")
		and RiftToolPreview.GHOST_THROUGH_SHADER.code.contains("depth_test_disabled"),"the ghosts are cut per fragment like the structures")
	check(GeneratedLooks.LOOKS.all(func(look: Dictionary) -> bool: return not str(look.name).begins_with("rift ghost")),"the StandardMaterial3D ghost looks are gone")
	for shape: int in [StructureLayer.SHAPE_STAIR,StructureLayer.SHAPE_SLOPE]:
		var mesh := ImmediateMesh.new()
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		RiftToolPreview._shape(mesh,[Vector2i(2,3),GROUND,2,shape,1],Color.WHITE)
		mesh.surface_end()
		check(mesh.get_surface_count()==1 and mesh.get_aabb().size.y>0.4 and mesh.get_aabb().position.y>=float(GROUND)*STEP-0.01,"the %s ghost stands on its cell" % ("stair step" if shape==StructureLayer.SHAPE_STAIR else "slope"))
	check(RiftToolPreview._shaped([Vector2i.ZERO,0,2,StructureLayer.SHAPE_SLOPE,0]) and not RiftToolPreview._shaped([Vector2i.ZERO,0,2,StructureLayer.SHAPE_NONE,0]) and not RiftToolPreview._shaped([Vector2i.ZERO,0,2]),
		"only a stair step or a slope is drawn by its shape")
	# A fence's ghost (found in play 2026-10-26): the aimed column while the
	# tool is idle, the drawn row while it is used, both typed.
	tool.strokes.tool = tool
	tool.target_column = Vector2i(3,4)
	check(preview._fence_cells()==([Vector2i(3,4)] as Array[Vector2i]),"an idle fence ghost stands on the aimed column")
	tool.using = true
	tool.path = [Vector2i(1,1),Vector2i(2,1)] as Array[Vector2i]
	check(preview._fence_cells()==tool.strokes.row() and preview._fence_cells().size()==2,"a drawn fence ghost follows the row")
	tool.using = false
	# The cell's projection (package 8): drawn on the rebuilt surface with the
	# cut, a colour per state, and living under the preview, so a menu that
	# hides the tool hides it too (Codex 2026-10-27).
	var code := BuildProjection.SHADER.code
	check(code.contains("depth_surface_world(") and code.contains("cutaway_discards(point, FRAGCOORD.xy)") and code.contains("depth_test_disabled"),
		"the projection draws on the rebuilt surface and goes with the cuts there")
	# A side face's square lies on the cell's own plane, where a block placed
	# on it touches, as on a block (user 2026-10-27); its ghost shows over the
	# cell's drawn rock and the crystal floats past it, upright.
	var side := FaceAnchor.new()
	side.face = FaceAnchor.Face.SIDE
	side.column = Vector2i(2,3)
	side.side = FaceAnchor.dir_of(Vector2(1,0))
	var back := FaceAnchor.new()
	back.face = FaceAnchor.Face.SIDE
	back.column = Vector2i(2,3)
	back.side = FaceAnchor.dir_of(Vector2(0,-1))
	check(is_equal_approx(BuildProjection.plane(side),3.0*SIZE) and BuildProjection.face_normal(side)==Vector3(1,0,0)
		and is_equal_approx(BuildProjection.plane(back),3.0*SIZE) and BuildProjection.face_normal(back)==Vector3(0,0,-1),"a side face's plane is its column's edge toward the air")
	var drawn_top := _top(Vector2i(2,3))
	drawn_top.point = Vector3(1.2,float(GROUND)*STEP-0.25,1.7)
	var riser := _top(Vector2i(2,3))
	riser.normal = Vector3(1,0,0)
	var plate_top := _top(Vector2i(2,3))
	plate_top.owner = FaceAnchor.PLATE
	plate_top.point = drawn_top.point
	check(is_equal_approx(BuildProjection.level(drawn_top),float(GROUND)*STEP-0.25) and is_equal_approx(BuildProjection.level(riser),float(GROUND)*STEP)
		and is_equal_approx(BuildProjection.level(plate_top),float(GROUND)*STEP),"a top's square lies on the drawn top it was hit on, a riser's and a plate's on the stored step")
	check(RiftToolPreview.GHOST_SHADER.code.contains("GHOST_OWN_CELLS") and RiftToolPreview.GHOST_SHADER.code.contains("depth_test_disabled") and include.contains("own_low")
		and not RiftToolPreview.GHOST_THROUGH_SHADER.code.contains("GHOST_OWN_CELLS"),"the block ghost goes behind what stands before its own cells only (a cliff's rock reaching into it never cuts it)")
	# Each ghost cell carries its own space (Codex 2026-10-27: an L-shaped
	# row's box held its empty corner, a block there never hid the ghost).
	preview._draw_boxes([[Vector2i(2,3),GROUND,2],[Vector2i(3,3),GROUND,2],[Vector2i(3,4),GROUND+2,2]],Color.WHITE,false)
	var arrays := (preview.body.mesh as ImmediateMesh).surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var columns: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var spans: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var carried := true
	for index in range(points.size()):
		var column := Vector2i(roundi(columns[index].x),roundi(columns[index].y))
		var middle := Vector3((float(column.x)+0.5)*SIZE,(spans[index].x+spans[index].y)*0.5,(float(column.y)+0.5)*SIZE)
		var inside := absf(points[index].x-middle.x)<=SIZE*0.5+0.001 and absf(points[index].z-middle.z)<=SIZE*0.5+0.001
		if column==Vector2i(2,4) or not inside or spans[index].y<=spans[index].x: carried = false
	check(points.size()>0 and carried,"each ghost cell's vertices carry its own column and span, the row's empty corner none")
	check(RiftTool.FOCUS_SIDE_OFF-RiftFx.FOCUS_EXTENT>=TerrainEdits.COLUMN_METRES-0.001,"the crystal before a side face stays clear of the block its ghost shows")
	var crystal := Node3D.new()
	root.add_child(crystal)
	RiftFx.place_focus(crystal,Vector3(1.5,2.0,1.0),Vector3(1,0,0),RiftTool.FOCUS_HOVER,RiftTool.FOCUS_SIDE_OFF,0.0)
	check(crystal.basis.is_equal_approx(Basis.from_scale(Vector3.ONE*RiftFx.FOCUS_SCALE)) and crystal.global_position.is_equal_approx(Vector3(1.5+RiftTool.FOCUS_SIDE_OFF,2.0,1.0)),
		"before a wall the crystal stands upright on the face's normal")
	crystal.free()
	check(BuildProjection.looks(BuildProjection.State.PLACE)!=BuildProjection.looks(BuildProjection.State.BREAK) and BuildProjection.looks(BuildProjection.State.REFUSED)[0]==RiftToolPreview.SHORT_TINT,
		"placing, breaking and a refusal each have their colour, red only for the refusal")
	var stand := Node3D.new()
	root.add_child(stand)
	stand.add_child(preview)
	var face := FaceAnchor.new()
	face.column = Vector2i(2,3)
	face.band = Vector2i(GROUND-2,GROUND)
	tool.anchor = face
	check(tool.building() and preview._project(BuildProjection.State.PLACE) and preview.projection.box.get_parent()==preview and preview.projection.box.is_visible_in_tree(),
		"the aimed cell's projection shows under the tool's preview")
	stand.visible = false
	check(not preview.projection.box.is_visible_in_tree(),"hiding the tool hides its projection")
	stand.free()
	tool.free()

## The preview's verdict (package 8, user 2026-10-27: red only for a
## refusal): the authorities' own checks, read only, asked again when what
## they read changes: the material held, the figure's column, a revision; a
## held right click's cell judged by the terrain's check, a protected one
## refused.
func _verdicts() -> void:
	var generator := TerracedWorldGenerator.create(WorldSeed.create(SEED),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)
	var authority := TerrainEditAuthority.create(TerrainEdits.new(),TerrainNaturalField.create(generator))
	var feet: Array[Vector3] = [Vector3.ZERO]
	authority.actor_position = func(_actor: String) -> Variant: return feet[0]
	authority.gate.clock = _tick
	var builds := StructureAuthority.create(StructureLayer.new(),authority)
	builds.gate.clock = _tick
	var held := {"stone":0}
	builds.amount_of = func(_actor: String, id: String) -> int: return int(held.get(id,0))
	var guarded := {}
	authority.guarded = func(_actor: String, column: Vector2i) -> bool: return guarded.has(column)
	var bodies: Array = []
	authority.occupants = func() -> Array: return bodies
	for z in range(4):
		for x in range(4): authority.edits.set_column(Vector2i(x,z),Vector3i(GROUND,TerrainEdits.HARD,TerrainEdits.NO_WATER),1)
	authority.edits.set_column(EDGE_CELL,Vector3i(GROUND,TerrainEdits.HARD,TerrainEdits.NO_WATER),1)
	authority.edits.revision = maxi(authority.edits.revision,1)
	var world := GeneratedWorld.new()
	world.authority = authority
	world.builds = builds
	var tool := RiftTool.new()
	tool.world = world
	tool.strokes.tool = tool
	tool.breaker.tool = tool
	tool.entry = "block:stone"
	tool.material = "stone"
	var preview := RiftToolPreview.new()
	preview.configure(tool)
	tool.anchor = _top(Vector2i(1,1))
	tool.target_column = Vector2i(1,1)
	tool.target_level = GROUND
	var now := 0
	preview._judge(now)
	check(preview.verdict=="material" and preview._state()==BuildProjection.State.REFUSED,"with no stone held the block is refused (%s)" % preview.verdict)
	held.stone = 10
	preview._judge(now)
	check(preview.verdict.is_empty() and preview._state()==BuildProjection.State.PLACE,"with stone held it goes, asked again at once (%s)" % preview.verdict)
	# A body steps into the cell: nothing the key reads changes, the next
	# refresh sees it (Codex 2026-10-27).
	bodies.append({"position":Vector3(0.75,float(GROUND)*STEP,0.75),"radius":0.3})
	preview._judge(now+1)
	check(preview.verdict.is_empty(),"within the refresh the verdict stands (%s)" % preview.verdict)
	now += RiftToolPreview.VERDICT_REFRESH_MSEC
	preview._judge(now)
	check(preview.verdict=="occupied","after it a body in the cell refuses it (%s)" % preview.verdict)
	bodies.clear()
	# The figure moving within one column across the reach (Codex 2026-10-27):
	# the cell at EDGE_CELL lies 10.05 m off at x 0.2 and 9.95 m at x 0.3.
	tool.anchor = _top(EDGE_CELL)
	tool.target_column = EDGE_CELL
	feet[0] = Vector3(0.2,0.0,0.25)
	now += RiftToolPreview.VERDICT_REFRESH_MSEC
	preview._judge(now)
	check(preview.verdict=="range","beyond the reach (%s)" % preview.verdict)
	feet[0] = Vector3(0.3,0.0,0.25)
	now += RiftToolPreview.VERDICT_REFRESH_MSEC
	preview._judge(now)
	check(preview.verdict.is_empty(),"a step within the same column brings it into reach (%s)" % preview.verdict)
	feet[0] = Vector3.ZERO
	tool.anchor = _top(Vector2i(1,1))
	tool.target_column = Vector2i(1,1)
	var placed := _structure(builds,"plates",{"cells":[[1,1,GROUND,2,0,0]],"material":"stone"})
	preview._judge(now)
	check(placed.ok and preview.verdict=="occupied_structure","a block placed there since: asked again on the revision (%s)" % preview.verdict)
	tool.breaking = _top(Vector2i(2,2))
	var before := [authority.revision(),builds.revision(),authority.edits.column(Vector2i(2,2))]
	preview._judge(now)
	check(preview.verdict.is_empty() and preview._state()==BuildProjection.State.BREAK,"a held right click on the ground's top goes (%s)" % preview.verdict)
	check([authority.revision(),builds.revision(),authority.edits.column(Vector2i(2,2))]==before,"the checks change nothing")
	# A plot's protection comes with a structures' revision (its core placed):
	# the guard set here moves the revision with it.
	guarded[Vector2i(2,2)] = true
	authority.edits.revision += 1
	preview._judge(now)
	check(preview.verdict=="protected" and preview._state()==BuildProjection.State.REFUSED,"on a protected column it is refused (%s)" % preview.verdict)
	# The frame's own checks (package 8 H6): nothing is read anew for a still
	# aim on an unchanged world, a revision reads it anew.
	tool.breaking = null
	tool.anchor = _top(Vector2i(3,3))
	tool.target_column = Vector2i(3,3)
	preview._update_body()
	var drawn := preview.body.mesh
	preview._update_body()
	tool.anchor = _top(Vector2i(3,3))
	preview._update_body()
	check(drawn!=null and preview.body.mesh==drawn,"a still frame and a fresh anchor naming the same face keep the ghost's mesh")
	check(tool.anchor.same(_top(Vector2i(3,3))) and not tool.anchor.same(_top(Vector2i(2,3))) and FaceAnchor.alike(null,null) and not FaceAnchor.alike(tool.anchor,null),
		"anchors compare by the face they name")
	authority.edits.revision += 1
	preview._update_body()
	check(preview.body.mesh!=drawn,"a revision draws the ghost anew")
	# The same face hit higher (over a contour within it): its square follows
	# the hit's height though nothing the ghost reads changed (Codex).
	root.add_child(preview)
	var low_hit := _top(Vector2i(3,3))
	low_hit.point = Vector3(1.6,float(GROUND)*STEP-0.25,1.6)
	tool.anchor = low_hit
	preview._update_body()
	var low_plane: float = preview.projection._plane.y
	var high_hit := _top(Vector2i(3,3))
	high_hit.point = Vector3(1.6,float(GROUND)*STEP,1.6)
	tool.anchor = high_hit
	preview._update_body()
	check(low_hit.same(high_hit) and is_equal_approx(low_plane,float(GROUND)*STEP-0.25) and is_equal_approx(preview.projection._plane.y,float(GROUND)*STEP),
		"a top's square follows the hit's height within the same face")
	root.remove_child(preview)
	var aim := RiftToolAim.new()
	aim.tool = tool
	var hit := _at(Vector2i(1,2),Vector2(0.5,0.5),GROUND)
	var first := aim._face_of(hit,Vector3.UP,FaceAnchor.GROUND)
	check(first!=null and aim._face_of(hit,Vector3.UP,FaceAnchor.GROUND)==first and aim._face_of(hit+Vector3(0.1,0.0,0.0),Vector3.UP,FaceAnchor.GROUND)!=first,
		"the same hit on an unchanged world reads the same anchor, another hit its own")
	var cached := aim._face_of(hit,Vector3.UP,FaceAnchor.GROUND)
	var still := aim._face_of(hit,Vector3.UP,FaceAnchor.GROUND)
	authority.edits.revision += 1
	var again := aim._face_of(hit,Vector3.UP,FaceAnchor.GROUND)
	check(still==cached and again!=null and again!=cached and again.same(cached),"a revision reads the hit anew")
	preview.free()
	tool.free()
	world.free()
	builds.release()

## A cell of the verdict's reach check: its middle 10.25 m along x.
const EDGE_CELL := Vector2i(20,0)

## A ground top's anchor on `column` of the flat test ground.
static func _top(column: Vector2i) -> FaceAnchor:
	var face := FaceAnchor.new()
	face.column = column
	face.band = Vector2i(GROUND-2,GROUND)
	face.air_column = column
	face.air_bottom = GROUND
	return face

## The build sounds (audio check 2026-10-26): a block sounds in the material
## its edit took or gave back, not in the tool's chosen one; the ore blocks
## of copper, iron and silver as metal.
func _sounds() -> void:
	check(WorldSounds.build_material({"planks":2},"stone")=="wood" and WorldSounds.build_material({},"planks")=="wood"
		and WorldSounds.build_material({"stone":1,"planks":4},"")=="wood" and WorldSounds.build_material({},"")==WorldSounds.DEFAULT_BUILD_MATERIAL,
		"the largest share of the edit names the sound material, the tool's only without one")
	check(["copper_block","iron_block","silver_block"].all(func(id: String) -> bool: return WorldSounds.build_material({id:2},"stone")=="metal")
		and WorldSounds.build_material({"dusk_stone":2},"planks")=="stone","the copper, iron and silver blocks sound as metal, the Dämmerstein as stone")
	var generator := TerracedWorldGenerator.create(WorldSeed.create(SEED),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)
	var authority := TerrainEditAuthority.create(TerrainEdits.new(),TerrainNaturalField.create(generator))
	authority.actor_position = func(_actor: String) -> Variant: return Vector3.ZERO
	authority.gate.clock = _tick
	var builds := StructureAuthority.create(StructureLayer.new(),authority)
	builds.gate.clock = _tick
	for column: Vector2i in [Vector2i(1,1),Vector2i(2,1)]:
		authority.edits.set_column(column,Vector3i(GROUND,TerrainEdits.HARD,TerrainEdits.NO_WATER),1)
	authority.edits.revision = maxi(authority.edits.revision,1)
	var app := FakeApp.new()
	app.tool = FakeTool.new()
	app.audio = FakeAudio.new()
	app.add_child(app.audio)
	var sounds := WorldSounds.new()
	sounds.app = app
	var placed := _structure(builds,"plates",{"cells":[[1,1,GROUND,2,0,0]],"material":"planks"})
	sounds._on_structures_changed(placed)
	var ore := _structure(builds,"plates",{"cells":[[2,1,GROUND,2,0,0]],"material":"iron_block"})
	sounds._on_structures_changed(ore)
	var broken := _structure(builds,"cut",{"cells":[[1,1,GROUND,GROUND+2]]})
	sounds._on_structures_changed(broken)
	check(placed.ok and ore.ok and broken.ok and app.audio.played==[&"sfx_bld_plate_wood",&"sfx_bld_plate_metal",&"sfx_bld_remove_wood"],
		"a plank block placed and broken and an iron block placed while stone is chosen sound as wood and metal: %s %s %s %s" % [placed.reason,ore.reason,broken.reason,str(app.audio.played)])
	builds.release()
	sounds.free()
	app.free()
