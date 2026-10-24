extends "res://tests/capture_beast_look.gd"
## The old look against CreatureLook for the Elementals (creature-architecture.md
## section 10, package 6; the window A/B gate of every kind the look part takes
## over). Each element in four scenes (the body at rest, in a second phase's
## slam with its effects, dying, putting itself together from an empty
## effects pose), each with a hand over the body, a free fist beside it, a rock
## column (earth) and a thrown splinter at the height it was let go at, their
## glow, flash and lights; on the prop stage (the game's camera, sun and
## atmosphere), drawn in one process with the clocks stopped (each scene at a
## fire time of its own): first with the old look, then with CreatureLook,
## then with the old look again, by day and by night, at the fitting scale, the
## game's zoom and one screen pixel a sprite texel.
## The old look is rebuilt here as the Elemental drew itself before the move
## (2c1984a8b), independent of the look part: AncientLook (as it was before
## package 7, frozen in tests/look_ab/ancient_old) on its own library build,
## the old piece's show_part on such pieces, the splinter as such a piece of its effect, the fire passes in the
## shaders of that commit (frozen in tests/look_ab/elemental_old).
## Usage: Godot --path game --script res://tests/capture_elemental_look.gd [-- --no-effect-lights]
## `--no-effect-lights` keeps the column's and the splinter's lights dark on
## both sides (their values are the golden trace's): with them lit, the
## renderer's order of lights rounds single pixels by one step from pass to
## pass, the old look against itself too.
## Writes artifacts/elemental-look/<group>_<framing>_<light>_<pass>.png and a
## difference picture where two passes differ. Exits 1 when the old look and
## CreatureLook differ in any shot, the old look differs from itself, a shot
## does not show its whole group, or a scene could not be made.
## Windowed, on the user's word, with the coord lock `measuring`.

const FROZEN_FIRE := preload("res://tests/look_ab/elemental_old/dr_creature_fire_glow.gdshader")
const FROZEN_FRINGE := preload("res://tests/look_ab/elemental_old/dr_creature_fire_fringe.gdshader")
const OldLook := preload("res://tests/look_ab/ancient_old/ancient_look.gd")
const ELEMENTS_SHOWN: Array[String] = ["earth","flame"]
## The scenes: the body's clip (its second phase's where the phase is 2), its
## pose (from the clip's end where negative), facing, phase, state and its
## time in it (a heap's breath): hovering, a second phase's slam and dying
## each in a burst's flash, putting itself together from an empty effects
## pose, a heap at rest, a slain heap.
const SCENES := [
	{"clip":"idle","pose":3,"facing":"south-east","phase":1,"state":"ready"},
	{"clip":"slam","pose":7,"facing":"west","phase":2,"state":"slam"},
	{"clip":"death","pose":2,"facing":"north","phase":1,"state":"death"},
	{"clip":"assemble","pose":0,"facing":"south","phase":1,"state":"assemble"},
	{"clip":"rest","pose":0,"facing":"south-west","phase":1,"state":"rest","time":1.3},
	{"clip":"death","pose":-1,"facing":"east","phase":2,"state":"dead"},
]
## The old figure's glow and flash (ElementalActor._glow / _flash at
## 2c1984a8b), kept here so the reference side owes nothing to the move.
const OLD_BREATH := [1.0,1.06,1.12,1.06,1.0,0.94,0.88,0.94]
const OLD_REST_GLOW := 0.35
const OLD_DEAD_GLOW := 0.15
const OLD_PHASE_TWO_GLOW := 1.35
const OLD_FLASH := [1.0,0.6,0.3,0.1]
const OLD_FLASH_POSES := {"phase_change":7,"death":1,"slam":6}
const OLD_BEAT_MS := 100.0
## The free fist: its clip, pose and how far beside its body it stands (m).
const FREE_CLIP := "fist_hit_r"
const FREE_POSE := 1
const FREE_SIDE_M := 1.4
## The column (earth) and the splinter: beside the body (m), the column's
## pose, the splinter's height over its picture's (m) and its heading.
const PIECE_SIDE_M := 1.6
const COLUMN_POSE := 3
const SPLINTER_RAISE_M := 0.4
const SPLINTER_FORWARD_M := 1.2
## Frames the clocks run between two scenes: each its own fire time.
const FIRE_TIME_FRAMES := 7
## The figure's height on screen (camera-plane m) for the framing.
const FIGURE_SCREEN_M := 2.6
const PLAYER_SIDE_M := 3.6

## Group -> [the new nodes, the old nodes].
var _sides := {}
## The effects' lights stay dark (`--no-effect-lights`).
var _dark := false

func run() -> void:
	_dark = "--no-effect-lights" in OS.get_cmdline_user_args()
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
	directory = ProjectSettings.globalize_path("res://../artifacts/elemental-look")
	DirAccess.make_dir_recursive_absolute(directory)
	# One screen pixel a sprite texel: the Elementals' pixel size.
	var texel: float = JSON.parse_string(FileAccess.get_file_as_string(ElementalActor.data_root(ELEMENTS_SHOWN[0])+"library.json")).pixel_size
	var framings := {"fit":0.0,"game":float(app.camera.size),"texel":VIEWPORT.y*texel}
	for i in range(SETTLE_FRAMES): await process_frame
	var shots := {}
	var groups: Array[String] = []
	for element: String in ELEMENTS_SHOWN:
		for index in range(SCENES.size()): groups.append("%s_%d" % [element,index])
	for group: String in groups:
		# Each scene at a fire time of its own, then the clocks stand.
		Engine.time_scale = 1.0
		for i in range(FIRE_TIME_FRAMES): await process_frame
		Engine.time_scale = 0.0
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
	print("ELEMENTAL_LOOK_AB %s" % ("PASS" if differing.is_empty() else "FAIL: "+", ".join(differing)))
	quit(0 if differing.is_empty() else 1)

## Shows the old side (`old`) or CreatureLook's of `group`, the other hidden.
func _show_side(group: String, old: bool) -> void:
	for node: Node3D in _sides[group][0]: node.visible = not old
	for node: Node3D in _sides[group][1]: node.visible = old

## One scene on the stage, both sides at the same places, held still. False
## (noted for the gate) when a side cannot be made.
func _scene(group: String) -> bool:
	var element := group.get_slice("_",0)
	var scene: Dictionary = SCENES[int(group.get_slice("_",1))]
	var actor := ElementalActor.new()
	actor.element = element
	actor.player = players[0].node as CharacterBody3D
	actor.facing = str(scene.facing)
	actor.name = "Elemental_"+group
	ActorContact.enter(stage,actor,Vector3.ZERO)
	if actor.data.is_empty():
		differing.append(group+" (not made)")
		actor.queue_free()
		return false
	actor.set_physics_process(false)
	actor.set_process(false)
	actor.phase = int(scene.phase)
	actor.state = str(scene.state)
	actor.state_time = float(scene.get("time",0.0))
	actor.clip = actor.phased(str(scene.clip))
	var count: int = (actor.data.timing_ms[actor.clip] as Array).size()
	actor.pose = posmod(int(scene.pose),count)
	var glow := ElementalFigure.glow_of(actor)
	var flash := ElementalFigure.flash_of(actor)
	var old_glow := _old_glow(actor)
	var old_flash := _old_flash(actor)
	# The old look reads the strips (since package 7c in the source version the export names).
	var root_path := LookContract.strips_of(actor.root,actor.data)
	var entry: Dictionary = OldLook.library(root_path,LookContract.LAYERED_SCHEMA)
	# Untyped: the frozen look has no class name.
	var old_body = OldLook.new()
	stage.add_child(old_body)
	old_body.configure(root_path,entry)
	old_body.wear_ground("")
	_freeze(old_body)
	var new_nodes: Array[Node3D] = [actor]
	var old_nodes: Array[Node3D] = [old_body]
	# The body.
	actor.look.present(actor.clip,actor.facing,actor.pose,true,glow,flash)
	old_body.present(actor.clip,actor.facing,actor.pose,true,old_glow,old_flash)
	# A hand over the body, the other free beside it.
	var pieces: Array = actor.hands.get("_pieces")
	var over := CardinalFacing.screen_to_world(Vector2(0.0,1.0))*ElementalPiece.OVER_BODY_M
	var free_at := actor.global_position+right*FREE_SIDE_M
	var old_over := _old_piece(root_path,entry,"hand_l")
	var old_free := _old_piece(root_path,entry,"hand_r")
	for piece: Node3D in [old_over,old_free]: stage.add_child(piece)
	old_nodes.append_array([old_over,old_free])
	(pieces[0] as ElementalPiece).show_part(actor.global_position+over,0.0,actor.clip,"",actor.facing,actor.pose,glow)
	_old_show_part(old_over,actor.global_position+over,0.0,actor.clip,"",actor.facing,actor.pose,old_glow)
	(pieces[1] as ElementalPiece).show_part(free_at,0.0,FREE_CLIP,FREE_CLIP,actor.facing,FREE_POSE,glow)
	_old_show_part(old_free,free_at,0.0,FREE_CLIP,FREE_CLIP,actor.facing,FREE_POSE,old_glow)
	# A column (earth): the actor's piece of it, lit as it stands.
	var beside := actor.global_position-right*PIECE_SIDE_M
	if element=="earth":
		# Its values are the column's ground effect spec's (package 6b; the old ElementalColumn's).
		var shown := GroundEffectSpec.of(ElementalArtsEarth.COLUMN_EFFECT).look
		var gains: Array[float] = GroundEffectSpec.of(ElementalArtsEarth.COLUMN_EFFECT).light.gains
		var column := ElementalPiece.create(actor.library)
		column.light_height = float(shown.light_height)
		stage.add_child(column)
		var old_column := _old_piece(root_path,entry,"")
		stage.add_child(old_column)
		var gain := 0.0 if _dark else gains[COLUMN_POSE%gains.size()]
		column.show_part(beside,0.0,"",str(shown.clip),str(shown.facing),COLUMN_POSE,1.0,gain)
		_old_show_part(old_column,beside,0.0,"",str(shown.clip),str(shown.facing),COLUMN_POSE,1.0,gain,float(shown.light_height))
		new_nodes.append(column)
		old_nodes.append(old_column)
	# A splinter in flight: a projectile of its spec, held still where it was let go.
	var spec := ProjectileSpec.of(ElementalFight.SPLINTER_SPEC)
	var picture := float(actor.runtime.splinter_height_m)
	var from := beside+toward*SPLINTER_FORWARD_M
	var thing := MobProjectile.made(spec,0,element) if spec!=null else null
	if thing==null:
		differing.append(group+" (no splinter)")
	else:
		stage.add_child(thing)
		var targets: Array[Vector3] = [from+right*spec.range_m]
		var launch := ProjectileLaunch.make(spec.id,actor,from,targets,spec.damage,[],"elemental_"+element,1.0)
		launch.element = element
		launch.height = picture+SPLINTER_RAISE_M
		thing.skim(launch,targets[0])
		thing.set_physics_process(false)
		if _dark and thing.light!=null: EffectLights.want(thing.light,0.0)
		thing.visual.pause()
		thing.visual.frame = 0
		var old_splinter := _old_piece(root_path,entry,"")
		stage.add_child(old_splinter)
		var facing := str(thing.visual.animation).trim_prefix(spec.form(0)+"_")
		_old_show_part(old_splinter,from,_old_rise(actor.data,thing.height-picture),"",spec.form(0),facing,0,1.0,0.0 if _dark else spec.light_from_export,picture)
		new_nodes.append(thing)
		old_nodes.append(old_splinter)
	_sides[group] = [new_nodes,old_nodes]
	items.clear()
	items.append({"name":group,"kind":"creature","node":actor,"shadow":null,"model_m":-1.0,"width_m":(FREE_SIDE_M+PIECE_SIDE_M)*2.0,"screen_m":FIGURE_SCREEN_M,
		"below_m":0.0,"true_m":1.0,"elevation":0.0})
	return true

func _old_glow(actor: ElementalActor) -> float:
	if actor.state=="dead": return OLD_DEAD_GLOW
	var breath: float = OLD_BREATH[actor.pose%OLD_BREATH.size()] if actor.state!="rest" else OLD_BREATH[int(actor.state_time*1000.0/(OLD_BEAT_MS*4.0))%OLD_BREATH.size()]
	return breath*(OLD_REST_GLOW if actor.state=="rest" else (OLD_PHASE_TWO_GLOW if actor.phase==2 else 1.0))

func _old_flash(actor: ElementalActor) -> float:
	var plain := actor.clip.trim_prefix(ElementalActor.PHASE_TWO)
	var since: int = actor.pose-int(OLD_FLASH_POSES.get(plain,actor.fight.arts.flash_poses().get(plain,actor.pose+1)))
	return float(OLD_FLASH[since]) if since>=0 and since<OLD_FLASH.size() else 0.0

## ElementalPiece.rise before the move.
static func _old_rise(data: Dictionary, up: float) -> float:
	var rows := up*cos(deg_to_rad(float(data.camera_elevation_deg)))/float(data.pixel_size)
	return CardinalFacing.upright_metres(rows,float(data.pixel_size))

## A piece as ElementalPiece made it before the move (an old look of the
## figure's library, top level, its layer's frames or an effect alone, dark).
func _old_piece(root_path: String, entry: Dictionary, layer: String) -> Node3D:
	var piece = OldLook.new()
	piece.configure(root_path,entry)
	piece.name = "OldPiece_"+(layer if not layer.is_empty() else "fx")
	piece.top_level = true
	if layer.is_empty(): piece.visual.visible = false
	else: piece.visual.sprite_frames = OldLook.layer_frames_of(root_path,entry.data,layer)
	piece.wear_ground("")
	piece.light.light_energy = 0.0
	piece.light.visible = false
	piece.set_meta("layer",layer)
	_freeze(piece)
	return piece

## ElementalPiece.show_part as it was before the move.
func _old_show_part(piece, at: Vector3, lift: float, part_clip: String, fx_clip: String, facing: String, pose: int, glow: float, light_gain: float = 0.0, light_height: float = 0.0) -> void:
	piece._show_ground()
	piece.global_position = at+Vector3.UP*lift
	var layer := str(piece.get_meta("layer"))
	var animation := part_clip+"_"+facing
	var has_part: bool = not layer.is_empty() and piece.data.layers.frames.get(part_clip,{}).has(layer)
	piece.visual.visible = has_part
	if has_part:
		piece.visual.animation = animation
		piece.visual.frame = mini(pose,piece.visual.sprite_frames.get_frame_count(animation)-1)
		piece._show_texture(piece.visual,piece._materials)
	var fx_animation := fx_clip+"_"+facing
	var has_fx: bool = piece.data.fx.clips.has(fx_clip)
	piece.fx_visual.visible = has_fx
	if has_fx:
		piece.fx_visual.animation = fx_animation
		piece.fx_visual.frame = mini(pose,piece.fx_visual.sprite_frames.get_frame_count(fx_animation)-1)
		piece._show_texture(piece.fx_visual,piece._fx_materials)
	for material: ShaderMaterial in [piece._materials[0],piece._fx_materials[0]]:
		material.set_shader_parameter("crack_glow",float(piece.runtime.glow_strength)*glow)
	for material: ShaderMaterial in [piece._materials[1],piece._fx_materials[1]]:
		material.set_shader_parameter("halo_strength",float(piece.runtime.halo_strength)*glow)
	piece.light.position = Vector3(0.0,light_height,0.0)
	EffectLights.want(piece.light,float(piece.runtime.light_energy)*light_gain)

## The old look's fire passes in the shaders of the commit before the move
## (their uniforms kept): the shaders this package changed are compared too.
func _freeze(look) -> void:
	for material: ShaderMaterial in look._materials+look._fx_materials:
		var frozen: Shader = FROZEN_FIRE if material.shader==OldLook.FIRE_SHADER else (FROZEN_FRINGE if material.shader==OldLook.FIRE_FRINGE_SHADER else null)
		if frozen==null: continue
		var values := {}
		for uniform: Dictionary in material.shader.get_shader_uniform_list(): values[str(uniform.name)] = material.get_shader_parameter(str(uniform.name))
		material.shader = frozen
		for uniform_name: String in values:
			if values[uniform_name]!=null: material.set_shader_parameter(uniform_name,values[uniform_name])
