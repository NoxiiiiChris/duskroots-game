class_name TerrainHollows
extends RefCounted
## Hollows under intact ground (A4.8 tunnels, world.md §3.2 row "Tunnels").
## The heightfield keeps one top per 0.5 m column; a column may also hold
## hollow spans below it: [floor, ceiling] in 0.25 m steps, bottom to top,
## with at least ROOF steps of ground between two spans and between the
## topmost ceiling and the column's top. A span is air from `floor` up to
## `ceiling`; the ground above stays as it is (surface, cover, props, water).
## Owned by the terrain edit authority (TerrainHollowOps): nothing else
## writes here. Every chunk (32x32 columns) keeps the world edit revision of
## its last change, the same revision the terrain edits count.
##
## Persistence: binary region files `h.<rx>.<ry>.dkhl` beside the edit
## regions (REGION_CHUNKS x REGION_CHUNKS chunks), written atomically with
## every save (temp file, verified read-back, rename). A region file is
## MAGIC, format VERSION (u16), rx, ry (s32), chunk count (u16), per chunk
## cx, cy (s32), revision (u32), column count (u16), per column local index
## (u16), span count (u8), per span floor (s16), ceiling (s16); then the
## SHA-256 of all of it. A damaged file fails the whole load.
## Pure data: no scene or global dependencies (runs headless on a server).

const CHUNK_COLUMNS := TerrainEdits.CHUNK_COLUMNS
const REGION_CHUNKS := TerrainEdits.REGION_CHUNKS
## A dug hollow's height (user 2026-10-10: 2.5 m, fixed).
const HEIGHT := 10
## Least ground over a ceiling and between two hollows (0.5 m); less breaks
## through.
const ROOF := 2
const MAX_SPANS := 16
const MAGIC := "DKHL"
const VERSION := 1
const SUFFIX := ".dkhl"
const MAX_FILE_BYTES := 16777216
## Bytes before the first chunk plus the hash; a chunk's and a column's head.
const FILE_HEAD := 48
const CHUNK_HEAD := 14
const COLUMN_HEAD := 3
const SPAN_BYTES := 4
const HASH_BYTES := 32
const NO_REGION := Vector2i(2147483647,0)

var revision := 0
## Vector2i chunk -> {"revision": int, "columns": {Vector2i local ->
##   PackedInt32Array [floor, ceiling, ...] bottom to top}}
var chunks := {}
var _dirty_regions := {}
## Undo journal (WorldUndo): while a Dictionary {columns: {}}, the first
## change of every column records its spans before; null = not recording.
var journal: Variant = null

func is_empty() -> bool:
	return chunks.is_empty()

func has(column: Vector2i) -> bool:
	var owner := TerrainEdits.chunk_of(column)
	var chunk: Dictionary = chunks.get(owner,{})
	return not chunk.is_empty() and (chunk.columns as Dictionary).has(column-owner*CHUNK_COLUMNS)

## The column's spans, bottom to top: [floor, ceiling, ...]; empty when none.
func spans(column: Vector2i) -> PackedInt32Array:
	var owner := TerrainEdits.chunk_of(column)
	var chunk: Dictionary = chunks.get(owner,{})
	if chunk.is_empty(): return PackedInt32Array()
	return (chunk.columns as Dictionary).get(column-owner*CHUNK_COLUMNS,PackedInt32Array())

## True when the level ending at step `step` of the column is hollow air.
func inside(column: Vector2i, step: int) -> bool:
	var held := spans(column)
	for i in range(0,held.size(),2):
		if step>held[i] and step<=held[i+1]: return true
	return false

## The ground a body whose feet are at step `at` stands over in a column
## with its top at `top`: the floor of the lowest hollow whose ceiling lies
## above the feet, else the top (tunnels, package 2: a body in a tunnel has
## the tunnel's floor under it, one on the land above it the surface).
static func ground_below(held: PackedInt32Array, top: int, at: int) -> int:
	for i in range(0,held.size(),2):
		if at<held[i+1]: return held[i]
	return top

## The hollow span [floor, ceiling] of the column a body with its feet at
## step `at` stands in (its feet under the ceiling, at most `sunk` steps
## under the floor); empty when it stands in none.
func span_at(column: Vector2i, at: int, sunk: int = 0) -> PackedInt32Array:
	var held := spans(column)
	for i in range(0,held.size(),2):
		if at<held[i+1]: return held.slice(i,i+2) if at>=held[i]-sunk else PackedInt32Array()
	return PackedInt32Array()

func chunk_revision(chunk: Vector2i) -> int:
	return int(chunks.get(chunk,{}).get("revision",0))

## Stores a column's spans (empty: none left) at world revision `at_revision`.
func set_spans(column: Vector2i, value: PackedInt32Array, at_revision: int) -> void:
	if journal is Dictionary and not (journal.columns as Dictionary).has(column): journal.columns[column] = snapshot(column)
	var owner := TerrainEdits.chunk_of(column)
	if not chunks.has(owner): chunks[owner] = {"revision":0,"columns":{}}
	var chunk: Dictionary = chunks[owner]
	if value.is_empty(): (chunk.columns as Dictionary).erase(column-owner*CHUNK_COLUMNS)
	else: chunk.columns[column-owner*CHUNK_COLUMNS] = value.duplicate()
	chunk.revision = at_revision
	revision = maxi(revision,at_revision)
	_dirty_regions[TerrainEdits.region_of(owner)] = true

## A column's record for the undo journal: its spans (a copy).
func snapshot(column: Vector2i) -> PackedInt32Array:
	return spans(column).duplicate()

## `held` with the span [floor, ceiling] dug: spans it touches or leaves less
## than ROOF of ground to become one hollow with it.
static func carved(held: PackedInt32Array, floor: int, ceiling: int) -> PackedInt32Array:
	var result := PackedInt32Array()
	var placed := false
	for i in range(0,held.size(),2):
		if held[i+1]+ROOF<=floor:
			result.append(held[i])
			result.append(held[i+1])
		elif held[i]-ROOF>=ceiling:
			if not placed:
				result.append(floor)
				result.append(ceiling)
				placed = true
			result.append(held[i])
			result.append(held[i+1])
		else:
			floor = mini(floor,held[i])
			ceiling = maxi(ceiling,held[i+1])
	if not placed:
		result.append(floor)
		result.append(ceiling)
	return result

## The break-through rule: [top, spans] of a column whose ground would end
## at `top`. Every span left with less than ROOF of ground above it opens:
## the ground falls to its floor and the span is gone (an open cut, a shaft).
static func settled(held: PackedInt32Array, top: int) -> Array:
	var result := held.duplicate()
	while result.size()>=2 and top<result[result.size()-1]+ROOF:
		top = mini(top,result[result.size()-2])
		result.resize(result.size()-2)
	return [top,result]

## True for well-formed spans under a ground top of `top` (see the class notes).
static func valid(held: PackedInt32Array, top: int = TerrainEdits.MAX_HEIGHT+ROOF) -> bool:
	if held.size()%2!=0 or held.size()>MAX_SPANS*2: return false
	var below := TerrainEdits.MIN_HEIGHT-ROOF
	for i in range(0,held.size(),2):
		if held[i]<below+ROOF or held[i+1]<=held[i]: return false
		below = held[i+1]
	return held.is_empty() or below+ROOF<=top

## Spans of the chunk's columns plus `margin` columns around it, keyed by
## global column: a fresh dictionary, safe to hand to a worker thread.
func window(chunk: Vector2i, margin: int) -> Dictionary:
	var result := {}
	if chunks.is_empty(): return result
	var low := chunk*CHUNK_COLUMNS-Vector2i(margin,margin)
	var high := chunk*CHUNK_COLUMNS+Vector2i(CHUNK_COLUMNS+margin-1,CHUNK_COLUMNS+margin-1)
	for owner_y in range(TerrainEdits.chunk_of(low).y,TerrainEdits.chunk_of(high).y+1):
		for owner_x in range(TerrainEdits.chunk_of(low).x,TerrainEdits.chunk_of(high).x+1):
			var owner := Vector2i(owner_x,owner_y)
			if not chunks.has(owner): continue
			for local: Vector2i in chunks[owner].columns:
				var global: Vector2i = owner*CHUNK_COLUMNS+local
				if global.x>=low.x and global.y>=low.y and global.x<=high.x and global.y<=high.y:
					result[global] = (chunks[owner].columns[local] as PackedInt32Array).duplicate()
	return result

func has_unsaved() -> bool:
	return not _dirty_regions.is_empty()

func clear() -> void:
	chunks.clear()
	_dirty_regions.clear()
	revision = 0

# --- Persistence ----------------------------------------------------------------

## Loads every hollow region of `folder` (missing folder: none). Returns
## {ok, message}; a damaged file fails the whole load (never silently drops).
func load_folder(folder: String) -> Dictionary:
	clear()
	if folder.is_empty() or not DirAccess.dir_exists_absolute(folder): return {"ok":true,"message":""}
	for file: String in DirAccess.get_files_at(folder):
		if not file.ends_with(SUFFIX): continue
		var region := region_from_name(file)
		if region==NO_REGION: return _fail("Unexpected hollow file "+file)
		var decoded := decode(FileAccess.get_file_as_bytes(folder+"/"+file))
		if decoded.is_empty() or decoded.region!=region: return _fail("Damaged hollow file "+file)
		for owner: Vector2i in decoded.chunks:
			chunks[owner] = decoded.chunks[owner]
			revision = maxi(revision,int(decoded.chunks[owner].revision))
	return {"ok":true,"message":""}

func _fail(message: String) -> Dictionary:
	clear()
	return {"ok":false,"message":message}

## Writes every changed region atomically. Returns {ok, message}. With a
## `plan` (RegionCommit) the moves are only listed, see TerrainEdits.flush.
func flush(folder: String, plan: Variant = null) -> Dictionary:
	if _dirty_regions.is_empty(): return {"ok":true,"message":""}
	var error := DirAccess.make_dir_recursive_absolute(folder)
	if error!=OK: return {"ok":false,"message":"Hollow folder: "+error_string(error)}
	for region: Vector2i in _dirty_regions.keys():
		var path := folder+"/"+region_name(region)
		var owned := {}
		for owner: Vector2i in chunks:
			# Emptied chunks are kept: their revision keeps stale intents stale
			# after a reload.
			if TerrainEdits.region_of(owner)==region and int(chunks[owner].revision)>0: owned[owner] = chunks[owner]
		var bytes := encode(region,owned)
		var temp := path+".tmp"
		var file := FileAccess.open(temp,FileAccess.WRITE)
		if file==null: return {"ok":false,"message":"Cannot write "+temp}
		file.store_buffer(bytes)
		file.close()
		if FileAccess.get_file_as_bytes(temp)!=bytes:
			DirAccess.remove_absolute(temp)
			return {"ok":false,"message":"Hollow file verification failed"}
		if plan is Dictionary:
			(plan.moves as Array).append([temp,path])
			continue
		error = DirAccess.rename_absolute(temp,path)
		if error!=OK: return {"ok":false,"message":"Hollow file rename: "+error_string(error)}
		_dirty_regions.erase(region)
	return {"ok":true,"message":""}

## A commit carried this store's planned moves out (RegionCommit).
func flushed() -> void:
	_dirty_regions.clear()

static func region_name(region: Vector2i) -> String:
	return "h.%d.%d%s" % [region.x,region.y,SUFFIX]

static func region_from_name(file: String) -> Vector2i:
	var parts := file.split(".")
	if parts.size()!=4 or parts[0]!="h" or "."+parts[3]!=SUFFIX or not parts[1].is_valid_int() or not parts[2].is_valid_int():
		return NO_REGION
	return Vector2i(int(parts[1]),int(parts[2]))

static func _by_row(a: Vector2i, b: Vector2i) -> bool:
	return a.y<b.y or (a.y==b.y and a.x<b.x)

static func encode(region: Vector2i, owned: Dictionary) -> PackedByteArray:
	var buffer := StreamPeerBuffer.new()
	buffer.big_endian = false
	buffer.put_data(MAGIC.to_ascii_buffer())
	buffer.put_u16(VERSION)
	buffer.put_32(region.x)
	buffer.put_32(region.y)
	var keys := owned.keys()
	keys.sort_custom(_by_row)
	buffer.put_u16(keys.size())
	for owner: Vector2i in keys:
		var chunk: Dictionary = owned[owner]
		buffer.put_32(owner.x)
		buffer.put_32(owner.y)
		buffer.put_u32(int(chunk.revision))
		var locals: Array = chunk.columns.keys()
		locals.sort_custom(_by_row)
		buffer.put_u16(locals.size())
		for local: Vector2i in locals:
			var held: PackedInt32Array = chunk.columns[local]
			buffer.put_u16(local.y*CHUNK_COLUMNS+local.x)
			buffer.put_u8(held.size()/2)
			for value: int in held: buffer.put_16(value)
	var payload := buffer.data_array
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	hashing.update(payload)
	payload.append_array(hashing.finish())
	return payload

## {region, chunks} or {} when the bytes are not a valid region file.
static func decode(bytes: PackedByteArray) -> Dictionary:
	if bytes.size()<FILE_HEAD or bytes.size()>MAX_FILE_BYTES: return {}
	var payload := bytes.slice(0,bytes.size()-HASH_BYTES)
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	hashing.update(payload)
	if hashing.finish()!=bytes.slice(bytes.size()-HASH_BYTES): return {}
	var buffer := StreamPeerBuffer.new()
	buffer.big_endian = false
	buffer.data_array = payload
	if buffer.get_data(MAGIC.length())[1].get_string_from_ascii()!=MAGIC: return {}
	if buffer.get_u16()!=VERSION: return {}
	var region := Vector2i(buffer.get_32(),buffer.get_32())
	var result := {}
	for i in range(buffer.get_u16()):
		if buffer.get_available_bytes()<CHUNK_HEAD: return {}
		var owner := Vector2i(buffer.get_32(),buffer.get_32())
		if TerrainEdits.region_of(owner)!=region or result.has(owner): return {}
		var chunk := {"revision":buffer.get_u32(),"columns":{}}
		for k in range(buffer.get_u16()):
			if buffer.get_available_bytes()<COLUMN_HEAD: return {}
			var index := buffer.get_u16()
			var count := buffer.get_u8()
			if index>=CHUNK_COLUMNS*CHUNK_COLUMNS or count<1 or count>MAX_SPANS or buffer.get_available_bytes()<count*SPAN_BYTES: return {}
			var local := Vector2i(index%CHUNK_COLUMNS,index/CHUNK_COLUMNS)
			if chunk.columns.has(local): return {}
			var held := PackedInt32Array()
			for s in range(count*2): held.append(buffer.get_16())
			if not valid(held) or held[held.size()-1]>TerrainEdits.MAX_HEIGHT: return {}
			chunk.columns[local] = held
		result[owner] = chunk
	if buffer.get_available_bytes()!=0: return {}
	return {"region":region,"chunks":result}
