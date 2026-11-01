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
## Persistence: region files of 8x8 chunks next to the terrain edit
## regions, written atomically with every save; the file format and its
## versions live in StructureRegionCodec.

const CHUNK_COLUMNS := TerrainEdits.CHUNK_COLUMNS
const REGION_CHUNKS := TerrainEdits.REGION_CHUNKS
## Solid height (steps), footprint radius (columns) and width along the
## wall (columns, default 1) per piece kind. Doors are two columns (1 m)
## wide so players and mobs fit through (user decision 2026-09-28). "dams":
## the piece holds water back like a wall (user 2026-10-02: walls and
## plates only; doors and windows count as wall, the home core and stairs
## too; fences, chests and furniture stand in the water).
const KINDS := {
	"core":{"height":3,"radius":1,"solid":true,"dams":true},
	"door":{"height":8,"radius":0,"width":2,"solid":true,"dams":true},
	"window":{"height":3,"radius":0,"solid":true,"dams":true},
	"fence":{"height":3,"radius":0,"solid":true},
	"chest":{"height":2,"radius":0,"solid":true},
	"echo":{"height":0,"radius":0,"solid":false,"flat":true},
	"stairs":{"height":2,"radius":0,"solid":true,"dams":true},
	"ladder":{"height":0,"radius":0,"solid":false},
	# A4.5 furniture: size = Vector2i(across, along DIRS[rot]).
	"bed":{"height":2,"radius":0,"solid":true,"size":Vector2i(2,3)},
	"table":{"height":3,"radius":0,"solid":true,"size":Vector2i(2,2)},
	"chair":{"height":2,"radius":0,"solid":true},
	"shelf":{"height":6,"radius":0,"solid":true,"size":Vector2i(2,1)},
	"rug":{"height":0,"radius":0,"solid":false,"flat":true,"size":Vector2i(2,3)},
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
## Block shapes (A4.8 part 8, build-rework.md §2.3), two more fields of the
## flags: the shape (none, stair step, slope) and the direction it rises
## toward (a DIRS index). A shaped plate is a hard, built block of
## SHAPE_THICKNESS steps; a cut through part of it leaves plain plates.
const SHAPE_NONE := 0
const SHAPE_STAIR := 1
const SHAPE_SLOPE := 2
const SHAPES := [SHAPE_NONE,SHAPE_STAIR,SHAPE_SLOPE]
const SHAPE_SHIFT := 2
const DIR_SHIFT := 4
const SHAPE_BITS := 3<<SHAPE_SHIFT
const DIR_BITS := 3<<DIR_SHIFT
const SHAPE_THICKNESS := 2
const MAX_ID := 96
const MAX_TRUST := 64
const MAX_AMOUNT := 2147483647

var revision := 0
## A4.5 undo journal (WorldUndo): while a Dictionary {plates: {}, pieces: {}},
## the first change of every plate key / piece id records its previous value
## (null / {} when it did not exist); null = not recording.
var journal: Variant = null
## Vector2i chunk -> {"revision": int, "pieces": {id: piece}, "plates": {Vector3i: Vector4i},
##   "natural": bool (the chunk's generator plates were taken into the file;
##   no generator makes plates since 2026-09-29, kept for the file format
##   until its next version)}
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

## A plate value (A4.5 v2; a block shape and its direction since A4.8 part 8).
static func make_plate(material: int, thickness: int, group: int, soft: bool = false, shape: int = SHAPE_NONE, dir: int = 0) -> Vector4i:
	var flags := FLAG_SOFT if soft else 0
	if shape!=SHAPE_NONE: flags |= (shape<<SHAPE_SHIFT)|((dir&3)<<DIR_SHIFT)
	return Vector4i(material,thickness,group,flags)

static func shape_of(value: Vector4i) -> int:
	return (value.w&SHAPE_BITS)>>SHAPE_SHIFT

static func dir_of(value: Vector4i) -> int:
	return (value.w&DIR_BITS)>>DIR_SHIFT

## The plate without its shape (what a cut leaves of part of a shaped block).
static func unshaped(value: Vector4i) -> Vector4i:
	return Vector4i(value.x,value.y,value.z,value.w&~(SHAPE_BITS|DIR_BITS))

## True for a plate whose shape fields are well formed: none without a
## direction, or a hard built block of SHAPE_THICKNESS steps.
static func valid_shape(value: Vector4i) -> bool:
	var shape := shape_of(value)
	if not shape in SHAPES: return false
	if shape==SHAPE_NONE: return dir_of(value)==0
	return value.y==SHAPE_THICKNESS and not is_soft(value) and not is_natural(value)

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
	return chunks.get(chunk,{}).get("plates",{})

## Bottom steps of the plates on a column.
func plate_levels(column: Vector2i) -> Array:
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
	return _overlaps(column,low,high,"solid",ignore)

## True when steps [low, high) on `column` overlap a plate, or a piece whose
## kind carries `flag` (KINDS: "solid", "dams").
func _overlaps(column: Vector2i, low: int, high: int, flag: String, ignore: String = "") -> bool:
	for id: String in _column_pieces.get(column,[]):
		if id==ignore: continue
		var other := piece(id)
		if not _is(other,flag): continue
		var span := piece_span(other,column)
		if low<span.y and high>span.x: return true
	for bottom: int in plate_levels(column):
		var slab := plate(column,bottom)
		if low<bottom+slab.y and high>bottom: return true
	return false

## Whether a piece's kind carries `flag` (KINDS).
static func _is(value: Dictionary, flag: String) -> bool:
	return bool(KINDS[value.kind].get(flag,false))

## True when steps [low, high) on `column` hold anything ground cover may
## not grow through (user 2026-09-29, binding for all cover): a solid piece
## or a plate (occupied), or a flat piece lying there (rug, echo: one step
## thick, KINDS "flat"); hanging ladders and wall pictures leave the ground
## free.
func covers_ground(column: Vector2i, low: int, high: int) -> bool:
	return spans_overlap(ground_spans(column),low,high)

## The steps on `column` that covers_ground holds, as [low, high) pairs in a
## flat array: a solid piece's span, a plate's, and a flat piece's one step.
## A snapshot of them lets the ground cover grow on a worker (GroundCover,
## 2026-10-27).
func ground_spans(column: Vector2i) -> PackedInt32Array:
	var result := PackedInt32Array()
	for id: String in _column_pieces.get(column,[]):
		var other := piece(id)
		if _is(other,"solid"):
			var span := piece_span(other,column)
			result.append_array([span.x,span.y])
		if _is(other,"flat"): result.append_array([int(other.level),int(other.level)+1])
	for bottom: int in plate_levels(column): result.append_array([bottom,bottom+plate(column,bottom).y])
	return result

## Whether steps [low, high) overlap one of the pairs of `spans`
## (ground_spans).
static func spans_overlap(spans: PackedInt32Array, low: int, high: int) -> bool:
	for k in range(0,spans.size(),2):
		if low<spans[k+1] and high>spans[k]: return true
	return false

## The columns a structures_changed result (StructureAuthority) built on or
## cleared: the footprints of placed and removed pieces and the plates;
## `with_data` adds a piece whose data only changed (a door swung, a chest
## filled), which changes nothing on the ground.
func touched_columns(result: Dictionary, with_data: bool) -> Array[Vector2i]:
	var touched := {}
	for id: String in result.get("placed",[]):
		var value := piece(id)
		if not value.is_empty():
			for column: Vector2i in piece_footprint(value): touched[column] = true
	for value: Dictionary in result.get("removed_pieces",[]):
		for column: Vector2i in piece_footprint(value): touched[column] = true
	for key: Vector3i in result.get("plates",[]): touched[Vector2i(key.x,key.z)] = true
	var changed: Dictionary = result.get("piece",{})
	if with_data and changed.has("column"): touched[changed.column] = true
	var result_columns: Array[Vector2i] = []
	result_columns.assign(touched.keys())
	return result_columns

## Whether a plate or a damming piece (KINDS "dams") stands on a column's
## ground (TerrainWater `blocked`: the water flows round it; a plate with a
## gap beneath lets it pass, and so does every other piece).
func blocks_ground(column: Vector2i, ground: int) -> bool:
	return _overlaps(column,ground,ground+TerrainWater.BLOCK_STEPS,"dams")

## Every column a plate or a damming piece stands on (TerrainWater
## `blockers`: the water near them is solved at a load).
func dam_columns() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for column: Vector2i in _column_plates: result.append(column)
	for column: Vector2i in _column_pieces:
		if _column_plates.has(column): continue
		for id: String in _column_pieces[column]:
			if _is(piece(id),"dams"):
				result.append(column)
				break
	return result

## Lowest structure step standing on a column above `from` (terrain may not
## rise into it), or MAX: TerrainEdits.MAX_HEIGHT+1 when nothing is there.
func lowest_above(column: Vector2i, from: int) -> int:
	var result := TerrainEdits.MAX_HEIGHT+1
	for id: String in _column_pieces.get(column,[]):
		var other := piece(id)
		if _is(other,"solid") and int(other.level)>=from: result = mini(result,int(other.level))
	for bottom: int in plate_levels(column):
		if bottom>=from: result = mini(result,bottom)
	return result

## True when a solid piece stands on the column (terrain under it is fixed).
func anchors(column: Vector2i) -> bool:
	for id: String in _column_pieces.get(column,[]):
		if _is(piece(id),"solid"): return true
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
	if not chunks.has(owner): chunks[owner] = {"revision":0,"pieces":{},"plates":{},"natural":false}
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

## Loads every structure region of `folder` (missing folder: none). A
## damaged file fails the whole load. Returns {ok, message}.
func load_folder(folder: String) -> Dictionary:
	chunks.clear()
	_dirty_regions.clear()
	revision = 0
	if DirAccess.dir_exists_absolute(folder):
		for file: String in DirAccess.get_files_at(folder):
			if not file.ends_with(".dkst"): continue
			var region := StructureRegionCodec.region_from_name(file)
			if region.x==2147483647: return _fail("Unexpected structure file "+file)
			var decoded := StructureRegionCodec.decode(FileAccess.get_file_as_bytes(folder+"/"+file))
			if decoded.is_empty() or decoded.region!=region: return _fail("Damaged structure file "+file)
			for owner: Vector2i in decoded.chunks:
				chunks[owner] = decoded.chunks[owner]
				revision = maxi(revision,int(decoded.chunks[owner].revision))
	_reindex()
	return {"ok":true,"message":""}

func _fail(message: String) -> Dictionary:
	chunks.clear()
	_reindex()
	return {"ok":false,"message":message}

## Writes every changed region atomically (temp file, verified read-back,
## rename). Returns {ok, message}.
## With a `plan` (RegionCommit) the moves and removals are only listed, see
## TerrainEdits.flush.
func flush(folder: String, plan: Variant = null) -> Dictionary:
	if _dirty_regions.is_empty(): return {"ok":true,"message":""}
	var error := DirAccess.make_dir_recursive_absolute(folder)
	if error!=OK: return {"ok":false,"message":"Structure folder: "+error_string(error)}
	for region: Vector2i in _dirty_regions.keys():
		var path := folder+"/"+StructureRegionCodec.region_name(region)
		var owned := {}
		for owner: Vector2i in chunks:
			# Emptied chunks are kept: their revision keeps the world revision
			# from stepping back after a reload (stale intents stay stale).
			# Never-changed chunks hold only generated natural plates: not stored.
			if region_of(owner)==region and (int(chunks[owner].revision)>0 or bool(chunks[owner].get("natural",false))): owned[owner] = chunks[owner]
		if owned.is_empty():
			if plan is Dictionary:
				if FileAccess.file_exists(path): (plan.removes as Array).append(path)
				continue
			if FileAccess.file_exists(path) and DirAccess.remove_absolute(path)!=OK: return {"ok":false,"message":"Cannot remove "+path}
			_dirty_regions.erase(region)
			continue
		var bytes := StructureRegionCodec.encode(region,owned)
		var temp := path+".tmp"
		var file := FileAccess.open(temp,FileAccess.WRITE)
		if file==null: return {"ok":false,"message":"Cannot write "+temp}
		file.store_buffer(bytes)
		file.close()
		if FileAccess.get_file_as_bytes(temp)!=bytes:
			DirAccess.remove_absolute(temp)
			return {"ok":false,"message":"Structure file verification failed"}
		if plan is Dictionary:
			(plan.moves as Array).append([temp,path])
			continue
		error = DirAccess.rename_absolute(temp,path)
		if error!=OK: return {"ok":false,"message":"Structure file rename: "+error_string(error)}
		_dirty_regions.erase(region)
	return {"ok":true,"message":""}

## A commit carried this store's planned moves out (RegionCommit).
func flushed() -> void:
	_dirty_regions.clear()
