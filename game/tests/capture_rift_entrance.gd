extends SceneTree
## Rift entrance stage (A4.8 cave mockups, not a test): the entrance to a
## cave is a rift of rift energy projected onto the terrain (user
## 2026-10-09). The stage is terrain built as cells and meshed by the real
## contour mesher and terrain presenter under the game's camera: a grass
## plain, terraces stepping up on the screen's left and a rock cliff on its
## right. Three rifts lie on it: on level ground, across the terrace steps
## and on the cliff's wall. Shots: the three looks of the mockup shader on
## level ground, the rift over the steps and on the wall, by night, and the
## whole stage at the game's default zoom.
## Usage: Godot --path game --script res://tests/capture_rift_entrance.gd
## Writes artifacts/cave-mockups/rift_<shot>.png (1280x800).

const PlayerScript := preload("res://scripts/gameplay/player.gd")
const RiftMock := preload("res://tests/rift_mock.gd")
const VIEWPORT := Vector2i(1280,800)
const CHUNKS := 3
const SEED := 1
## Left of the view (x < y): terraces by the cell diagonal x + y, [from this
## diagonal on, level (steps)], highest first.
const TERRACES := [[23,0],[21,1],[19,2],[17,4],[15,6],[13,8],[0,10]]
## Right of the view: a cliff of CLIFF_LEVEL steps behind diagonal CLIFF_DIAG.
const CLIFF_DIAG := 18
const CLIFF_LEVEL := 14
## The rifts (RiftMock): on level ground, over the steps, on the cliff.
const RIFTS := [
	{"origin":Vector3(31.0,0.0,31.0),"along":Vector3(-1.0,0.0,-0.8),"normal":Vector3.UP,"size":Vector2(2.3,0.75),"seed":0.31},
	{"origin":Vector3(13.5,0.0,25.5),"along":Vector3(-1.0,0.0,-1.0),"normal":Vector3.UP,"size":Vector2(3.2,0.7),"seed":0.62},
	{"origin":Vector3(23.3,1.85,13.3),"along":Vector3(0.2,1.0,-0.2),"normal":Vector3(1.0,0.0,1.0),"size":Vector2(1.55,0.55),"seed":0.87},
]
## Where the figure stands beside each rift (m).
const STANDS := [Vector3(33.4,0.0,30.4),Vector3(16.9,0.0,25.1),Vector3(26.6,0.0,13.4)]
## Shots: [name, rift, look, night (0..1), camera zoom]. Zoom 12.5 shows a
## terrain texel as 2x2 screen pixels.
const SHOTS := [
	["look_flat",0,RiftMock.LOOK_FLAT,0.0,12.5],["look_depth",0,RiftMock.LOOK_DEPTH,0.0,12.5],["look_broken",0,RiftMock.LOOK_BROKEN,0.0,12.5],
	["steps",1,RiftMock.LOOK_DEPTH,0.0,12.5],["wall",2,RiftMock.LOOK_DEPTH,0.0,12.5],["night",0,RiftMock.LOOK_DEPTH,1.0,12.5],
	["wide",0,RiftMock.LOOK_DEPTH,0.0,21.0],
]
## Variance (user 2026-10-09: form, colour and size by the rift's element
## and difficulty): [name, element, size factor, seed] of the level rift.
const VARIANTS := [["v_base_small","",0.7,0.12],["v_flame","flame",1.0,0.47],["v_frost","frost",1.0,0.93],
	["v_nature","nature",1.25,0.68],["v_earth","earth",1.25,0.21],["v_moon_large","moon",1.6,0.55]]
const SETTLE_FRAMES := 12

var app: Node

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.size = VIEWPORT
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.backdrop.hide()
	app.ui_layer.hide()
	var stage := Node3D.new()
	stage.name = "RiftStage"
	app.add_child(stage)
	_build(stage,_cells())
	var player: CharacterBody3D = PlayerScript.new()
	stage.add_child(player)
	player.set_physics_process(false)
	player.controls_enabled = false
	var lights := RiftMock.lights(stage,RIFTS)
	var chips := RiftMock.chips(stage,RIFTS[0])
	var directory := ProjectSettings.globalize_path("res://../artifacts/cave-mockups")
	DirAccess.make_dir_recursive_absolute(directory)
	for shot: Array in SHOTS:
		var rift: Dictionary = RIFTS[int(shot[1])]
		RiftMock.cover(stage,RiftMock.material(RIFTS,int(shot[2])))
		chips.visible = int(shot[2])==RiftMock.LOOK_BROKEN
		app.apply_atmosphere(float(shot[3]))
		RiftMock.set_night(lights,float(shot[3]))
		player.position = STANDS[int(shot[1])]
		app.focus = rift.origin
		app.place_camera()
		app.camera.size = float(shot[4])
		for i in range(SETTLE_FRAMES): await process_frame
		await RenderingServer.frame_post_draw
		var path := "%s/rift_%s.png" % [directory,str(shot[0])]
		root.get_texture().get_image().save_png(path)
		print("Captured ",path)
	chips.visible = false
	app.apply_atmosphere(0.0)
	player.position = STANDS[0]+Vector3(1.2,0.0,-1.2)
	app.focus = RIFTS[0].origin
	app.place_camera()
	app.camera.size = 12.5
	for variant: Array in VARIANTS:
		var rift: Dictionary = (RIFTS[0] as Dictionary).duplicate()
		rift.size = (rift.size as Vector2)*float(variant[2])
		rift.seed = float(variant[3])
		RiftMock.cover(stage,RiftMock.material([rift],RiftMock.LOOK_DEPTH,str(variant[1])))
		RiftMock.set_night(lights,0.0,str(variant[1]))
		for i in range(SETTLE_FRAMES): await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/rift_%s.png" % [directory,str(variant[0])])
		print("Captured variant ",variant[0])
	quit(0)

## The plain, the terraces on the left and the cliff on the right.
func _cells() -> Dictionary:
	var cells := {}
	var side := CHUNKS*8
	for y in range(side):
		for x in range(side):
			var level := 0
			var biome := "grass"
			if x>=y:
				if x+y<CLIFF_DIAG:
					level = CLIFF_LEVEL
					biome = "stone"
			else:
				for terrace: Array in TERRACES:
					if x+y>=int(terrace[0]):
						level = int(terrace[1])
						break
			cells[Vector2i(x,y)] = {"x":x,"y":y,"level":level,"kind":"ground","biome":biome}
	return cells

func _build(stage: Node3D, cells: Dictionary) -> void:
	var depths := PackedFloat32Array()
	depths.resize(81)
	for cy in range(CHUNKS):
		for cx in range(CHUNKS):
			var data := TerrainContourMesher.mesh(cells,cx*8,cy*8,SEED)
			var visual := MeshInstance3D.new()
			visual.mesh = TerrainPresenter.array_mesh(data,cells,depths,cx*8,cy*8)
			stage.add_child(visual)
