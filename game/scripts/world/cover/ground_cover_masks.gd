class_name GroundCoverMasks
extends RefCounted
## Tile masks of the standing ground cover (GroundCover): which texels of a
## set's ground tile (TerrainPresenter PACK_DIR "<set>_top.png") show given
## tones, looked up on the tops' screen-aligned texel grid (TerrainTexel),
## one tile per TOP_TILE_METRES of screen metres. Keys: FREE (a style's
## free_tones: bare wet patches, glowing joints), SHORT and TALL (a variant
## kind's on_tones: stone gravel in the joints).

const FREE := "free"
const SHORT := "short"
const TALL := "tall"
const KEYS := [FREE,SHORT,TALL]
const TILE_TEXELS := roundi(TerrainPresenter.TOP_TILE_METRES*TerrainCliffRelief.TEXELS)

static var _masks: Dictionary = {}   # "set|key" -> PackedByteArray (tile texels, 1 = in the tones)
## The masks being built ahead on a worker: {task, out}; empty when none.
static var _warming: Dictionary = {}

## The texels of a set's ground tile in `wanted_tones`, grown by `margin`
## texels, cached under `key`; empty without tones.
static func tone_mask(texture_set: String, key: String, wanted_tones: Array, margin: int) -> PackedByteArray:
	var cache := texture_set+"|"+key
	if _masks.has(cache): return _masks[cache]
	var mask := PackedByteArray()
	if not wanted_tones.is_empty(): mask = _mask(_pixels(texture_set),wanted_tones,margin)
	_masks[cache] = mask
	return mask

## A set's ground tile as RGB8 bytes of TILE_TEXELS squared (main thread:
## it reads a texture); empty without the tile.
static func _pixels(texture_set: String) -> PackedByteArray:
	var path := GroundCover.top_tile_path(texture_set)
	if not ResourceLoader.exists(path): return PackedByteArray()
	var image := (load(path) as Texture2D).get_image()
	if image.is_compressed(): image.decompress()
	image.convert(Image.FORMAT_RGB8)
	var size := TILE_TEXELS
	if image.get_size()!=Vector2i(size,size): image.resize(size,size,Image.INTERPOLATE_NEAREST)
	return image.get_data()

## The mask of a tile's `data` (_pixels): pure, safe on a worker.
static func _mask(data: PackedByteArray, wanted_tones: Array, margin: int) -> PackedByteArray:
	var mask := PackedByteArray()
	if data.is_empty(): return mask
	# Tones as packed 0xRRGGBB, compared on the raw bytes.
	var wanted := {}
	for tone: String in wanted_tones: wanted[tone.hex_to_int()] = true
	var size := TILE_TEXELS
	mask.resize(size*size)
	for y in range(size):
		for x in range(size):
			var at := (y*size+x)*3
			if not wanted.has((data[at] << 16) | (data[at+1] << 8) | data[at+2]): continue
			for dy in range(-margin,margin+1):
				for dx in range(-margin,margin+1):
					mask[posmod(y+dy,size)*size+posmod(x+dx,size)] = 1
	return mask

## Builds every style's masks ahead of their first use (SharedPreload, from
## the title on): the tiles are read here, their texel loops (65,536 steps
## a mask) run on one worker, and warm_taken stores them. A mask asked for
## meanwhile is built at once as before.
static func warm() -> void:
	if not _warming.is_empty(): return
	var rows: Array = []   # [cache key, tile bytes, tones, margin]
	for texture_set: String in GroundCover.STYLES:
		if not GroundCover.has_tufts(texture_set): continue
		var style := GroundCover.style_of(texture_set)
		var data := PackedByteArray()
		for wanted: Array in [[FREE,style.get("free_tones",[]),GroundCover.FREE_MARGIN],[SHORT,style.short.get("on_tones",[]),0],[TALL,style.tall.get("on_tones",[]),0]]:
			if (wanted[1] as Array).is_empty() or _masks.has(texture_set+"|"+str(wanted[0])): continue
			if data.is_empty(): data = _pixels(texture_set)
			if data.is_empty(): break
			rows.append([texture_set+"|"+str(wanted[0]),data,wanted[1],wanted[2]])
	if rows.is_empty(): return
	var out := {}
	_warming = {"task":WorkerThreadPool.add_task(_warm_rows.bind(rows,out)),"out":out}

## Worker: fills only its own `out`.
static func _warm_rows(rows: Array, out: Dictionary) -> void:
	for row: Array in rows: out[row[0]] = _mask(row[1],row[2],row[3])

## Stores the warmed masks when their worker is done (`wait`: now, however
## long it takes); true when no warming is under way any more.
static func warm_taken(wait: bool = false) -> bool:
	if _warming.is_empty(): return true
	if not wait and not WorkerThreadPool.is_task_completed(_warming.task): return false
	WorkerThreadPool.wait_for_task_completion(_warming.task)
	var built: Dictionary = _warming.out
	for cache: String in built:
		if not _masks.has(cache): _masks[cache] = built[cache]
	_warming = {}
	return true

## True where a mask is set on texel `px` (TerrainTexel.texel).
static func at(mask: PackedByteArray, px: Vector2) -> bool:
	if mask.is_empty(): return false
	return mask[posmod(int(px.y),TILE_TEXELS)*TILE_TEXELS+posmod(int(px.x),TILE_TEXELS)]==1

## Drops a set's masks (a look under review changed its tones).
static func forget(texture_set: String) -> void:
	for key: String in KEYS: _masks.erase(texture_set+"|"+key)
