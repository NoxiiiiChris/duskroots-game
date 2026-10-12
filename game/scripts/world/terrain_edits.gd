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
## Version 2 (A3, matter memory) adds per column its built material layers
## (u8 run count, then per run material index (u8) and step count (u8),
## bottom to top) and per chunk the removed props/rift remnants (u16 count,
## per key u8 length + ASCII). Version 1 files still load (no layers).
## Layers cover the top of a column: the `sum(counts)` steps below its
## height were built; everything below them is natural ground.
## Pure data: no scene or global dependencies (runs headless on a server).

const CHUNK_COLUMNS := 32
const COLUMN_METRES := 0.5
const STEP_METRES := 0.25
## Absolute limits (user decisions): -16 m (A4.8, 2026-09-30, from -8 m:
## the depth forms reach 16 m) .. +48 m (raised from 32 m with the taller
## mountains, 2026-09-29).
const MIN_HEIGHT := -64
const MAX_HEIGHT := 192
const NO_WATER := TerrainContourMesher.NO_WATER
const SOFT := TerrainContourMesher.SOFT
const HARD := TerrainContourMesher.HARD
## A natural-height column that only holds a pool of the water model (no
## shape change). Window-only (TerrainWater.merge_pools): never stored.
const WATER_ONLY := 2
const REGION_CHUNKS := 8
const MAGIC := "DKED"
const VERSION := 2
const MAX_KEY := 96
const MAX_RUNS := 64
const MAX_FILE_BYTES := 16777216

var revision := 0
## Vector2i chunk -> {"revision": int, "columns": {Vector2i local -> Vector3i},
##   optional "layers": {Vector2i local -> PackedByteArray runs [material, count, ...]},
##   optional "removed": {String prop/remnant key -> true}}
var chunks := {}
var _dirty_regions := {}
## A4.5 undo journal (WorldUndo): while a Dictionary {columns: {}, props: []},
## the first change of every column records its previous state and every
## newly removed prop/remnant key is listed; null = not recording.
var journal: Variant = null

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

## Built material runs of a column, bottom to top: [material, count, ...].
func layers(column: Vector2i) -> PackedByteArray:
	var owner := chunk_of(column)
	var chunk: Dictionary = chunks.get(owner,{})
	if chunk.is_empty() or not chunk.has("layers"): return PackedByteArray()
	return (chunk.layers as Dictionary).get(column-owner*CHUNK_COLUMNS,PackedByteArray())

## Stores the layers of a column (call together with set_column).
func set_layers(column: Vector2i, runs: PackedByteArray, at_revision: int) -> void:
	_note(column)
	var owner := chunk_of(column)
	if not chunks.has(owner): chunks[owner] = {"revision":0,"columns":{}}
	var chunk: Dictionary = chunks[owner]
	if not chunk.has("layers"): chunk["layers"] = {}
	if runs.is_empty(): (chunk.layers as Dictionary).erase(column-owner*CHUNK_COLUMNS)
	else: chunk.layers[column-owner*CHUNK_COLUMNS] = runs
	chunk.revision = at_revision
	revision = maxi(revision,at_revision)
	_dirty_regions[region_of(owner)] = true

## Top built material index of a column (0: natural ground on top).
func top_material(column: Vector2i) -> int:
	var runs := layers(column)
	return runs[runs.size()-2] if runs.size()>=2 else 0

## Props and rift remnants dissolved for good in a 16 m chunk.
func removed(chunk: Vector2i) -> Dictionary:
	return chunks.get(chunk,{}).get("removed",{})

func is_removed(chunk: Vector2i, key: String) -> bool:
	return removed(chunk).has(key)

func remove(chunk: Vector2i, key: String, at_revision: int) -> void:
	if journal is Dictionary and not is_removed(chunk,key): (journal.props as Array).append([chunk,key])
	if not chunks.has(chunk): chunks[chunk] = {"revision":0,"columns":{}}
	if not chunks[chunk].has("removed"): chunks[chunk]["removed"] = {}
	chunks[chunk].removed[key] = true
	chunks[chunk].revision = at_revision
	revision = maxi(revision,at_revision)
	_dirty_regions[region_of(chunk)] = true

func chunk_revision(chunk: Vector2i) -> int:
	return int(chunks.get(chunk,{}).get("revision",0))

func is_empty() -> bool:
	return chunks.is_empty()

## Stores one column at world revision `at_revision` (the caller bumps it).
func set_column(column: Vector2i, value: Vector3i, at_revision: int) -> void:
	_note(column)
	var owner := chunk_of(column)
	if not chunks.has(owner): chunks[owner] = {"revision":0,"columns":{}}
	chunks[owner].columns[column-owner*CHUNK_COLUMNS] = value
	chunks[owner].revision = at_revision
	revision = maxi(revision,at_revision)
	_dirty_regions[region_of(owner)] = true

func _note(column: Vector2i) -> void:
	if journal is Dictionary and not (journal.columns as Dictionary).has(column): journal.columns[column] = snapshot(column)

## A column's edit record: [edited, Vector3i(height, style, water), layers].
func snapshot(at: Vector2i) -> Array:
	var had := has_column(at)
	return [had,column(at) if had else Vector3i.ZERO,layers(at).duplicate()]

## Puts a column back to a snapshot (WorldUndo; an unedited column loses its record).
func restore(column: Vector2i, record: Array, at_revision: int) -> void:
	var owner := chunk_of(column)
	var local := column-owner*CHUNK_COLUMNS
	if bool(record[0]):
		set_column(column,record[1],at_revision)
		set_layers(column,record[2],at_revision)
		return
	if not chunks.has(owner): return
	(chunks[owner].columns as Dictionary).erase(local)
	if chunks[owner].has("layers"): (chunks[owner].layers as Dictionary).erase(local)
	chunks[owner].revision = at_revision
	revision = maxi(revision,at_revision)
	_dirty_regions[region_of(owner)] = true

## Brings a dissolved prop/remnant back (WorldUndo).
func unremove(chunk: Vector2i, key: String, at_revision: int) -> void:
	if not is_removed(chunk,key): return
	(chunks[chunk].removed as Dictionary).erase(key)
	chunks[chunk].revision = at_revision
	revision = maxi(revision,at_revision)
	_dirty_regions[region_of(chunk)] = true

## Edits of the chunk's columns plus `margin` columns around it, keyed by
## global column: a fresh dictionary, safe to hand to a worker thread. The
## style field carries the top built layers (see _with_layers).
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
					result[global] = _with_layers(chunks[owner],local)
	return result

## Window value: the style field also carries the top two built layers
## (TerrainContourMesher.LAYER_SHIFT): material, count, material, count.
static func _with_layers(chunk: Dictionary, local: Vector2i) -> Vector3i:
	var value: Vector3i = chunk.columns[local]
	var runs: PackedByteArray = chunk.get("layers",{}).get(local,PackedByteArray())
	if runs.is_empty(): return value
	var n := runs.size()
	var packed := int(runs[n-2])|(int(runs[n-1])<<TerrainContourMesher.COUNT_SHIFT)
	if n>=4: packed |= (int(runs[n-4])<<TerrainContourMesher.SECOND_SHIFT)|(int(runs[n-3])<<TerrainContourMesher.SECOND_COUNT_SHIFT)
	return Vector3i(value.x,value.y|(packed<<TerrainContourMesher.LAYER_SHIFT),value.z)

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

## Writes every changed region atomically. Returns {ok, message}. With a
## `plan` (RegionCommit: {moves, removes}) the temp files are written and
## checked, their moves and the removals only listed: the commit carries
## them out and calls flushed().
func flush(folder: String, plan: Variant = null) -> Dictionary:
	if _dirty_regions.is_empty(): return {"ok":true,"message":""}
	var error := DirAccess.make_dir_recursive_absolute(folder)
	if error!=OK: return {"ok":false,"message":"Edit folder: "+error_string(error)}
	for region: Vector2i in _dirty_regions.keys():
		var path := folder+"/"+region_name(region)
		var owned := {}
		for owner: Vector2i in chunks:
			if region_of(owner)==region and not (chunks[owner].columns.is_empty() and removed(owner).is_empty()): owned[owner] = chunks[owner]
		if owned.is_empty():
			if plan is Dictionary:
				if FileAccess.file_exists(path): (plan.removes as Array).append(path)
				continue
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
		if plan is Dictionary:
			(plan.moves as Array).append([temp,path])
			continue
		error = DirAccess.rename_absolute(temp,path)
		if error!=OK: return {"ok":false,"message":"Edit file rename: "+error_string(error)}
		_dirty_regions.erase(region)
	return {"ok":true,"message":""}

## A commit carried this store's planned moves out (RegionCommit).
func flushed() -> void:
	_dirty_regions.clear()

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
			var runs: PackedByteArray = chunk.get("layers",{}).get(local,PackedByteArray())
			buffer.put_u8(runs.size()/2)
			buffer.put_data(runs)
		var keys_removed: Array = chunk.get("removed",{}).keys()
		keys_removed.sort()
		buffer.put_u16(keys_removed.size())
		for key: String in keys_removed:
			var ascii := key.to_ascii_buffer()
			buffer.put_u8(ascii.size())
			buffer.put_data(ascii)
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
	if buffer.get_data(4)[1].get_string_from_ascii()!=MAGIC: return {}
	var version := buffer.get_u16()
	if version<1 or version>VERSION: return {}
	var region := Vector2i(buffer.get_32(),buffer.get_32())
	var result := {}
	for i in range(buffer.get_u16()):
		if buffer.get_available_bytes()<14: return {}
		var owner := Vector2i(buffer.get_32(),buffer.get_32())
		if region_of(owner)!=region or result.has(owner): return {}
		var chunk := {"revision":buffer.get_u32(),"columns":{}}
		var count := buffer.get_u16()
		if buffer.get_available_bytes()<count*(7 if version==1 else 8): return {}
		for k in range(count):
			var index := buffer.get_u16()
			var value := Vector3i(buffer.get_16(),buffer.get_u8(),buffer.get_16())
			if index>=CHUNK_COLUMNS*CHUNK_COLUMNS or value.x<MIN_HEIGHT or value.x>MAX_HEIGHT or value.y>HARD: return {}
			var local := Vector2i(index%CHUNK_COLUMNS,index/CHUNK_COLUMNS)
			if chunk.columns.has(local): return {}
			chunk.columns[local] = value
			if version==1: continue
			if buffer.get_available_bytes()<1: return {}
			var run_count := buffer.get_u8()
			if run_count>MAX_RUNS or buffer.get_available_bytes()<run_count*2: return {}
			if run_count==0: continue
			var runs: PackedByteArray = buffer.get_data(run_count*2)[1]
			var total := 0
			for r in range(run_count):
				if runs[r*2]<1 or runs[r*2]>=MaterialRegistry.IDS.size() or runs[r*2+1]<1: return {}
				total += runs[r*2+1]
			if total>MAX_HEIGHT-MIN_HEIGHT: return {}
			if not chunk.has("layers"): chunk["layers"] = {}
			chunk.layers[local] = runs
		if version>=2:
			if buffer.get_available_bytes()<2: return {}
			var removed_count := buffer.get_u16()
			for r in range(removed_count):
				if buffer.get_available_bytes()<1: return {}
				var length := buffer.get_u8()
				if length<1 or length>MAX_KEY or buffer.get_available_bytes()<length: return {}
				if not chunk.has("removed"): chunk["removed"] = {}
				chunk.removed[(buffer.get_data(length)[1] as PackedByteArray).get_string_from_ascii()] = true
		result[owner] = chunk
	if buffer.get_available_bytes()!=0: return {}
	return {"region":region,"chunks":result}
