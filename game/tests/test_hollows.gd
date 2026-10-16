extends SceneTree
## Hollow layer (A4.8 tunnels, package 1; world.md §3.2 row "Tunnels"),
## headless on the generator, the terrain edit authority, the mesher and
## WorldUndo (no scene). A mesa is raised on flat ground and dug into:
##   * a corridor dug into its face leaves the ground above as it was, and
##     its mouth is cut square (both mouth columns hard edits);
##   * the same intents give the same hollows and the same mesh twice;
##   * the mesh: a floor to stand on, a ceiling and walls that collide, a
##     wall at the corridor's end, the mouth open in the terrain's wall
##     (which is closed without the hollow) and closed above it;
##   * a second corridor crosses above with 0.5 m between (two spans in one
##     column); one with less between becomes one hollow with the first;
##   * break-through: a hollow with too thin a roof opens the ground to its
##     floor, and so does digging down onto a hollow;
##   * intents are validated (schema, reach, staleness, floors in the air);
##   * save and load are exact, a damaged or cut file fails the load closed,
##     and so do hollows that do not fit the loaded ground;
##   * a save is one commit over the edit and hollow files: cut short
##     before its commit the old save stays, cut short after it the next
##     load finishes it; a damaged commit file fails closed and names
##     outside the folder are refused;
##   * undo takes a corridor and its mouth back, redo brings both again.

const SEED := "1"
const ACTOR := "digger"
## The mesa: MESA columns square, raised twice by RAISE steps.
const MESA := 12
const RAISE := 16
## Free flat ground searched round the mesa (columns) and how far out
## (chunks) the search goes.
const MARGIN := 4
const SEARCH := 6
## The mesa's corner inside its chunk (columns).
const CORNER := 8
const EDIT_MARGIN := ChunkRuntimeCoordinator.EDIT_MARGIN
const STEP := TerrainEdits.STEP_METRES
const COLUMN := TerrainEdits.COLUMN_METRES
const HEIGHT := TerrainHollows.HEIGHT
## Faces are matched within this (m).
const NEAR := 0.01
const INSET := 0.05
## The gates' clock steps this far (ms) per intent: no rate limit in a test.
const TICK := 100

var checks := 0
var failures := 0
var generator: TerracedWorldGenerator
var natural: TerrainNaturalField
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
	generator = TerracedWorldGenerator.create(WorldSeed.create(SEED),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)
	natural = TerrainNaturalField.create(generator)
	var origin := _site()
	check(origin!=Vector2i.MAX,"Seed %s: flat dry ground for the mesa" % SEED)
	if origin!=Vector2i.MAX:
		_statics()
		_dig(origin)
	print("HOLLOW TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

## The mesa's corner column: flat dry natural ground round it.
func _site() -> Vector2i:
	for ring in range(SEARCH+1):
		for cy in range(-ring,ring+1):
			for cx in range(-ring,ring+1):
				if maxi(absi(cx),absi(cy))!=ring: continue
				var corner := Vector2i(cx,cy)*TerrainEdits.CHUNK_COLUMNS+Vector2i(CORNER,CORNER)
				if _flat(corner): return corner
	return Vector2i.MAX

func _flat(corner: Vector2i) -> bool:
	var level := natural.column(corner).x
	for dy in range(-MARGIN,MESA+MARGIN):
		for dx in range(-MARGIN,MESA+MARGIN):
			var value := natural.column(corner+Vector2i(dx,dy))
			if value.x!=level or value.y!=TerrainEdits.NO_WATER: return false
	return true

func _world(origin: Vector2i) -> Dictionary:
	var edits := TerrainEdits.new()
	var authority := TerrainEditAuthority.create(edits,TerrainNaturalField.create(generator))
	var feet := Vector3((origin.x+MESA*0.5)*COLUMN,0.0,(origin.y+MESA*0.5)*COLUMN)
	authority.actor_position = func(_actor: String) -> Variant: return feet
	authority.gate.clock = _tick
	var builds := StructureAuthority.create(StructureLayer.new(),authority)
	var undo := WorldUndo.create(builds)
	undo.gate.clock = _tick
	return {"edits":edits,"authority":authority,"undo":undo}

func _tick() -> int:
	_clock += TICK
	return _clock

func _intent(authority: TerrainEditAuthority, op: String, targets: Array, extra: Dictionary = {}) -> Dictionary:
	_ids += 1
	var intent := {"intent_id":"t%d" % _ids,"actor":ACTOR,"op":op,"center":[targets[0][0],targets[0][1]],"size":1,"style":"hard",
		"base_revision":authority.revision(),"targets":targets}
	intent.merge(extra)
	return intent

func _hollow(authority: TerrainEditAuthority, columns: Array, floor: int) -> Dictionary:
	var targets := []
	for column: Vector2i in columns: targets.append([column.x,column.y,floor])
	return authority.submit(_intent(authority,TerrainHollowOps.OP,targets))

## The mesa: the square raised twice, hard.
func _mesa(authority: TerrainEditAuthority, origin: Vector2i) -> bool:
	for pass_index in range(2):
		_ids += 1
		var raised := authority.submit({"intent_id":"m%d" % _ids,"actor":ACTOR,"op":"raise","center":[origin.x,origin.y],"size":1,"style":"hard",
			"base_revision":authority.revision(),"shape":"rect","to":[origin.x+MESA-1,origin.y+MESA-1],"steps":RAISE})
		if not raised.ok: return false
	return true

## The first corridor: two columns wide, into the west face.
static func _corridor(origin: Vector2i) -> Array:
	var columns := []
	for dx in range(6):
		for dz in [5,6]: columns.append(origin+Vector2i(dx,dz))
	return columns

func _statics() -> void:
	var one := TerrainHollows.carved(PackedInt32Array(),0,10)
	check(one==PackedInt32Array([0,10]),"A first hollow is one span")
	check(TerrainHollows.carved(one,12,22)==PackedInt32Array([0,10,12,22]),"A hollow 0.5 m above another stays its own span")
	check(TerrainHollows.carved(one,11,21)==PackedInt32Array([0,21]),"A hollow with less than 0.5 m between joins the other")
	check(TerrainHollows.carved(PackedInt32Array([0,10,30,40]),12,29)==PackedInt32Array([0,10,12,40]),"A hollow joins the one above it and keeps the one below")
	check(TerrainHollows.settled(one,12)==[12,one],"0.5 m of roof holds")
	check(TerrainHollows.settled(one,11)==[0,PackedInt32Array()],"Less than 0.5 m of roof breaks through to the floor")
	check(TerrainHollows.settled(PackedInt32Array([0,10,12,22]),20)==[12,PackedInt32Array([0,10])],"A break-through stops on the hollow below")
	check(not TerrainHollows.valid(PackedInt32Array([0,10,11,20])) and not TerrainHollows.valid(PackedInt32Array([5,5])) and TerrainHollows.valid(PackedInt32Array([0,10,12,22])),"Span rules")

func _dig(origin: Vector2i) -> void:
	var world := _world(origin)
	var authority: TerrainEditAuthority = world.authority
	var hollows := authority.hollows
	var base := natural.column(origin).x
	var top := base+RAISE*2
	check(_mesa(authority,origin) and authority.height(origin)==top,"The mesa stands")
	# Validation.
	var corridor := _corridor(origin)
	var bad := _intent(authority,TerrainHollowOps.OP,[[origin.x,origin.y,base]],{"fit":"cut"})
	check(authority.submit(bad).reason=="invalid","A hollow intent with a fit is invalid")
	check(_hollow(authority,[origin+Vector2i(60,0)],base).reason=="range","A hollow beyond reach is refused")
	check(_hollow(authority,[origin],top).reason==TerrainHollowOps.NOTHING,"A hollow floor at the ground's top digs nothing")
	var stale := _intent(authority,TerrainHollowOps.OP,[[origin.x,origin.y,base]])
	stale.base_revision = 0
	check(authority.submit(stale).reason=="stale","A hollow intent on an older revision is stale")
	check(hollows.is_empty(),"Refused intents dig nothing")
	# The corridor.
	var dug := _hollow(authority,corridor,base)
	check(dug.ok and (dug.hollowed as Array).size()==corridor.size(),"The corridor is dug")
	var intact := true
	for column: Vector2i in corridor:
		if authority.height(column)!=top or hollows.spans(column)!=PackedInt32Array([base,base+HEIGHT]): intact = false
	check(intact,"The ground over the corridor is as it was, every column holds its span")
	check(int(dug.matter.removed_steps)==corridor.size()*HEIGHT,"The corridor removed its own volume")
	var outside := origin+Vector2i(-1,5)
	check(authority.edits.has_column(outside) and authority.edits.column(outside)==Vector3i(base,TerrainEdits.HARD,TerrainEdits.NO_WATER),
		"The ground before the mouth is cut square at its own height")
	# The same intents again: the same hollows, the same mesh.
	var twin := _world(origin)
	_mesa(twin.authority,origin)
	_hollow(twin.authority,corridor,base)
	var region := TerrainEdits.region_of(TerrainEdits.chunk_of(origin))
	check(TerrainHollows.encode(region,hollows.chunks)==TerrainHollows.encode(region,(twin.authority as TerrainEditAuthority).hollows.chunks),"The same intents give the same hollows")
	var mesh := _mesh(authority,origin,true)
	check(_fingerprint(mesh)==_fingerprint(_mesh(twin.authority,origin,true)),"The same hollows give the same mesh")
	_mesh_checks(mesh,_mesh(authority,origin,false),origin,base,top)
	# Crossing above with 0.5 m between; joining with less.
	var above := []
	for dz in range(2,10): above.append(origin+Vector2i(3,dz))
	check(_hollow(authority,above,base+HEIGHT+TerrainHollows.ROOF).ok,"A corridor crosses above")
	check(hollows.spans(origin+Vector2i(3,5))==PackedInt32Array([base,base+HEIGHT,base+HEIGHT+2,base+HEIGHT*2+2]),"The crossing column holds two spans")
	var close := []
	for dz in range(3,9): close.append(origin+Vector2i(1,dz))
	check(_hollow(authority,close,base+HEIGHT+1).ok,"A corridor crosses with less than 0.5 m between")
	check(hollows.spans(origin+Vector2i(1,5))==PackedInt32Array([base,base+HEIGHT*2+1]),"The two became one hollow there")
	check(hollows.spans(origin+Vector2i(1,3))==PackedInt32Array([base+HEIGHT+1,base+HEIGHT*2+1]),"Beside the crossing the upper corridor is its own span")
	# Break-through.
	var thin := origin+Vector2i(9,9)
	var opened := _hollow(authority,[thin],top-HEIGHT-1)
	check(opened.ok and authority.height(thin)==top-HEIGHT-1 and hollows.spans(thin).is_empty() and (opened.changed as Array).has(thin),
		"A hollow under less than 0.5 m of roof opens the ground to its floor")
	var shaft := origin+Vector2i(5,5)
	var sunk := authority.submit(_intent(authority,"set",[[shaft.x,shaft.y,base+HEIGHT+1]],{"fit":"cut"}))
	check(sunk.ok and authority.height(shaft)==base and hollows.spans(shaft).is_empty() and (sunk.hollowed as Array).has(shaft),
		"Digging down onto a hollow breaks through to its floor")
	check(int(sunk.matter.removed_steps)==top-base-HEIGHT,"The shaft's air yields nothing")
	var held := authority.submit(_intent(authority,"set",[[origin.x,origin.y+5,base+HEIGHT+2]],{"fit":"cut"}))
	check(held.ok and authority.height(origin+Vector2i(0,5))==base+HEIGHT+2 and not hollows.spans(origin+Vector2i(0,5)).is_empty(),"Ground dug down to 0.5 m over a hollow holds")
	_save_load(world,origin)
	_commit(world,origin,base,top)
	_release(twin)
	_undo(world,origin,base)

## The chunk mesh round the mesa, with or without its hollows.
func _mesh(authority: TerrainEditAuthority, origin: Vector2i, hollow: bool) -> Dictionary:
	var chunk := TerrainEdits.chunk_of(origin)
	var water := {"columns":{},"dry":{},"meets":{}}
	if hollow: water[TerrainContourMesher.HOLLOWS] = authority.hollows.window(chunk,EDIT_MARGIN)
	var ring := generator.cells_around(ChunkCoord.create(chunk.x,chunk.y),3)
	return TerrainContourMesher.mesh(ring,chunk.x*8,chunk.y*8,generator.edge_seed(),authority.edits.window(chunk,EDIT_MARGIN),[],water)

static func _fingerprint(mesh: Dictionary) -> String:
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	for faces: String in ["floor","steps","walls"]: hashing.update((mesh[faces] as PackedVector3Array).to_byte_array())
	var keys: Array = mesh.surfaces.keys()
	keys.sort()
	for key: String in keys:
		hashing.update(key.to_utf8_buffer())
		hashing.update((mesh.surfaces[key].vertices as PackedVector3Array).to_byte_array())
	return hashing.finish().hex_encode()

## A face of `faces` stands in the plane x = `x` across the box z0..z1, y0..y1.
static func _wall_x(faces: PackedVector3Array, x: float, z0: float, z1: float, y0: float, y1: float) -> bool:
	for i in range(0,faces.size(),3):
		var low := faces[i].min(faces[i+1]).min(faces[i+2])
		var high := faces[i].max(faces[i+1]).max(faces[i+2])
		if absf(low.x-x)>NEAR or absf(high.x-x)>NEAR: continue
		if low.z<z1-INSET and high.z>z0+INSET and low.y<y1-INSET and high.y>y0+INSET: return true
	return false

## A level face of `faces` at height `y` covers the point (x, z).
static func _level(faces: PackedVector3Array, y: float, x: float, z: float) -> bool:
	for i in range(0,faces.size(),3):
		var low := faces[i].min(faces[i+1]).min(faces[i+2])
		var high := faces[i].max(faces[i+1]).max(faces[i+2])
		if absf(low.y-y)>NEAR or absf(high.y-y)>NEAR: continue
		if low.x<=x and high.x>=x and low.z<=z and high.z>=z: return true
	return false

func _mesh_checks(mesh: Dictionary, plain: Dictionary, origin: Vector2i, base: int, top: int) -> void:
	var first: Vector2i = origin+Vector2i(0,5)
	var middle := (Vector2(first)+Vector2(0.5,0.5))*COLUMN
	var floor_y := base*STEP
	var ceiling_y := (base+HEIGHT)*STEP
	check(_level(mesh.floor,floor_y,middle.x,middle.y),"The corridor has a floor to stand on")
	check(_level(mesh.floor,top*STEP,middle.x,middle.y),"The ground over the corridor still collides")
	check(_level(mesh.steps,ceiling_y,middle.x,middle.y),"The corridor's ceiling collides")
	var mouth_x := first.x*COLUMN
	var z0 := first.y*COLUMN
	var solid: PackedVector3Array = mesh.steps+mesh.walls
	var before: PackedVector3Array = plain.steps+plain.walls
	check(_wall_x(before,mouth_x,z0,z0+COLUMN,floor_y,ceiling_y),"Without the hollow the mesa's face is closed there")
	check(not _wall_x(solid,mouth_x,z0,z0+COLUMN,floor_y,ceiling_y),"The mouth is open in the mesa's face")
	check(_wall_x(solid,mouth_x,z0,z0+COLUMN,ceiling_y,top*STEP),"The face over the mouth stays closed")
	check(_wall_x(solid,mouth_x,z0-COLUMN,z0,floor_y,ceiling_y),"The face beside the mouth stays closed")
	check(_wall_x(mesh.steps,(origin.x+6)*COLUMN,z0,z0+COLUMN,floor_y,ceiling_y),"The corridor ends in a wall")
	var looks := {"mtop:":false,TerrainHollowMesh.GROUND_KEY:false}
	for key: String in mesh.surfaces:
		for prefix: String in looks:
			if key.begins_with(prefix): looks[prefix] = true
	check(looks["mtop:"] and looks[TerrainHollowMesh.GROUND_KEY],"The hollow draws its floor, its ceiling and its walls in the ground's material")

func _save_load(world: Dictionary, origin: Vector2i) -> void:
	var authority: TerrainEditAuthority = world.authority
	var hollows := authority.hollows
	var region := TerrainEdits.region_of(TerrainEdits.chunk_of(origin))
	var folder := OS.get_user_data_dir()+"/test_hollows_%d" % Time.get_ticks_usec()
	check(hollows.has_unsaved() and hollows.flush(folder).ok and not hollows.has_unsaved(),"The hollows are written")
	check((authority.edits as TerrainEdits).flush(folder).ok,"The edits are written beside them")
	var loaded := TerrainHollows.new()
	check(loaded.load_folder(folder).ok and loaded.chunks==hollows.chunks and loaded.revision==hollows.revision,"Save and load are exact")
	var again := TerrainEdits.new()
	check(again.load_folder(folder).ok and TerrainEdits.encode(region,again.chunks)==TerrainEdits.encode(region,authority.edits.chunks),"The edits load beside the hollow files")
	# Hollows and ground are separate files: a pair that does not fit is told.
	check(TerrainHollowOps.mismatch(authority).is_empty(),"The loaded hollows fit their ground")
	var bare := TerrainEditAuthority.create(TerrainEdits.new(),natural)
	bare.hollows = loaded
	check(not TerrainHollowOps.mismatch(bare).is_empty(),"Hollows without the ground they were dug in are refused")
	var path := folder+"/"+TerrainHollows.region_name(region)
	var bytes := FileAccess.get_file_as_bytes(path)
	check(not TerrainHollows.decode(bytes).is_empty(),"The region file decodes")
	var damaged := bytes.duplicate()
	damaged[bytes.size()/2] = damaged[bytes.size()/2]^0xff
	_write(path,damaged)
	var failed := loaded.load_folder(folder)
	check(not failed.ok and loaded.is_empty(),"A damaged hollow file fails the load closed")
	_write(path,bytes.slice(0,bytes.size()-7))
	check(not loaded.load_folder(folder).ok,"A cut hollow file fails the load")
	check(TerrainHollows.region_from_name("h.1.x.dkhl")==TerrainHollows.NO_REGION and TerrainHollows.region_from_name("h.-3.4.dkhl")==Vector2i(-3,4),"Region file names")
	for file: String in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder+"/"+file)
	DirAccess.remove_absolute(folder)

## The region files of a folder: name -> bytes.
static func _files(folder: String) -> Dictionary:
	var result := {}
	for file: String in DirAccess.get_files_at(folder): result[file] = FileAccess.get_file_as_bytes(folder+"/"+file)
	return result

func _commit(world: Dictionary, origin: Vector2i, base: int, top: int) -> void:
	var authority: TerrainEditAuthority = world.authority
	var hollows := authority.hollows
	var region := TerrainEdits.region_of(TerrainEdits.chunk_of(origin))
	var folder := OS.get_user_data_dir()+"/test_hollow_commit_%d" % Time.get_ticks_usec()
	var manifest := folder+"/"+RegionCommit.MANIFEST
	var stores := [authority.edits,StructureLayer.new(),hollows]
	# A first save: a hollow with a mouth in the mesa's east face (both files).
	check(_hollow(authority,[origin+Vector2i(MESA-1,2)],base).ok and RegionCommit.save(folder,stores).ok,"A save commits the edits and the hollows")
	var first := _files(folder)
	check(first.size()==2 and not hollows.has_unsaved() and not authority.edits.has_unsaved(),"The commit leaves the region files and nothing else")
	# A second change of both: a break-through.
	check(_hollow(authority,[origin+Vector2i(MESA-2,MESA-2)],top-HEIGHT-1).ok,"A break-through changes ground and hollows")
	var plan := RegionCommit.stage(folder,stores)
	check(plan.ok and (plan.moves as Array).size()==2,"Both files are staged")
	var staged := _files(folder)
	var old := true
	for file: String in first:
		if staged.get(file)!=first[file]: old = false
	check(old and RegionCommit.recover(folder).ok and TerrainHollows.new().load_folder(folder).ok,"A save cut short before its commit leaves the old save")
	check(RegionCommit.seal(folder,plan).ok and FileAccess.file_exists(manifest),"The commit file is written")
	# Cut short after the first move: the load finishes the save.
	DirAccess.rename_absolute(plan.moves[0][0],plan.moves[0][1])
	check(RegionCommit.recover(folder).ok and not FileAccess.file_exists(manifest) and _files(folder).size()==2,"A save cut short after its commit is finished by the load")
	var edits := TerrainEdits.new()
	var loaded := TerrainHollows.new()
	check(edits.load_folder(folder).ok and loaded.load_folder(folder).ok and loaded.chunks==hollows.chunks
		and TerrainEdits.encode(region,edits.chunks)==TerrainEdits.encode(region,authority.edits.chunks),"The finished save is the new state of both")
	var fresh := TerrainEditAuthority.create(edits,natural)
	fresh.hollows = loaded
	check(TerrainHollowOps.mismatch(fresh).is_empty(),"Its hollows fit its ground")
	# Commit files are checked before anything is moved.
	_write(manifest,"not a commit".to_utf8_buffer())
	check(not RegionCommit.recover(folder).ok,"A damaged commit file fails closed")
	var outside := JSON.stringify({"moves":[["../r.0.0.dked.tmp","../r.0.0.dked"]],"removes":[]})
	check(RegionCommit.read(folder,outside.sha256_text()+"\n"+outside).is_empty(),"A commit file naming a path outside the folder is refused")
	var foreign := JSON.stringify({"moves":[],"removes":["world.json"]})
	check(RegionCommit.read(folder,foreign.sha256_text()+"\n"+foreign).is_empty(),"A commit file naming another kind of file is refused")
	for store: Variant in stores: store.flushed()
	for file: String in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder+"/"+file)
	DirAccess.remove_absolute(folder)

static func _write(path: String, bytes: PackedByteArray) -> void:
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()

func _undo(world: Dictionary, origin: Vector2i, base: int) -> void:
	var authority: TerrainEditAuthority = world.authority
	var undo: WorldUndo = world.undo
	var hollows := authority.hollows
	var columns := [origin+Vector2i(7,MESA-1),origin+Vector2i(7,MESA-2)]
	var outside := origin+Vector2i(7,MESA)
	undo.begin(ACTOR)
	var dug := _hollow(authority,columns,base)
	check(dug.ok and undo.end(),"A corridor is one undo step")
	check(authority.edits.has_column(outside),"Its mouth was cut square")
	_ids += 1
	var back := undo.submit({"intent_id":"u%d" % _ids,"actor":ACTOR,"op":"undo"})
	check(back.ok and (back.hollowed as Array).size()==columns.size(),"Undo takes the corridor back")
	check(hollows.spans(columns[0]).is_empty() and hollows.spans(columns[1]).is_empty() and not authority.edits.has_column(outside),"Hollow and mouth are gone")
	_ids += 1
	var forth := undo.submit({"intent_id":"u%d" % _ids,"actor":ACTOR,"op":"redo"})
	check(forth.ok and hollows.spans(columns[0])==PackedInt32Array([base,base+HEIGHT]) and authority.edits.has_column(outside),"Redo brings both again")
	_release(world)

## A structure authority and its parts hold each other: let them go.
static func _release(world: Dictionary) -> void:
	var builds: StructureAuthority = (world.undo as WorldUndo).builds
	builds.plate_ops.auth = null
	builds.supply.auth = null
