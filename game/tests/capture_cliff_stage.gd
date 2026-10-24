extends SceneTree
## Cliff stage (A4.7 review tool, not a test): synthetic terrain with natural
## cliffs of several heights, round so every wall orientation shows, meshed
## by the real contour mesher and terrain presenter under the game's camera,
## sun and atmosphere (the App scene without a world: seconds per run), with
## the player at the foot for scale.
##   lowland   a 2.5 m grass mesa
##   low       a 1 m grass edge (walk-up rock)
##   mountain  a 6 m stone tier under a 12 m snow tier
##   desert    a 2.5 m desert mesa on sand
##   lake      a shallow lake on the grass (flooding)
## Digging (2026-09-29): `--dig` applies the DIGS strokes through the real
## TerrainEditAuthority (lasso "set" intents: cut, or fill with earth; soft or
## hard) on the stage's natural field, so pits, notches, raised ground and
## flooded trenches beside the rock walls mesh as in the game. `--verify`
## re-meshes every cell the strokes reach one by one on top of the unedited
## pieces (the game's per-cell rebuild) and reports every cell whose geometry
## differs from a full build. `--collision` overlays the step (yellow) and
## railed wall (red) collision faces.
## `--ash` (2026-10-04) turns the whole stage into ash fields (the basalt rock set).
## Usage: Godot --path game --script res://tests/capture_cliff_stage.gd -- [shot,shot,...] [--tag=<name>] [--night] [--dig] [--verify] [--collision] [--ash]
## Writes artifacts/cliff-stage/<tag>_<shot>.png (1280x800).

const PlayerScript := preload("res://scripts/gameplay/player.gd")
const VIEWPORT := Vector2i(1280,800)
## Stage size in chunks of 8 x 8 cells (2 m); features keep clear of its rim.
const CHUNKS := 3
const SEED := 1
## Features: centre (m), radius (m), level (0.25 m steps), biome, optional
## kind; later ones win. Ground: level 0, grass.
const FEATURES := [
	{"centre":Vector2(14,12),"radius":9.0,"level":0,"biome":"desert"},
	{"centre":Vector2(14,12),"radius":5.0,"level":10,"biome":"desert"},
	{"centre":Vector2(12,32),"radius":7.0,"level":10,"biome":"grass"},
	{"centre":Vector2(32,16),"radius":9.0,"level":24,"biome":"stone"},
	{"centre":Vector2(33,14),"radius":5.0,"level":48,"biome":"snow"},
	{"centre":Vector2(31,37),"radius":5.0,"level":4,"biome":"grass"},
	{"centre":Vector2(42,31),"radius":3.5,"level":0,"biome":"water","kind":"water_shallow"},
]
## Shots: camera focus (feature index), zoom; the player stands STAND_OFF
## metres out on the camera side of that feature's wall, turned by
## `player` degrees around the feature (dig shots keep the pits clear).
const SHOTS := {"lowland":{"feature":2,"zoom":21.0},"low":{"feature":5,"zoom":21.0},"mountain":{"feature":3,"zoom":24.0},
	"desert":{"feature":1,"zoom":21.0},
	"dig_lowland":{"feature":2,"zoom":14.0,"player":75.0},"dig_mountain":{"feature":3,"zoom":16.0,"player":70.0},
	"dig_low":{"feature":5,"zoom":12.0,"player":-70.0},"dig_lake":{"feature":6,"zoom":12.0,"player":-120.0}}
const DIG_SHOTS := ["dig_lowland","dig_mountain","dig_low","dig_lake"]
## Dig strokes: a strip through a feature's wall, `angle` degrees around the
## feature from the camera side, from `from` to `to` metres off its radius
## (negative: inside), `width` metres wide; every column inside is cut down
## or filled up (earth) to `level`.
##   pit     a hole at the lowland cliff's foot, into the wall's line
##   notch   a passage cut into the lowland cliff at its foot level
##   raise   ground raised against the lowland cliff (0.5 m below its top)
##   rim     a trench from the lowland top through the rim, 1 m deep
##   cut     a pit cut into the mountain's 6 m face, 1 m below its foot
##   step    a 0.5 m pit across the 1 m edge
##   trench  a trench from the lake out to dry ground (floods)
const DIGS := [
	{"name":"pit","feature":2,"angle":-8.0,"from":-0.2,"to":1.6,"width":2.5,"level":-4,"fit":"cut","style":"hard"},
	{"name":"notch","feature":2,"angle":-45.0,"from":-2.0,"to":1.0,"width":1.5,"level":0,"fit":"cut","style":"soft"},
	{"name":"raise","feature":2,"angle":28.0,"from":0.0,"to":1.5,"width":2.0,"level":8,"fit":"fill","style":"hard"},
	{"name":"rim","feature":2,"angle":55.0,"from":-2.5,"to":0.6,"width":1.0,"level":6,"fit":"cut","style":"soft"},
	{"name":"cut","feature":3,"angle":10.0,"from":-2.0,"to":1.5,"width":2.0,"level":-4,"fit":"cut","style":"hard"},
	{"name":"step","feature":5,"angle":0.0,"from":-1.0,"to":1.0,"width":1.5,"level":-2,"fit":"cut","style":"soft"},
	{"name":"trench","feature":6,"angle":90.0,"from":-1.0,"to":4.0,"width":1.0,"level":-4,"fit":"cut","style":"soft"},
]
const DIG_MATERIAL := "earth"
const STAND_OFF := 1.2
const SETTLE_FRAMES := 12
const DAY := 0.0
const NIGHT := 1.0
## Collision overlay colours (steps, railed walls).
const STEP_COLOUR := Color(1.0,0.85,0.1,0.35)
const WALL_COLOUR := Color(1.0,0.15,0.1,0.35)
## Vertex positions closer than this count as equal (--verify).
const MATCH := 0.0001

## The stage's natural field: the authority's view of the untouched stage.
class StageField extends TerrainNaturalField:
	var stage_cells := {}

	func setup(source: Dictionary) -> void:
		stage_cells = source
		_mesher = TerrainContourMesher.create(source,SEED)

	func column(at: Vector2i) -> Vector2i:
		return _mesher.fields.natural_column(at)

	func biome(at: Vector2i) -> String:
		return str(stage_cells.get(Vector2i(floori(at.x/4.0),floori(at.y/4.0)),{}).get("biome","grass"))

var app: Node
var player: CharacterBody3D
var _feet := Vector3.ZERO
## --ash: every land feature and the ground lie in the ash fields (the basalt rock set).
var _ash := false

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var shots: Array = SHOTS.keys()
	var tag := "cliffs"
	var night := DAY
	var dig := false
	var verify := false
	var collision := false
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--tag="): tag = argument.trim_prefix("--tag=")
		elif argument=="--night": night = NIGHT
		elif argument=="--dig": dig = true
		elif argument=="--verify": verify = true
		elif argument=="--collision": collision = true
		elif argument=="--ash": _ash = true
		elif not argument.begins_with("--"): shots = Array(argument.split(","))
	if not dig: shots = shots.filter(func(name: String) -> bool: return name not in DIG_SHOTS)
	root.size = VIEWPORT
	# A background window stops drawing on macOS: keep this one on top.
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.backdrop.hide()
	app.ui_layer.hide()
	var stage := Node3D.new()
	stage.name = "CliffStage"
	app.add_child(stage)
	var cells := _cells()
	var edits := TerrainEdits.new()
	var changed: Array = _apply_digs(cells,edits) if dig else []
	var started := Time.get_ticks_msec()
	var built := _build_terrain(stage,cells,edits,collision)
	print("Cliff stage meshed in %d ms" % (Time.get_ticks_msec()-started))
	# The foot shadow's heights (a world keeps them itself, TerrainEdgeHeights).
	var levels := {}
	for coord: Vector2i in built:
		levels[coord] = TerrainEdgeHeights.levels_of(built[coord].pieces,PackedVector3Array(),Vector2(coord)*ChunkRuntimeCoordinator.CHUNK_METRES)
	TerrainEdgeHeights.show(self,levels)
	if verify: _verify(cells,edits,changed,built)
	player = PlayerScript.new()
	stage.add_child(player)
	player.set_physics_process(false)
	player.controls_enabled = false
	app.apply_atmosphere(night)
	player.glow.set_night_factor(night)
	var directory := ProjectSettings.globalize_path("res://../artifacts/cliff-stage")
	DirAccess.make_dir_recursive_absolute(directory)
	for name: String in shots:
		if not SHOTS.has(name): continue
		var shot: Dictionary = SHOTS[name]
		var feature: Dictionary = FEATURES[int(shot.feature)]
		var centre := Vector3(feature.centre.x,0.0,feature.centre.y)
		var toward := CardinalFacing.screen_to_world(Vector2.DOWN)
		var side := toward.rotated(Vector3.UP,deg_to_rad(float(shot.get("player",0.0))))
		player.position = centre+side*(float(feature.radius)+STAND_OFF)
		app.focus = centre+toward*float(feature.radius)*0.5
		app.place_camera()
		app.camera.size = float(shot.zoom)
		for i in range(SETTLE_FRAMES): await process_frame
		await RenderingServer.frame_post_draw
		var path := "%s/%s_%s.png" % [directory,tag,name]
		root.get_texture().get_image().save_png(path)
		print("Captured ",path)
	quit(0)

## Cells of the whole stage (every chunk sees all of them, so the seams agree
## as in the game).
func _cells() -> Dictionary:
	var cells := {}
	var side := CHUNKS*8
	for y in range(side):
		for x in range(side):
			var centre := (Vector2(x,y)+Vector2(0.5,0.5))*TerrainPresenter.CELL_METRES
			var cell := {"level":0,"kind":"ground","biome":"ash" if _ash else "grass"}
			for feature: Dictionary in FEATURES:
				if centre.distance_to(feature.centre)<float(feature.radius):
					cell.level = int(feature.level)
					cell.biome = "ash" if _ash and not feature.has("kind") else str(feature.biome)
					cell.kind = str(feature.get("kind","ground"))
			cells[Vector2i(x,y)] = cell
	return cells

## Applies DIGS through the real authority; returns every changed column.
func _apply_digs(cells: Dictionary, edits: TerrainEdits) -> Array:
	var field := StageField.new()
	field.setup(cells)
	var authority := TerrainEditAuthority.create(edits,field)
	authority.actor_position = func(_actor: String) -> Variant: return _feet
	var changed := []
	for index in range(DIGS.size()):
		var stroke: Dictionary = DIGS[index]
		var targets := _stroke_targets(stroke)
		if targets.is_empty(): continue
		var middle: Array = targets[targets.size()/2]
		_feet = Vector3((float(middle[0])+0.5)*TerrainEdits.COLUMN_METRES,0.0,(float(middle[1])+0.5)*TerrainEdits.COLUMN_METRES)
		var intent := {"intent_id":"stage-%d" % index,"actor":"stage","op":"set","center":[middle[0],middle[1]],"size":1,
			"style":stroke.style,"base_revision":edits.revision,"targets":targets,"fit":stroke.fit}
		if stroke.fit!="cut": intent["material"] = DIG_MATERIAL
		var result := authority.submit(intent)
		print("Dig %s: %s, %d columns" % [stroke.name,"ok" if result.ok else str(result.reason),(result.changed as Array).size()])
		changed.append_array(result.changed)
	return changed

## Columns [x, z, level] of one stroke's strip.
func _stroke_targets(stroke: Dictionary) -> Array:
	var feature: Dictionary = FEATURES[int(stroke.feature)]
	var toward := CardinalFacing.screen_to_world(Vector2.DOWN).rotated(Vector3.UP,deg_to_rad(float(stroke.angle)))
	var axis := Vector2(toward.x,toward.z)
	var across := Vector2(-axis.y,axis.x)
	var radius := float(feature.radius)
	var reach := radius+float(stroke.to)+float(stroke.width)
	var low := TerrainEdits.column_at(feature.centre.x-reach,feature.centre.y-reach)
	var high := TerrainEdits.column_at(feature.centre.x+reach,feature.centre.y+reach)
	var targets := []
	for z in range(low.y,high.y+1):
		for x in range(low.x,high.x+1):
			var offset := (Vector2(x,z)+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES-(feature.centre as Vector2)
			var along := offset.dot(axis)-radius
			if along<float(stroke.from) or along>float(stroke.to) or absf(offset.dot(across))>float(stroke.width)*0.5: continue
			targets.append([x,z,int(stroke.level)])
	return targets

## One mesh (and optionally the collision overlay) per chunk; returns the
## mesher output per chunk.
func _build_terrain(stage: Node3D, cells: Dictionary, edits: TerrainEdits, collision: bool) -> Dictionary:
	var depths := PackedFloat32Array()
	depths.resize(81)
	var built := {}
	for cy in range(CHUNKS):
		for cx in range(CHUNKS):
			var window := edits.window(Vector2i(cx,cy),ChunkRuntimeCoordinator.EDIT_MARGIN)
			var data := TerrainContourMesher.mesh(cells,cx*8,cy*8,SEED,window)
			built[Vector2i(cx,cy)] = data
			var visual := MeshInstance3D.new()
			visual.name = "Chunk_%d_%d" % [cx,cy]
			visual.mesh = TerrainPresenter.array_mesh(data,cells,depths,cx*8,cy*8)
			stage.add_child(visual)
			if collision:
				stage.add_child(_overlay(data.steps,STEP_COLOUR))
				stage.add_child(_overlay(data.walls,WALL_COLOUR))
				for rails: PackedVector3Array in data.rails: stage.add_child(_overlay(rails,WALL_COLOUR))
	return built

func _overlay(faces: PackedVector3Array, colour: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	if faces.is_empty(): return instance
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = colour
	mesh.surface_set_material(0,material)
	instance.mesh = mesh
	return instance

## The game's edit path: per chunk, the unedited pieces with every cell the
## changed columns reach re-meshed alone (ChunkRuntimeCoordinator.rebuild_cell),
## compared with the full build.
func _verify(cells: Dictionary, edits: TerrainEdits, changed: Array, built: Dictionary) -> void:
	var reach := TerrainContourMesher.reach_cells(changed)
	var differing := []
	var checked := 0
	for chunk: Vector2i in built:
		var natural: Dictionary = TerrainContourMesher.mesh(cells,chunk.x*8,chunk.y*8,SEED).pieces
		var window := edits.window(chunk,ChunkRuntimeCoordinator.EDIT_MARGIN)
		var full: Dictionary = built[chunk].pieces
		for at: Vector2i in full:
			var piece: Dictionary = natural[at]
			if reach.has(at):
				piece = TerrainContourMesher.mesh(cells,chunk.x*8,chunk.y*8,SEED,window,[at]).pieces[at]
				checked += 1
			if not _same_piece(piece,full[at]): differing.append(at)
	print("Verify: %d cells re-meshed alone, %d differ from the full build %s" % [checked,differing.size(),str(differing)])

static func _same_piece(a: Dictionary, b: Dictionary) -> bool:
	for faces: String in ["floor","steps","walls"]:
		if not _same_points(a[faces],b[faces]): return false
	for held in range(CliffRails.SETS):
		if not _same_points(a.rails[held],b.rails[held]): return false
	if a.surfaces.keys().size()!=b.surfaces.keys().size(): return false
	for key: String in a.surfaces:
		if not b.surfaces.has(key) or not _same_points(a.surfaces[key].vertices,b.surfaces[key].vertices): return false
	return true

static func _same_points(a: PackedVector3Array, b: PackedVector3Array) -> bool:
	if a.size()!=b.size(): return false
	for i in range(a.size()):
		if a[i].distance_to(b[i])>MATCH: return false
	return true
