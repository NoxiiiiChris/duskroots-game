class_name ChunkCache
extends RefCounted
## The chunk cache in memory (plan item 3a, the user's decisions of
## 2026-10-16 and 2026-10-18): a chunk left behind keeps its contour mesher's
## result, so walking back does not run the mesher again (three quarters of a
## generation task, measured 2026-10-18). One blob a chunk: the mesher's
## per-cell pieces and the shadow walls together with the exact inputs they
## were made from (the ring of generator cells and the edit and water
## windows), compressed. Everything else of a task runs on every visit, so the
## admission check stays the one on a freshly generated chunk state.
##
## Fail closed: a worker uses an entry only when its two checksums hold (the
## compressed bytes before they are unpacked, the raw bytes before they are
## decoded, so no damaged byte reaches the decoder), its shape is the
## mesher's (a piece for each of the chunk's cells) and its coordinate, ring
## and windows equal the task's own (`refusal`); otherwise
## the mesher runs and the fresh blob replaces the entry. The key holds the
## generator's identity, so one world's entries never serve another. A world
## that fails drops its entries; one that closes keeps them for its next visit.
##
## Threads: the map is read and written on the main thread only (the
## runtime's update, collect, release and abort). A worker gets a blob bound
## as a PackedByteArray, a copy-on-write value it only reads, and uses the
## static functions alone.
##
## Budget: BUDGET_MB, counted in blob bytes. The chunks a runtime holds (asked
## for, pending, resident) are pinned; a released chunk becomes the newest
## unvisited one, and over the budget the longest unvisited leave first. In
## memory only: nothing is written to disk (item 5a); saves, edits and the
## world descriptor are never read or touched.

## The user's budget (2026-10-18): about 300 chunks of the measured mean.
const BUDGET_MB := 128
const MEGABYTE := 1048576
## The blob's layout; a blob of another format is refused unread.
const FORMAT := 1
## Format, raw size, the checksum of the compressed rest and the checksum of
## the raw bytes (u32 each, at these offsets).
const HEADER := 16
const AT_FORMAT := 0
const AT_RAW_SIZE := 4
const AT_BODY_HASH := 8
const AT_RAW_HASH := 12
const COMPRESSION := FileAccess.COMPRESSION_ZSTD
## A larger raw size is refused unread (the largest measured: 7.3 MB).
const RAW_LIMIT := 64*MEGABYTE
## The developer switch that leaves the cache out (a reading's comparison).
const OFF_SWITCH := "--no-chunk-cache"
## What a task reports in its out (ChunkRuntimeCoordinator._generate).
const STATUS := "cache"
const BLOB := "cache_blob"
const HIT := "hit"
const REFUSED := "refused:"
const UNPACKABLE := "unpackable"
## Every field of an entry and its type.
const SHAPE := {"format":TYPE_INT,"coord":TYPE_VECTOR2I,"ring":TYPE_DICTIONARY,"edits":TYPE_DICTIONARY,
	"water":TYPE_DICTIONARY,"pieces":TYPE_DICTIONARY,"shadow":TYPE_PACKED_VECTOR3_ARRAY,"shadow_slack":TYPE_FLOAT}
## Every field of a cell's piece and its type (TerrainContourMesher._build).
const PIECE := {"surfaces":TYPE_DICTIONARY,"floor":TYPE_PACKED_VECTOR3_ARRAY,"steps":TYPE_PACKED_VECTOR3_ARRAY,
	"walls":TYPE_PACKED_VECTOR3_ARRAY,"rails":TYPE_ARRAY,"falls":TYPE_ARRAY}
## Every array of a piece's surface and its type (what TerrainContourMesher.merge reads).
const SURFACE := {"vertices":TYPE_PACKED_VECTOR3_ARRAY,"normals":TYPE_PACKED_VECTOR3_ARRAY,"colors":TYPE_PACKED_COLOR_ARRAY,
	"uvs":TYPE_PACKED_VECTOR2_ARRAY,"uv2s":TYPE_PACKED_VECTOR2_ARRAY}
## Values bytes cannot carry back (var_to_bytes keeps an object's id only).
const UNPLAIN: Array[int] = [TYPE_OBJECT,TYPE_CALLABLE,TYPE_SIGNAL,TYPE_RID]

## Whether worlds cache at all (the developer switch).
static var enabled := not (OFF_SWITCH in OS.get_cmdline_user_args())

var budget := BUDGET_MB*MEGABYTE
var bytes := 0
## Key -> {blob, pinned}; the order is the unvisited order, oldest first.
var _entries := {}
## hits, misses (no entry), stored, evicted, full (pinned entries fill the
## budget), unpackable, and "refused:<reason>".
var counts := {}

static func key_of(identity: String, chunk_key: String) -> String:
	return identity+"|"+chunk_key

## Main thread: the blob a task of `key` gets (empty: none); the entry is
## pinned while the runtime holds the chunk.
func take(key: String) -> PackedByteArray:
	if not _entries.has(key):
		_count("misses")
		return PackedByteArray()
	_entries[key].pinned = true
	return _entries[key].blob

## Main thread: what an admitted task of `key` reported in its `out`; `live`:
## the runtime still holds the chunk.
func settle(key: String, out: Dictionary, live: bool) -> void:
	var status := str(out.get(STATUS,""))
	if status==HIT: _count(HIT)
	elif status.begins_with(REFUSED) or status==UNPACKABLE:
		_count(status)
		_erase(key)
	var blob: PackedByteArray = out.get(BLOB,PackedByteArray())
	if not blob.is_empty(): put(key,blob,live)

## Main thread: stores `blob` under `key` (replacing what was there), the
## longest unvisited entries leaving first; false when pinned entries fill
## the budget.
func put(key: String, blob: PackedByteArray, pinned: bool) -> bool:
	_erase(key)
	for old: String in _entries.keys():
		if bytes+blob.size()<=budget: break
		if _entries[old].pinned: continue
		_erase(old)
		_count("evicted")
	if bytes+blob.size()>budget:
		_count("full")
		return false
	_entries[key] = {"blob":blob,"pinned":pinned}
	bytes += blob.size()
	_count("stored")
	return true

## Main thread: the runtime let `key` go; its entry is the newest unvisited.
func release(key: String) -> void:
	if not _entries.has(key): return
	var entry: Dictionary = _entries[key]
	_entries.erase(key)
	entry.pinned = false
	_entries[key] = entry

## Main thread: every entry of the generator `identity` leaves (its world failed).
func drop(identity: String) -> void:
	if identity.is_empty(): return
	for key: String in _entries.keys():
		if key.begins_with(identity+"|"): _erase(key)

func has(key: String) -> bool:
	return _entries.has(key)

func pinned(key: String) -> bool:
	return _entries.has(key) and bool(_entries[key].pinned)

func size() -> int:
	return _entries.size()

## One line for the readings.
func report() -> String:
	var held := 0
	for key: String in _entries: if _entries[key].pinned: held += 1
	return "%.1f of %d MB in %d entries (%d pinned); %s" % [bytes/float(MEGABYTE),budget/MEGABYTE,_entries.size(),held,str(counts)]

func _erase(key: String) -> void:
	if not _entries.has(key): return
	bytes -= (_entries[key].blob as PackedByteArray).size()
	_entries.erase(key)

func _count(what: String) -> void:
	counts[what] = int(counts.get(what,0))+1

## Worker: the entry of a fresh mesher run for `coord`; `windows` are the
## task's (ChunkRuntimeCoordinator.windows), `mesh` the mesher's result with
## its ring and, when drawn, its shadow walls.
static func entry_of(coord: ChunkCoord, windows: Dictionary, mesh: Dictionary) -> Dictionary:
	return {"format":FORMAT,"coord":Vector2i(coord.x,coord.y),"ring":mesh.ring,"edits":windows.get("edits",{}),
		"water":windows.get("water",{}),"pieces":mesh.pieces,"shadow":mesh.get("shadow",PackedVector3Array()),
		"shadow_slack":float(mesh.get("shadow_slack",-1.0))}

## Worker: the entry as a blob; empty when it holds a value bytes cannot
## carry back.
static func pack(entry: Dictionary) -> PackedByteArray:
	if not plain(entry): return PackedByteArray()
	var raw := var_to_bytes(entry)
	var body := raw.compress(COMPRESSION)
	var blob := PackedByteArray()
	blob.resize(HEADER)
	blob.encode_u32(AT_FORMAT,FORMAT)
	blob.encode_u32(AT_RAW_SIZE,raw.size())
	blob.encode_u32(AT_BODY_HASH,hash(body))
	blob.encode_u32(AT_RAW_HASH,hash(raw))
	blob.append_array(body)
	return blob

## Worker: the entry of a blob, or {} when the blob is not one this format
## wrote whole (format, size or a checksum: nothing is unpacked or decoded
## then, so the engine prints no error).
static func unpack(blob: PackedByteArray) -> Dictionary:
	if blob.size()<=HEADER or blob.decode_u32(AT_FORMAT)!=FORMAT: return {}
	var raw_size := blob.decode_u32(AT_RAW_SIZE)
	if raw_size<=0 or raw_size>RAW_LIMIT: return {}
	var body := blob.slice(HEADER)
	if hash(body)!=blob.decode_u32(AT_BODY_HASH): return {}
	var raw := body.decompress(raw_size,COMPRESSION)
	if raw.size()!=raw_size or hash(raw)!=blob.decode_u32(AT_RAW_HASH): return {}
	var value: Variant = bytes_to_var(raw)
	return value if value is Dictionary else {}

## Worker: "" when `entry` is the mesher's result for this coordinate (of
## `chunk_cells` cells a side), ring and windows; otherwise why it is refused.
static func refusal(entry: Dictionary, coord: ChunkCoord, chunk_cells: int, ring: Dictionary, windows: Dictionary) -> String:
	if entry.is_empty(): return "damaged"
	for field: String in SHAPE:
		if not entry.has(field) or typeof(entry[field])!=SHAPE[field]: return "shape"
	if entry.format!=FORMAT or entry.coord!=Vector2i(coord.x,coord.y): return "coord"
	if not _pieces_whole(entry.pieces,coord,chunk_cells): return "shape"
	if entry.ring!=ring: return "ring"
	if entry.edits!=windows.get("edits",{}) or entry.water!=windows.get("water",{}): return "windows"
	return ""

## True when `pieces` holds a piece of the mesher's shape for each of the
## chunk's cells and nothing else: every field, a rail set for each of
## CliffRails.SETS, every surface with its arrays (what merge() reads).
static func _pieces_whole(pieces: Dictionary, coord: ChunkCoord, chunk_cells: int) -> bool:
	if pieces.size()!=chunk_cells*chunk_cells: return false
	for y in range(coord.y*chunk_cells,(coord.y+1)*chunk_cells):
		for x in range(coord.x*chunk_cells,(coord.x+1)*chunk_cells):
			var piece: Variant = pieces.get(Vector2i(x,y))
			if not piece is Dictionary: return false
			for field: String in PIECE:
				if typeof(piece.get(field))!=PIECE[field]: return false
			if (piece.rails as Array).size()!=CliffRails.SETS: return false
			for rails: Variant in piece.rails:
				if typeof(rails)!=TYPE_PACKED_VECTOR3_ARRAY: return false
			for surface: Variant in (piece.surfaces as Dictionary).values():
				if not surface is Dictionary: return false
				for array: String in SURFACE:
					if typeof(surface.get(array))!=SURFACE[array]: return false
	return true

## True when no value inside `value` is one bytes cannot carry back.
static func plain(value: Variant) -> bool:
	if typeof(value) in UNPLAIN: return false
	if value is Dictionary:
		for key: Variant in value:
			if not plain(key) or not plain(value[key]): return false
	elif value is Array:
		for item: Variant in value:
			if not plain(item): return false
	return true
