extends SceneTree
## The one texel reader's twins against the old strips (creature-architecture.md
## 13.2, package 7b; Codex's read 13.4.5: tested, not assumed equal). For real
## cells of every layered export (body and effects; the cells at the edges of
## their canvas and a spread of the others) a GPU pass computes, at every texel
## of the cell, what a creature shader takes from its frame: the opaque rows
## below it (the effects' ground depth, the expression its callers use) and the
## texel the fire's noise counts (dr_creature_heat_texel). Once as the strip
## drew it (the cell's quad, the strip's UV, the sampler), once through the
## reader (the whole canvas, the cell's uniforms, the frame's effect
## coordinates); the two must agree at every texel of the cell
## (tests/frame_twins_probe.gdshader). A source check: each creature shader
## that counts rows takes the reader's twin with the reader on.
## Usage: Godot --path game --script res://tests/test_frame_twins.gd
## A window (it renders), a short pixel check; exits 1 on a difference.

const PROBE := preload("res://tests/frame_twins_probe.gdshader")
## How far a scan looks down (the effects' column scan).
const SCAN := CreatureLookProfile.LAYERED_FX_SCAN
## Cells taken per export and channel: those at the canvas's edges, and a
## spread of the others (every SPREAD_STEP-th).
const EDGE_CELLS := 8
const SPREAD_CELLS := 8
const SPREAD_STEP := 97
## The creature shaders that count rows, and the expression they take them by.
const CALLERS := {"res://art/shaders/character/dr_creature_crack_glow.gdshader":"UV","res://art/shaders/character/dr_creature_crack_halo.gdshader":"UV",
	"res://art/shaders/character/dr_creature_fire.gdshaderinc":"uv"}
const TWIN_CALL := "frame_reader ? dr_frame_column_rows(frame_texture, %s, column_scan) : dr_column_rows(frame_texture, %s, texel_size, column_scan)"
const RENDER_FRAMES := 2

var checks := 0
var failures := 0
var _viewport: SubViewport
var _polygon: Polygon2D
var _material: ShaderMaterial
## Canvas size -> a blank texture of it (the reader's quad takes its UV from it).
var _blanks := {}

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	_sources()
	_viewport = SubViewport.new()
	_viewport.disable_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(_viewport)
	_polygon = Polygon2D.new()
	_material = ShaderMaterial.new()
	_material.shader = PROBE
	_polygon.material = _material
	_viewport.add_child(_polygon)
	var roots: Array[String] = []
	for id: String in AncientActor.VERSIONS: roots.append(AncientActor.data_root(id))
	for element: String in ElementalActor.VERSIONS: roots.append(ElementalActor.data_root(element))
	for library_root: String in roots:
		if not Creature.library_exists(library_root): continue
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(library_root+"library.json"))
		for channel: Dictionary in LookContract.channels_of(library_root,data):
			if str(channel.role)==LookContract.LAYER: continue
			var canvas := Vector2i(int(channel.canvas[0]),int(channel.canvas[1]))
			var cells := _cells(channel,canvas)
			var differing := 0
			for entry: Dictionary in cells: differing += await _compare(entry,canvas)
			check(not cells.is_empty() and differing==0,"%s %s: %d cells (the canvas's edges and a spread), %d texels differ between the strip and the reader" % [
				library_root,channel.name,cells.size(),differing])
			print("FRAME TWINS %s %s: %d cells, %d texels differ" % [library_root,channel.name,cells.size(),differing])
	print("FRAME TWINS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

## Every creature shader that counts rows takes the reader's twin with the
## reader on, the strip's scan with it off, and counts them no other way.
func _sources() -> void:
	for path: String in CALLERS:
		var code := FileAccess.get_file_as_string(path)
		var uv := str(CALLERS[path])
		var expression := TWIN_CALL % [uv,uv]
		check(code.contains(expression) and code.count("dr_column_rows(")==code.count(expression),"%s counts its rows by the reader's twin with the reader on" % path.get_file())

## The cells of `channel` the check takes: at the canvas's edges, and a spread.
static func _cells(channel: Dictionary, canvas: Vector2i) -> Array[Dictionary]:
	var edges: Array[Dictionary] = []
	var spread: Array[Dictionary] = []
	var seen := {}
	var index := 0
	for clip: String in channel.poses:
		for direction: String in channel.poses[clip]:
			for entry: Variant in channel.poses[clip][direction]:
				if LookContract.pose_kind(entry)!=LookContract.Pose.CELL: continue
				var cell: Array = entry[LookContract.CELL]
				var key := str(entry[LookContract.STRIP])+str(cell)
				if seen.has(key): continue
				seen[key] = true
				index += 1
				var at := Vector2i(int(cell[1]),int(cell[2]))
				var size := Vector2i(int(cell[3]),int(cell[4]))
				if (at.x==0 or at.y==0 or at.x+size.x==canvas.x or at.y+size.y==canvas.y) and edges.size()<EDGE_CELLS: edges.append(entry)
				elif index%SPREAD_STEP==0 and spread.size()<SPREAD_CELLS: spread.append(entry)
	return edges+spread

## The texels of a cell where the strip's pass and the reader's disagree.
func _compare(entry: Dictionary, canvas: Vector2i) -> int:
	var strip := load(str(entry[LookContract.STRIP])) as Texture2D
	if strip==null:
		check(false,"strip %s loads" % str(entry[LookContract.STRIP]))
		return 1
	var cell: Array = entry[LookContract.CELL]
	var x := int(cell[0])
	var at := Vector2i(int(cell[1]),int(cell[2]))
	var size := Vector2i(int(cell[3]),int(cell[4]))
	var origin := Vector2i(x-at.x,-at.y)
	_viewport.size = canvas
	# As the strip drew it: the cell's quad on the canvas, the strip's UV, the sampler.
	_polygon.texture = strip
	_polygon.polygon = _rect(Vector2(at),Vector2(size))
	_polygon.uv = _rect(Vector2(x,0),Vector2(size))
	_material.set_shader_parameter("frame_reader",false)
	_material.set_shader_parameter("frame_texture",strip)
	_material.set_shader_parameter("texel_size",Vector2.ONE/strip.get_size())
	_material.set_shader_parameter("column_scan",SCAN)
	var old := await _render()
	# Through the reader: the whole canvas, the cell's uniforms, the effect coordinates.
	_polygon.texture = _blank(canvas)
	_polygon.polygon = _rect(Vector2.ZERO,Vector2(canvas))
	_polygon.uv = _rect(Vector2.ZERO,Vector2(canvas))
	_material.set_shader_parameter("frame_reader",true)
	_material.set_shader_parameter("frame_canvas",Vector2(canvas))
	_material.set_shader_parameter("frame_page_origin",origin)
	_material.set_shader_parameter("frame_cell",Vector4i(at.x,at.y,size.x,size.y))
	_material.set_shader_parameter("effect_origin",origin)
	_material.set_shader_parameter("texel_size",Vector2.ONE/Vector2(canvas))
	var read := await _render()
	var differing := 0
	for row in range(size.y):
		for column in range(size.x):
			if old.get_pixel(at.x+column,at.y+row)!=read.get_pixel(at.x+column,at.y+row): differing += 1
	return differing

func _render() -> Image:
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	for i in range(RENDER_FRAMES): await RenderingServer.frame_post_draw
	return _viewport.get_texture().get_image()

func _blank(canvas: Vector2i) -> Texture2D:
	if not _blanks.has(canvas): _blanks[canvas] = ImageTexture.create_from_image(Image.create_empty(canvas.x,canvas.y,false,Image.FORMAT_RGBA8))
	return _blanks[canvas]

static func _rect(at: Vector2, size: Vector2) -> PackedVector2Array:
	return PackedVector2Array([at,at+Vector2(size.x,0.0),at+size,at+Vector2(0.0,size.y)])
