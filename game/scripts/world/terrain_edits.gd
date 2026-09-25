class_name TerrainEdits
extends RefCounted
## Sparse player terrain edits (A1, alpha-plan §3.1). The natural world stays
## the generator's; an edited 0.5 m column stores Vector3i(height in 0.25 m
## steps, style, water level or NO_WATER). Every chunk (32x32 columns) keeps
## the world edit revision of its last change; the world revision only grows.
##
## Persistence: binary region files (REGION_CHUNKS x REGION_CHUNKS chunks)
## `r.<rx>.<ry>.dked` in the world's `edits/` folder, written atomically with
## every save (temp file, verified read-back, rename). A region file is
## MAGIC, format VERSION (u16), rx, ry (s32), chunk count (u16), per chunk
## cx, cy (s32), revision (u32), column count (u16), per column local index
## (u16), height (s16), style (u8), water (s16); then the SHA-256 of all of it.
## Pure data: no scene or global dependencies (runs headless on a server).

const CHUNK_COLUMNS := 32
const COLUMN_METRES := 0.5
const STEP_METRES := 0.25
## Absolute limits (user decision): -8 m .. +32 m.
const MIN_HEIGHT := -32
const MAX_HEIGHT := 128
const NO_WATER := TerrainContourMesher.NO_WATER
const SOFT := TerrainContourMesher.SOFT
const HARD := TerrainContourMesher.HARD
## A natural-height column that only holds flood water (no shape change).
const WATER_ONLY := 2
const REGION_CHUNKS := 8
const MAGIC := "DKED"
const VERSION := 1
const MAX_FILE_BYTES := 16777216

var revision := 0
## Vector2i chunk -> {"revision": int, "columns": {Vector2i local -> Vector3i}}
var chunks := {}
var _dirty_regions := {}

static func column_at(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x/COLUMN_METRES),floori(z/COLUMN_METRES))

static func chunk_of(column: Vector2i) -> Vector2i:
	return Vector2i(floori(float(column.x)/CHUNK_COLUMNS),floori(float(column.y)/CHUNK_COLUMNS))

static func region_of(chunk: Vector2i) -> Vector2i:
	return Vector2i(floori(float(chunk.x)/REGION_CHUNKS),floori(float(chunk.y)/REGION_CHUNKS))

func has_column(column: Vector2i) -> bool:
	var chunk: Dictionary = chunks.get(chunk_of(column),{})
	return not chunk.is_empty() and chunk.columns.has(column-chunk_of(column)*CHUNK_COLUMNS)

## Vector3i(height, style, water); only valid when has_column().
func column(column: Vector2i) -> Vector3i:
	var owner := chunk_of(column)
	return chunks[owner].columns[column-owner*CHUNK_COLUMNS]

func chunk_revision(chunk: Vector2i) -> int:
	return int(chunks.get(chunk,{}).get("revision",0))

func is_empty() -> bool:
	return chunks.is_empty()

## Stores one column at world revision `at_revision` (the caller bumps it).
func set_column(column: Vector2i, value: Vector3i, at_revision: int) -> void:
	var owner := chunk_of(column)
	if not chunks.has(owner): chunks[owner] = {"revision":0,"columns":{}}
	chunks[owner].columns[column-owner*CHUNK_COLUMNS] = value
	chunks[owner].revision = at_revision
	revision = maxi(revision,at_revision)
	_dirty_regions[region_of(owner)] = true

## Edits of the chunk's columns plus `margin` columns around it, keyed by
## global column: a fresh dictionary, safe to hand to a worker thread.
func window(chunk: Vector2i, margin: int) -> Dictionary:
	var result := {}
	if chunks.is_empty(): return result
	var low := chunk*CHUNK_COLUMNS-Vector2i(margin,margin)
	var high := chunk*CHUNK_COLUMNS+Vector2i(CHUNK_COLUMNS+margin-1,CHUNK_COLUMNS+margin-1)
	for owner_y in range(chunk_of(low).y,chunk_of(high).y+1):
		for owner_x in range(chunk_of(low).x,chunk_of(high).x+1):
			var owner := Vector2i(owner_x,owner_y)
			if not chunks.has(owner): continue
			for local: Vector2i in chunks[owner].columns:
				var global: Vector2i = owner*CHUNK_COLUMNS+local
				if global.x>=low.x and global.y>=low.y and global.x<=high.x and global.y<=high.y:
					result[global] = chunks[owner].columns[local]
	return result

func has_unsaved() -> bool:
	return not _dirty_regions.is_empty()

## Loads every region file of `folder` (missing folder: no edits). Returns
## {ok, message}; a damaged file fails the whole load (never silently drops).
func load_folder(folder: String) -> Dictionary:
	chunks.clear()
	_dirty_regions.clear()
	revision = 0
	if not DirAccess.dir_exists_absolute(folder): return {"ok":true,"message":""}
	for file: String in DirAccess.get_files_at(folder):
		if not file.ends_with(".dked"): continue
		var region := region_from_name(file)
		if region.x==2147483647: return {"ok":false,"message":"Unexpected edit file "+file}
		var bytes := FileAccess.get_file_as_bytes(folder+"/"+file)
		var decoded := decode(bytes)
		if decoded.is_empty() or decoded.region!=region: return {"ok":false,"message":"Damaged edit file "+file}
		for owner: Vector2i in decoded.chunks:
			chunks[owner] = decoded.chunks[owner]
			revision = maxi(revision,int(decoded.chunks[owner].revision))
	return {"ok":true,"message":""}

## Writes every changed region atomically. Returns {ok, message}.
func flush(folder: String) -> Dictionary:
	if _dirty_regions.is_empty(): return {"ok":true,"message":""}
	var error := DirAccess.make_dir_recursive_absolute(folder)
	if error!=OK: return {"ok":false,"message":"Edit folder: "+error_string(error)}
	for region: Vector2i in _dirty_regions.keys():
		var path := folder+"/"+region_name(region)
		var owned := {}
		for owner: Vector2i in chunks:
			if region_of(owner)==region and not chunks[owner].columns.is_empty(): owned[owner] = chunks[owner]
		if owned.is_empty():
			if FileAccess.file_exists(path) and DirAccess.remove_absolute(path)!=OK: return {"ok":false,"message":"Cannot remove "+path}
			_dirty_regions.erase(region)
			continue
		var bytes := encode(region,owned)
		var temp := path+".tmp"
		var file := FileAccess.open(temp,FileAccess.WRITE)
		if file==null: return {"ok":false,"message":"Cannot write "+temp}
		file.store_buffer(bytes)
		file.close()
		if FileAccess.get_file_as_bytes(temp)!=bytes:
			DirAccess.remove_absolute(temp)
			return {"ok":false,"message":"Edit file verification failed"}
		error = DirAccess.rename_absolute(temp,path)
		if error!=OK: return {"ok":false,"message":"Edit file rename: "+error_string(error)}
		_dirty_regions.erase(region)
	return {"ok":true,"message":""}

static func region_name(region: Vector2i) -> String:
	return "r.%d.%d.dked" % [region.x,region.y]

static func region_from_name(file: String) -> Vector2i:
	var parts := file.split(".")
	if parts.size()!=4 or parts[0]!="r" or parts[3]!="dked" or not parts[1].is_valid_int() or not parts[2].is_valid_int():
		return Vector2i(2147483647,0)
	return Vector2i(int(parts[1]),int(parts[2]))

static func encode(region: Vector2i, owned: Dictionary) -> PackedByteArray:
	var buffer := StreamPeerBuffer.new()
	buffer.big_endian = false
	buffer.put_data(MAGIC.to_ascii_buffer())
	buffer.put_u16(VERSION)
	buffer.put_32(region.x)
	buffer.put_32(region.y)
	var keys := owned.keys()
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y<b.y or (a.y==b.y and a.x<b.x))
	buffer.put_u16(keys.size())
	for owner: Vector2i in keys:
		var chunk: Dictionary = owned[owner]
		buffer.put_32(owner.x)
		buffer.put_32(owner.y)
		buffer.put_u32(int(chunk.revision))
		var locals: Array = chunk.columns.keys()
		locals.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y<b.y or (a.y==b.y and a.x<b.x))
		buffer.put_u16(locals.size())
		for local: Vector2i in locals:
			var value: Vector3i = chunk.columns[local]
			buffer.put_u16(local.y*CHUNK_COLUMNS+local.x)
			buffer.put_16(value.x)
			buffer.put_u8(value.y)
			buffer.put_16(value.z)
	var payload := buffer.data_array
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	hashing.update(payload)
	payload.append_array(hashing.finish())
	return payload

## {region, chunks} or {} when the bytes are not a valid region file.
static func decode(bytes: PackedByteArray) -> Dictionary:
	if bytes.size()<46 or bytes.size()>MAX_FILE_BYTES: return {}
	var payload := bytes.slice(0,bytes.size()-32)
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	hashing.update(payload)
	if hashing.finish()!=bytes.slice(bytes.size()-32): return {}
	var buffer := StreamPeerBuffer.new()
	buffer.big_endian = false
	buffer.data_array = payload
	if buffer.get_data(4)[1].get_string_from_ascii()!=MAGIC or buffer.get_u16()!=VERSION: return {}
	var region := Vector2i(buffer.get_32(),buffer.get_32())
	var result := {}
	for i in range(buffer.get_u16()):
		if buffer.get_available_bytes()<14: return {}
		var owner := Vector2i(buffer.get_32(),buffer.get_32())
		if region_of(owner)!=region or result.has(owner): return {}
		var chunk := {"revision":buffer.get_u32(),"columns":{}}
		var count := buffer.get_u16()
		if buffer.get_available_bytes()<count*7: return {}
		for k in range(count):
			var index := buffer.get_u16()
			var value := Vector3i(buffer.get_16(),buffer.get_u8(),buffer.get_16())
			if index>=CHUNK_COLUMNS*CHUNK_COLUMNS or value.x<MIN_HEIGHT or value.x>MAX_HEIGHT or value.y>WATER_ONLY: return {}
			chunk.columns[Vector2i(index%CHUNK_COLUMNS,index/CHUNK_COLUMNS)] = value
		result[owner] = chunk
	if buffer.get_available_bytes()!=0: return {}
	return {"region":region,"chunks":result}
