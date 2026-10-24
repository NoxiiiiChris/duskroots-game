class_name StructureRegionCodec
extends RefCounted
## The structure layer's region file format (StructureLayer persistence):
## file names `s.<rx>.<ry>.dkst`; the bytes are MAGIC, VERSION (u16), rx, ry
## (s32), the payload as a Godot Variant (never objects), then the SHA-256
## of all of it. Decoding validates every field. VERSION 2 (A4.5) stores
## Vector4i plates and a per-chunk "natural" mark from the removed generator
## plates (A4.7, user 2026-09-29: the stacked natural rock forms are gone;
## plates stored with FLAG_NATURAL keep their terrain look); VERSION 1 files (Vector3i plates, all hard and built by players)
## still load. VERSION 3 (A4.8 part 8, build-rework.md §2.3) lets a plate carry
## a block shape and its direction in its flags; each version reads only the
## flag bits it was written with (`allowed_flags`), so a version 2 file never
## carries a shape. A region is written in the current version only when it
## changed. Pure data, runs headless.

const MAGIC := "DKST"
const VERSION := 3
const VERSIONS := [1,2,3]
const MAX_FILE_BYTES := 16777216

static func region_name(region: Vector2i) -> String:
	return "s.%d.%d.dkst" % [region.x,region.y]

static func region_from_name(file: String) -> Vector2i:
	var parts := file.split(".")
	if parts.size()!=4 or parts[0]!="s" or parts[3]!="dkst" or not parts[1].is_valid_int() or not parts[2].is_valid_int():
		return Vector2i(2147483647,0)
	return Vector2i(int(parts[1]),int(parts[2]))

static func encode(region: Vector2i, owned: Dictionary) -> PackedByteArray:
	var buffer := StreamPeerBuffer.new()
	buffer.big_endian = false
	buffer.put_data(MAGIC.to_ascii_buffer())
	buffer.put_u16(VERSION)
	buffer.put_32(region.x)
	buffer.put_32(region.y)
	# Deterministic bytes: chunks, pieces and plates in sorted order.
	var payload := []
	var keys := owned.keys()
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y<b.y or (a.y==b.y and a.x<b.x))
	for owner: Vector2i in keys:
		var chunk: Dictionary = owned[owner]
		var ids: Array = chunk.pieces.keys()
		ids.sort()
		var pieces := []
		for id: String in ids: pieces.append(chunk.pieces[id])
		var cells: Array = chunk.plates.keys()
		cells.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return a.z<b.z or (a.z==b.z and (a.x<b.x or (a.x==b.x and a.y<b.y))))
		var plates := []
		for key: Vector3i in cells: plates.append([key,chunk.plates[key]])
		payload.append([owner,int(chunk.revision),pieces,plates,bool(chunk.get("natural",false))])
	buffer.put_data(var_to_bytes(payload))
	var data := buffer.data_array
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	hashing.update(data)
	data.append_array(hashing.finish())
	return data

## {region, chunks} or {} when the bytes are not a valid structure region.
static func decode(bytes: PackedByteArray) -> Dictionary:
	if bytes.size()<46 or bytes.size()>MAX_FILE_BYTES: return {}
	var data := bytes.slice(0,bytes.size()-32)
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	hashing.update(data)
	if hashing.finish()!=bytes.slice(bytes.size()-32): return {}
	if data.slice(0,4).get_string_from_ascii()!=MAGIC: return {}
	var buffer := StreamPeerBuffer.new()
	buffer.big_endian = false
	buffer.data_array = data
	buffer.seek(4)
	var version := buffer.get_u16()
	if not version in VERSIONS: return {}
	var region := Vector2i(buffer.get_32(),buffer.get_32())
	var payload: Variant = bytes_to_var(data.slice(buffer.get_position()))
	if not payload is Array: return {}
	var result := {}
	for entry: Variant in payload:
		if not entry is Array or (entry as Array).size()!=(4 if version==1 else 5): return {}
		var owner: Variant = entry[0]
		if not owner is Vector2i or StructureLayer.region_of(owner)!=region or result.has(owner): return {}
		if not entry[1] is int or int(entry[1])<0 or not entry[2] is Array or not entry[3] is Array: return {}
		if version>1 and not entry[4] is bool: return {}
		var chunk := {"revision":int(entry[1]),"pieces":{},"plates":{},"natural":version>1 and bool(entry[4])}
		for value: Variant in entry[2]:
			if not valid_piece(value) or StructureLayer.chunk_of(value.column)!=owner or chunk.pieces.has(value.id): return {}
			chunk.pieces[value.id] = value
		for cell: Variant in entry[3]:
			if not cell is Array or (cell as Array).size()!=2 or not cell[0] is Vector3i: return {}
			if not (cell[1] is Vector3i if version==1 else cell[1] is Vector4i): return {}
			var key: Vector3i = cell[0]
			# Version 1 plates are hard and built by players.
			var slab: Vector4i = Vector4i(cell[1].x,cell[1].y,cell[1].z,0) if version==1 else cell[1]
			if slab.w<0 or slab.w&~allowed_flags(version)!=0: return {}
			if version>=3 and not StructureLayer.valid_shape(slab): return {}
			if StructureLayer.chunk_of(Vector2i(key.x,key.z))!=owner or chunk.plates.has(key): return {}
			if key.y<TerrainEdits.MIN_HEIGHT or key.y>TerrainEdits.MAX_HEIGHT or not MaterialRegistry.buildable(MaterialRegistry.id_of(slab.x)): return {}
			if slab.y<1 or slab.y>StructureLayer.MAX_THICKNESS or key.y+slab.y>TerrainEdits.MAX_HEIGHT: return {}
			chunk.plates[key] = slab
		result[owner] = chunk
	return {"region":region,"chunks":result}

## The plate flag bits a file of `version` may carry, frozen with the version
## (Codex 2026-10-18): version 1 none, 2 soft and natural, 3 also a block's
## shape and direction.
static func allowed_flags(version: int) -> int:
	match version:
		2: return StructureLayer.FLAG_SOFT|StructureLayer.FLAG_NATURAL
		3: return StructureLayer.FLAG_SOFT|StructureLayer.FLAG_NATURAL|StructureLayer.SHAPE_BITS|StructureLayer.DIR_BITS
	return 0

## Strict piece schema (also used for decoded files).
static func valid_piece(value: Variant) -> bool:
	if not value is Dictionary or value.size()!=7 or not value.has_all(["id","kind","column","level","rot","owner","data"]): return false
	if not value.id is String or (value.id as String).is_empty() or (value.id as String).length()>StructureLayer.MAX_ID: return false
	if not StructureLayer.KINDS.has(value.kind) or not value.column is Vector2i or not value.level is int or not value.rot is int: return false
	if int(value.level)<TerrainEdits.MIN_HEIGHT or int(value.level)>TerrainEdits.MAX_HEIGHT or int(value.rot)<0 or int(value.rot)>3: return false
	if not value.owner is String or (value.owner as String).length()>64 or not value.data is Dictionary: return false
	var data: Dictionary = value.data
	match str(value.kind):
		"core":
			if data.size()!=3 or not data.get("stage") is int or int(data.stage)<1 or int(data.stage)>3: return false
			if not _valid_matter(data.get("paid")) or not data.get("distrust") is Array or (data.distrust as Array).size()>StructureLayer.MAX_TRUST: return false
			for actor: Variant in data.distrust:
				if not actor is String or (actor as String).is_empty() or (actor as String).length()>64: return false
		"door":
			if data.size()!=1 or not data.get("open") is bool: return false
		"chest":
			if data.size()!=1 or not _valid_matter(data.get("matter")): return false
		"echo":
			if data.size()!=2 or not _valid_matter(data.get("matter")) or not data.get("expires") is int: return false
		"bed":
			if data.size()!=1 or not data.get("respawn") is Array or (data.respawn as Array).size()>StructureLayer.MAX_TRUST: return false
			for actor: Variant in data.respawn:
				if not actor is String or (actor as String).is_empty() or (actor as String).length()>64: return false
		"crystal_lamp":
			if data.size()!=1 or not data.get("element") is String or not data.element in Entity.BASE_ELEMENTS+Entity.SPECIAL_ELEMENTS: return false
		"stairs","ladder":
			var limit := StructureLayer.MAX_STAIRS_RISE if value.kind=="stairs" else StructureLayer.MAX_LADDER_RISE
			if data.size()!=1 or not data.get("rise") is int or int(data.rise)<1 or int(data.rise)>limit: return false
		_:
			if not data.is_empty(): return false
	return true

static func _valid_matter(value: Variant) -> bool:
	if not value is Dictionary: return false
	for id: Variant in value:
		if not id is String or not MaterialRegistry.valid(id): return false
		var amount: Variant = value[id]
		if not amount is int or int(amount)<0 or int(amount)>StructureLayer.MAX_AMOUNT: return false
	return true
