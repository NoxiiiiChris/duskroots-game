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

## The texels of a set's ground tile in `wanted_tones`, grown by `margin`
## texels, cached under `key`; empty without tones.
static func tone_mask(texture_set: String, key: String, wanted_tones: Array, margin: int) -> PackedByteArray:
	var cache := texture_set+"|"+key
	if _masks.has(cache): return _masks[cache]
	var mask := PackedByteArray()
	var path := GroundCover.top_tile_path(texture_set)
	if not wanted_tones.is_empty() and ResourceLoader.exists(path):
		var image := (load(path) as Texture2D).get_image()
		if image.is_compressed(): image.decompress()
		image.convert(Image.FORMAT_RGB8)
		var size := TILE_TEXELS
		if image.get_size()!=Vector2i(size,size): image.resize(size,size,Image.INTERPOLATE_NEAREST)
		# Tones as packed 0xRRGGBB, compared on the raw bytes.
		var wanted := {}
		for tone: String in wanted_tones: wanted[tone.hex_to_int()] = true
		var data := image.get_data()
		mask.resize(size*size)
		for y in range(size):
			for x in range(size):
				var at := (y*size+x)*3
				if not wanted.has((data[at] << 16) | (data[at+1] << 8) | data[at+2]): continue
				for dy in range(-margin,margin+1):
					for dx in range(-margin,margin+1):
						mask[posmod(y+dy,size)*size+posmod(x+dx,size)] = 1
	_masks[cache] = mask
	return mask

## True where a mask is set on texel `px` (TerrainTexel.texel).
static func at(mask: PackedByteArray, px: Vector2) -> bool:
	if mask.is_empty(): return false
	return mask[posmod(int(px.y),TILE_TEXELS)*TILE_TEXELS+posmod(int(px.x),TILE_TEXELS)]==1

## Drops a set's masks (a look under review changed its tones).
static func forget(texture_set: String) -> void:
	for key: String in KEYS: _masks.erase(texture_set+"|"+key)
