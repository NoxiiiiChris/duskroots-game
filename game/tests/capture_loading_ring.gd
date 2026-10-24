extends SceneTree
## Review stills of the loading ring and the planet's look layers (user
## 2026-10-24), in a window (run only with the user's release), without
## loading a world:
##     Godot --path game --script res://tests/capture_loading_ring.gd
## Two planets (open sea, rivers) in their rings on the space backdrop at the
## loading screen's scale: waiting (the glint circles), then the load at a
## few shares. Writes artifacts/loading-ring/ring_<step>.png.

const SIZE := Vector2i(1280,720)
const PIXEL_SCALE := 3
const SETTLE_FRAMES := 30
## The ring eases toward each share over this many frames before a still.
const EASE_FRAMES := 90
const SHARES: Array[float] = [0.0,0.3,0.62,0.9]
const DIRECTORY := "res://../artifacts/loading-ring"
const SEA_SEED := "1003"
const RIVER_SEED := "1001"

var orbits: Array[MedallionOrbit] = []

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	# One screen pixel per canvas unit, so the stills show the real pixel grid.
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	DisplayServer.window_set_size(SIZE)
	root.size = SIZE
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIRECTORY))
	root.add_child(SpaceBackdrop.new())
	var layer := CanvasLayer.new()
	layer.layer = SpaceBackdrop.LAYER+1
	root.add_child(layer)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	layer.add_child(row)
	for seed_text: String in [_seed_of("land_masses"),_seed_of("rivers")]:
		var orbit := MedallionOrbit.new()
		orbit.pixel_scale = PIXEL_SCALE
		orbit.speed = LoadingScreen.ORBIT_SPEED
		var weights := PackedFloat32Array()
		for id: String in LoadJob.PHASES: weights.append(float(LoadJob.WEIGHTS[id]))
		orbit.set_phases(weights)
		row.add_child(orbit)
		var preview := PlanetPreview.new()
		orbit.hold(preview)
		preview.show_world(WorldDescriptor.create("Ring",seed_text))
		orbits.append(orbit)
	await _shot("waiting",SETTLE_FRAMES)
	for share: float in SHARES:
		if share<=0.0: continue
		for orbit: MedallionOrbit in orbits: orbit.set_progress(share)
		await _shot("load_%02d" % roundi(share*100.0),EASE_FRAMES)
	quit(0)

## The first test seed whose planet is of `type`.
func _seed_of(type: String) -> String:
	for index: int in 64:
		var seed_text := str(1000+index)
		if PlanetPreview.parameters_for(WorldDescriptor.create("Ring",seed_text)).type==type: return seed_text
	return SEA_SEED if type=="land_masses" else RIVER_SEED

func _shot(step: String, frames: int) -> void:
	for _frame: int in frames: await process_frame
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path("%s/ring_%s.png" % [DIRECTORY,step])
	var error := root.get_texture().get_image().save_png(path)
	print("capture ",path," ",error_string(error))
