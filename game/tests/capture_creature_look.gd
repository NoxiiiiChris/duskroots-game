extends "res://tests/capture_prop_stage.gd"
## The old look against CreatureLook (creature look part, package 1; the
## window A/B of every kind it moves, a gate, not a review tool): each
## fragment kind in several clips, poses and facings, and every thing flung,
## on the prop stage (the game's camera, sun and atmosphere), drawn in one
## process with the clocks stopped: first with their old look
## (CreatureLook.legacy), then with CreatureLook, then with the old look
## again, by day and by night, at the fitting scale, the game's zoom and one
## screen pixel a sprite texel. Two passes of different runs differ wherever
## the shaders' TIME moves, so all three are drawn here.
## Usage: Godot --path game --script res://tests/capture_creature_look.gd
## A group is one clip of one kind in two poses, facings and sizes side by
## side, or two of the things flung, so every framing shows its group whole. Writes artifacts/creature-look/<group>_<framing>_<light>_<pass>.png
## and a difference picture where two passes differ. Exits 1 when the old look
## and CreatureLook differ in any shot, the old look differs from itself, or a
## shot does not show its whole group.
## Windowed, on the user's word, with the coord lock `measuring`.

const PASSES := [["old",true],["look",false],["old_again",true]]
## Clips of a kind shown at most, a column each; the poses run down its rows.
const CLIPS_SHOWN := 4
const CELL_M := 2.4
const STRONG_STEP := 40
## Where the things flung hang (m above the ground) and how far they are thrown.
const FLUNG_HEIGHT := 0.6
const FLUNG_REACH := 3.0

var shown_mobs: Array[Node3D] = []
var differing: Array[String] = []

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
	(players[0].node as Node3D).position = -right*CELL_M
	directory = ProjectSettings.globalize_path("res://../artifacts/creature-look")
	DirAccess.make_dir_recursive_absolute(directory)
	var framings := {"fit":0.0,"game":float(app.camera.size),"texel":VIEWPORT.y*Glutkaefer.PIXEL_SIZE}
	var was := CreatureLook.legacy
	for i in range(SETTLE_FRAMES): await process_frame
	# The clocks stand from here on: the shaders' TIME and every node's delta.
	Engine.time_scale = 0.0
	var shots := {}
	for index in range(PASSES.size()):
		var pass_name: String = PASSES[index][0]
		CreatureLook.legacy = bool(PASSES[index][1])
		# One group a time (a kind, or the things flung), so every framing shows it whole.
		for group: String in _look_groups():
			_grid(group)
			if floor_node==null: _add_floor()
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
					shots[key][pass_name] = image
			for node: Node3D in shown_mobs: node.queue_free()
			shown_mobs.clear()
			for i in range(4): await process_frame
	for key: String in shots: _compare(key,shots[key])
	CreatureLook.legacy = was
	Engine.time_scale = 1.0
	print("CREATURE_LOOK_AB %s" % ("PASS" if differing.is_empty() else "FAIL: "+", ".join(differing)))
	quit(0 if differing.is_empty() else 1)

## The kinds shown, by character, and the element each wears.
const KINDS: Array[String] = ["glutkaefer","kieselmolch","eisschnepfe","erzknacker","hohlspinne","glimmfalter"]

## A new individual of `character`, unplaced.
static func _new_kind(character: String) -> FragmentMob:
	match character:
		"glutkaefer": return Glutkaefer.new()
		"kieselmolch": return Kieselmolch.new()
		"eisschnepfe": return Eisschnepfe.new()
		"erzknacker":
			var beetle := Erzknacker.new()
			beetle.ore = CaveFinds.SILVER
			return beetle
		"hohlspinne": return Hohlspinne.new()
	return Glimmfalter.new()

const ELEMENTS := {"glutkaefer":"flame","kieselmolch":"earth","eisschnepfe":"frost","erzknacker":"earth","hohlspinne":"moon","glimmfalter":"moon"}

## The things flung, shown as groups of their own.
const FLUNG := "flung"
## Individuals of a group, side by side across the screen (so the texel
## framing, about 10 m across and 6 m deep, shows them whole).
const PER_GROUP := 2

## The groups shot one at a time: "<kind>:<clip index>" (a clip in two poses,
## facings and sizes) for each kind, "flung:<n>" for the things flung.
func _look_groups() -> Array[String]:
	var groups: Array[String] = []
	for character: String in KINDS:
		var probe := _new_kind(character)
		var count: int = mini(CLIPS_SHOWN,(FragmentMob._library(probe.data_root).data.timing_ms as Dictionary).size())
		probe.free()
		for clip_index in range(count): groups.append("%s:%d" % [character,clip_index])
	for index in range(ceili(float(FLUNG_COUNT)/PER_GROUP)): groups.append("%s:%d" % [FLUNG,index])
	return groups

## One group on the stage.
func _grid(group: String) -> void:
	items.clear()
	var character := group.get_slice(":",0)
	var index := int(group.get_slice(":",1))
	if character==FLUNG:
		_flung(index)
		return
	var probe := _new_kind(character)
	var data: Dictionary = FragmentMob._library(probe.data_root).data
	probe.free()
	var clips: Array = data.timing_ms.keys()
	clips.sort()
	var clip: String = clips[index*clips.size()/mini(CLIPS_SHOWN,clips.size())]
	var poses: int = (data.timing_ms[clip] as Array).size()
	for slot in range(PER_GROUP):
		var mob := _new_kind(character)
		mob.configure(Entity.create("look@%s%d_%d" % [character,index,slot],character,1,str(ELEMENTS.get(character,"")),"wild",100.0),null,
			Callable(self,"_ground"),7+index*31+slot,Vector3.ZERO,1.0+0.15*slot)
		mob.home = stage.to_global(right*CELL_M*slot)
		ActorContact.enter(stage,mob,mob.home)
		mob.set_physics_process(false)
		var directions: Array = data.directions
		mob.turn_to(str(directions[(index*3+slot*5) % directions.size()]))
		mob.show_pose(clip,poses/2 if slot==0 else poses-1)
		shown_mobs.append(mob)
		items.append({"name":character,"kind":"creature","node":mob,"shadow":mob.contact_shadow,"model_m":-1.0,
			"width_m":CELL_M,"screen_m":CELL_M,"below_m":0.0,"true_m":1.0,"elevation":0.0})

func _ground(x: float, z: float, _from_y: float = 0.0) -> Dictionary:
	return {"position":Vector3(x,0.0,z),"normal":Vector3.UP}

## How many kinds of things are flung (_flung).
const FLUNG_COUNT := 4

## The things flung of group `group` (PER_GROUP of them), hanging in their
## flight (their physics stopped), side by side.
func _flung(group: int) -> void:
	for slot in range(PER_GROUP):
		var kind := group*PER_GROUP+slot
		if kind>=FLUNG_COUNT: break
		var thing: MobProjectile
		match kind:
			0:
				var lump := GelLump.new()
				lump.tint = Entity.ELEMENT_TINTS.get("frost",Color.WHITE)
				thing = lump
			1: thing = IceShard.new()
			2:
				var splinter := RockSplinter.new()
				splinter.form(1)
				thing = splinter
			_: thing = WebLump.new()
		var at := stage.to_global(right*CELL_M*slot+Vector3.UP*FLUNG_HEIGHT)
		stage.add_child(thing)
		thing.launch(null,at,at+toward*FLUNG_REACH,1.0,[],"look",1.0)
		thing.set_physics_process(false)
		if thing.visual!=null:
			thing.visual.pause()
			thing.visual.frame = mini(1,thing.visual.sprite_frames.get_frame_count(thing.visual.animation)-1)
		shown_mobs.append(thing)
		items.append({"name":thing.get_script().get_global_name(),"kind":"flung","node":thing,"shadow":null,"model_m":-1.0,
			"width_m":CELL_M,"screen_m":CELL_M,"below_m":0.0,"true_m":1.0,"elevation":FLUNG_HEIGHT})

## What the three passes of one shot differ by: old against CreatureLook, old against itself.
func _compare(key: String, passes: Dictionary) -> void:
	var old: Image = passes["old"]
	var look: Image = passes["look"]
	var again: Image = passes["old_again"]
	if old.get_data()==look.get_data() and old.get_data()==again.get_data():
		print("CREATURE LOOK %s: the three passes are identical" % key)
		return
	differing.append(key)
	var unlike := 0
	var noise := 0
	var strong := 0
	var marks := Image.create_empty(old.get_width(),old.get_height(),false,Image.FORMAT_RGBA8)
	for y in range(old.get_height()):
		for x in range(old.get_width()):
			var a := old.get_pixel(x,y)
			var b := look.get_pixel(x,y)
			marks.set_pixel(x,y,Color(a.r*0.3,a.g*0.3,a.b*0.3,1.0))
			if a!=again.get_pixel(x,y): noise += 1
			if a==b: continue
			unlike += 1
			var step := maxf(maxf(absf(a.r-b.r),absf(a.g-b.g)),absf(a.b-b.b))*255.0
			if step>STRONG_STEP: strong += 1
			marks.set_pixel(x,y,Color(1,0,1,1) if step>STRONG_STEP else Color(0,1,1,1))
	marks.save_png("%s/%s_difference.png" % [directory,key])
	print("CREATURE LOOK %s: old against CreatureLook %d pixels of %d (over a step of %d: %d), old against itself %d" % [
		key,unlike,old.get_width()*old.get_height(),STRONG_STEP,strong,noise])
