class_name StructureLayer
extends RefCounted
## The structure layer of the changeable world (A4, alpha-plan §3/§7.1):
## pieces and plates placed on the 0.5 m column grid on top of the terrain
## heightfield. Pure data: no scene or global dependencies (runs headless on
## a server). Only StructureAuthority mutates it.
##
## Pieces: {id, kind, column: Vector2i, level: bottom step (0.25 m), rot
## 0..3, owner: actor id, data: kind-specific}. Kinds and their data:
##   core   {stage 1..3, paid {material: amount}, distrust [actor ids]}
##          (owner may also be "village:<id>", prepared for villages)
##   door   {open: bool}      window {}      fence {}
##   chest  {matter {material: amount}}
##   echo   {matter {material: amount}, expires: game minute}
##   stairs {rise: steps} (A4.5): open wooden stairs, 0.5 m per column along
##          DIRS[rot], column i stands to level + min(rise, 2 (i + 1))
##   ladder {rise: steps} (A4.5): a rope ladder on its column, hooked to the
##          edge toward DIRS[rot]; not solid (climbed)
##   furniture (A4.5, own plot only): bed {respawn: [actor ids who respawn
##          here]}, crystal_lamp {element}, table, chair, shelf, rug, plant,
##          picture, lamp, lantern, rift_shelf {}; `size` columns (across x
##          along DIRS[rot]) from the anchor, the bed's head at the anchor
## Plates (floors, roofs, lintels, ledges): per column and bottom step a
## slab of `thickness` steps of one material; `group` joins the cells one
## stroke placed; `flags` (A4.5 v2) hold the style (FLAG_SOFT: rounded
## terrain look, else hard/square) and the origin (FLAG_NATURAL: made by the
## world generator, not by a player): plates[Vector3i(x, bottom, z)] =
## Vector4i(material index, thickness, group, flags). Plates stack: building
## on a plate adds a plate on its top, a partial dissolve trims or splits one.
##
## Persistence: region files `s.<rx>.<ry>.dkst` (8x8 chunks, next to the
## terrain edit regions), written atomically with every save: MAGIC, VERSION
## (u16), rx, ry (s32), the payload as a Godot Variant (never objects), then
## the SHA-256 of all of it. Decoding validates every field. VERSION 2
## (A4.5) stores Vector4i plates and per chunk whether its natural plates
## live in the file; VERSION 1 files (Vector3i plates, all hard and built by
## players) still load.

const CHUNK_COLUMNS := TerrainEdits.CHUNK_COLUMNS
const REGION_CHUNKS := TerrainEdits.REGION_CHUNKS
const MAGIC := "DKST"
const VERSION := 2
const VERSIONS := [1,2]
const MAX_FILE_BYTES := 16777216
## Solid height (steps), footprint radius (columns) and width along the
## wall (columns, default 1) per piece kind. Doors are two columns (1 m)
## wide so players and mobs fit through (user decision 2026-09-28).
const KINDS := {
	"core":{"height":3,"radius":1,"solid":true},
	"door":{"height":8,"radius":0,"width":2,"solid":true},
	"window":{"height":3,"radius":0,"solid":true},
	"fence":{"height":3,"radius":0,"solid":true},
	"chest":{"height":2,"radius":0,"solid":true},
	"echo":{"height":0,"radius":0,"solid":false},
	"stairs":{"height":2,"radius":0,"solid":true},
	"ladder":{"height":0,"radius":0,"solid":false},
	# A4.5 furniture: size = Vector2i(across, along DIRS[rot]).
	"bed":{"height":2,"radius":0,"solid":true,"size":Vector2i(2,3)},
	"table":{"height":3,"radius":0,"solid":true,"size":Vector2i(2,2)},
	"chair":{"height":2,"radius":0,"solid":true},
	"shelf":{"height":6,"radius":0,"solid":true,"size":Vector2i(2,1)},
	"rug":{"height":0,"radius":0,"solid":false,"size":Vector2i(2,3)},
	"plant":{"height":2,"radius":0,"solid":true},
	"picture":{"height":0,"radius":0,"solid":false},
	# A floor lamp of 1.5 m (user 2026-09-29).
	"lamp":{"height":6,"radius":0,"solid":true},
	"lantern":{"height":6,"radius":0,"solid":true},
	"crystal_lamp":{"height":2,"radius":0,"solid":true},
	"rift_shelf":{"height":6,"radius":0,"solid":true,"size":Vector2i(2,1)},
}
const FURNITURE := ["bed","table","chair","shelf","rug","plant","picture","lamp","lantern","crystal_lamp","rift_shelf"]
## Furniture that shines (real lights, mobs keep away) and the decoration
## kinds comfort counts (a light of any kind counts once).
const LIGHTS := ["lamp","lantern","crystal_lamp"]
const DECORATION := {"table":"table","chair":"chair","shelf":"shelf","rift_shelf":"shelf","rug":"rug","plant":"plant",
	"picture":"picture","lamp":"light","lantern":"light","crystal_lamp":"light"}
## Direction per rotation (stairs rise, ladder faces its edge).
const DIRS := [Vector2i(1,0),Vector2i(0,1),Vector2i(-1,0),Vector2i(0,-1)]
const MAX_STAIRS_RISE := 32
const MAX_LADDER_RISE := 64
const MAX_THICKNESS := 16
## Plate flags (A4.5).
const FLAG_SOFT := 1
const FLAG_NATURAL := 2
const FLAGS := FLAG_SOFT|FLAG_NATURAL
const MAX_ID := 96
const MAX_TRUST := 64
const MAX_AMOUNT := 2147483647

var revision := 0
## A4.5 natural plates: (chunk: Vector2i) -> {Vector3i: Vector4i} from the
## world generator (NaturalPlates); empty = none. A chunk takes them in the
## first time it is asked for; they reach the file only once the chunk is
## changed (its "natural" mark then says the file holds them).
var natural_source := func(_chunk: Vector2i) -> Dictionary: return {}
## A4.5 undo journal (WorldUndo): while a Dictionary {plates: {}, pieces: {}},
## the first change of every plate key / piece id records its previous value
## (null / {} when it did not exist); null = not recording.
var journal: Variant = null
var _generated := {}
## Vector2i chunk -> {"revision": int, "pieces": {id: piece}, "plates": {Vector3i: Vector4i},
##   "natural": bool (the chunk's generator plates were taken into the file)}
var chunks := {}
var _dirty_regions := {}
## Indexes (rebuilt on load): id -> chunk, column -> [ids], column -> [bottom steps], core ids.
var _piece_chunk := {}
var _column_pieces := {}
var _column_plates := {}
var _cores := {}
var _lights := {}
var _beds := {}
var _chests := {}

static func chunk_of(column: Vector2i) -> Vector2i:
	return TerrainEdits.chunk_of(column)

static func region_of(chunk: Vector2i) -> Vector2i:
	return TerrainEdits.region_of(chunk)

## Columns a piece covers (the core stands on 3 x 3, a door on two columns
## along its wall from the anchor, stairs one column per 0.5 m of rise along
## their direction).
static func footprint(kind: String, column: Vector2i, rot: int = 0, data: Dictionary = {}) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if kind=="stairs":
		for i in range(ceili(float(data.get("rise",2))/2.0)): result.append(column+DIRS[rot%4]*i)
		return result
	if KINDS.get(kind,{}).has("size"):
		var size: Vector2i = KINDS[kind].size
		var along: Vector2i = DIRS[rot%4]
		var across := Vector2i(-along.y,along.x)
		for i in range(size.y):
			for j in range(size.x): result.append(column+along*i+across*j)
		return result
	var spec: Dictionary = KINDS.get(kind,{})
	var radius := int(spec.get("radius",0))
	for index in range(int(spec.get("width",1))):
		for dy in range(-radius,radius+1):
			for dx in range(-radius,radius+1): result.append(column+along(rot)*index+Vector2i(dx,dy))
	return result

## The wall direction of a door or window: rot 0/2 runs along x, 1/3 along z.
static func along(rot: int) -> Vector2i:
	return Vector2i(1,0) if rot%2==0 else Vector2i(0,1)

## A plate value (A4.5 v2).
static func make_plate(material: int, thickness: int, group: int, soft: bool = false, natural: bool = false) -> Vector4i:
	return Vector4i(material,thickness,group,(FLAG_SOFT if soft else 0)|(FLAG_NATURAL if natural else 0))

static func is_soft(value: Vector4i) -> bool:
	return value.w&FLAG_SOFT!=0

static func is_natural(value: Vector4i) -> bool:
	return value.w&FLAG_NATURAL!=0

static func piece_footprint(value: Dictionary) -> Array[Vector2i]:
	return footprint(value.kind,value.column,int(value.rot),value.data)

## Ground centre (x, z in metres) of a piece's footprint.
static func centre_of(value: Dictionary) -> Vector2:
	var columns := piece_footprint(value)
	var sum := Vector2.ZERO
	for column: Vector2i in columns: sum += Vector2(column)+Vector2(0.5,0.5)
	return sum/float(columns.size())*TerrainEdits.COLUMN_METRES

## Steps [low, high) a piece fills on one of its columns.
static func piece_span(value: Dictionary, column: Vector2i) -> Vector2i:
	var level := int(value.level)
	match str(value.kind):
		"stairs":
			var along: Vector2i = column-(value.column as Vector2i)
			return Vector2i(level,level+mini(int(value.data.rise),2*(absi(along.x)+absi(along.y)+1)))
		"ladder": return Vector2i(level,level+int(value.data.rise))
	return Vector2i(level,level+int(KINDS[value.kind].height))

## Where a stairs or ladder piece leads: {column, level} of the surface its
## top steps onto.
static func exit_of(value: Dictionary) -> Dictionary:
	var dir: Vector2i = DIRS[int(value.rot)%4]
	var rise := int(value.data.get("rise",0))
	var steps := ceili(float(rise)/2.0) if value.kind=="stairs" else 1
	return {"column":(value.column as Vector2i)+dir*steps,"level":int(value.level)+rise}

func is_empty() -> bool:
	return chunks.is_empty()

func has_unsaved() -> bool:
	return not _dirty_regions.is_empty()

func chunk_revision(chunk: Vector2i) -> int:
	return int(chunks.get(chunk,{}).get("revision",0))

# --- Queries -----------------------------------------------------------------

func piece(id: String) -> Dictionary:
	if not _piece_chunk.has(id): return {}
	return chunks[_piece_chunk[id]].pieces.get(id,{})

func pieces_at(column: Vector2i) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id: String in _column_pieces.get(column,[]): result.append(piece(id))
	return result

## Pieces whose anchor lies in `chunk` (presentation).
func pieces_in(chunk: Vector2i) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for value: Dictionary in chunks.get(chunk,{}).get("pieces",{}).values(): result.append(value)
	return result

## Plates of `chunk`: {Vector3i(x, bottom, z): Vector4i(material, thickness, group, flags)}.
func plates_in(chunk: Vector2i) -> Dictionary:
	_ensure(chunk)
	return chunks.get(chunk,{}).get("plates",{})

## Bottom steps of the plates on a column.
func plate_levels(column: Vector2i) -> Array:
	_ensure(chunk_of(column))
	return _column_plates.get(column,[])

func plate(column: Vector2i, bottom: int) -> Vector4i:
	return plates_in(chunk_of(column)).get(Vector3i(column.x,bottom,column.y),Vector4i.ZERO)

## Top steps of the plates on a column (plate surfaces), unordered.
func plate_tops(column: Vector2i) -> Array[int]:
	var result: Array[int] = []
	for bottom: int in plate_levels(column): result.append(bottom+plate(column,bottom).y)
	return result

## The plate whose steps [bottom, bottom + thickness) contain `step`, as its
## bottom, or MIN_HEIGHT - 1 when none does.
func plate_containing(column: Vector2i, step: int) -> int:
	for bottom: int in plate_levels(column):
		if step>=bottom and step<bottom+plate(column,bottom).y: return bottom
	return TerrainEdits.MIN_HEIGHT-1

func has_plate(column: Vector2i, bottom: int) -> bool:
	return plates_in(chunk_of(column)).has(Vector3i(column.x,bottom,column.y))

## Every plate cell of a group: [Vector3i key, ...] (searches the chunks
## around `near`, where a stroke's cells lie).
func plate_group(near: Vector2i, group: int) -> Array[Vector3i]:
	var result: Array[Vector3i] = []
	var home := chunk_of(near)
	for dy in range(-1,2):
		for dx in range(-1,2):
			var cells: Dictionary = plates_in(home+Vector2i(dx,dy))
			for key: Vector3i in cells:
				if (cells[key] as Vector4i).z==group: result.append(key)
	return result

## Light furniture (A4.5) and beds, from the index.
func lights() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id: String in _lights: result.append(piece(id))
	return result

func beds() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id: String in _beds: result.append(piece(id))
	return result

func chests() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id: String in _chests: result.append(piece(id))
	return result

## The bed an actor respawns at, or {}.
func bed_of(actor: String) -> Dictionary:
	for id: String in _beds:
		var bed := piece(id)
		if (bed.data.respawn as Array).has(actor): return bed
	return {}

func cores() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id: String in _cores: result.append(piece(id))
	return result

## The core an actor owns, or {}.
func core_of(owner: String) -> Dictionary:
	for id: String in _cores:
		var core := piece(id)
		if core.owner==owner: return core
	return {}

## True when steps [low, high) on `column` overlap a solid piece or a plate.
func occupied(column: Vector2i, low: int, high: int, ignore: String = "") -> bool:
	for id: String in _column_pieces.get(column,[]):
		if id==ignore: continue
		var other := piece(id)
		if not KINDS[other.kind].solid: continue
		var span := piece_span(other,column)
		if low<span.y and high>span.x: return true
	for bottom: int in plate_levels(column):
		var slab := plate(column,bottom)
		if low<bottom+slab.y and high>bottom: return true
	return false

## Lowest structure step standing on a column above `from` (terrain may not
## rise into it), or MAX: TerrainEdits.MAX_HEIGHT+1 when nothing is there.
func lowest_above(column: Vector2i, from: int) -> int:
	var result := TerrainEdits.MAX_HEIGHT+1
	for id: String in _column_pieces.get(column,[]):
		var other := piece(id)
		if KINDS[other.kind].solid and int(other.level)>=from: result = mini(result,int(other.level))
	for bottom: int in plate_levels(column):
		if bottom>=from: result = mini(result,bottom)
	return result

## True when a solid piece stands on the column (terrain under it is fixed).
func anchors(column: Vector2i) -> bool:
	for id: String in _column_pieces.get(column,[]):
		if KINDS[piece(id).kind].solid: return true
	return false

# --- Mutation (StructureAuthority only) ---------------------------------------

## Records a piece's current state in the undo journal before it changes
## (callers that mutate a piece's data in place call this first).
func note_piece(id: String) -> void:
	if journal is Dictionary and not (journal.pieces as Dictionary).has(id): journal.pieces[id] = piece(id).duplicate(true)

func _note_plate(column: Vector2i, bottom: int) -> void:
	var key := Vector3i(column.x,bottom,column.y)
	if journal is Dictionary and not (journal.plates as Dictionary).has(key): journal.plates[key] = plates_in(chunk_of(column)).get(key)

func put_piece(value: Dictionary, at_revision: int) -> void:
	note_piece(str(value.id))
	var owner := chunk_of(value.column)
	_touch(owner,at_revision)
	chunks[owner].pieces[value.id] = value
	_index_piece(value,owner)

func remove_piece(id: String, at_revision: int) -> Dictionary:
	note_piece(id)
	var value := piece(id)
	if value.is_empty(): return {}
	var owner: Vector2i = _piece_chunk[id]
	_touch(owner,at_revision)
	(chunks[owner].pieces as Dictionary).erase(id)
	_unindex_piece(value)
	return value

## Marks a piece's data changed (door state, chest contents, core stage).
func touch_piece(id: String, at_revision: int) -> void:
	if _piece_chunk.has(id): _touch(_piece_chunk[id],at_revision)

func put_plate(column: Vector2i, bottom: int, value: Vector4i, at_revision: int) -> void:
	_note_plate(column,bottom)
	var owner := chunk_of(column)
	_touch(owner,at_revision)
	chunks[owner].plates[Vector3i(column.x,bottom,column.y)] = value
	var levels: Array = _column_plates.get(column,[])
	if not levels.has(bottom): levels.append(bottom)
	_column_plates[column] = levels

func remove_plate(column: Vector2i, bottom: int, at_revision: int) -> Vector4i:
	_note_plate(column,bottom)
	var owner := chunk_of(column)
	var key := Vector3i(column.x,bottom,column.y)
	if not plates_in(owner).has(key): return Vector4i.ZERO
	_touch(owner,at_revision)
	var value: Vector4i = chunks[owner].plates[key]
	(chunks[owner].plates as Dictionary).erase(key)
	var levels: Array = _column_plates.get(column,[])
	levels.erase(bottom)
	if levels.is_empty(): _column_plates.erase(column)
	return value

func _touch(owner: Vector2i, at_revision: int) -> void:
	_ensure(owner)
	if not chunks.has(owner): chunks[owner] = {"revision":0,"pieces":{},"plates":{},"natural":false}
	# From its first change on, the chunk's natural plates live in the file.
	chunks[owner].natural = true
	chunks[owner].revision = at_revision
	revision = maxi(revision,at_revision)
	_dirty_regions[region_of(owner)] = true

func _index_piece(value: Dictionary, owner: Vector2i) -> void:
	_piece_chunk[value.id] = owner
	for column: Vector2i in piece_footprint(value):
		var ids: Array = _column_pieces.get(column,[])
		if not ids.has(value.id): ids.append(value.id)
		_column_pieces[column] = ids
	if value.kind=="core": _cores[value.id] = true
	if value.kind in LIGHTS: _lights[value.id] = true
	if value.kind=="bed": _beds[value.id] = true
	if value.kind=="chest": _chests[value.id] = true

func _unindex_piece(value: Dictionary) -> void:
	_piece_chunk.erase(value.id)
	_cores.erase(value.id)
	_lights.erase(value.id)
	_beds.erase(value.id)
	_chests.erase(value.id)
	for column: Vector2i in piece_footprint(value):
		var ids: Array = _column_pieces.get(column,[])
		ids.erase(value.id)
		if ids.is_empty(): _column_pieces.erase(column)

## Takes in the natural plates of a chunk once (never over a stored plate).
func _ensure(owner: Vector2i) -> void:
	if _generated.has(owner): return
	_generated[owner] = true
	if chunks.has(owner) and bool(chunks[owner].get("natural",false)): return
	var cells: Dictionary = natural_source.call(owner)
	if cells.is_empty(): return
	if not chunks.has(owner): chunks[owner] = {"revision":0,"pieces":{},"plates":{},"natural":false}
	var plates: Dictionary = chunks[owner].plates
	for key: Vector3i in cells:
		var column := Vector2i(key.x,key.z)
		var value: Vector4i = cells[key]
		var free := true
		for bottom: int in _column_plates.get(column,[]):
			if key.y<bottom+plate(column,bottom).y and key.y+value.y>bottom: free = false
		if not free: continue
		plates[key] = value
		var levels: Array = _column_plates.get(column,[])
		levels.append(key.y)
		_column_plates[column] = levels

func _reindex() -> void:
	_piece_chunk.clear()
	_column_pieces.clear()
	_column_plates.clear()
	_cores.clear()
	_lights.clear()
	_beds.clear()
	_chests.clear()
	for owner: Vector2i in chunks:
		for value: Dictionary in chunks[owner].pieces.values(): _index_piece(value,owner)
		for key: Vector3i in chunks[owner].plates:
			var column := Vector2i(key.x,key.z)
			var levels: Array = _column_plates.get(column,[])
			levels.append(key.y)
			_column_plates[column] = levels

# --- Persistence ----------------------------------------------------------------

static func region_name(region: Vector2i) -> String:
	return "s.%d.%d.dkst" % [region.x,region.y]

static func region_from_name(file: String) -> Vector2i:
	var parts := file.split(".")
	if parts.size()!=4 or parts[0]!="s" or parts[3]!="dkst" or not parts[1].is_valid_int() or not parts[2].is_valid_int():
		return Vector2i(2147483647,0)
	return Vector2i(int(parts[1]),int(parts[2]))

## Loads every structure region of `folder` (missing folder: none). A
## damaged file fails the whole load. Returns {ok, message}.
func load_folder(folder: String) -> Dictionary:
	chunks.clear()
	_generated.clear()
	_dirty_regions.clear()
	revision = 0
	if DirAccess.dir_exists_absolute(folder):
		for file: String in DirAccess.get_files_at(folder):
			if not file.ends_with(".dkst"): continue
			var region := region_from_name(file)
			if region.x==2147483647: return _fail("Unexpected structure file "+file)
			var decoded := decode(FileAccess.get_file_as_bytes(folder+"/"+file))
			if decoded.is_empty() or decoded.region!=region: return _fail("Damaged structure file "+file)
			for owner: Vector2i in decoded.chunks:
				chunks[owner] = decoded.chunks[owner]
				revision = maxi(revision,int(decoded.chunks[owner].revision))
	_reindex()
	return {"ok":true,"message":""}

func _fail(message: String) -> Dictionary:
	chunks.clear()
	_generated.clear()
	_reindex()
	return {"ok":false,"message":message}

## Writes every changed region atomically (temp file, verified read-back,
## rename). Returns {ok, message}.
func flush(folder: String) -> Dictionary:
	if _dirty_regions.is_empty(): return {"ok":true,"message":""}
	var error := DirAccess.make_dir_recursive_absolute(folder)
	if error!=OK: return {"ok":false,"message":"Structure folder: "+error_string(error)}
	for region: Vector2i in _dirty_regions.keys():
		var path := folder+"/"+region_name(region)
		var owned := {}
		for owner: Vector2i in chunks:
			# Emptied chunks are kept: their revision keeps the world revision
			# from stepping back after a reload (stale intents stay stale).
			# Never-changed chunks hold only generated natural plates: not stored.
			if region_of(owner)==region and (int(chunks[owner].revision)>0 or bool(chunks[owner].get("natural",false))): owned[owner] = chunks[owner]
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
			return {"ok":false,"message":"Structure file verification failed"}
		error = DirAccess.rename_absolute(temp,path)
		if error!=OK: return {"ok":false,"message":"Structure file rename: "+error_string(error)}
		_dirty_regions.erase(region)
	return {"ok":true,"message":""}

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
		if not owner is Vector2i or region_of(owner)!=region or result.has(owner): return {}
		if not entry[1] is int or int(entry[1])<0 or not entry[2] is Array or not entry[3] is Array: return {}
		if version>1 and not entry[4] is bool: return {}
		var chunk := {"revision":int(entry[1]),"pieces":{},"plates":{},"natural":version>1 and bool(entry[4])}
		for value: Variant in entry[2]:
			if not valid_piece(value) or chunk_of(value.column)!=owner or chunk.pieces.has(value.id): return {}
			chunk.pieces[value.id] = value
		for cell: Variant in entry[3]:
			if not cell is Array or (cell as Array).size()!=2 or not cell[0] is Vector3i: return {}
			if not (cell[1] is Vector3i if version==1 else cell[1] is Vector4i): return {}
			var key: Vector3i = cell[0]
			# Version 1 plates are hard and built by players.
			var slab: Vector4i = Vector4i(cell[1].x,cell[1].y,cell[1].z,0) if version==1 else cell[1]
			if slab.w<0 or slab.w&~FLAGS!=0: return {}
			if chunk_of(Vector2i(key.x,key.z))!=owner or chunk.plates.has(key): return {}
			if key.y<TerrainEdits.MIN_HEIGHT or key.y>TerrainEdits.MAX_HEIGHT or not MaterialRegistry.buildable(MaterialRegistry.id_of(slab.x)): return {}
			if slab.y<1 or slab.y>MAX_THICKNESS or key.y+slab.y>TerrainEdits.MAX_HEIGHT: return {}
			chunk.plates[key] = slab
		result[owner] = chunk
	return {"region":region,"chunks":result}

## Strict piece schema (also used for decoded files).
static func valid_piece(value: Variant) -> bool:
	if not value is Dictionary or value.size()!=7 or not value.has_all(["id","kind","column","level","rot","owner","data"]): return false
	if not value.id is String or (value.id as String).is_empty() or (value.id as String).length()>MAX_ID: return false
	if not KINDS.has(value.kind) or not value.column is Vector2i or not value.level is int or not value.rot is int: return false
	if int(value.level)<TerrainEdits.MIN_HEIGHT or int(value.level)>TerrainEdits.MAX_HEIGHT or int(value.rot)<0 or int(value.rot)>3: return false
	if not value.owner is String or (value.owner as String).length()>64 or not value.data is Dictionary: return false
	var data: Dictionary = value.data
	match str(value.kind):
		"core":
			if data.size()!=3 or not data.get("stage") is int or int(data.stage)<1 or int(data.stage)>3: return false
			if not _valid_matter(data.get("paid")) or not data.get("distrust") is Array or (data.distrust as Array).size()>MAX_TRUST: return false
			for actor: Variant in data.distrust:
				if not actor is String or (actor as String).is_empty() or (actor as String).length()>64: return false
		"door":
			if data.size()!=1 or not data.get("open") is bool: return false
		"chest":
			if data.size()!=1 or not _valid_matter(data.get("matter")): return false
		"echo":
			if data.size()!=2 or not _valid_matter(data.get("matter")) or not data.get("expires") is int: return false
		"bed":
			if data.size()!=1 or not data.get("respawn") is Array or (data.respawn as Array).size()>MAX_TRUST: return false
			for actor: Variant in data.respawn:
				if not actor is String or (actor as String).is_empty() or (actor as String).length()>64: return false
		"crystal_lamp":
			if data.size()!=1 or not data.get("element") is String or not data.element in Entity.BASE_ELEMENTS+Entity.SPECIAL_ELEMENTS: return false
		"stairs","ladder":
			var limit := MAX_STAIRS_RISE if value.kind=="stairs" else MAX_LADDER_RISE
			if data.size()!=1 or not data.get("rise") is int or int(data.rise)<1 or int(data.rise)>limit: return false
		_:
			if not data.is_empty(): return false
	return true

static func _valid_matter(value: Variant) -> bool:
	if not value is Dictionary: return false
	for id: Variant in value:
		if not id is String or not MaterialRegistry.valid(id): return false
		var amount: Variant = value[id]
		if not amount is int or int(amount)<0 or int(amount)>MAX_AMOUNT: return false
	return true
