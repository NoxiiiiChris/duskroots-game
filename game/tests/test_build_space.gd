extends SceneTree
## BuildSpace, the one occupancy query of building (A4.8 part 8,
## build-rework.md §2.6), headless on the terrain edit authority and the
## structure layer (no scene):
##   * without hollows its runs and surfaces are the ones StructureAuthority
##     answered before it asked BuildSpace (the old algorithm kept below as
##     the reference; plates on the ground and floating above it);
##   * a hollow is cut out of the ground: a tunnel's floor and ceiling are
##     runs of their own, a plate on the floor joins the floor;
##   * solid pieces count for `solid` and `air`, not for `runs`;
##   * floor_below, ceiling_above, under_rock, in_ground and ground_ceiling
##     inside and outside a tunnel;
##   * a prospective state (a step's other side) is read through overrides:
##     heights, spans, plates and pieces, the world itself left unchanged.

const SEED := "1"
const ACTOR := "builder"
## Ground height of the test columns (steps) and a tunnel in them.
const TOP := 40
const TUNNEL_FLOOR := 20
const TUNNEL_CEILING := 30
const REVISION := 1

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
	var generator := TerracedWorldGenerator.create(WorldSeed.create(SEED),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)
	var authority := TerrainEditAuthority.create(TerrainEdits.new(),TerrainNaturalField.create(generator))
	var builds := StructureAuthority.create(StructureLayer.new(),authority)
	var space := BuildSpace.of(builds.layer,authority)
	_parity(builds,space)
	_tunnel(builds,space)
	_prospect(builds,space)
	builds.release()
	print("BUILD SPACE TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _ground(authority: TerrainEditAuthority, column: Vector2i, top: int) -> void:
	authority.edits.set_column(column,Vector3i(top,TerrainEdits.HARD,TerrainEdits.NO_WATER),REVISION)

func _plate(builds: StructureAuthority, column: Vector2i, bottom: int, thickness: int) -> void:
	builds.layer.put_plate(column,bottom,StructureLayer.make_plate(MaterialRegistry.index_of("stone"),thickness,REVISION),REVISION)

func _chest(column: Vector2i, level: int) -> Dictionary:
	return {"id":"chest:%d:%d:%d" % [column.x,level,column.y],"kind":"chest","column":column,"level":level,"rot":0,"owner":ACTOR,"data":{"matter":{}}}

## Without hollows the old answers hold (StructureAuthority.runs/surface).
func _parity(builds: StructureAuthority, space: BuildSpace) -> void:
	var bare := Vector2i(2,2)
	var stacked := Vector2i(3,2)
	var floating := Vector2i(4,2)
	for column: Vector2i in [bare,stacked,floating]: _ground(builds.terrain,column,TOP)
	_plate(builds,stacked,TOP,2)
	_plate(builds,stacked,TOP+2,1)
	_plate(builds,floating,TOP+8,2)
	for column: Vector2i in [bare,stacked,floating]:
		check(space.runs(column)==_old_runs(builds,column),"Runs as before on %s: %s" % [column,space.runs(column)])
		check(builds.runs(column)==space.runs(column),"StructureAuthority asks the space on %s" % [column])
		for level in range(TOP-4,TOP+16):
			var old := _old_surface(builds,column,level)
			var now := space.surface(column,level)
			var same := true
			for key: String in ["top","gap","run","ceiling","terrain"]:
				if old[key]!=now[key]: same = false
			check(same,"Surface as before on %s at %d: %s against %s" % [column,level,now,old])
	check(space.runs(stacked)==([Vector2i(TerrainEdits.MIN_HEIGHT-1,TOP+3)] as Array[Vector2i]),"Plates on the ground join it")
	check(space.surface(floating,TOP+1).terrain and not space.surface(floating,TOP+9).terrain,"The ground's top is ground, a plate's top is not")

## StructureAuthority.runs before A4.8 part 8 (the reference): the terrain
## from far below up to its height, then the plates, touching spans joined.
static func _old_runs(builds: StructureAuthority, column: Vector2i) -> Array[Vector2i]:
	var spans: Array[Vector2i] = [Vector2i(TerrainEdits.MIN_HEIGHT-1,builds.terrain.height(column))]
	for bottom: int in builds.layer.plate_levels(column): spans.append(Vector2i(bottom,bottom+builds.layer.plate(column,bottom).y))
	spans.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x<b.x)
	var result: Array[Vector2i] = []
	for span: Vector2i in spans:
		if not result.is_empty() and span.x<=result[-1].y: result[-1] = Vector2i(result[-1].x,maxi(result[-1].y,span.y))
		else: result.append(span)
	return result

## StructureAuthority.surface before A4.8 part 8 (the reference).
static func _old_surface(builds: StructureAuthority, column: Vector2i, level: int) -> Dictionary:
	var all := _old_runs(builds,column)
	var index := -1
	var gap := true
	for i in range(all.size()):
		if all[i].x<=level-1 and level-1<all[i].y:
			index = i
			gap = false
			break
		if all[i].y<level: index = i
	var run: Vector2i = all[maxi(index,0)]
	var above := all[index+1].x if index+1<all.size() else TerrainEdits.MAX_HEIGHT+1
	return {"top":run.y,"gap":gap,"run":run,"ceiling":above,"terrain":run.y==builds.terrain.height(column)}

func _tunnel(builds: StructureAuthority, space: BuildSpace) -> void:
	var column := Vector2i(6,2)
	_ground(builds.terrain,column,TOP)
	builds.terrain.hollows.set_spans(column,PackedInt32Array([TUNNEL_FLOOR,TUNNEL_CEILING]),REVISION)
	var low := TerrainEdits.MIN_HEIGHT-1
	check(space.ground_runs(column)==([Vector2i(low,TUNNEL_FLOOR),Vector2i(TUNNEL_CEILING,TOP)] as Array[Vector2i]),
		"A tunnel is cut out of the ground: %s" % [space.ground_runs(column)])
	var floor_surface := space.surface(column,TUNNEL_FLOOR+1)
	check(int(floor_surface.top)==TUNNEL_FLOOR and bool(floor_surface.terrain) and int(floor_surface.ceiling)==TUNNEL_CEILING,
		"A level in the tunnel stands on its floor under its ceiling: %s" % [floor_surface])
	check(int(space.surface(column,TOP+1).top)==TOP,"The land above keeps its top")
	check(space.air(column,TUNNEL_FLOOR,TUNNEL_FLOOR+2) and not space.air(column,TUNNEL_FLOOR-2,TUNNEL_FLOOR),"The tunnel is air, the floor is not")
	check(not space.air(column,TUNNEL_CEILING-1,TUNNEL_CEILING+1),"Nothing reaches into the ceiling")
	check(space.floor_below(column,TUNNEL_FLOOR+3)==TUNNEL_FLOOR and space.ceiling_above(column,TUNNEL_FLOOR+3)==TUNNEL_CEILING,
		"Floor and ceiling round a point in the tunnel")
	check(space.under_rock(column,TUNNEL_FLOOR+3) and not space.under_rock(column,TOP+1),"In the tunnel under rock, above it not")
	check(not space.in_ground(column,TUNNEL_FLOOR,TUNNEL_CEILING) and space.in_ground(column,TUNNEL_CEILING-1,TUNNEL_CEILING+1)
		and space.in_ground(column,TUNNEL_FLOOR-1,TUNNEL_FLOOR+1),"In the ground: the ceiling and the floor, not the tunnel's air")
	check(space.ground_ceiling(column,TUNNEL_FLOOR+8)==TUNNEL_CEILING and space.ground_ceiling(column,TOP+2)==BuildSpace.NO_CEILING
		and space.ground_ceiling(column,TUNNEL_FLOOR-3)==TUNNEL_FLOOR-3,"The rock over a point: the ceiling, none over the top, itself in the ground")
	# A block on the tunnel's floor joins it; a chest beside it is solid but no run.
	_plate(builds,column,TUNNEL_FLOOR,2)
	check(space.runs(column)==([Vector2i(low,TUNNEL_FLOOR+2),Vector2i(TUNNEL_CEILING,TOP)] as Array[Vector2i]),"A block joins the floor it stands on")
	var on_block := space.surface(column,TUNNEL_FLOOR+3)
	check(int(on_block.top)==TUNNEL_FLOOR+2 and not bool(on_block.terrain),"The block's top is the new floor and no ground")
	var beside := column+Vector2i(1,0)
	_ground(builds.terrain,beside,TOP)
	builds.terrain.hollows.set_spans(beside,PackedInt32Array([TUNNEL_FLOOR,TUNNEL_CEILING]),REVISION)
	builds.layer.put_piece(_chest(beside,TUNNEL_FLOOR),REVISION)
	check(space.runs(beside)==space.ground_runs(beside),"A piece makes no run")
	check(not space.air(beside,TUNNEL_FLOOR,TUNNEL_FLOOR+1) and space.air(beside,TUNNEL_FLOOR+2,TUNNEL_FLOOR+4),"A chest is solid to its height")
	check(space.floor_below(beside,TUNNEL_FLOOR+5)==TUNNEL_FLOOR+2,"The chest's top is a floor for what stands on it")
	space.underground = true
	check(space.under_rock(column,TOP+1),"A cave world lies under rock everywhere")
	space.underground = false

## A step's other side through overrides; the world itself stays.
func _prospect(builds: StructureAuthority, space: BuildSpace) -> void:
	var column := Vector2i(6,2)
	var beside := column+Vector2i(1,0)
	var view := space.prospect()
	view.override_spans(column,PackedInt32Array())
	view.override_height(column,TOP+2)
	check(view.ground_runs(column)==([Vector2i(TerrainEdits.MIN_HEIGHT-1,TOP+2)] as Array[Vector2i]),"A closed tunnel in the prospect")
	check(space.ground_runs(column).size()==2,"The world keeps its tunnel")
	view.override_plate(column,TUNNEL_FLOOR,null)
	check(not view.plate_levels(column).has(TUNNEL_FLOOR) and space.plate_levels(column).has(TUNNEL_FLOOR),"A plate gone in the prospect only")
	view.override_plate(column,TOP+4,StructureLayer.make_plate(MaterialRegistry.index_of("stone"),2,REVISION))
	check(view.runs(column)[-1]==Vector2i(TOP+4,TOP+6),"A plate added in the prospect: %s" % [view.runs(column)])
	var chest := _chest(beside,TUNNEL_FLOOR)
	view.override_piece(str(chest.id),{})
	check(view.air(beside,TUNNEL_FLOOR,TUNNEL_FLOOR+2) and not space.air(beside,TUNNEL_FLOOR,TUNNEL_FLOOR+2),"A piece gone in the prospect only")
	var moved := chest.duplicate(true)
	moved.level = TUNNEL_FLOOR+4
	view.override_piece(str(chest.id),moved)
	check(view.pieces_at(beside).size()==1 and not view.air(beside,TUNNEL_FLOOR+4,TUNNEL_FLOOR+5),"A piece placed anew in the prospect")
