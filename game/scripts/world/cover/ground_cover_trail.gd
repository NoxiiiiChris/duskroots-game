class_name GroundCoverTrail
extends RefCounted
## Lasting prints in a ground layer (snow, user 2026-09-29: tracks that stay
## for a while and drift shut): a world-space map around the focus that
## every step, landing or roll stamps into. Each texel keeps when it was
## pressed and how deep, so the layer's shader (ground_layer.gdshader)
## refills it on its own as it ages; nothing is updated per frame but the
## stamps. The map wraps (toroidal): a texel is a world point's only while
## its tile code (the MAP_METRES tile it lies in) matches.
##
## Texel: R, G = stamp time in STAMP_TICKS per second (16 bit, wraps after
## ~4.5 h), B = depth 0..255 (share of the layer's dent depth), A = tile code.

const TEXELS := 512
const PX_PER_METRE := 16.0
## Stamp time resolution (ticks per second) and its 16-bit wrap.
const STAMP_TICKS := 4.0
const TIME_WRAP := 65536
## A print without a heading faces this way.
const MIN_HEADING := 0.001
const DEFAULT_HEADING := Vector2(0.0,1.0)
## Expired prints are cleared SWEEP_ROWS map rows per flush (the whole map
## within minutes), so the 16-bit clock never brings one back after a wrap.
const SWEEP_ROWS := 1
## Tile code mixing (odd factors, 8 bits).
const TILE_X := 31
const TILE_Z := 17

var image: Image
var texture: ImageTexture
var _dirty := false
var _sweep_row := 0

func _init() -> void:
	image = Image.create(TEXELS,TEXELS,false,Image.FORMAT_RGBA8)
	image.fill(Color(0,0,0,0))
	texture = ImageTexture.create_from_image(image)

## The current stamp time as the shader reads it (ticks, wrapped).
static func now_ticks(seconds: float) -> float:
	return float(posmod(floori(seconds*STAMP_TICKS),TIME_WRAP))

## Presses an oval print (radius `across` sideways, `along` in the walking
## direction `heading`) of relative depth `depth` (0..1) at world (x, z),
## now. A deeper remaining print is kept (a fresh shallow step does not
## fill a crater); a fresh one always restarts its clock.
func stamp(x: float, z: float, across: float, along: float, heading: Vector2, depth: float, seconds: float, drift_seconds: float) -> void:
	var dir := heading.normalized() if heading.length()>MIN_HEADING else DEFAULT_HEADING
	var side := Vector2(-dir.y,dir.x)
	var reach := maxf(across,along)
	var ticks := posmod(floori(seconds*STAMP_TICKS),TIME_WRAP)
	for j in range(floori((z-reach)*PX_PER_METRE),floori((z+reach)*PX_PER_METRE)+1):
		for i in range(floori((x-reach)*PX_PER_METRE),floori((x+reach)*PX_PER_METRE)+1):
			var offset := Vector2((i+0.5)/PX_PER_METRE-x,(j+0.5)/PX_PER_METRE-z)
			var u := offset.dot(side)/across
			var v := offset.dot(dir)/along
			var r := u*u+v*v
			if r>=1.0: continue
			# A soft bowl: deepest in the middle.
			var value := depth*(1.0-r)
			var px := posmod(i,TEXELS)
			var pz := posmod(j,TEXELS)
			var old := image.get_pixel(px,pz)
			var tile := _tile_code(i,j)
			if roundi(old.a*255.0)==tile:
				value = maxf(value,remaining(old,seconds,drift_seconds))
			image.set_pixel(px,pz,Color(_byte(ticks & 0xFF),_byte(ticks >> 8),clampf(value,0.0,1.0),_byte(tile)))
	_dirty = true

## A texel's remaining depth share after `drift_seconds` of refilling.
static func remaining(texel: Color, seconds: float, drift_seconds: float) -> float:
	var stamped := roundi(texel.r*255.0)+(roundi(texel.g*255.0) << 8)
	var age := float(posmod(floori(seconds*STAMP_TICKS)-stamped,TIME_WRAP))/STAMP_TICKS
	return texel.b*clampf(1.0-age/drift_seconds,0.0,1.0)

## A byte as a channel value that survives set_pixel's truncation to 8
## bits exactly (a quarter step above the byte).
static func _byte(value: int) -> float:
	return (value+0.25)/255.0

## The tile code of a map texel's world tile (texel indices in world texels).
static func _tile_code(i: int, j: int) -> int:
	return posmod(floori(float(i)/TEXELS)*TILE_X+floori(float(j)/TEXELS)*TILE_Z,256)

## Clears the next SWEEP_ROWS rows' refilled prints (`drift_seconds` of the
## slowest layer) and uploads this frame's changes (once).
func flush(seconds: float, drift_seconds: float) -> void:
	for step in range(SWEEP_ROWS):
		for x in range(TEXELS):
			var texel := image.get_pixel(x,_sweep_row)
			if texel.b>0.0 and remaining(texel,seconds,drift_seconds)<=0.0:
				texel.b = 0.0
				image.set_pixel(x,_sweep_row,texel)
				_dirty = true
		_sweep_row = (_sweep_row+1)%TEXELS
	if not _dirty: return
	texture.update(image)
	_dirty = false
