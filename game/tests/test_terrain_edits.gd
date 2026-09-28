extends SceneTree
## Phase A1 terrain foundation (alpha-plan §3/§3.1): terrain v5 (0.25 m steps,
## individual worlds per seed), sparse edit deltas and their binary region
## files, the headless edit authority (schema, duplicates, stale revisions,
## rate, range, bounds, props, occupancy, simple flooding), the fine mesher
## (seams, incremental = full rebuild, hard walls on column edges, rebuild
## budget) and the real app path (edit -> atomic swap -> collision, save,
## reopen, delete). Uses its own folders; never the player's worlds.

const ROOT := "user://duskroot_test_runs/terrain_edits"
const CATALOGUE := "user://duskroot_test_runs/terrain_edit_worlds"
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	if OS.has_environment("DK_VERBOSE"): print("CHECK ",ok," ",message)
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func frames(count: int) -> void:
	for i in range(count): await physics_frame

func run() -> void:
	_wipe(ROOT)
	_wipe_catalogue()
	generator_checks()
	store_checks()
	authority_checks()
	mesher_checks()
	style_mix_checks()
	await app_checks()
	_wipe(ROOT)
	_wipe_catalogue()
	print("TERRAIN EDIT TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _wipe(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(folder): return
	for file: String in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder+"/"+file)
	DirAccess.remove_absolute(folder)

func _wipe_catalogue() -> void:
	if not DirAccess.dir_exists_absolute(CATALOGUE): return
	for world: String in DirAccess.get_directories_at(CATALOGUE):
		_wipe(CATALOGUE+"/"+world+"/edits")
		_wipe(CATALOGUE+"/"+world)
	DirAccess.remove_absolute(CATALOGUE)

static func config() -> WorldGenerationConfig:
	return WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE)

static func generator(seed: String) -> TerracedWorldGenerator:
	return TerracedWorldGenerator.create(WorldSeed.create(seed),config())

func generator_checks() -> void:
	var one := generator("1")
	check(TerracedWorldGenerator.VERSION==5 and is_equal_approx(TerracedWorldGenerator.STEP_METRES,0.25),"Terrain v5 uses 0.25 m steps")
	var odd := false
	for y in range(-20,20):
		for x in range(-20,20):
			if one.cell(x,y).level%2==1: odd = true
	check(odd,"Natural terrain uses the 0.25 m in-between steps (option B)")
	# Individual worlds: spawn surroundings differ between seeds (v4 put every
	# spawn on the same flat meadow because Simplex is 0 at the origin).
	var signatures := {}
	for seed: String in ["1","5993915885309691917","234960244329021425","7278720480326881503"]:
		var gen := generator(seed)
		var signature := ""
		for x in range(-6,6,2): signature += str(gen.cell(x,0).level)+gen.cell(x,0).biome
		signatures[signature] = true
	check(signatures.size()==4,"Different seeds give different worlds around the spawn")
	check(generator("1").generate(ChunkCoord.create(2,-1)).base_hash(config())==one.generate(ChunkCoord.create(2,-1)).base_hash(config()),"Same seed, same chunk")

func store_checks() -> void:
	var edits := TerrainEdits.new()
	check(TerrainEdits.chunk_of(Vector2i(-1,31))==Vector2i(-1,0) and TerrainEdits.chunk_of(Vector2i(32,-33))==Vector2i(1,-2),"Columns map to chunks with floor division")
	edits.set_column(Vector2i(3,4),Vector3i(10,TerrainEdits.SOFT,TerrainEdits.NO_WATER),1)
	edits.set_column(Vector2i(-40,70),Vector3i(-32,TerrainEdits.HARD,2),2)
	edits.set_column(Vector2i(300,4),Vector3i(128,TerrainEdits.SOFT,TerrainEdits.NO_WATER),3)
	check(edits.has_column(Vector2i(3,4)) and edits.column(Vector2i(-40,70))==Vector3i(-32,1,2) and not edits.has_column(Vector2i(3,5)),"Columns store height, style and water")
	check(edits.revision==3 and edits.chunk_revision(Vector2i(0,0))==1 and edits.chunk_revision(Vector2i(9,0))==3,"Chunk revisions follow the world revision")
	var window := edits.window(Vector2i(-3,0),8)
	check(window.is_empty(),"A far window holds no edits")
	window = edits.window(Vector2i(0,0),8)
	check(window.size()==1 and window.has(Vector2i(3,4)),"A chunk window holds its own and nearby edits only")
	var bytes := TerrainEdits.encode(Vector2i(0,0),{Vector2i(0,0):edits.chunks[Vector2i(0,0)]})
	var decoded := TerrainEdits.decode(bytes)
	check(not decoded.is_empty() and decoded.chunks[Vector2i(0,0)].columns[Vector2i(3,4)]==Vector3i(10,0,TerrainEdits.NO_WATER),"Region bytes round-trip")
	var damaged := bytes.duplicate()
	damaged[20] = damaged[20]^0xff
	check(TerrainEdits.decode(damaged).is_empty() and TerrainEdits.decode(bytes.slice(0,bytes.size()-1)).is_empty(),"Damaged or cut region bytes are refused")
	var flushed := edits.flush(ROOT)
	check(flushed.ok and not edits.has_unsaved(),"Flush writes every changed region")
	var files := Array(DirAccess.get_files_at(ROOT))
	check(files.size()==3 and files.has("r.0.0.dked") and files.has("r.1.0.dked") and files.has("r.-1.0.dked"),"One file per touched region, no temp files: %s" % [files])
	var loaded := TerrainEdits.new()
	check(loaded.load_folder(ROOT).ok and loaded.revision==3 and loaded.column(Vector2i(-40,70))==Vector3i(-32,1,2) and loaded.column(Vector2i(300,4)).x==128,"Saved edits load back exactly")
	var file := FileAccess.open(ROOT+"/r.1.0.dked",FileAccess.READ_WRITE)
	file.seek(12)
	file.store_8(99)
	file.close()
	check(not TerrainEdits.new().load_folder(ROOT).ok,"A damaged edit file fails the load instead of dropping edits")
	_wipe(ROOT)

## Authority over a fresh store and the natural field of seed 1.
func _authority(now: Array) -> TerrainEditAuthority:
	var authority := TerrainEditAuthority.create(TerrainEdits.new(),TerrainNaturalField.create(generator("1")))
	authority.actor_position = func(actor: String) -> Variant: return Vector3(1,0,1) if actor=="local" else null
	authority.clock = func() -> int: return int(now[0])
	return authority

var _serial := 0
func intent(op: String, center: Vector2i, size: int = 1, style: String = "soft", base := -1, authority: TerrainEditAuthority = null, actor := "local") -> Dictionary:
	_serial += 1
	return {"intent_id":"test:%d" % _serial,"actor":actor,"op":op,"center":[center.x,center.y],"size":size,"style":style,
		"base_revision":base if base>=0 else (authority.revision() if authority!=null else 0)}

func authority_checks() -> void:
	var now := [0]
	var authority := _authority(now)
	var natural := authority.height(Vector2i(2,2))
	check(authority.submit({"op":"raise"}).reason=="invalid" and authority.submit(intent("dig",Vector2i(2,2),1,"soft",0)).reason=="invalid","Malformed intents are refused")
	var first := intent("raise",Vector2i(2,2),1,"soft",0)
	var result := authority.submit(first)
	check(result.ok and result.revision==1 and authority.height(Vector2i(2,2))==natural+1 and result.changed==[Vector2i(2,2)],"An intent raises one column by 0.25 m")
	check(authority.submit(first).reason=="duplicate" and authority.height(Vector2i(2,2))==natural+1 and authority.revision()==1,"A duplicate intent changes nothing")
	check(authority.submit(intent("raise",Vector2i(2,2),1,"soft",0)).reason=="stale" and authority.height(Vector2i(2,2))==natural+1,"A stale intent (older revision) changes nothing")
	check(authority.submit(intent("raise",Vector2i(40,40),1,"soft",-1,authority)).reason=="range","Out-of-reach intents are refused")
	check(authority.submit(intent("raise",Vector2i(2,2),1,"soft",-1,authority,"ghost")).reason=="unknown_actor","Unknown actors are refused")
	var brush := TerrainEditAuthority.brush(Vector2i(10,10),4)
	check(brush.size()==12 and TerrainEditAuthority.brush(Vector2i(10,10),1)==[Vector2i(10,10)] and TerrainEditAuthority.brush(Vector2i(0,0),8).size()==52,"Brushes are discs of the requested size")
	var wide := authority.submit(intent("lower",Vector2i(6,6),3,"hard",-1,authority))
	check(wide.ok and wide.changed.size()>=7 and authority.edits.column(Vector2i(6,6)).y==TerrainEdits.HARD,"A hard brush stores its style")
	# Rate: at most RATE_LIMIT per second per actor.
	var accepted := 0
	for i in range(TerrainEditAuthority.RATE_LIMIT+5):
		if authority.submit(intent("raise",Vector2i(-4,-4),1,"soft",-1,authority)).ok: accepted += 1
	check(accepted<TerrainEditAuthority.RATE_LIMIT and authority.submit(intent("raise",Vector2i(-4,-4),1,"soft",-1,authority)).reason=="rate","Intent floods are rate limited")
	now[0] = 5000
	check(authority.submit(intent("raise",Vector2i(-4,-4),1,"soft",-1,authority)).ok,"The rate window recovers")
	# Bounds: absolute +32 m.
	var column := Vector2i(-2,6)
	authority.edits.set_column(column,Vector3i(TerrainEdits.MAX_HEIGHT,0,TerrainEdits.NO_WATER),authority.revision()+1)
	check(authority.submit(intent("raise",column,1,"soft",-1,authority)).reason=="bounds","Raising beyond +32 m is refused")
	# Props block; occupants are never buried, lowering under them is fine.
	authority.blocked = func(at: Vector2i) -> bool: return at==Vector2i(0,-6)
	check(authority.submit(intent("raise",Vector2i(0,-6),1,"soft",-1,authority)).reason=="blocked_prop","Edits under a prop are blocked")
	var feet := Vector3(2.25,float(authority.height(Vector2i(4,-8)))*0.25,-3.75)
	authority.occupants = func() -> Array: return [{"position":feet,"radius":0.35}]
	check(authority.submit(intent("raise",Vector2i(4,-8),1,"soft",-1,authority)).reason=="occupied","Ground is never raised into a creature or player")
	check(authority.submit(intent("lower",Vector2i(4,-8),1,"soft",-1,authority)).ok,"Lowering under an occupant is allowed")
	# Rift tool (A2): areas, bodies of several steps, the cost hook.
	var tool_authority := _authority([0])
	var charged := []
	tool_authority.cost_check = func(intent: Dictionary, planned: Dictionary, _matter: Dictionary) -> String:
		charged.append(planned.size())
		return "energy" if intent.op=="lower" else ""
	var rect := intent("raise",Vector2i(0,0),1,"hard",-1,tool_authority)
	rect.merge({"shape":"rect","to":[3,2],"steps":4})
	var before := tool_authority.height(Vector2i(3,2))
	var applied := tool_authority.submit(rect)
	check(applied.ok and applied.changed.size()==12 and tool_authority.height(Vector2i(3,2))==before+4,"A body raises a 4x3 rectangle by 1 m in one intent")
	var ellipse := TerrainEditAuthority.area(Vector2i(0,0),Vector2i(5,5),true)
	check(ellipse.size()<36 and ellipse.size()>20 and not ellipse.has(Vector2i(0,0)),"Soft areas are ellipses inside their rectangle")
	var dig := intent("lower",Vector2i(0,0),1,"soft",-1,tool_authority)
	dig.merge({"shape":"ellipse","to":[2,2]})
	check(tool_authority.submit(dig).reason=="energy" and tool_authority.height(Vector2i(1,1))==before+4 and charged.size()==2,"A refused cost changes nothing")
	var huge := intent("raise",Vector2i(0,0),1,"soft",-1,tool_authority)
	huge.merge({"shape":"rect","to":[40,40]})
	check(tool_authority.submit(huge).reason in ["area","range"],"Oversized areas are refused")
	var bad := intent("raise",Vector2i(0,0),1,"soft",-1,tool_authority)
	bad.merge({"steps":99})
	check(tool_authority.submit(bad).reason=="invalid","Step counts are bounded")
	# Lasso strokes: flat target levels, one direction per fit.
	var low := tool_authority.height(Vector2i(6,0))
	var fill := intent("raise",Vector2i(3,2),1,"hard",-1,tool_authority)
	fill.merge({"op":"set","fit":"fill","targets":[[3,2,before+2],[6,0,low+2]]},true)
	var filled := tool_authority.submit(fill)
	check(filled.ok and tool_authority.height(Vector2i(3,2))==before+4 and tool_authority.height(Vector2i(6,0))==low+2,"Shape fills up to the target and never cuts")
	var level := intent("raise",Vector2i(3,2),1,"hard",-1,tool_authority)
	level.merge({"op":"set","fit":"level","targets":[[3,2,low+1],[6,0,low+1]]},true)
	check(tool_authority.submit(level).ok and tool_authority.height(Vector2i(3,2))==low+1 and tool_authority.height(Vector2i(6,0))==low+1,"Level brings every column to the target both ways")
	flood_checks()

## Simple flooding next to a real lake of seed 1.
func flood_checks() -> void:
	var now := [0]
	var authority := _authority(now)
	var natural := authority.natural
	var bank := Vector2i(999999,0)
	var lake_level := 0
	for radius in range(4,400,4):
		for x in range(-radius,radius+1,2):
			for y in [-radius,radius]:
				for at: Vector2i in [Vector2i(x,y),Vector2i(y,x)]:
					var here := natural.column(at)
					var east := natural.column(at+Vector2i(1,0))
					if here.y==TerrainEdits.NO_WATER and east.y!=TerrainEdits.NO_WATER and here.x==east.y and bank.x==999999:
						bank = at
						lake_level = east.y
		if bank.x!=999999: break
	check(bank.x!=999999,"A lake bank exists near the origin")
	if bank.x==999999: return
	var reach := (Vector2(bank)+Vector2(0.5,0.5))*0.5
	authority.actor_position = func(_actor: String) -> Variant: return Vector3(reach.x,0,reach.y)
	# A dry pit two columns inland stays dry.
	var pit := bank-Vector2i(2,0)
	check(natural.column(pit).x>=lake_level and natural.column(pit).y==TerrainEdits.NO_WATER,"Fixture: dry ground behind the bank")
	for i in range(natural.column(pit).x-lake_level+2):
		now[0] += 1000
		authority.submit(intent("lower",pit,1,"soft",-1,authority))
	check(authority.height(pit)<lake_level and authority.water(pit)==TerrainEdits.NO_WATER,"A pit that does not touch water stays dry")
	# Digging the bank below the lake surface floods it and the connected pit.
	var result := {}
	for i in range(natural.column(bank).x-lake_level+1):
		now[0] += 1000
		result = authority.submit(intent("lower",bank+Vector2i(-1,0),1,"soft",-1,authority))
	for i in range(3):
		now[0] += 1000
		result = authority.submit(intent("lower",bank,1,"soft",-1,authority))
		if authority.water(bank)!=TerrainEdits.NO_WATER: break
	check(authority.water(bank)==lake_level,"A dug bank below the lake surface floods")
	check(authority.water(pit)==lake_level and authority.water(bank+Vector2i(-1,0))==lake_level,"The connected pit floods in the same step")
	now[0] += 1000
	authority.submit(intent("raise",bank,1,"soft",-1,authority))
	for i in range(8):
		now[0] += 1000
		authority.submit(intent("raise",bank,1,"soft",-1,authority))
	check(authority.height(bank)>=lake_level and authority.water(bank)==TerrainEdits.NO_WATER,"Ground raised above the surface is dry again")

func mesher_checks() -> void:
	var gen := generator("1")
	var coord := ChunkCoord.create(0,0)
	var cells := gen.cells_around(coord,3)
	var plain := TerrainContourMesher.mesh(cells,0,0,gen.edge_seed())
	check(plain.pieces.size()==64,"The mesher keeps one piece per 2 m cell")
	var again := TerrainContourMesher.mesh(cells,0,0,gen.edge_seed(),{})
	check(_same(plain,again),"Meshing is deterministic")
	# A hard lone column: walls exactly on its edges, top at its height.
	var column := Vector2i(9,9)
	var top := TerrainNaturalField.create(gen).column(column).x+4
	var hard := {column:Vector3i(top,TerrainEdits.HARD,TerrainEdits.NO_WATER)}
	var edited := TerrainContourMesher.mesh(cells,0,0,gen.edge_seed(),hard)
	var on_edges := true
	var any_wall := false
	for key: String in edited.surfaces:
		if not key.begins_with("side:"): continue
		for point: Vector3 in edited.surfaces[key].vertices:
			if point.y<=float(top-4)*0.25+0.001 and point.y>float(top)*0.25-0.001: continue
			if absf(point.x-4.75)<0.3 and absf(point.z-4.75)<0.3:
				any_wall = true
				if not (is_equal_approx(point.x,4.5) or is_equal_approx(point.x,5.0) or is_equal_approx(point.z,4.5) or is_equal_approx(point.z,5.0)): on_edges = false
	check(any_wall and on_edges,"Hard column walls lie exactly on the column edges")
	var tops := 0
	for index in range(0,edited.floor.size(),3):
		var point: Vector3 = edited.floor[index]
		if is_equal_approx(point.y,float(top)*0.25) and point.x>=4.5-0.001 and point.x<=5.001 and point.z>=4.5-0.001 and point.z<=5.001: tops += 1
	check(tops>0,"The raised column has walkable floor at its height")
	# Only cells within reach change; incremental = full rebuild.
	var reach := TerrainContourMesher.reach_cells([column])
	var unchanged := true
	for at: Vector2i in plain.pieces:
		if reach.has(at): continue
		if not _same_piece(plain.pieces[at],edited.pieces[at]): unchanged = false
	check(unchanged,"An edit leaves every cell outside its reach untouched")
	var started := Time.get_ticks_usec()
	var partial := TerrainContourMesher.mesh(cells,0,0,gen.edge_seed(),hard,reach.keys())
	var rebuild_ms := (Time.get_ticks_usec()-started)/1000.0
	var pieces: Dictionary = plain.pieces.duplicate()
	for at: Vector2i in partial.pieces: pieces[at] = partial.pieces[at]
	check(_same(TerrainContourMesher.merge(pieces),edited),"Incremental rebuild equals the full rebuild")
	print("METRIC reach rebuild %.1f ms for %d cells" % [rebuild_ms,reach.size()])
	check(rebuild_ms<150.0,"A small edit re-meshes within the 150 ms budget: %.1f ms" % rebuild_ms)
	# Seams: an edit across a chunk border meshes identically on both sides.
	var seam := {}
	for y in range(8,12):
		for x in range(30,34): seam[Vector2i(x,y)] = Vector3i(TerrainNaturalField.create(gen).column(Vector2i(x,y)).x-3,TerrainEdits.SOFT,TerrainEdits.NO_WATER)
	var west := TerrainContourMesher.mesh(cells,0,0,gen.edge_seed(),seam)
	var east := TerrainContourMesher.mesh(gen.cells_around(ChunkCoord.create(1,0),3),8,0,gen.edge_seed(),seam)
	var cracks := _seam_cracks(west,east,16.0)+_seam_cracks(east,west,16.0)
	check(cracks.is_empty() and not _seam_points(west,16.0).is_empty(),"Edited seams close without cracks between neighbouring chunks: %s" % [cracks.slice(0,6)])

## Soft and hard columns side by side (user bug 2026-09-27: switching the
## style while building left bits behind, neighbours changed shape, and the
## soft/hard boundary flickered with holes).
func style_mix_checks() -> void:
	var gen := generator("1")
	var cells := gen.cells_around(ChunkCoord.create(0,0),3)
	var natural := TerrainNaturalField.create(gen)
	var area := []
	var high := -999
	for y in range(8,16):
		for x in range(8,16):
			area.append(Vector2i(x,y))
			high = maxi(high,natural.column(Vector2i(x,y)).x)
	var top := high+6
	# 1. A raised block in one style, a notch cut down in the other style:
	# nothing of the block may stay inside the cut columns.
	for build: int in [TerrainEdits.SOFT,TerrainEdits.HARD]:
		var cut_style := TerrainEdits.HARD if build==TerrainEdits.SOFT else TerrainEdits.SOFT
		var edits := {}
		for column: Vector2i in area: edits[column] = Vector3i(top,build,TerrainEdits.NO_WATER)
		var notch := [Vector2i(11,11),Vector2i(12,11),Vector2i(11,12),Vector2i(12,12)]
		for column: Vector2i in notch: edits[column] = Vector3i(natural.column(column).x,cut_style,TerrainEdits.NO_WATER)
		var data := TerrainContourMesher.mesh(cells,0,0,gen.edge_seed(),edits)
		var left := _area_at(data.floor,Rect2(5.5,5.5,1.0,1.0),float(top)*0.25)
		check(left<0.001,"A %s cut through a %s build leaves nothing of it inside the cut (%.3f m² left)" % [["soft","hard"][cut_style],["soft","hard"][build],left])
	# 2. A soft column keeps its shape whether its raised neighbour is soft or hard.
	var shapes := []
	for neighbour: int in [TerrainEdits.SOFT,TerrainEdits.HARD]:
		var edits := {Vector2i(11,11):Vector3i(top,TerrainEdits.SOFT,TerrainEdits.NO_WATER),Vector2i(12,11):Vector3i(top,neighbour,TerrainEdits.NO_WATER)}
		var data := TerrainContourMesher.mesh(cells,0,0,gen.edge_seed(),edits)
		shapes.append(_area_at(data.floor,Rect2(5.5,5.5,0.5,0.5),float(top)*0.25))
	check(absf(float(shapes[0])-float(shapes[1]))<0.005,"A soft column keeps its shape when its neighbour turns hard (%.3f vs %.3f m²)" % shapes)
	# 3. No wall or gap on the shared edge of a soft and a hard column of one height.
	var mixed := {Vector2i(11,11):Vector3i(top,TerrainEdits.SOFT,TerrainEdits.NO_WATER),Vector2i(12,11):Vector3i(top,TerrainEdits.HARD,TerrainEdits.NO_WATER)}
	var data := TerrainContourMesher.mesh(cells,0,0,gen.edge_seed(),mixed)
	var seam_walls := 0
	for index in range(0,data.walls.size(),3):
		var a: Vector3 = data.walls[index]
		var b: Vector3 = data.walls[index+1]
		var c: Vector3 = data.walls[index+2]
		if absf(a.x-6.0)<0.01 and absf(b.x-6.0)<0.01 and absf(c.x-6.0)<0.01 and a.z>5.55 and a.z<5.95 and maxf(a.y,maxf(b.y,c.y))>float(high)*0.25+0.3: seam_walls += 1
	var bridge := _area_at(data.floor,Rect2(5.9,5.6,0.2,0.3),float(top)*0.25)
	check(seam_walls==0 and bridge>0.05,"A soft and a hard column of one height join without a wall or gap (%d walls, %.3f m² across)" % [seam_walls,bridge])
	# 4. Soft at +1 m next to hard at +1.5 m: the hard wall only rises above the soft top.
	var stepped := {Vector2i(11,11):Vector3i(high+4,TerrainEdits.SOFT,TerrainEdits.NO_WATER),Vector2i(12,11):Vector3i(high+6,TerrainEdits.HARD,TerrainEdits.NO_WATER)}
	data = TerrainContourMesher.mesh(cells,0,0,gen.edge_seed(),stepped)
	var low_walls := 0
	for index in range(0,data.walls.size(),3):
		var a: Vector3 = data.walls[index]
		var b: Vector3 = data.walls[index+1]
		var c: Vector3 = data.walls[index+2]
		var middle := (a+b+c)/3.0
		if absf(middle.x-6.0)<0.01 and middle.z>5.55 and middle.z<5.95 and middle.y<float(high+4)*0.25-0.02 and middle.y>float(high)*0.25+0.3: low_walls += 1
	check(low_walls==0,"A soft column beside a taller hard one leaves no sliver walls on their shared edge (%d)" % low_walls)

## Floor area (m²) at height `y` whose triangle centres lie inside `rect` (x, z).
static func _area_at(floor: PackedVector3Array, rect: Rect2, y: float) -> float:
	var total := 0.0
	for index in range(0,floor.size(),3):
		var a: Vector3 = floor[index]
		var b: Vector3 = floor[index+1]
		var c: Vector3 = floor[index+2]
		if absf(a.y-y)>0.01 or absf(b.y-y)>0.01 or absf(c.y-y)>0.01: continue
		var centre := (a+b+c)/3.0
		if not rect.has_point(Vector2(centre.x,centre.z)): continue
		total += absf((b-a).cross(c-a).y)*0.5
	return total

## Seam edges of `a` (floor triangle edges lying on x) whose end and middle
## points do not lie on a seam edge of `b` at the same height. Point contacts
## (a band pinching out on the seam) cannot open a gap and are ignored.
static func _seam_cracks(a: Dictionary, b: Dictionary, x: float) -> Array:
	var theirs := _seam_edges(b,x)
	var result := []
	for edge: Array in _seam_edges(a,x):
		var p: Vector3 = edge[0]
		var q: Vector3 = edge[1]
		for point: Vector3 in [p,q,(p+q)*0.5]:
			if not _covered(point,theirs): result.append(point)
	return result

static func _seam_edges(data: Dictionary, x: float) -> Array:
	var result := []
	for index in range(0,data.floor.size(),3):
		for k in range(3):
			var p: Vector3 = data.floor[index+k]
			var q: Vector3 = data.floor[index+(k+1)%3]
			if absf(p.x-x)<0.0005 and absf(q.x-x)<0.0005 and p.distance_to(q)>0.001: result.append([p,q])
	return result

static func _covered(point: Vector3, edges: Array) -> bool:
	for edge: Array in edges:
		var p: Vector3 = edge[0]
		var q: Vector3 = edge[1]
		var t := 0.0 if is_equal_approx(p.z,q.z) else (point.z-p.z)/(q.z-p.z)
		if t<-0.0001 or t>1.0001: continue
		if absf(lerpf(p.y,q.y,t)-point.y)<0.002 and absf(lerpf(p.z,q.z,t)-point.z)<0.002: return true
	return false

static func _seam_points(data: Dictionary, x: float) -> Array:
	var result := {}
	for index in range(data.floor.size()):
		var point: Vector3 = data.floor[index]
		if absf(point.x-x)<0.0005: result["%.3f,%.3f" % [point.y,point.z]] = true
	var keys := result.keys()
	keys.sort()
	return keys

static func _same(a: Dictionary, b: Dictionary) -> bool:
	if a.floor!=b.floor or a.steps!=b.steps or a.walls!=b.walls or a.surfaces.keys().size()!=b.surfaces.keys().size(): return false
	for key: String in a.surfaces:
		if not b.surfaces.has(key) or a.surfaces[key].vertices!=b.surfaces[key].vertices or a.surfaces[key].uv2s!=b.surfaces[key].uv2s: return false
	return true

static func _same_piece(a: Dictionary, b: Dictionary) -> bool:
	return _same(a,b)

func app_checks() -> void:
	var app: Node = load("res://scenes/main.tscn").instantiate()
	app.catalogue_root = CATALOGUE
	root.add_child(app)
	await frames(2)
	var created: Dictionary = app.catalogue.create("Edit World","42")
	check(created.ok,"Fixture: a catalogue world")
	if not created.ok: return
	var descriptor: WorldDescriptor = created.descriptor
	app.open_world(descriptor,"frost")
	for i in range(900):
		await physics_frame
		if app.world_ready: break
	check(app.world_ready and app.world_root is GeneratedWorld,"The world opens")
	if not app.world_ready: return
	var world: GeneratedWorld = app.world_root
	check(world.edits_folder.ends_with("/edits") and world.authority!=null,"The world owns its edit folder and authority")
	# Main-thread budget while streaming a new area.
	world.step_peak_ms = 0.0
	var far: Vector3 = app.player.position+Vector3(60,0,0)
	app.player.set_physics_process(false)
	app.player.position = far+Vector3.UP*20
	app.last_safe_position = app.player.position
	# The runtime must have re-centred on the new area first; right after the
	# teleport it still reports the old (settled) centre.
	var far_key := ChunkRuntimeCoordinator.key_for(ChunkRuntimeCoordinator.coord_for_position(far))
	for i in range(600):
		await physics_frame
		var centred: bool = world.runtime.center!=null and ChunkRuntimeCoordinator.key_for(world.runtime.center)==far_key
		if centred and world.runtime.settled() and world._jobs.is_empty(): break
	print("METRIC streaming peak %.1f ms %s" % [world.step_peak_ms,world.peak_parts])
	check(world.step_peak_ms<16.7,"Streaming stays inside one 60 fps frame: peak %.1f ms (%s)" % [world.step_peak_ms,world.peak_parts])
	var ground := world.terrain_ray(far.x,far.z,app.player.get_rid())
	app.player.position = ground.position+Vector3.UP*0.2 if not ground.is_empty() else far
	app.player.set_physics_process(true)
	await frames(10)
	# Edit through the world (as the dev brush does): column 2 m east.
	var feet: Vector3 = app.player.global_position
	var target := TerrainEdits.column_at(feet.x+2.0,feet.z)
	var before: int = world.authority.height(target)
	var result := {}
	for i in range(4):
		result = world.submit_edit(intent("raise",target,2,"hard",-1,world.authority))
		await frames(1)
	check(result.ok and world.authority.height(target)==before+4,"Four intents raise the ground by 1 m: %s" % [result])
	for i in range(240):
		await process_frame
		if world.edits_settled(): break
	check(world.edits_settled(),"The rebuild swaps in")
	print("METRIC edit rebuild %.1f ms, submit-to-swap %.1f ms, mesher-only %s" % [world.last_rebuild_ms,world.last_edit_latency_ms,world.peak_parts])
	check(world.last_rebuild_ms<150.0 and world.last_edit_latency_ms<400.0,"Edit rebuild %.1f ms, submit-to-swap %.1f ms" % [world.last_rebuild_ms,world.last_edit_latency_ms])
	var centre := (Vector2(target)+Vector2(0.5,0.5))*0.5
	var hit := world.terrain_ray(centre.x,centre.y,app.player.get_rid())
	check(not hit.is_empty() and absf(hit.position.y-float(before+4)*0.25)<0.02,"Collision follows the edit at once: %.2f vs %.2f" % [hit.position.y if not hit.is_empty() else -99.0,float(before+4)*0.25])
	check(world.submit_edit(intent("raise",target,2,"hard",0)).reason=="stale","The world refuses stale intents")
	# Save, close, reopen: edits persist.
	check(app.session.save_session(),"Saving writes the edits with the save")
	check(FileAccess.file_exists(world.edits_folder+"/"+TerrainEdits.region_name(TerrainEdits.region_of(TerrainEdits.chunk_of(target)))),"The region file exists")
	app.close_world(false)
	await frames(3)
	app.open_world(app.catalogue.find(descriptor.world_id))
	for i in range(900):
		await physics_frame
		if app.world_ready: break
	world = app.world_root
	check(app.world_ready and world.authority.height(target)==before+4,"Edits survive closing and reopening the world")
	# Deleting the world removes its edit folder too.
	app.close_world(false)
	await frames(3)
	var deleted: Dictionary = app.catalogue.delete(descriptor.world_id)
	check(deleted.ok and not DirAccess.dir_exists_absolute(CATALOGUE+"/"+descriptor.world_id),"Deleting a world removes its edits: %s" % [deleted])
	app.queue_free()
	await frames(2)
