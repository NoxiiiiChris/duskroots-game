extends SceneTree
## The chunk cache in memory (plan item 3a, ChunkCache): walking back over a
## chunk takes its mesh from the cache instead of the mesher, and the row is
## the same as a fresh generation's; an entry that does not fit (damaged,
## another chunk, another ring, other edit or water windows) is refused and
## the mesher runs; the budget lets the longest unvisited chunk go first and
## keeps the chunks the runtime holds; a world that closes keeps its entries,
## one that fails drops them. Red on the old path: run it with
## `-- --no-chunk-cache` (no cache: walking back runs the mesher again).
## Headless:
## Godot --headless --path game --script res://tests/test_chunk_cache.gd

const SEED := "1"
const HOME := Vector2i(0,0)
## A centre whose radius-1 area shares no chunk with HOME's (PROFILE: unload radius 2).
const AWAY := Vector2i(6,0)
## An edited column inside HOME's chunk: a 10 m pillar of hard ground.
const EDIT_COLUMN := Vector2i(10,10)
const EDIT_HEIGHT := 40
const EDIT_REVISION := 1
## How long a streaming visit may take before the test gives up (s).
const VISIT_SECONDS := 120
## Raw bytes no encoder wrote (an invalid Variant type in every word).
const GARBAGE_BYTES := 64
const GARBAGE_BYTE := 0xff

var checks := 0
var failures: Array[String] = []
var settings := WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE)
var accept := WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.STREAMING)
var generator: TerracedWorldGenerator
var planner: WorldPropPlan
var slack := float(TerrainShadowMesh.TOLERANCE[TerrainShadowMesh.EFFICIENT])

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok: failures.append(what)
	print(("ok   " if ok else "FAIL ")+what)

## One generation task run here, as a worker runs it.
func _task(coord: ChunkCoord, windows: Dictionary, cached: PackedByteArray = PackedByteArray(), at_slack: float = slack) -> Dictionary:
	var out := {}
	ChunkRuntimeCoordinator._generate(generator,settings,coord,out,windows,accept,at_slack,planner,cached,true)
	return out

## What a row is built from: everything of a task but its timing and cache fields.
static func _row_of(out: Dictionary) -> Dictionary:
	var row := out.duplicate()
	for key: String in ["ms","chunk",ChunkCache.STATUS,ChunkCache.BLOB]: row.erase(key)
	return row

func tasks() -> void:
	var coord := ChunkCoord.create(HOME.x,HOME.y)
	var plain_windows := {}
	var fresh := _task(coord,plain_windows)
	var blob: PackedByteArray = fresh.get(ChunkCache.BLOB,PackedByteArray())
	check(not fresh.has(ChunkCache.STATUS) and blob.size()>ChunkCache.HEADER,"a fresh task leaves its mesher's blob (%d bytes)" % blob.size())
	var again := _task(coord,plain_windows,blob)
	check(again.get(ChunkCache.STATUS)==ChunkCache.HIT and not again.has(ChunkCache.BLOB),"the blob given back is a hit and makes no new blob")
	check(_row_of(again)==_row_of(fresh),"a hit's row equals the fresh row: mesh with pieces, ring and shadow, props, borders, water, pools, snapshot, hashes")
	var other_slack := float(TerrainShadowMesh.TOLERANCE[TerrainShadowMesh.FAST])
	var drawn := _task(coord,plain_windows,blob,other_slack)
	var drawn_fresh := _task(coord,plain_windows,PackedByteArray(),other_slack)
	check(drawn.get(ChunkCache.STATUS)==ChunkCache.HIT and drawn.mesh.shadow==drawn_fresh.mesh.shadow and drawn.mesh.shadow_slack==other_slack,"another shadow setting draws its own walls on a hit")
	# Edits made while the chunk was away: other windows, the mesher runs.
	var runtime := ChunkRuntimeCoordinator.new(ChunkManager.new(settings),SEED)
	runtime.edits = TerrainEdits.new()
	runtime.edits.set_column(EDIT_COLUMN,Vector3i(EDIT_HEIGHT,TerrainEdits.HARD,TerrainEdits.NO_WATER),EDIT_REVISION)
	var edited_windows := runtime.windows(coord)
	var edited := _task(coord,edited_windows,blob)
	var edited_fresh := _task(coord,edited_windows)
	check(edited.get(ChunkCache.STATUS)==ChunkCache.REFUSED+"windows","an entry made before an edit is refused for the edited windows")
	check(_row_of(edited)==_row_of(edited_fresh) and edited.mesh!=fresh.mesh,"the refused task's row is the fresh one with the edit")
	var edited_blob: PackedByteArray = edited.get(ChunkCache.BLOB,PackedByteArray())
	check(not edited_blob.is_empty() and _task(coord,edited_windows,edited_blob).get(ChunkCache.STATUS)==ChunkCache.HIT,"the edited windows' own blob is a hit for them (real windows come back whole)")
	# Damaged, foreign or misshapen blobs fail closed into the mesher.
	var damaged := blob.duplicate()
	damaged[damaged.size()/2] = (damaged[damaged.size()/2]+1)%256
	var broken := _task(coord,plain_windows,damaged)
	check(broken.get(ChunkCache.STATUS)==ChunkCache.REFUSED+"damaged" and _row_of(broken)==_row_of(fresh),"a damaged blob is refused unread, the mesher runs")
	var old_format := blob.duplicate()
	old_format.encode_u32(0,ChunkCache.FORMAT+1)
	check(_task(coord,plain_windows,old_format).get(ChunkCache.STATUS)==ChunkCache.REFUSED+"damaged","a blob of another format is refused unread")
	var neighbour := ChunkCoord.create(HOME.x+1,HOME.y)
	var foreign := _task(neighbour,plain_windows,blob)
	check(foreign.get(ChunkCache.STATUS)==ChunkCache.REFUSED+"coord" and _row_of(foreign)==_row_of(_task(neighbour,plain_windows)),"another chunk's blob is refused")
	var entry := ChunkCache.unpack(blob)
	var ring: Dictionary = entry.ring.duplicate(true)
	var cell: Vector2i = ring.keys()[0]
	ring[cell] = {}
	entry.ring = ring
	check(_task(coord,plain_windows,ChunkCache.pack(entry)).get(ChunkCache.STATUS)==ChunkCache.REFUSED+"ring","an entry made from another ring is refused")
	entry = ChunkCache.unpack(blob)
	entry.erase("pieces")
	check(_task(coord,plain_windows,ChunkCache.pack(entry)).get(ChunkCache.STATUS)==ChunkCache.REFUSED+"shape","an entry missing a field is refused")
	entry = ChunkCache.unpack(blob)
	entry.pieces = {}
	check(_task(coord,plain_windows,ChunkCache.pack(entry)).get(ChunkCache.STATUS)==ChunkCache.REFUSED+"shape","an entry without the chunk's pieces is refused")
	entry = ChunkCache.unpack(blob)
	(entry.pieces[(entry.pieces.keys()[0])] as Dictionary).erase("floor")
	check(_task(coord,plain_windows,ChunkCache.pack(entry)).get(ChunkCache.STATUS)==ChunkCache.REFUSED+"shape","an entry with a misshapen piece is refused")
	entry = ChunkCache.unpack(blob)
	entry.pieces[entry.pieces.keys()[0]].rails = []
	check(_task(coord,plain_windows,ChunkCache.pack(entry)).get(ChunkCache.STATUS)==ChunkCache.REFUSED+"shape","an entry with a piece's rail sets missing is refused")
	entry = ChunkCache.unpack(blob)
	var drawn_piece: Dictionary = {}
	for at: Vector2i in entry.pieces:
		if not (entry.pieces[at].surfaces as Dictionary).is_empty(): drawn_piece = entry.pieces[at]
	(drawn_piece.surfaces.values()[0] as Dictionary).erase("normals")
	check(not drawn_piece.is_empty() and _task(coord,plain_windows,ChunkCache.pack(entry)).get(ChunkCache.STATUS)==ChunkCache.REFUSED+"shape","an entry with a surface's array missing is refused")
	# Bytes no encoder wrote, behind a valid outer checksum: the raw checksum
	# stops them before the decoder (which would print an engine error).
	var garbage := PackedByteArray()
	garbage.resize(GARBAGE_BYTES)
	garbage.fill(GARBAGE_BYTE)
	var body := garbage.compress(ChunkCache.COMPRESSION)
	var forged := blob.slice(0,ChunkCache.HEADER)
	forged.encode_u32(ChunkCache.AT_RAW_SIZE,garbage.size())
	forged.encode_u32(ChunkCache.AT_BODY_HASH,hash(body))
	forged.append_array(body)
	check(ChunkCache.unpack(forged).is_empty() and _task(coord,plain_windows,forged).get(ChunkCache.STATUS)==ChunkCache.REFUSED+"damaged","raw bytes that fail their checksum are never decoded")
	entry = ChunkCache.unpack(blob)
	entry.pieces[cell] = {"probe":Node.new()}
	var probe: Node = entry.pieces[cell].probe
	check(ChunkCache.pack(entry).is_empty() and not ChunkCache.plain(entry),"an entry holding an object makes no blob")
	probe.free()

func budget() -> void:
	var cache := ChunkCache.new()
	var blob := PackedByteArray()
	blob.resize(100)
	cache.budget = 300
	for key: String in ["a","b","c"]: cache.put(key,blob,false)
	cache.release("a")
	check(cache.put("d",blob,false) and not cache.has("b") and cache.has("a") and cache.bytes==300,"over the budget the longest unvisited entry leaves first (a released entry is the newest)")
	check(cache.take("c")==blob and cache.pinned("c"),"a taken entry is pinned")
	check(cache.put("e",blob,false) and cache.has("c") and not cache.has("a"),"a pinned entry stays over the budget, the oldest unpinned leaves")
	cache.take("d")
	cache.take("e")
	check(not cache.put("f",blob,false) and int(cache.counts.get("full",0))==1 and cache.size()==3,"pinned entries filling the budget store nothing more")
	cache.release("d")
	check(cache.put("f",blob,false) and not cache.has("d"),"released, the entry may leave again")
	check(cache.take("missing").is_empty() and int(cache.counts.get("misses",0))==1,"a chunk without an entry is a miss")
	cache.budget = 1000
	cache.put(ChunkCache.key_of("one","overworld/0,0"),blob,false)
	cache.put(ChunkCache.key_of("two","overworld/0,0"),blob,false)
	cache.drop("one")
	check(not cache.has(ChunkCache.key_of("one","overworld/0,0")) and cache.has(ChunkCache.key_of("two","overworld/0,0")),"a failed world drops its own entries only")
	var refused := {ChunkCache.STATUS:ChunkCache.REFUSED+"windows",ChunkCache.BLOB:blob}
	cache.settle("e",refused,true)
	check(cache.has("e") and int(cache.counts.get(ChunkCache.REFUSED+"windows",0))==1,"a refused entry is counted and replaced by the task's fresh blob")

## The cache keys of the radius-1 area round `centre`.
static func _area_keys(identity: String, centre: Vector2i) -> Array[String]:
	var keys: Array[String] = []
	for y in range(centre.y-1,centre.y+2):
		for x in range(centre.x-1,centre.x+2): keys.append(ChunkCache.key_of(identity,ChunkRuntimeCoordinator.key_for(ChunkCoord.create(x,y))))
	return keys

## A row without what belongs to its request alone.
static func _content(row: Dictionary) -> Dictionary:
	var content := row.duplicate()
	content.erase("token")
	return content

## Streams a radius-1 area round `centre` until it is resident; the rows by key.
func _visit(runtime: ChunkRuntimeCoordinator, centre: Vector2i) -> Dictionary:
	var rows := {}
	runtime.update(ChunkCoord.create(centre.x,centre.y))
	var deadline := Time.get_ticks_msec()+VISIT_SECONDS*1000
	while Time.get_ticks_msec()<deadline:
		if runtime.settled() or not runtime.failed.is_empty(): break
		await process_frame
		runtime.update(ChunkCoord.create(centre.x,centre.y))
		for row: Dictionary in runtime.collect():
			rows[row.request.chunk_key] = row
			runtime.collision_ready(row.request.chunk_key,row.token)
	return rows

func streaming() -> void:
	var runtime := ChunkRuntimeCoordinator.new(ChunkManager.new(settings),SEED)
	runtime.prop_plan = planner
	runtime.cache = ChunkCache.new() if ChunkCache.enabled else null
	var first: Dictionary = await _visit(runtime,HOME)
	check(runtime.settled() and first.size()==9,"the home area streams in (%d chunks)" % first.size())
	var identity := runtime.generator.identity()
	var home := _area_keys(identity,HOME)
	var cache := runtime.cache
	check(cache!=null and cache.size()==9 and home.all(func(key: String) -> bool: return cache.pinned(key)),"every chunk of the area is cached and pinned while resident")
	await _visit(runtime,AWAY)
	check(cache!=null and home.all(func(key: String) -> bool: return cache.has(key) and not cache.pinned(key)) and _area_keys(identity,AWAY).all(func(key: String) -> bool: return cache.pinned(key)),"the chunks left behind keep their entries, unpinned; the new area's are pinned")
	var hits_before := int(cache.counts.get(ChunkCache.HIT,0)) if cache!=null else 0
	var back: Dictionary = await _visit(runtime,HOME)
	var hits := (int(cache.counts.get(ChunkCache.HIT,0)) if cache!=null else 0)-hits_before
	check(hits==9,"walking back takes all 9 meshes from the cache, the mesher runs for none (%d hits)" % hits)
	var same := back.size()==first.size()
	for key: String in first:
		if not same: break
		same = back.has(key) and _content(back[key])==_content(first[key])
	check(same,"the rows walking back equal the first visit's, field by field")
	check(cache==null or not cache.counts.keys().any(func(what: String) -> bool: return what.begins_with(ChunkCache.REFUSED)),"no entry was refused on the clean walk")
	# A closing world keeps its entries for the next visit; a failing one drops them.
	var world := GeneratedWorld.new()
	world.cover = GroundCoverField.new()
	var bootstrap := StaticBody3D.new()
	bootstrap.name = "BootstrapSurface"
	world.add_child(bootstrap)
	world.runtime = runtime
	world.shut()
	var all_keys := home+_area_keys(identity,AWAY)
	check(cache!=null and cache.size()==18 and all_keys.all(func(key: String) -> bool: return not cache.pinned(key)),"a world that closes keeps its entries, none pinned")
	# Closed with tasks in flight: what they took is let go too.
	var closing := ChunkRuntimeCoordinator.new(ChunkManager.new(settings),SEED)
	closing.cache = cache
	closing.update(ChunkCoord.create(HOME.x,HOME.y))
	var taken := home.filter(func(key: String) -> bool: return cache!=null and cache.pinned(key)).size()
	var in_flight := closing.jobs.size()
	closing.abort("chunk cache test",true)
	check(taken>0 and taken==in_flight,"each request in flight pins its entry (%d of %d)" % [taken,in_flight])
	check(cache!=null and all_keys.all(func(key: String) -> bool: return not cache.pinned(key)) and cache.size()==18,"closing with tasks in flight unpins what they took and keeps the entries")
	var failing := ChunkRuntimeCoordinator.new(ChunkManager.new(settings),SEED)
	failing.cache = cache
	world.runtime = failing
	world.fail("chunk cache test")
	check(cache!=null and cache.size()==0,"a world that fails drops its entries")
	world.cover.free()
	world.free()

func run() -> void:
	generator = TerracedWorldGenerator.create(WorldSeed.create(SEED),settings,ChunkRuntimeCoordinator.WORLD)
	planner = WorldPropPlan.create(WorldSeed.create(SEED),WorldPropCatalog.shared(),generator)
	print("CHUNK CACHE: cache %s" % ("on" if ChunkCache.enabled else "OFF (--no-chunk-cache)"))
	tasks()
	budget()
	await streaming()
	print("CHUNK CACHE: %d checks, %d failures" % [checks,failures.size()])
	quit(0 if failures.is_empty() else 1)
