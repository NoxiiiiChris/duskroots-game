extends SceneTree
## What writing the trail's tiles to the renderer costs (performance review
## tool, not a test; ground cover cells package P0, user 2026-11-01): a
## window with one quad that draws from the textures under test, and each
## frame a number of layers written anew (Texture2DArray.update_layer, the
## call GroundCoverTrail._upload makes), the calls timed on this thread and
## the frames by their length:
##   * "drawn": an array the quad draws from (the trail's: LAYERS layers of
##     TILE x TILE RG8);
##   * "idle": the same array bound to no material (what the call costs when
##     the renderer does not read the texture);
##   * "turns": TURNS arrays the quad draws from in turn, the one written
##     this frame drawn again TURNS frames later (LiquidRipples' remedy);
##   * "wide": tiles of twice the side, a quarter of the layers;
##   * "map": the trail before the cells, one 512 x 512 RGBA8 picture written
##     whole (ImageTexture.update), once a frame.
## For 1, 4, 16 and 64 layers a frame: a frame's calls (mean and longest,
## ms), a call (mean, usec), and the frames (mean and longest, ms).
## Only a window says anything here (a headless run's renderer is a dummy),
## and only while the display is awake.
## Usage: Godot --path game --script res://tests/bench_cover_upload.gd

const TILE := GroundCoverTrail.TILE
const LAYERS := GroundCoverTrail.SLOTS
const TURNS := 3
const MAP_TEXELS := 512
const COUNTS := [1,4,16,64]
## Frames a case runs, after this many to settle.
const FRAMES := 120
const SETTLE_FRAMES := 20
## The layers written in a frame lie this far apart (within the fewest
## layers a case has: 64 x 3 < LAYERS / 4).
const LAYER_STRIDE := 3
const QUAD_METRES := 4.0
const CAMERA_METRES := 5.0
const SHADER := """
shader_type spatial;
render_mode unshaded;
uniform sampler2DArray cells : filter_nearest, repeat_disable;
uniform sampler2D map : filter_nearest;
uniform float tile = 64.0;
uniform float layers = 1024.0;
void fragment() {
	vec4 cell = texelFetch(cells, ivec3(ivec2(fract(UV * 8.0) * tile), int(UV.y * (layers - 1.0))), 0);
	ALBEDO = vec3(cell.rg, texture(map, UV).r);
}
"""

var _material: ShaderMaterial
## The pictures written, by (side, turn): made ahead, so only a write is timed.
var _tiles: Dictionary = {}

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.size = Vector2i(1280,800)
	var camera := Camera3D.new()
	camera.position = Vector3(0.0,0.0,CAMERA_METRES)
	root.add_child(camera)
	var quad := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2(QUAD_METRES,QUAD_METRES)
	quad.mesh = mesh
	var shader := Shader.new()
	shader.code = SHADER
	_material = ShaderMaterial.new()
	_material.shader = shader
	quad.material_override = _material
	root.add_child(quad)
	var drawn := _array(TILE,LAYERS)
	var idle := _array(TILE,LAYERS)
	var turns: Array[Texture2DArray] = []
	for turn in range(TURNS): turns.append(_array(TILE,LAYERS))
	var wide := _array(TILE*2,LAYERS/4)
	var map_image := Image.create_empty(MAP_TEXELS,MAP_TEXELS,false,Image.FORMAT_RGBA8)
	var map := ImageTexture.create_from_image(map_image)
	_material.set_shader_parameter("map",map)
	_show(drawn,TILE,LAYERS)
	print("BENCH COVER UPLOAD: %d frames a case, %s" % [FRAMES,RenderingServer.get_video_adapter_name()])
	for count: int in COUNTS:
		_report("drawn",count,await _run(count,func(frame: int, layer: int) -> void: drawn.update_layer(_tile(TILE,frame+layer),layer)))
	for count: int in COUNTS:
		_report("idle",count,await _run(count,func(frame: int, layer: int) -> void: idle.update_layer(_tile(TILE,frame+layer),layer)))
	for count: int in COUNTS:
		_report("turns",count,await _run(count,func(frame: int, layer: int) -> void:
			# The array written now is the one drawn longest ago.
			var written: Texture2DArray = turns[frame%TURNS]
			written.update_layer(_tile(TILE,frame+layer),layer)
			if layer==0: _show(turns[(frame+1)%TURNS],TILE,LAYERS)))
	_show(wide,TILE*2,LAYERS/4)
	for count: int in COUNTS:
		_report("wide",count,await _run(count,func(frame: int, layer: int) -> void: wide.update_layer(_tile(TILE*2,frame+layer),layer)))
	_show(drawn,TILE,LAYERS)
	_report("map",1,await _run(1,func(frame: int, _layer: int) -> void:
		map_image.fill(Color(float(frame%255)/255.0,0.0,0.0))
		map.update(map_image)))
	quit(0)

## An array of `layers` untouched tiles of `side` cells.
func _array(side: int, layers: int) -> Texture2DArray:
	var images: Array[Image] = []
	images.resize(layers)
	images.fill(GroundCoverTrailCells.blank(side,side))
	var result := Texture2DArray.new()
	result.create_from_images(images)
	return result

## The quad draws from `array`.
func _show(array: Texture2DArray, side: int, layers: int) -> void:
	_material.set_shader_parameter("cells",array)
	_material.set_shader_parameter("tile",float(side))
	_material.set_shader_parameter("layers",float(layers))

## A tile's picture, another one each `turn`.
func _tile(side: int, turn: int) -> Image:
	var key := Vector2i(side,turn%8)
	if not _tiles.has(key):
		var image := Image.create_empty(side,side,false,Image.FORMAT_RG8)
		image.fill(Color(float(key.y)/8.0,0.5,0.0))
		_tiles[key] = image
	return _tiles[key]

## FRAMES frames, in each `count` calls of `write` (frame, layer): each
## frame's time in the calls (usec) and its length (usec).
func _run(count: int, write: Callable) -> Dictionary:
	# Every picture a case writes exists before it is timed.
	for turn in range(8):
		_tile(TILE,turn)
		_tile(TILE*2,turn)
	for frame in range(SETTLE_FRAMES): await process_frame
	var calls := PackedFloat32Array()
	var frames := PackedFloat32Array()
	var last := Time.get_ticks_usec()
	for frame in range(FRAMES):
		var began := Time.get_ticks_usec()
		for layer in range(count): write.call(frame,layer*LAYER_STRIDE)
		calls.append(float(Time.get_ticks_usec()-began))
		await process_frame
		var now := Time.get_ticks_usec()
		frames.append(float(now-last))
		last = now
	return {"calls":calls,"frames":frames}

func _report(title: String, count: int, readings: Dictionary) -> void:
	var calls: PackedFloat32Array = readings.calls
	var frames: PackedFloat32Array = readings.frames
	print("%-5s %2d a frame: calls %.3f / %.3f ms (a call %.0f usec), frames %.2f / %.2f ms" % [title,count,_mean(calls)/1000.0,_longest(calls)/1000.0,
		_mean(calls)/count,_mean(frames)/1000.0,_longest(frames)/1000.0])

func _mean(values: PackedFloat32Array) -> float:
	var sum := 0.0
	for value: float in values: sum += value
	return sum/maxi(values.size(),1)

func _longest(values: PackedFloat32Array) -> float:
	var longest := 0.0
	for value: float in values: longest = maxf(longest,value)
	return longest
