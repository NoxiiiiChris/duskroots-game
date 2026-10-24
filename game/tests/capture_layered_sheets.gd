extends "res://tests/capture_beast_look.gd"
## A layered export's pages against its strips (creature-architecture.md 13.2,
## package 7c; the release gate of every export, sheet system S1: identical
## in all three passes). Each kind (both Ancients, both Elementals) in its
## scenes on the prop stage (the game's camera, sun and atmosphere), drawn in
## one process with the clocks stopped: first from its pages, then from its
## strips, then from its pages again, by day and by night, at the fitting
## scale, the game's zoom and one screen pixel a sprite texel. Every pass
## shows libraries built by the one builder with its own backend (pages: the
## unit tables, released or not; strips: the source version's), the same
## look code on both: an Ancient's figure in a ground set of its own (each
## side's set unit held), an Elemental's figure, a hand over its body, a free
## fist, its splinter's clip and a rock column (earth) as pieces, lit as the
## game lights them (the splinter by its spec, the column by its ground
## effect's gains, the hands dark), only the shown side in the light budget
## and its count checked once a pass.
## The base's shot labels (tests/capture_beast_look.gd) read "old" for the
## pages and "CreatureLook" for the strips.
## Usage: Godot --path game --script res://tests/capture_layered_sheets.gd [-- --kind=<id>] [--no-effect-lights]
## (`--no-effect-lights` keeps the pieces' lights dark: with them lit, the
## renderer's order of lights rounds single pixels by one step from pass to
## pass, a side against itself too; the Elementals' A/B of 2026-10-20.)
## (`--kind`: sylvaroth, gaiathyr, elemental_earth or elemental_flame; all
## without it). Writes artifacts/layered-sheets/<group>_<framing>_<light>_<pass>.png
## and a difference picture where two passes differ. Exits 1 when any shot
## differs, a shot does not show its whole group, or a scene could not be made.
## Windowed, on the user's word, with the coord lock `measuring`.

const KINDS_SHOWN: Array[String] = ["sylvaroth","gaiathyr","elemental_earth","elemental_flame"]
## The Ancients' scenes (those of their look A/B, package 7a): clip, pose
## (from the clip's end where negative; EMPTY_FX: its first pose with an empty
## effects cell in that facing; LAST_BODY: its last pose with a body cell;
## EMPTY_BODY: its first without one, else any clip's in that facing), facing,
## the ground set worn, shown, glow and a crystal pulse (0..1).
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
	{"clip":"submerge","pose":EMPTY_BODY,"facing":"east","ground":"swamp","shown":true,"glow":0.8,"pulse":0.0},
]
## The Elementals' scenes: clip, pose (from the clip's end where negative),
## facing; each with a hand over its body, a free fist, its splinter and its
## column (earth).
const ELEMENT_SCENES := [
	{"clip":"idle","pose":3,"facing":"south-east"},
	{"clip":"p2_slam","pose":7,"facing":"west"},
	{"clip":"assemble","pose":0,"facing":"south"},
	{"clip":"death","pose":-1,"facing":"east"},
]
const FREE_CLIP := "fist_hit_r"
const FREE_POSE := 1
const SPLINTER_CLIP := "splinter"
const SIDE_M := 1.6
const COLUMN_POSE := 3
## A piece's effect light energy (its meta), lit as the game lights it: the
## splinter by its spec, the column by its ground effect's gains; the hands
## are dark as in the game.
const LIGHT_META := &"layered_light"
const FIGURE_SCREEN_M := 2.6
## The player beside a group: an Ancient's is wider than an Elemental's.
const PLAYER_SIDE_M := 6.0
const ELEMENT_PLAYER_SIDE_M := 3.6

## Group -> [the pages' nodes, the strips' nodes].
var _sides := {}
## The pieces' effect lights stay dark (`--no-effect-lights`).
var _dark := false

func run() -> void:
	var only := ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--kind="): only = argument.trim_prefix("--kind=")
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
	directory = ProjectSettings.globalize_path("res://../artifacts/layered-sheets")
	DirAccess.make_dir_recursive_absolute(directory)
	for i in range(SETTLE_FRAMES): await process_frame
	# The game's zoom, read once (each framing changes the camera's size).
	var game_size := float(app.camera.size)
	Engine.time_scale = 0.0
	var groups: Array[String] = []
	for kind: String in KINDS_SHOWN:
		if not only.is_empty() and kind!=only: continue
		var count := SCENES.size() if not kind.begins_with("elemental_") else ELEMENT_SCENES.size()
		for index in range(count): groups.append("%s_%d" % [kind,index])
	var shots := {}
	for group: String in groups:
		var kind := group.rsplit("_",true,1)[0]
		var texel: float = _data(_root_of(kind)).get("pixel_size",0.03)
		var framings := {"fit":0.0,"game":game_size,"texel":VIEWPORT.y*texel}
		if not _scene(group): continue
		if floor_node==null: _add_floor()
		for i in range(4): await process_frame
		for index in range(PASSES.size()):
			var pass_name: String = PASSES[index][0]
			_show_side(group,bool(PASSES[index][1]))
			for i in range(3): await process_frame
			# The shown side's effect lights lit, the hidden side's dark (one budget).
			if EffectLights.shown()!=_lit(group,bool(PASSES[index][1])): differing.append("%s %s (effect lights %d, wanted %d)" % [group,pass_name,EffectLights.shown(),_lit(group,bool(PASSES[index][1]))])
			for framing: String in framings:
				forced_size = float(framings[framing])
				clipped = false
				_frame_camera()
				for night: float in [DAY,NIGHT]:
					_atmosphere(night)
					var key := "%s_%s_%s" % [group,framing,"night" if night>0.5 else "day"]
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
	for group: String in groups:
		if int(_compared.get(group,0))==0: differing.append(group+" (no shot)")
	# A kind it does not know, or a run without a shot, proves nothing.
	if not only.is_empty() and not KINDS_SHOWN.has(only): differing.append("no kind %s" % only)
	if shots.is_empty(): differing.append("no shot")
	Engine.time_scale = 1.0
	print("LAYERED_SHEETS_AB %s: %d shots" % ["PASS" if differing.is_empty() else "FAIL: "+", ".join(differing),shots.size()])
	quit(0 if differing.is_empty() else 1)

static func _root_of(kind: String) -> String:
	return ElementalActor.data_root(kind.trim_prefix("elemental_")) if kind.begins_with("elemental_") else AncientActor.data_root(kind)

static func _data(data_root: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(data_root+"library.json"))
	return parsed if parsed is Dictionary else {}

## The pages' side (`pages`) or the strips' shown, the other hidden; only
## the shown side's effect lights take part in the budget (EffectLights).
func _show_side(group: String, pages: bool) -> void:
	for index in range(2):
		var shown := pages==(index==0)
		for node: Node3D in _sides[group][index]:
			node.visible = shown
			if node.has_meta(LIGHT_META): EffectLights.want((node as ElementalPiece).light,float(node.get_meta(LIGHT_META)) if shown else 0.0)

## The effect lights the shown side lights.
func _lit(group: String, pages: bool) -> int:
	return (_sides[group][0 if pages else 1] as Array).filter(func(node: Node3D) -> bool: return node.has_meta(LIGHT_META) and float(node.get_meta(LIGHT_META))>0.0).size()

## A unit's library by `backend` (pages: its tables whether released or not).
static func _built(key: String, backend: LookContract.Backend) -> Dictionary:
	return CreatureLibraryBuilder.build_library(key,backend)

func _scene(group: String) -> bool:
	var kind := group.rsplit("_",true,1)[0]
	var index := int(group.rsplit("_",true,1)[1])
	var data_root := _root_of(kind)
	var sides: Array = []
	for backend: LookContract.Backend in [LookContract.Backend.SHEETS,LookContract.Backend.FRAMES]:
		var nodes: Array[Node3D] = []
		var made := _ancient_side(data_root,SCENES[index],backend,nodes) if not kind.begins_with("elemental_") else _elemental_side(data_root,ELEMENT_SCENES[index],backend,nodes)
		if not made:
			differing.append("%s (%s side not made)" % [group,"pages" if backend==LookContract.Backend.SHEETS else "strips"])
			for node: Node in nodes: node.queue_free()
			return false
		sides.append(nodes)
	_sides[group] = sides
	(players[0].node as Node3D).position = -right*(ELEMENT_PLAYER_SIDE_M if kind.begins_with("elemental_") else PLAYER_SIDE_M)
	items.clear()
	# An Elemental's group framed as its look A/B framed it (the figure's height, its pieces beside it).
	items.append({"name":group,"kind":"creature","node":sides[0][0],"shadow":null,"model_m":-1.0,"width_m":SIDE_M*4.0,"screen_m":FIGURE_SCREEN_M,
		"below_m":0.0,"true_m":1.0,"elevation":0.0})
	if not kind.begins_with("elemental_"):
		# Framed as the Ancients' look A/B frames its scenes.
		var data: Dictionary = (sides[0][0] as AncientFigure).data
		var scene: Dictionary = SCENES[index]
		var found := _pose(data,str(scene.clip),str(scene.facing),str(scene.ground),int(scene.pose))
		var bounds := _bounds(data,str(found[0]),str(scene.facing),int(found[1]),str(scene.ground))
		var upright := float(data.pixel_size)*CardinalFacing.UPRIGHT_SCALE.y*cos_e
		items[0].width_m = 2.0*maxf(-bounds.position.x,bounds.end.x)*float(data.pixel_size)
		items[0].screen_m = maxf(0.0,-bounds.position.y)*upright
		items[0].below_m = maxf(0.0,bounds.end.y)*upright
	return true

## An Ancient's figure on `backend`'s libraries, in its scene's ground set.
func _ancient_side(data_root: String, scene: Dictionary, backend: LookContract.Backend, nodes: Array[Node3D]) -> bool:
	var library := _built(data_root,backend)
	if not LookContract.loaded(library): return false
	var data: Dictionary = library.data
	var found := _pose(data,str(scene.clip),str(scene.facing),str(scene.ground),int(scene.pose))
	if found.is_empty(): return false
	var ground := str(scene.ground)
	var key := LookContract.set_key(data_root,ground)
	var unit := {}
	if ground!=str(data.fx.default_ground):
		unit = _built(key,backend)
		if not LookContract.loaded(unit): return false
	var figure := AncientFigure.new()
	figure.root = data_root
	stage.add_child(figure)
	nodes.append(figure)
	if not figure.configure(library): return false
	# The side's set unit held while it is worn (its look keeps it after).
	var held: Variant = Creature._libraries.get(key)
	if not unit.is_empty(): Creature._libraries[key] = unit
	figure.wear_ground(ground)
	figure.present(str(found[0]),str(scene.facing),int(found[1]),bool(scene.shown),float(scene.glow),float(scene.pulse))
	if held==null: Creature._libraries.erase(key)
	else: Creature._libraries[key] = held
	return figure.ground_set==ground

## An Elemental's figure, a hand over its body, a free fist, its splinter's
## clip and its column (earth) as pieces, on `backend`'s library.
func _elemental_side(data_root: String, scene: Dictionary, backend: LookContract.Backend, nodes: Array[Node3D]) -> bool:
	var library := _built(data_root,backend)
	if not LookContract.loaded(library): return false
	var data: Dictionary = library.data
	var clip := str(scene.clip)
	if not data.timing_ms.has(clip): return false
	var pose := posmod(int(scene.pose),(data.timing_ms[clip] as Array).size())
	var facing := str(scene.facing)
	var figure := ElementalFigure.new()
	stage.add_child(figure)
	nodes.append(figure)
	if not figure.configure(library): return false
	figure.present(clip,facing,pose,true,1.0,0.0)
	var over := CardinalFacing.screen_to_world(Vector2(0.0,1.0))*ElementalPiece.OVER_BODY_M
	var hand := ElementalPiece.create(library,"hand_l")
	var fist := ElementalPiece.create(library,"hand_r")
	var splinter := ElementalPiece.create(library)
	for piece: ElementalPiece in [hand,fist,splinter]:
		stage.add_child(piece)
		nodes.append(piece)
		if not piece.bound: return false
	hand.show_part(figure.global_position+over,0.0,clip,"",facing,pose,1.0)
	fist.show_part(figure.global_position+right*SIDE_M,0.0,FREE_CLIP,FREE_CLIP,facing,FREE_POSE,1.0)
	var flung := ProjectileSpec.of(ElementalFight.SPLINTER_SPEC)
	var splinter_gain := 0.0 if _dark else flung.light_from_export
	splinter.light_height = float(data.runtime.get("splinter_height_m",0.0))
	splinter.show_part(figure.global_position-right*SIDE_M+toward*SIDE_M,0.0,"",SPLINTER_CLIP,facing,0,1.0,splinter_gain)
	splinter.set_meta(LIGHT_META,float(data.runtime.light_energy)*splinter_gain)
	# The earth's column as its ground effect shows it (its spec's clip and facing).
	var spec := GroundEffectSpec.of(ElementalArtsEarth.COLUMN_EFFECT)
	var shown := spec.look
	if data_root==ElementalActor.data_root("earth") and data.fx.clips.has(str(shown.clip)):
		var column := ElementalPiece.create(library)
		stage.add_child(column)
		nodes.append(column)
		if not column.bound: return false
		var gains: Array[float] = spec.light.gains
		var gain := 0.0 if _dark else gains[COLUMN_POSE%gains.size()]
		column.light_height = float(shown.light_height)
		column.show_part(figure.global_position-right*SIDE_M,0.0,"",str(shown.clip),str(shown.facing),COLUMN_POSE,1.0,gain)
		column.set_meta(LIGHT_META,float(data.runtime.light_energy)*gain)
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
