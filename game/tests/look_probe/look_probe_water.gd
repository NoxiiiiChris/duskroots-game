class_name LookProbeWater
extends Node
## The look probe's water: where it lies, and its caustics
## (visual-finish.md §16.11; scene 1's lake, scene 2's pool and frozen
## pool). A water map over the light mask's square (dr_probe_light: red under
## open water, green the band beside it that the water lights from below,
## blue on ice; built once per stage from its cells on the CPU, soft at its
## edges, the shaders' own heights doing the exact cut), a tiling caustic
## web made once, and the web's two layers drifting on the probe's clock.
## Read by the terrain, water, ice and prop shaders through
## dr_probe_light.gdshaderinc and by the mirror twins (LookProbeMirrors).

## The map's texels per metre (the light mask's square, 32 m).
const MAP_PX_PER_METRE := 8.0
## The web's texture side (texels) and its cells per texture; how thin a
## line is (share of a cell where F2 - F1 still glows).
const WEB_SIDE := 256
const WEB_CELLS := 9
const WEB_LINE := 0.11
const WEB_SEED := 17
## Open water reaches this far past its cells on the map (m): the contoured
## shore lies inside a cell's square; the heights cut it exactly.
const SPILL_METRES := 1.0
## The two layers drift these ways (unit, ground x z) at the variant's speed.
const DRIFT_A := Vector2(0.8,0.6)
const DRIFT_B := Vector2(-0.45,0.9)

## The probe's clock (s); pinned while `pinned` (the stills).
var clock := 0.0
var pinned := false
var map: Image
## The map's low corner on the ground (the light mask's).
var origin := Vector2.ZERO
var map_texture: ImageTexture
var web_texture: ImageTexture
var _speed := 0.0
var _cells_per_metre := 1.0

## Lays the water of `cells` (2 m cells; kinds water_* and ice) into the map
## over the square of `mask` (LookProbeLightMask), the band beside open
## water `reach` m wide.
func build(cells: Dictionary, cell_metres: float, mask: LookProbeLightMask, reach: float) -> void:
	var side := int(LookProbeLightMask.SIZE_METRES*MAP_PX_PER_METRE)
	var channels: Array[PackedFloat32Array] = []
	for _channel in range(3):
		var values := PackedFloat32Array()
		values.resize(side*side)
		channels.append(values)
	var half := cell_metres*0.5
	for at: Vector2i in cells:
		var kind := str((cells[at] as Dictionary).get("kind",""))
		var centre := (Vector2(at)+Vector2(0.5,0.5))*cell_metres
		if kind.begins_with("water"):
			_square(channels[0],side,mask.origin,centre,half,SPILL_METRES)
			_square(channels[1],side,mask.origin,centre,half,reach)
		elif kind=="ice": _square(channels[2],side,mask.origin,centre,half,SPILL_METRES)
	origin = mask.origin
	map = Image.create(side,side,false,Image.FORMAT_RGBA8)
	for y in range(side):
		for x in range(side):
			var i := y*side+x
			map.set_pixel(x,y,Color(channels[0][i],channels[1][i],channels[2][i],1.0))
	if map_texture==null: map_texture = ImageTexture.create_from_image(map)
	else: map_texture.update(map)
	if web_texture==null: web_texture = ImageTexture.create_from_image(web())
	LookProbeLook.set_global("probe_water_map",map_texture)
	LookProbeLook.set_global("probe_caustic_tex",web_texture)

## The map at a ground point (x, z): R open water, G beside it, B ice;
## null outside its square.
func map_texel(ground: Vector2) -> Variant:
	var at := Vector2i(((ground-origin)*MAP_PX_PER_METRE).floor())
	if at.x<0 or at.y<0 or at.x>=map.get_width() or at.y>=map.get_height(): return null
	return map.get_pixelv(at)

## Raises `values` (a side x side map from `origin`) to 1 inside the square
## round `centre` (half side `half`), fading out over `spill` m beyond it.
static func _square(values: PackedFloat32Array, side: int, origin: Vector2, centre: Vector2, half: float, spill: float) -> void:
	var low := ((centre-Vector2.ONE*(half+spill))-origin)*MAP_PX_PER_METRE
	var high := ((centre+Vector2.ONE*(half+spill))-origin)*MAP_PX_PER_METRE
	for y in range(maxi(floori(low.y),0),mini(ceili(high.y),side-1)+1):
		for x in range(maxi(floori(low.x),0),mini(ceili(high.x),side-1)+1):
			var ground := origin+(Vector2(x,y)+Vector2(0.5,0.5))/MAP_PX_PER_METRE
			var d := (ground-centre).abs()-Vector2(half,half)
			var out := Vector2(maxf(d.x,0.0),maxf(d.y,0.0)).length()
			var value := 1.0-clampf(out/maxf(spill,0.01),0.0,1.0)
			var i := y*side+x
			if value>values[i]: values[i] = value

## The caustic web: bright thin lines along the edges of cellular noise
## (F2 - F1), seamless.
static func web() -> Image:
	var noise := FastNoiseLite.new()
	noise.seed = WEB_SEED
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	noise.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
	noise.frequency = float(WEB_CELLS)/float(WEB_SIDE)
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	var raw := noise.get_seamless_image(WEB_SIDE,WEB_SIDE,false,false,0.1,true)
	var low := INF
	var high := -INF
	for y in range(WEB_SIDE):
		for x in range(WEB_SIDE):
			var v := raw.get_pixel(x,y).r
			low = minf(low,v)
			high = maxf(high,v)
	var result := Image.create(WEB_SIDE,WEB_SIDE,false,Image.FORMAT_L8)
	for y in range(WEB_SIDE):
		for x in range(WEB_SIDE):
			var v := (raw.get_pixel(x,y).r-low)/maxf(high-low,1e-5)
			var line := 1.0-smoothstep(0.0,WEB_LINE,v)
			result.set_pixel(x,y,Color(line,line,line))
	return result

## The variant's caustics (`look`: caustics, caustic_cells, caustic_speed,
## caustic_reach) on water at `level` m; off with `look.caustics` 0.
func apply(look: Dictionary, level: float) -> void:
	var strength := float(look.caustics)
	_speed = float(look.caustic_speed)
	_cells_per_metre = float(look.caustic_cells)
	LookProbeLook.set_global("probe_water",Vector4(strength,level,float(look.caustic_reach),_cells_per_metre/float(WEB_CELLS)) if strength>0.0 else Vector4.ZERO)
	_drift()

func _process(delta: float) -> void:
	if pinned: return
	clock += delta
	_drift()

func _drift() -> void:
	var a := DRIFT_A*_speed*clock*_cells_per_metre/float(WEB_CELLS)
	var b := DRIFT_B*_speed*clock*_cells_per_metre/float(WEB_CELLS)
	LookProbeLook.set_global("probe_caustic_at",Vector4(a.x,a.y,b.x,b.y))
