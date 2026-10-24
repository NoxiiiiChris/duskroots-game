extends SceneTree
## The home's cut and the views without a raster (user 2026-10-21: what
## hides the player is hidden with a hard edge, never thinned on a pixel
## raster), headless:
##   * a room's cut: the room, its camera-side walls and the two far corners
##     above floor + 1 m, the far walls up to the ceiling; its shader globals;
##   * a cellar is cut the same way, its cut reaching cellar_reach columns
##     over the ground in front of it; doors in its camera-side walls clip
##     like a room's; nothing is left for a raster (no cutaway_fade);
##   * hides (the rift tool's rays) agrees with cut_top;
##   * a solid piece on the ground cut in front of a cellar keeps its
##     collision, only its look goes (Codex 2026-10-23);
##   * the caps follow the ground with its hollows (caps_of): a room on open
##     ground is crowned where its walls rise over the cut; a room in a
##     tunnel under rock, whose cut lies in the hollow's air, gets no crown
##     over its floor, only its rock walls and the ground cut in front of it
##     (Codex 2026-10-21), and faces only where both columns stand solid;
##     a chunk's caps alone (cap_span) are the whole plan's within it;
##   * the depth view's band and the tunnel view's window hide with a hard
##     edge (DepthCutaway.band_hides, the shaders' rule).

const LOW := Vector2i(10,10)
const HIGH := Vector2i(13,12)
const FLOOR := 20
const CEILING := 30
## A cellar's depth below the ground in front of it (steps).
const CELLAR_DEPTH := 12
## A hair over or under a cut's height or a window's edge (m).
const HAIR := 0.01
## The caps' ground: the land's height, a room's walls over the floor, a
## tunnel's ceiling (steps), the ground's extent round the room (columns).
const LAND := 40
const WALL_RISE := 10
const TUNNEL_CEILING := 30
const GROUND_MARGIN := 20
const SEED := "1"
## A room moved so its cut, reaching ACROSS_REACH columns, crosses the
## chunks' edge at x = 32 (columns).
const ACROSS := Vector2i(16,0)
const ACROSS_REACH := 4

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
	_room()
	_cellar()
	_pieces()
	_caps()
	_views()
	print("STRUCTURE CUTAWAY TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

static func _area(reach: int) -> Dictionary:
	return {"low":LOW,"high":HIGH,"floor":FLOOR,"ceiling":CEILING,"reach":reach}

## A point over the middle of a column at `steps` plus `lift` (m).
static func _over(column: Vector2i, steps: int, lift: float) -> Vector3:
	return Vector3((column.x+0.5)*TerrainEdits.COLUMN_METRES,float(steps)*TerrainEdits.STEP_METRES+lift,(column.y+0.5)*TerrainEdits.COLUMN_METRES)

func _room() -> void:
	var cutaway := StructureCutaway.new()
	cutaway.cut = _area(0)
	var cut := FLOOR+StructureCutaway.CUT_STEPS
	check(cutaway.cut_top(LOW+Vector2i.ONE)==cut,"the room is cut at floor + 1 m")
	check(cutaway.cut_top(Vector2i(HIGH.x+1,LOW.y))==cut and cutaway.cut_top(Vector2i(LOW.x,HIGH.y+1))==cut,"so are its camera-side walls")
	check(cutaway.cut_top(Vector2i(LOW.x-1,HIGH.y+1))==cut and cutaway.cut_top(Vector2i(HIGH.x+1,LOW.y-1))==cut,"and the two far corners")
	check(cutaway.cut_top(Vector2i(LOW.x-1,LOW.y+1))==CEILING,"a far wall ends at the ceiling")
	check(cutaway.cut_top(Vector2i(HIGH.x+2,LOW.y))==2147483647,"the ground in front of a room stays whole")
	var globals := StructureCutaway.globals_of(cutaway.cut)
	var edge := StructureCutaway.EDGE
	var column := TerrainEdits.COLUMN_METRES
	check((globals[&"cutaway_rect"] as Vector4).is_equal_approx(Vector4(LOW.x*column+edge,LOW.y*column+edge,(HIGH.x+2)*column+edge,(HIGH.y+2)*column+edge)),
		"the rect runs from inside the room to beyond its camera-side walls")
	check(not globals.has(&"cutaway_fade") and not CutawayGlobals.RECTS.has(&"cutaway_fade"),"no rect is left for a raster")
	var off := StructureCutaway.globals_of({})
	check(off.values().all(func(value: Variant) -> bool: return value==Vector4.ZERO),"no room: every rect off")
	cutaway.free()

func _cellar() -> void:
	var reach := StructureCutaway.cellar_reach(CELLAR_DEPTH)
	# The view ray rises one column per column across and along.
	var expected := ceili(float(CELLAR_DEPTH)*TerrainEdits.STEP_METRES/TerrainEdits.COLUMN_METRES)
	check(reach==expected and reach>0,"a cellar's cut reaches as far as the view ray from its floor: %d" % reach)
	check(StructureCutaway.cellar_reach(TerrainEdits.MAX_HEIGHT)==StructureCutaway.CELLAR_REACH_MAX,"and no further than the depth view looks out")
	var chunks := StructureCutaway.chunks_of(_area(reach))
	var last := StructureLayer.chunk_of(HIGH+Vector2i.ONE*(1+reach))
	var first := StructureLayer.chunk_of(LOW-Vector2i.ONE)
	check(chunks.has(last+Vector2i.ONE) and chunks.has(first-Vector2i.ONE) and StructureCutaway.chunks_of({}).is_empty(),
		"the chunks rebuilt reach over the whole cut and one chunk round it")
	var cutaway := StructureCutaway.new()
	cutaway.cut = _area(reach)
	var cut := FLOOR+StructureCutaway.CUT_STEPS
	var front := HIGH+Vector2i.ONE*(1+reach)
	check(cutaway.cut_top(LOW+Vector2i.ONE)==cut,"a cellar is cut at floor + 1 m like a room")
	check(cutaway.cut_top(Vector2i(HIGH.x+1,LOW.y))==cut,"its camera-side walls too")
	check(cutaway.cut_top(front)==cut and cutaway.cut_top(Vector2i(front.x,LOW.y))==cut and cutaway.cut_top(Vector2i(LOW.x,front.y))==cut,
		"and the ground in front of it out to its reach")
	check(cutaway.cut_top(front+Vector2i.ONE)==2147483647 and cutaway.cut_top(Vector2i(LOW.x-1,front.y))==2147483647,"beyond the reach and beside it the ground stays whole")
	check(cutaway.cut_top(Vector2i(LOW.x-1,LOW.y+1))==CEILING,"its far walls end at the ceiling")
	check(not cutaway.hides(_over(front,cut,HAIR)),"the rift tool's rays meet what a cut not shown yet would hide")
	cutaway._shown = cutaway.cut
	check(cutaway.hides(_over(front,cut,HAIR)) and not cutaway.hides(_over(front,cut,-HAIR)),"they pass through what the shown cut hides, not below it")
	var door := {"column":Vector2i(HIGH.x+1,LOW.y+1)}
	var base := _over(door.column,FLOOR,0.0)
	check(is_equal_approx(cutaway.clip(door,base),1.0),"a door in a cellar's camera-side wall is clipped at 1 m like a room's: %f" % cutaway.clip(door,base))
	var globals := StructureCutaway.globals_of(cutaway.cut)
	var rect: Vector4 = globals[&"cutaway_rect"]
	var column := TerrainEdits.COLUMN_METRES
	check(is_equal_approx(rect.z,(front.x+1)*column+StructureCutaway.EDGE) and is_equal_approx(rect.w,(front.y+1)*column+StructureCutaway.EDGE),
		"its rect reaches over the ground in front of it")
	var row: Vector4 = globals[&"cutaway_near_row"]
	check(is_equal_approx(row.w,(HIGH.y+2)*column+StructureCutaway.EDGE),"the corner strip stays one wall wide (the cut beside the reach stays whole)")
	cutaway.free()

## Every solid piece standing on the ground cut in front of a cellar keeps
## its collision: the cut hides its look only (Codex 2026-10-23: a chest
## there lost its body, and mobs walked through it while the player stood
## in the cellar).
func _pieces() -> void:
	var presenter := StructurePresenter.new()
	var cutaway := StructureCutaway.new()
	presenter.cutaway = cutaway
	cutaway.view = presenter
	var pieces := StructurePieces.new()
	pieces.view = presenter
	var reach := StructureCutaway.cellar_reach(CELLAR_DEPTH)
	var front := HIGH+Vector2i.ONE*(1+reach)
	var level := FLOOR+CELLAR_DEPTH
	var layer := StructureLayer.new()
	for value: Dictionary in [_piece("fence",front,level,{}),_piece("chest",front,level,{}),_piece("core",front,level,{"stage":1,"paid":{},"distrust":[]}),
			_piece("stairs",front,level,{"rise":4}),_piece("table",front,level,{}),_piece("lantern",front,level,{})]:
		var shapes: Array[int] = []
		var drawn: Array[int] = []
		for area: Dictionary in [_area(reach),{}]:
			cutaway.cut = area
			var holder := Node3D.new()
			var body := StaticBody3D.new()
			holder.add_child(body)
			var boxes := StructureBoxes.new()
			pieces.build(holder,body,boxes,value,layer)
			shapes.append(body.get_child_count())
			drawn.append(holder.get_child_count()-1+boxes.surfaces.size())
			holder.free()
		check(shapes[0]>0 and shapes[0]==shapes[1],"a %s in the cut in front of a cellar keeps its collision: %s" % [value.kind,shapes])
		check(drawn[0]==0 and drawn[1]>0,"and only its look goes with the cut: %s" % [drawn])
	cutaway.free()
	presenter.free()

## A piece's value as the structure layer holds it.
static func _piece(kind: String, column: Vector2i, level: int, data: Dictionary) -> Dictionary:
	return {"id":"%s:%d:%d:%d" % [kind,column.x,level,column.y],"kind":kind,"column":column,"level":level,"rot":0,"owner":"tester","data":data}

## A terrain authority over `columns` (column -> height) with `spans`
## (column -> hollow [floor, ceiling]) laid straight into its stores.
static func _space(columns: Dictionary, spans: Dictionary) -> BuildSpace:
	var generator := TerracedWorldGenerator.create(WorldSeed.create(SEED),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)
	var authority := TerrainEditAuthority.create(TerrainEdits.new(),TerrainNaturalField.create(generator))
	for column: Vector2i in columns: authority.edits.set_column(column,Vector3i(int(columns[column]),TerrainEdits.HARD,TerrainEdits.NO_WATER),1)
	for column: Vector2i in spans: authority.hollows.set_spans(column,spans[column],1)
	return BuildSpace.of(StructureLayer.new(),authority)

## The ground round the room: `outside` steps high, the room's own columns
## at `inside`; the area's bounding box with a margin.
static func _ground(outside: int, inside: int) -> Dictionary:
	var columns := {}
	for z in range(LOW.y-GROUND_MARGIN,HIGH.y+GROUND_MARGIN):
		for x in range(LOW.x-GROUND_MARGIN,HIGH.x+GROUND_MARGIN):
			var column := Vector2i(x,z)
			var room := x>=LOW.x and x<=HIGH.x and z>=LOW.y and z<=HIGH.y
			columns[column] = inside if room else outside
	return columns

static func _crowned(plan: Dictionary) -> Dictionary:
	var result := {}
	for crown: Dictionary in plan.crowns: result[crown.column] = crown.open
	return result

func _caps() -> void:
	var cut := FLOOR+StructureCutaway.CUT_STEPS
	# A room on open ground, its walls WALL_RISE over its floor: crowns on
	# its cut walls, none over its floor.
	var open_room := _space(_ground(FLOOR+WALL_RISE,FLOOR),{})
	var room := _crowned(StructureCutaway.caps_of(_area(0),open_room))
	check(room.has(Vector2i(HIGH.x+1,LOW.y)) and not room.has(LOW+Vector2i.ONE),"a room's cut walls are crowned, its floor is not")
	check((room[Vector2i(HIGH.x+1,LOW.y)] as Array)[0]==true,"the crown's outline runs toward the room's air")
	# A room in a tunnel under the land: the hollow [FLOOR, TUNNEL_CEILING]
	# over its cells, the land LAND high all round (a cellar's ground).
	var spans := {}
	for z in range(LOW.y,HIGH.y+1):
		for x in range(LOW.x,HIGH.x+1): spans[Vector2i(x,z)] = PackedInt32Array([FLOOR,TUNNEL_CEILING])
	var tunnel := _space(_ground(LAND,LAND),spans)
	var reach := StructureCutaway.cellar_reach(LAND-FLOOR)
	var plan := StructureCutaway.caps_of(_area(reach),tunnel)
	var crowns := _crowned(plan)
	var floor_cells := 0
	for z in range(LOW.y,HIGH.y+1):
		for x in range(LOW.x,HIGH.x+1):
			if crowns.has(Vector2i(x,z)): floor_cells += 1
	check(floor_cells==0,"no crown closes a tunnel room whose cut lies in the hollow's air: %d" % floor_cells)
	check(crowns.has(Vector2i(HIGH.x+1,LOW.y)) and crowns.has(HIGH+Vector2i.ONE*(1+reach)),"its rock walls and the land cut in front of it are crowned")
	check((crowns[Vector2i(HIGH.x+1,LOW.y)] as Array)[0]==true and (crowns[Vector2i(HIGH.x+1,LOW.y)] as Array)[1]==false,
		"a wall's crown is open toward the room's air, closed toward the rock")
	var bare := true
	var over_hollow := false
	for face: Dictionary in plan.faces:
		var column: Vector2i = face.column
		var other: Vector2i = column+(face.side as Vector2i)
		var both := not tunnel.air(column,int(face.bottom),int(face.top)) and not tunnel.air(other,int(face.bottom),int(face.top))
		if not both or int(face.bottom)<cut: bare = false
		if column==Vector2i(LOW.x,LOW.y+1) and face.side==Vector2i(-1,0) and int(face.bottom)==TUNNEL_CEILING and int(face.top)==LAND: over_hollow = true
	check(not plan.faces.is_empty() and bare,"faces stand only where both columns are solid above the cut")
	check(over_hollow,"the far wall shows a face where the hidden rock over the hollow met it")
	# A cut across a chunk's edge: each chunk's caps (caps_in over its
	# cap_span, as its build plans them) add up to the whole plan.
	var across := {"low":LOW+ACROSS,"high":HIGH+ACROSS,"floor":FLOOR,"ceiling":CEILING,"reach":ACROSS_REACH}
	var whole := StructureCutaway.caps_of(across,open_room)
	var crowned := 0
	var faced := 0
	var chunks := 0
	for chunk: Vector2i in StructureCutaway.cap_chunks(across):
		var span := StructureCutaway.cap_span(across,chunk)
		if span.is_empty(): continue
		chunks += 1
		var part := StructureCutaway.caps_in(across,open_room,span[0],span[1],{})
		crowned += part.crowns.size()
		faced += part.faces.size()
	check(chunks>1 and crowned==whole.crowns.size() and faced==whole.faces.size(),
		"a cut across %d chunks: their caps add up to the whole plan (%d/%d crowns, %d/%d faces)" % [chunks,crowned,whole.crowns.size(),faced,whole.faces.size()])

func _views() -> void:
	var floor := 0.0
	var cut := floor+DepthCutaway.CAVE_CUT_METRES+HAIR
	var window := Vector4(0.0,0.0,DepthCutaway.TUNNEL_METRES,DepthCutaway.TUNNEL_BAND)
	check(DepthCutaway.band_hides(window,floor,Vector3(DepthCutaway.TUNNEL_METRES-HAIR*2.0,cut,0.0)),"just inside the tunnel window: hidden")
	check(not DepthCutaway.band_hides(window,floor,Vector3(DepthCutaway.TUNNEL_METRES+HAIR*2.0,cut,0.0)),"just outside it: whole (a hard edge, no rim)")
	check(not DepthCutaway.band_hides(window,floor,Vector3(0.0,floor+DepthCutaway.CAVE_CUT_METRES-HAIR,0.0)),"below the tunnel's cut nothing is hidden")
	var toward := Vector2(DepthCutaway.TOWARD).normalized()
	var reach := 8.0
	var band := Vector4(0.0,0.0,DepthCutaway.SIDE_METRES,reach)
	var along := 3.0
	var ground := Vector2(toward*along)
	var ray := floor+maxf(DepthCutaway.CUT_METRES,along*DepthCutaway.VIEW_RISE)
	check(DepthCutaway.band_hides(band,floor,Vector3(ground.x,ray+HAIR,ground.y)),"in the depth view's band above the view ray: hidden")
	check(not DepthCutaway.band_hides(band,floor,Vector3(ground.x,ray-HAIR,ground.y)),"below it: whole (a hard edge, no raster)")
	check(not DepthCutaway.band_hides(band,floor,Vector3(-ground.x,ray+HAIR,-ground.y)),"behind the feet: whole")
	check(not DepthCutaway.band_hides(Vector4.ZERO,floor,Vector3(ground.x,ray+HAIR,ground.y)),"no band: nothing hidden")
