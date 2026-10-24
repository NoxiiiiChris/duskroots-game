extends "res://tests/capture_beast_look.gd"
## The old look against CreatureLook for the Ancients (creature-architecture.md
## 13.2, package 7a; the window A/B gate of every kind the look part takes
## over). Each Ancient in its scenes (its stance, coming out of the torn
## soil, a blow, a roar in a crystal pulse, going under, hidden with only its
## chest light pulsing through the soil, without glow, an empty effects pose,
## an empty body pose: the figure under the soil),
## each in a ground set of its own, on the prop stage (the game's camera, sun
## and atmosphere), drawn in one process with the clocks stopped: first with
## the old look, then with AncientFigure (a CreatureLook a channel), then with
## the old look again, by day and by night, at the fitting scale, the game's
## zoom and one screen pixel a sprite texel.
## The old look is AncientLook as it drew the Ancients before package 7
## (frozen in tests/look_ab/ancient_old, its own library store); the new look
## is shown from the one library store with its ground set's unit held. Both
## are bare looks at one place (the actor's lift, feet and light timing are
## the golden trace's, tests/trace_ancients.gd). The one change of 7a (the
## user, 2026-10-23): at an empty body pose the old sun twin kept casting the
## last frame it showed, the new one casts nothing (test_ancient_ground); that
## scene is compared with the old twin's casting off, everything else as is.
## Usage: Godot --path game --script res://tests/capture_ancient_look.gd
## Writes artifacts/ancient-look/<group>_<framing>_<light>_<pass>.png and a
## difference picture where two passes differ. Exits 1 when the old look and
## CreatureLook differ in any shot, the old look differs from itself, a shot
## does not show its whole group, or a scene could not be made.
## Windowed, on the user's word, with the coord lock `measuring`.

const OldLook := preload("res://tests/look_ab/ancient_old/ancient_look.gd")
const ANCIENTS: Array[String] = ["sylvaroth","gaiathyr"]
## The scenes: clip, pose (from the clip's end where negative; EMPTY_FX: its
## first pose with an empty effects cell in that facing; LAST_BODY: its last
## pose with a body cell; EMPTY_BODY: its first without one, else any clip's
## in that facing), facing, the ground set worn, shown, glow, a crystal pulse
## (0..1) and whether the old twin's stale casting is off (`old_twin_off`).
const EMPTY_FX := 1000
const LAST_BODY := 1001
const EMPTY_BODY := 1002
const SCENES := [
	{"clip":"stance","pose":0,"facing":"south","ground":"grass","shown":true,"glow":1.0,"pulse":0.0},
	{"clip":"emerge","pose":-3,"facing":"south-east","ground":"stone","shown":true,"glow":1.0,"pulse":0.6},
	{"clip":"attack_primordial","pose":-2,"facing":"west","ground":"snow","shown":true,"glow":1.3,"pulse":0.0},
	{"clip":"roar","pose":3,"facing":"north-west","ground":"desert","shown":true,"glow":1.0,"pulse":1.0},
	{"clip":"submerge","pose":LAST_BODY,"facing":"east","ground":"swamp","shown":true,"glow":0.8,"pulse":0.0},
	{"clip":"stance","pose":0,"facing":"south","ground":"grass","shown":false,"glow":1.0,"pulse":1.0},
	{"clip":"calm","pose":2,"facing":"north","ground":"stone","shown":true,"glow":0.0,"pulse":0.0},
	{"clip":"emerge","pose":EMPTY_FX,"facing":"south-west","ground":"grass","shown":true,"glow":1.0,"pulse":0.0},
	{"clip":"submerge","pose":EMPTY_BODY,"facing":"east","ground":"swamp","shown":true,"glow":0.8,"pulse":0.0,"old_twin_off":true},
]
const PLAYER_SIDE_M := 6.0
const LAYERED_SCHEMA := 3

## Group -> [the new nodes, the old nodes].
var _sides := {}

func run() -> void:
	root.size = VIEWPORT
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.backdrop.hide()
	app.ui_layer.hide()
	stage = Node3D.new()
	stage.name = "PropStage"
	app.add_child(stage)
	_add_player(0)
	(players[0].node as Node3D).position = -right*PLAYER_SIDE_M
	directory = ProjectSettings.globalize_path("res://../artifacts/ancient-look")
	DirAccess.make_dir_recursive_absolute(directory)
	# One screen pixel a sprite texel: the Ancients' pixel size.
	var texel: float = JSON.parse_string(FileAccess.get_file_as_string(AncientActor.data_root(ANCIENTS[0])+"library.json")).pixel_size
	var framings := {"fit":0.0,"game":float(app.camera.size),"texel":VIEWPORT.y*texel}
	for i in range(SETTLE_FRAMES): await process_frame
	# The clocks stand from here on: the shaders' TIME and every node's delta.
	Engine.time_scale = 0.0
	var shots := {}
	var groups: Array[String] = []
	for id: String in ANCIENTS:
		for index in range(SCENES.size()): groups.append("%s_%d" % [id,index])
	for group: String in groups:
		if not _scene(group): continue
		if floor_node==null: _add_floor()
		for i in range(4): await process_frame
		for index in range(PASSES.size()):
			var pass_name: String = PASSES[index][0]
			_show_side(group,bool(PASSES[index][1]))
			for i in range(3): await process_frame
			for framing: String in framings:
				forced_size = float(framings[framing])
				clipped = false
				_frame_camera()
				for night: float in [DAY,NIGHT]:
					_atmosphere(night)
					var key := "%s_%s_%s" % [group,framing,"night" if night>0.5 else "day"]
					# A shot that does not show its whole group proves nothing: the gate fails.
					if clipped and index==0: differing.append(key+" (clipped)")
					var image := await _frame_image()
					image.save_png("%s/%s_%s.png" % [directory,key,pass_name])
					if not shots.has(key): shots[key] = {}
					if index==0: _compared[group] = int(_compared.get(group,0))+1
					shots[key][pass_name] = image
		for side: Array in _sides[group]:
			for node: Node in side: node.queue_free()
		items.clear()
		for i in range(4): await process_frame
	for key: String in shots: _compare(key,shots[key])
	# A scene that showed nothing proves nothing (a library that did not load).
	for group: String in groups:
		if int(_compared.get(group,0))==0: differing.append(group+" (no shot)")
	Engine.time_scale = 1.0
	print("ANCIENT_LOOK_AB %s" % ("PASS" if differing.is_empty() else "FAIL: "+", ".join(differing)))
	quit(0 if differing.is_empty() else 1)

## Shows the old side (`old`) or the new one of `group`, the other hidden.
func _show_side(group: String, old: bool) -> void:
	for node: Node3D in _sides[group][0]: node.visible = not old
	for node: Node3D in _sides[group][1]: node.visible = old

## One scene on the stage, both looks at the same place, held still. False
## (noted for the gate) when a side cannot be made.
func _scene(group: String) -> bool:
	var id := group.get_slice("_",0)
	var scene: Dictionary = SCENES[int(group.get_slice("_",1))]
	var data_root := AncientActor.data_root(id)
	var library := Creature.library_of(data_root)
	if not LookContract.loaded(library):
		differing.append(group+" (no library)")
		return false
	var data: Dictionary = library.data
	var clip := str(scene.clip)
	var facing := str(scene.facing)
	var ground := str(scene.ground)
	var found := _pose(data,clip,facing,ground,int(scene.pose))
	if found.is_empty():
		differing.append(group+" (no such pose)")
		return false
	clip = str(found[0])
	var pose := int(found[1])
	# The new look: its ground set's unit held, then worn from this present.
	if ground!=str(data.fx.default_ground): Creature.library_of(LookContract.set_key(data_root,ground))
	var figure := AncientFigure.new()
	figure.root = data_root
	stage.add_child(figure)
	if not figure.configure(library):
		differing.append(group+" (not made)")
		figure.queue_free()
		return false
	figure.wear_ground(ground)
	figure.present(clip,facing,pose,bool(scene.shown),float(scene.glow),float(scene.pulse))
	# The old look on its own library build of its strips (since package 7c in
	# the source version the export names), its set built where it is worn.
	var old := OldLook.new()
	stage.add_child(old)
	var strips := LookContract.strips_of(data_root,data)
	old.configure(strips,OldLook.library(strips,LAYERED_SCHEMA))
	old._fx_frames(ground)
	old.wear_ground(ground)
	old.present(clip,facing,pose,bool(scene.shown),float(scene.glow),float(scene.pulse))
	if bool(scene.get("old_twin_off",false)):
		# Its stale casting off: the twin stops following its sprite and is
		# hidden (cast_shadow OFF would draw a shadows-only twin visibly).
		for child: Node in old.get_children():
			if child is SpriteSunShadow:
				child.set_process(false)
				(child as SpriteSunShadow).visible = false
	if figure.ground_set!=ground or str(old.ground_set)!=ground:
		differing.append(group+" (ground %s, old %s)" % [figure.ground_set,str(old.ground_set)])
	_sides[group] = [[figure] as Array[Node3D],[old] as Array[Node3D]]
	# Framed by what its pose draws round its pivot (its body's and its
	# effects' cells, texels; the soil and roots reach wide and low).
	var bounds := _bounds(data,clip,facing,pose,ground)
	var upright := float(data.pixel_size)*CardinalFacing.UPRIGHT_SCALE.y*cos_e
	items.clear()
	items.append({"name":group,"kind":"creature","node":figure,"shadow":null,"model_m":-1.0,"width_m":2.0*maxf(-bounds.position.x,bounds.end.x)*float(data.pixel_size),
		"screen_m":maxf(0.0,-bounds.position.y)*upright,"below_m":maxf(0.0,bounds.end.y)*upright,"true_m":1.0,"elevation":0.0})
	return true

## What a pose draws round the pivot (texels: left and up negative), its
## body's and its effects' cells, a texel of halo round them; a pose that
## draws nothing (hidden under the soil) its stance's.
static func _bounds(data: Dictionary, clip: String, facing: String, pose: int, ground: String) -> Rect2:
	var pivot := Vector2(float(data.pivot[0]),float(data.pivot[1]))
	var cells: Array = [[data.body.get(clip,{}).get(facing,[]),pivot]]
	var sets: Dictionary = data.fx.clips.get(clip,{}).get("frames",{})
	if not sets.is_empty():
		var fx_pivot := pivot+Vector2(float(data.fx.offset[0]),float(data.fx.offset[1]))
		cells.append([sets.get(ground,sets.get(str(sets.keys()[0]),{})).get(facing,[]),fx_pivot])
	var bounds := Rect2()
	var found := false
	for pair: Array in cells:
		var row: Array = pair[0]
		if pose>=row.size() or row[pose]==null: continue
		var cell: Array = row[pose]
		var rect := Rect2(float(cell[1])-pair[1].x,float(cell[2])-pair[1].y,float(cell[3]),float(cell[4])).grow(1.0)
		bounds = rect if not found else bounds.merge(rect)
		found = true
	if not found and clip!=str(data.runtime.rest_clip): return _bounds(data,str(data.runtime.rest_clip),facing,0,ground)
	return bounds

## The clip and pose a scene names ([clip, pose]; []: none).
static func _pose(data: Dictionary, clip: String, facing: String, ground: String, wanted: int) -> Array:
	var count: int = (data.timing_ms.get(clip,[]) as Array).size()
	if count==0: return []
	var body: Array = data.body.get(clip,{}).get(facing,[])
	match wanted:
		EMPTY_FX:
			var sets: Dictionary = data.fx.clips.get(clip,{}).get("frames",{})
			var cells: Array = sets.get(ground,sets.get(str(sets.keys()[0]) if not sets.is_empty() else "",{})).get(facing,[])
			for index in range(cells.size()):
				if cells[index]==null: return [clip,index]
			return []
		LAST_BODY:
			for index in range(body.size()-1,-1,-1):
				if body[index]!=null: return [clip,index]
			return []
		EMPTY_BODY:
			for index in range(body.size()):
				if body[index]==null: return [clip,index]
			for other: String in data.body:
				var row: Array = data.body[other].get(facing,[])
				for index in range(row.size()):
					if row[index]==null: return [other,index]
			return []
	return [clip,posmod(wanted,count)]
