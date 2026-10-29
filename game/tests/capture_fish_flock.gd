extends SceneTree
## The fish flock's picture against the fish sprites' (fish-manager.md
## package 2; user 2026-10-29: the same picture, proven by captures). On
## SwimStage at noon, windowed: two sets of the same fish (kinds and forms
## that glow and that do not, a big one, shallow, deep past FishLook.LIMIT_M,
## cut at it, one in wading water with its back out), one drawn by FishFlock
## and one by their sprites (`FishFlock.enabled` off while they come). Their
## bodies are held still and the sprites' set takes the flock set's places,
## facings and poses; then each spot is drawn in one frame by three twins of
## the game's camera that see the same world: one sees the flock's set, one
## the sprites' set, one neither (render layers): the same water, the same
## time. Their glow lights are taken out (EffectLights chooses among them;
## they are the same nodes on both paths). Fails when a pixel of the flock's
## picture differs from the sprites', or when the fish show in fewer than
## MIN_FISH_PIXELS pixels against the picture without them (nothing would be
## compared). Writes artifacts/fish-flock/<spot>_flock.png, _sprites.png,
## _none.png and _diff.png. Run windowed with `--fixed-fps 30`. With
## `-- --old-shaders=<folder>` (the two passes' .gdshader files of an
## earlier commit, `git show <commit>:<path>`) a third set wears them and its
## picture is compared with the sprites' too (the shaders' rework keeps every
## creature's picture).

const STAGE_APP := "res://tests/fixtures/swim_stage_app.gd"
const WAIT_FRAMES := 4000
const WAIT_MSEC := 90000
const SIZE := Vector2i(1280,800)
const NOON := 720
const ZOOM := 4.0
## The lake's fish: kind, form ("": its first), offset from the lake's middle
## (m) and how deep its axis lies (m under the surface); the wader stands in
## the basin's shallowest step.
const SET := [["fish_trout","",Vector2(-1.2,-0.6),0.25],["fish_trout","spark",Vector2(-0.4,-0.6),0.6],
	["fish_cave_tetra","pearl",Vector2(0.4,-0.6),0.3],["fish_pike","",Vector2(1.2,-0.4),0.5],
	["fish_lantern","",Vector2(-1.0,0.5),1.0],["fish_wels","",Vector2(0.2,0.6),1.3],
	["fish_grayling","",Vector2(1.1,0.7),0.15]]
const WADE_KIND := "fish_carp"
const WADE_FROM := 0.6
## Ticks the fish swim before they are held, frames the cameras are given
## before the pictures are read, and the least pixels the fish must fill.
const SWIM_TICKS := 20
const DRAW_FRAMES := 4
const MIN_FISH_PIXELS := 200
## The render layers of the two sets (the world is on the first).
const FLOCK_LAYER := 2
const SPRITE_LAYER := 3
const OLD_LAYER := 4
const OLD_SWITCH := "--old-shaders="
const PASS_FILES := ["dr_creature_crack_glow.gdshader","dr_creature_crack_halo.gdshader"]

var app: Node
var directory := ""

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.size = SIZE
	directory = ProjectSettings.globalize_path("res://../artifacts/fish-flock")
	DirAccess.make_dir_recursive_absolute(directory)
	app = Node3D.new()
	app.set_script(load(STAGE_APP))
	root.add_child(app)
	await process_frame
	app.begin()
	var waited := Time.get_ticks_msec()
	for frame in range(WAIT_FRAMES):
		await process_frame
		if app.started or Time.get_ticks_msec()-waited>WAIT_MSEC: break
	if not FishFlock.enabled:
		print("FISH FLOCK CAPTURE: the switch keeps the sprites")
		quit(1)
		return
	app.session.world.state.minute = NOON
	app.zoom_target = ZOOM
	app.camera.size = ZOOM
	# The stage has no terrain authority, so the app gives it none of the
	# world's nodes: the flock comes here, as the app gives every world one.
	var flock := FishFlock.create()
	app.world_root.add_child(flock)
	var lake := SwimStage.lake_rect()
	var c := lake.get_center()
	app.player.global_position = Vector3(lake.position.x-1.0,0.0,c.y)
	var old_shaders := _old_shaders()
	var drawn: Array[Fish] = []
	var sprites: Array[Fish] = []
	var olds: Array[Fish] = []
	var basin := SwimStage.basin_rect()
	var wade := Vector3(basin.position.x+TerrainEdits.COLUMN_METRES*0.5,0.0,basin.position.y+WADE_FROM)
	var specs: Array = SET.duplicate()
	specs.append([WADE_KIND,"",wade,0.0])
	for spec: Array in specs:
		var at: Vector3 = spec[2] if spec[2] is Vector3 else Vector3(c.x+(spec[2] as Vector2).x,-float(spec[3]),c.y+(spec[2] as Vector2).y)
		drawn.append(_fish(str(spec[0]),str(spec[1]),at,true))
		sprites.append(_fish(str(spec[0]),str(spec[1]),at,false))
		if not old_shaders.is_empty(): olds.append(_fish(str(spec[0]),str(spec[1]),at,false))
	for tick in range(SWIM_TICKS): await physics_frame
	var flocked := drawn.filter(func(fish: Fish) -> bool: return fish.flock!=null).size()
	# Held still; the sprites' sets show what the flock's set shows.
	for index in range(drawn.size()):
		var one := drawn[index]
		one.set_physics_process(false)
		var others: Array[Fish] = [sprites[index]]
		if not olds.is_empty(): others.append(olds[index])
		for other: Fish in others:
			other.set_physics_process(false)
			other.global_position = one.global_position
			other.reset_physics_interpolation()
			other.turn_to(one.facing)
			other.visual.animation = one.visual.animation
			other.visual.frame = one.visual.frame
		var all: Array[Fish] = [one]
		all.append_array(others)
		for fish: Fish in all:
			if fish.look!=null and fish.look.light!=null:
				fish.look.light.queue_free()
				fish.look.light = null
		sprites[index].visual.layers = 1 << (SPRITE_LAYER-1)
		if not olds.is_empty():
			olds[index].visual.layers = 1 << (OLD_LAYER-1)
			_wear(olds[index],old_shaders)
	for herd: Node in flock.get_children():
		if herd is MultiMeshInstance3D: (herd as MultiMeshInstance3D).layers = 1 << (FLOCK_LAYER-1)
	var failed := flocked!=drawn.size()
	for spot: Array in [["lake",Vector3(c.x,0.0,c.y)],["wade",wade]]:
		failed = not await _compare(str(spot[0]),spot[1],not olds.is_empty()) or failed
	print("FISH FLOCK CAPTURE: %d of %d fish drawn by the flock (%d in it); pictures in %s" % [flocked,drawn.size(),flock.drawn(),directory])
	quit(1 if failed else 0)

## The pictures of `spot` (named `label`) in one frame; whether the flock's
## (and with `old` the old shaders' set's) equals the sprites' and the fish
## show.
func _compare(label: String, spot: Vector3, old: bool) -> bool:
	var flock_bit := 1 << (FLOCK_LAYER-1)
	var sprite_bit := 1 << (SPRITE_LAYER-1)
	var old_bit := 1 << (OLD_LAYER-1)
	var views: Array[SubViewport] = [_view(spot,sprite_bit|old_bit),_view(spot,flock_bit|old_bit),_view(spot,flock_bit|sprite_bit|old_bit)]
	if old: views.append(_view(spot,flock_bit|sprite_bit))
	for frame in range(DRAW_FRAMES): await process_frame
	await RenderingServer.frame_post_draw
	var pictures: Array[Image] = []
	for view: SubViewport in views: pictures.append(view.get_texture().get_image())
	for index in range(3): pictures[index].save_png(directory.path_join("%s_%s.png" % [label,["flock","sprites","none"][index]]))
	var differing := _differing(pictures[0],pictures[1],directory.path_join("%s_diff.png" % label))
	var fish := _differing(pictures[0],pictures[2],"")
	var old_differing := _differing(pictures[3],pictures[1],directory.path_join("%s_old_diff.png" % label)) if old else 0
	for view: SubViewport in views: view.queue_free()
	print("FISH FLOCK CAPTURE: %s: the fish fill %d pixels; %d pixels of the flock's picture differ from the sprites'%s" % [label,fish,differing,("; %d of the old shaders' picture" % old_differing) if old else ""])
	return differing==0 and old_differing==0 and fish>=MIN_FISH_PIXELS

## How many pixels of `a` and `b` differ; with a path, a picture of them
## (magenta) over `a` darkened.
func _differing(a: Image, b: Image, path: String) -> int:
	var diff := Image.create_empty(SIZE.x,SIZE.y,false,Image.FORMAT_RGB8) if not path.is_empty() else null
	var count := 0
	for y in range(SIZE.y):
		for x in range(SIZE.x):
			var one := a.get_pixel(x,y)
			var same := one.is_equal_approx(b.get_pixel(x,y)) and one==b.get_pixel(x,y)
			if not same: count += 1
			if diff!=null: diff.set_pixel(x,y,one.darkened(0.6) if same else Color(1.0,0.0,1.0))
	if diff!=null: diff.save_png(path)
	return count

## The passes' shaders of an earlier commit (OLD_SWITCH's folder; none
## without it): the file name -> its Shader.
func _old_shaders() -> Dictionary:
	var shaders := {}
	for argument: String in OS.get_cmdline_user_args():
		if not argument.begins_with(OLD_SWITCH): continue
		for file: String in PASS_FILES:
			var shader := Shader.new()
			shader.code = FileAccess.get_file_as_string(argument.trim_prefix(OLD_SWITCH).path_join(file))
			shaders[file] = shader
	return shaders

## `fish`'s passes wear the old shaders of the same files (their values kept).
func _wear(fish: Fish, shaders: Dictionary) -> void:
	for pass_material: ShaderMaterial in fish.creature_look.passes:
		var file := pass_material.shader.resource_path.get_file()
		if shaders.has(file): pass_material.shader = shaders[file]

## A fish of `kind` and `form` at `at`, held at its depth, drawn by the flock
## or by its sprite.
func _fish(kind: String, form: String, at: Vector3, by_flock: bool) -> Fish:
	FishFlock.enabled = by_flock
	var fish := Fish.new()
	fish.name = "FlockFish" if by_flock else "SpriteFish"
	fish.configure(kind,form,app.player)
	fish.position = at
	fish.wanted_height = at.y
	app.world_root.add_child(fish)
	FishFlock.enabled = true
	return fish

## A twin of the game's camera moved onto `spot`, in a viewport of the same
## world, that does not see `hidden` (render layers).
func _view(spot: Vector3, hidden: int) -> SubViewport:
	var game: Camera3D = app.camera
	var view := SubViewport.new()
	view.size = SIZE
	view.world_3d = root.find_world_3d()
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var twin := game.duplicate() as Camera3D
	view.add_child(twin)
	twin.global_transform = game.global_transform.translated(spot-app.focus)
	twin.size = game.size
	twin.cull_mask = game.cull_mask & ~hidden
	twin.current = true
	return view
