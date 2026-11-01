extends "res://tests/capture_prop_stage.gd"
## The picture of a creature's sheets against the picture of its single
## frames (performance package 6s; a tool for the art gate, not a test): the
## Slime of every element in several clips, poses and facings on the prop
## stage (the game's camera, sun and atmosphere), drawn in one process with
## the clocks stopped, first from the sheets, then from the single frames,
## then from the sheets again, by day and by night. The candidates are read
## from their sheets on trial (CreatureSheets.trial), released or not, and a
## pass that shows another backend than its own fails. The third pass shows what
## two passes of the same kind differ by; with the clocks stopped that should
## be nothing, and what the frames then differ by is the sheets' own.
##
## Layouts: "mixed" (the three size classes, at the largest fitting integer
## scale of the props and at the game's zoom) and "texel" (every slime at
## size 1 with one sprite texel a screen pixel, shot in views of
## TEXEL_VIEW_ELEMENTS elements by TEXEL_VIEW_POSES poses so each view shows
## its slimes whole; the player is left out of their framing).
## Every pass first builds each form's library on the main thread, as a
## slime's first dress does without the loader, and prints what each took,
## the textures it is drawn from and the texture memory before and after.
## The art gate of the sheets: every shot identical in all three passes
## (2026-10-16, once both kinds are drawn on the frame's canvas and read
## through one texel reader). The probes that found the cause of the earlier
## differences (cropped quads: the shadow twin and nearest-sampling ties) are
## in the history of feature/sheets-6s (tests/sheet_probe.gd, 34e1cbe63).
## Any other kind (sheet system S2, `--kind=<id>`): a fragment mob, the
## Moosling, the fox (adult or juvenile), a fish of the fish palette
## (`fish_<kind>`: its forms side by side, each in two poses and facings, a
## frame's width apart, its body's middle over the ground, as many forms a
## group as fit the texel view) or a thing flung by its projectile spec, a
## group a clip (up to CLIPS_SHOWN, and every part of a split clip) in two
## poses, facings and elements or sizes, or the spec's forms in
## flight; every pass spawns its group afresh on libraries built with that
## pass's backend, at the fitting scale, the game's zoom and one screen
## pixel a texel of the kind's own sprite.
## Usage: Godot --path game --script res://tests/capture_sheet_compare.gd [-- --kind=<id>] [--no-effect-lights]
## Writes artifacts/sheet-compare/[<kind>/]<shot>_<pass>.png and a difference
## picture where two passes differ, and prints the counts. Exits 1 when any
## shot differs between its passes, a pass shows another backend, a shot
## does not show its whole group or a kind shows nothing (a gate, creature
## look package 1). `--no-effect-lights` keeps the effect lights dark (with
## several lit, the renderer's order of lights rounds single pixels by one
## step from pass to pass; the Elementals' A/B of 2026-10-20).
## Windowed, with the coord lock `measuring`.

## [clip, pose, facing] shown for every element.
const POSES := [["idle",0,"south"],["hop",3,"east"],["attack",5,"south-west"],["death",5,"north"],["spawn",2,"north-east"],["sleep",2,"west"]]
const SIZE_CLASSES: Array[float] = [0.74,1.0,1.45]
const PASSES := [["sheets",true],["frames",false],["sheets_again",true]]
## The grid: an element a column, a pose a row (m on the ground and on screen).
const CELL_M := 1.6
## A colour step (of 255) above which a differing pixel is counted as strong.
const STRONG_STEP := 40
## Frames between dropping a pass's libraries and reading the texture memory.
const FREE_FRAMES := 2
## Frames for a grid's nodes to enter and settle, and for freed ones to go.
const SPAWN_FRAMES := 4
## The texel layout's views: elements (columns) by poses (rows) each.
const TEXEL_VIEW_ELEMENTS := 3
const TEXEL_VIEW_POSES := 3
const MEGABYTE := 1048576.0

## The kinds of `--kind` besides the Slime, and the element each wears.
const FRAGMENT_KINDS := {"glutkaefer":"flame","kieselmolch":"earth","eisschnepfe":"frost","erzknacker":"earth","hohlspinne":"moon","glimmfalter":"moon"}
const BEASTS: Array[String] = ["moosling","fadenfuchs","fadenfuchs_juvenile"]
const BEAST_ELEMENTS: Array[String] = ["nature","frost"]
## The things flung (projectile spec ids), in the element of their thrower.
const FLUNG := {"gel_lump":"frost","ice_shard":"frost","rock_splinter":"earth","web_lump":"moon"}
## A fish kind's id begins with this (its row in fish.json makes it one).
const FISH_PREFIX := "fish_"
## Clips of a kind shown at most, a group each; individuals of a group, side by side.
const CLIPS_SHOWN := 4
const PER_GROUP := 2
## The group's cell for a kind (m); where the things flung hang and how far they are thrown.
const KIND_CELL_M := 2.4
const FLUNG_HEIGHT := 0.6
const FLUNG_REACH := 3.0
## The size of the second individual of a fragment group.
const SECOND_SIZE := 1.15
## Spawn seeds of a group's individuals: BASE_SEED + group * GROUP_SEED + slot.
const BASE_SEED := 7
const GROUP_SEED := 31
## A slot's facing: the kind's directions stepped by group and slot.
const FACING_GROUP_STEP := 3
const FACING_SLOT_STEP := 5
## The frame of its flight a thing flung is shown in.
const FLUNG_FRAME := 1
## The health the shown individuals are made with (as the earlier look A/Bs).
const FRAGMENT_HEALTH := 100.0
const BEAST_HEALTH := 40.0

var slimes: Array[SlimeMotion] = []
## Shots whose passes differ.
var differing: Array[String] = []
## The individuals of a `--kind` group on the stage.
var shown: Array[Node3D] = []
## The effect lights stay dark (`--no-effect-lights`).
var dark := false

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
	var kind := "slime"
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--kind="): kind = argument.trim_prefix("--kind=")
	dark = "--no-effect-lights" in OS.get_cmdline_user_args()
	# Only a known kind names a folder (the argument is never a path).
	if kind!="slime" and not (FRAGMENT_KINDS.has(kind) or BEASTS.has(kind) or _is_fish(kind) or (FLUNG.has(kind) and ProjectileSpec.of(kind)!=null)):
		print("SHEET_COMPARE FAIL: no kind %s" % kind)
		quit(1)
		return
	directory = ProjectSettings.globalize_path("res://../artifacts/sheet-compare"+("" if kind=="slime" else "/"+kind))
	DirAccess.make_dir_recursive_absolute(directory)
	if kind!="slime":
		await _run_kind(kind)
		return
	var game_size: float = app.camera.size
	var default_enabled := CreatureSheets.enabled
	# The candidate is read from its sheets whether released or not (its gate).
	var candidates: Array[String] = [SlimeMotion.DATA_ROOT]
	for element: String in Entity.BASE_ELEMENTS+Entity.SPECIAL_ELEMENTS:
		if not candidates.has(SlimeForm.root(SlimeMotion.DATA_ROOT,element)): candidates.append(SlimeForm.root(SlimeMotion.DATA_ROOT,element))
	for candidate: String in candidates: CreatureSheets.trial[candidate] = true
	for i in range(SETTLE_FRAMES): await process_frame
	# The clocks stand from here on: the shaders' TIME and every node's delta.
	Engine.time_scale = 0.0
	for layout: String in ["mixed","texel"]:
		var framings := {"fit":0.0,"game":game_size} if layout=="mixed" else {"texel":VIEWPORT.y*SlimeMotion.PIXEL_SIZE}
		var shots := {}
		for index in range(PASSES.size()):
			var pass_name: String = PASSES[index][0]
			CreatureSheets.enabled = bool(PASSES[index][1])
			Creature._libraries.clear()
			for i in range(FREE_FRAMES): await process_frame
			var textures_before := _texture_megabytes()
			# Read at once: a library nobody owns may be released at any sweep
			# (CreatureLibraries.GRACE_S).
			var built := _build_forms()
			print("SHEET COMPARE %s, pass %s: the forms' libraries built on the main thread: %s; texture memory %.1f -> %.1f MB" % [
				layout,pass_name,built,textures_before,_texture_megabytes()])
			_slime_grid(layout=="mixed")
			if floor_node==null: _add_floor()
			var cells := 0
			for slime: SlimeMotion in slimes:
				if slime.visual.sprite_frames.get_frame_texture(slime.visual.animation,slime.visual.frame) is SheetFrame: cells += 1
			print("SHEET COMPARE %s, pass %s: %d slimes, %d show a cell of a sheet" % [layout,pass_name,slimes.size(),cells])
			# A pass that does not show what it compares fails (three passes of
			# frames would match each other).
			if slimes.is_empty() or cells!=(slimes.size() if bool(PASSES[index][1]) else 0): differing.append("%s_%s shows the wrong backend" % [layout,pass_name])
			var views := _views(layout=="texel")
			var stage_players := players.duplicate()
			# The texel views frame their slimes only (the player would stretch them past the screen).
			if layout=="texel": players.clear()
			for view_index in range(views.size()):
				items.assign(views[view_index])
				for framing: String in framings:
					forced_size = float(framings[framing])
					clipped = false
					var px_per_m := _frame_camera()
					for night: float in [DAY,NIGHT]:
						_atmosphere(night)
						for slime: SlimeMotion in slimes:
							slime.render_pose()
							slime.form._look_in = 0.0
							slime.form.look(slime,1.0)
						var key := "%s%s_%s_%s" % [layout,"" if views.size()==1 else str(view_index),framing,"night" if night>0.5 else "day"]
						# A shot that does not show its slimes whole proves nothing: the gate fails.
						if clipped and index==0: differing.append(key+" (clipped)")
						var image := await _frame_image()
						image.save_png("%s/%s_%s.png" % [directory,key,pass_name])
						if not shots.has(key): shots[key] = {}
						shots[key][pass_name] = image
						if index==0: print("SHEET COMPARE %s: %.2f screen pixels a sprite texel at size 1%s" % [key,px_per_m*SlimeMotion.PIXEL_SIZE," (clipped)" if clipped else ""])
			players.assign(stage_players)
			for slime: SlimeMotion in slimes: slime.queue_free()
			slimes.clear()
			for i in range(SPAWN_FRAMES): await process_frame
		for key: String in shots: _compare(key,shots[key])
	CreatureSheets.enabled = default_enabled
	for candidate: String in candidates: CreatureSheets.trial.erase(candidate)
	Creature._libraries.clear()
	Engine.time_scale = 1.0
	print("SHEET_COMPARE %s" % ("PASS" if differing.is_empty() else "FAIL: "+", ".join(differing)))
	quit(0 if differing.is_empty() else 1)

## The window A/B of `kind`: each group spawned afresh in every pass, on
## libraries built with that pass's backend, its candidates on trial.
func _run_kind(kind: String) -> void:
	if not (FRAGMENT_KINDS.has(kind) or BEASTS.has(kind) or FLUNG.has(kind) or _is_fish(kind)):
		print("SHEET_COMPARE FAIL: no kind %s" % kind)
		quit(1)
		return
	var default_enabled := CreatureSheets.enabled
	var candidates := _roots_of(kind)
	for candidate: String in candidates:
		if not FileAccess.file_exists(candidate+CreatureSheets.TABLE): differing.append(candidate+" (no sheets)")
		CreatureSheets.trial[candidate] = true
	var framings := {"fit":0.0,"game":float(app.camera.size),"texel":0.0}
	for i in range(SETTLE_FRAMES): await process_frame
	# The clocks stand from here on: the shaders' TIME and every node's delta.
	Engine.time_scale = 0.0
	var groups := _groups_of(kind)
	if groups.is_empty(): differing.append(kind+" (no group: its library did not load)")
	for group: int in groups:
		var shots := {}
		for index in range(PASSES.size()):
			var pass_name: String = PASSES[index][0]
			CreatureSheets.enabled = bool(PASSES[index][1])
			Creature._libraries.clear()
			for i in range(FREE_FRAMES): await process_frame
			_kind_grid(kind,group)
			if floor_node==null: _add_floor()
			for i in range(SPAWN_FRAMES): await process_frame
			# One screen pixel a texel of the kind's own sprite (at the group's first size).
			var first: AnimatedSprite3D = shown[0].get("visual") if not shown.is_empty() else null
			framings["texel"] = VIEWPORT.y*first.pixel_size if first!=null else VIEWPORT.y*SlimeMotion.PIXEL_SIZE
			var cells := 0
			for node: Node3D in shown:
				var sprite: AnimatedSprite3D = node.get("visual")
				if sprite!=null and sprite.sprite_frames!=null and sprite.sprite_frames.get_frame_texture(sprite.animation,sprite.frame) is SheetFrame: cells += 1
			print("SHEET COMPARE %s:%d, pass %s: %d shown, %d show a cell of a sheet" % [kind,group,pass_name,shown.size(),cells])
			# A pass that does not show what it compares fails (three passes of frames would match each other).
			if shown.is_empty() or cells!=(shown.size() if bool(PASSES[index][1]) else 0): differing.append("%s:%d_%s shows the wrong backend" % [kind,group,pass_name])
			for framing: String in framings:
				forced_size = float(framings[framing])
				clipped = false
				_frame_camera()
				for night: float in [DAY,NIGHT]:
					_atmosphere(night)
					var key := "%d_%s_%s" % [group,framing,"night" if night>0.5 else "day"]
					# A shot that does not show its whole group proves nothing: the gate fails.
					if clipped and index==0: differing.append("%s:%s (clipped)" % [kind,key])
					var image := await _frame_image()
					image.save_png("%s/%s_%s.png" % [directory,key,pass_name])
					if not shots.has(key): shots[key] = {}
					shots[key][pass_name] = image
			for node: Node3D in shown: node.queue_free()
			shown.clear()
			for i in range(SPAWN_FRAMES): await process_frame
		for key: String in shots: _compare(kind+":"+key,shots[key])
	CreatureSheets.enabled = default_enabled
	for candidate: String in candidates: CreatureSheets.trial.erase(candidate)
	Creature._libraries.clear()
	Engine.time_scale = 1.0
	print("SHEET_COMPARE %s %s (%d groups)" % [kind,"PASS" if differing.is_empty() else "FAIL: "+", ".join(differing),groups.size()])
	quit(0 if differing.is_empty() else 1)

## The export folders `kind` shows from.
static func _roots_of(kind: String) -> Array[String]:
	var roots: Array[String] = []
	if FLUNG.has(kind):
		var spec := ProjectileSpec.of(kind)
		roots.append(spec.root_for(str(FLUNG[kind])) if spec.per_element() else spec.root)
	elif kind=="moosling": roots.append(Moosling.DATA_ROOT)
	elif kind=="fadenfuchs": roots.append(Fadenfuchs.DATA_ROOT)
	elif kind=="fadenfuchs_juvenile": roots.append(Fadenfuchs.JUVENILE_DATA_ROOT)
	elif _is_fish(kind):
		for form: String in _fish_forms(kind): roots.append(Fish.root_of(kind,form))
		# Without its forms (no library) the first folder still names what failed.
		if roots.is_empty(): roots.append(Fish.root_of(kind,""))
	else:
		var probe := _new_fragment(kind)
		roots.append(probe.data_root)
		probe.free()
	return roots

## The groups of `kind`: a part each (_parts_shown), or the one group of a thing flung.
static func _groups_of(kind: String) -> Array[int]:
	var groups: Array[int] = []
	if FLUNG.has(kind): return [0]
	var library: Dictionary = Creature.library_of(_roots_of(kind)[0])
	if not LookContract.loaded(library): return groups
	for index in range(_parts_shown(library).size()*_fish_rows(kind,library)): groups.append(index)
	return groups

## The parts of `library` shown, a group each: CLIPS_SHOWN spread over its
## parts, and every part of a split clip (the fox's sit and sleep, which the
## sheets build from their clip's cells).
static func _parts_shown(library: Dictionary) -> Array[String]:
	var parts: Array = (library.frame_maps as Dictionary).keys()
	parts.sort()
	var shown_parts: Array[String] = []
	for index in range(mini(CLIPS_SHOWN,parts.size())): shown_parts.append(str(parts[index*parts.size()/mini(CLIPS_SHOWN,parts.size())]))
	for part: String in parts:
		if str(library.frame_maps[part][0])!=part and not shown_parts.has(part): shown_parts.append(part)
	return shown_parts

## A new fragment mob of `kind`, unplaced.
static func _new_fragment(kind: String) -> FragmentMob:
	match kind:
		"glutkaefer": return Glutkaefer.new()
		"eisschnepfe": return Eisschnepfe.new()
		"erzknacker":
			var beetle := Erzknacker.new()
			beetle.ore = CaveFinds.SILVER
			return beetle
		"hohlspinne": return Hohlspinne.new()
		"glimmfalter": return Glimmfalter.new()
	return Kieselmolch.new()

## Group `group` of `kind` on the stage: a part in two poses and facings, or
## the forms of a thing flung hanging in their flight; `items` names them.
func _kind_grid(kind: String, group: int) -> void:
	items.clear()
	if FLUNG.has(kind):
		_flung(kind)
		return
	var library: Dictionary = Creature.library_of(_roots_of(kind)[0])
	var part: String = _parts_shown(library)[group/_fish_rows(kind,library)]
	var poses: int = (library.frame_maps[part][1] as Array).size()
	var directions: Array = library.data.directions
	if _is_fish(kind):
		_fish_grid(kind,library,part,poses,group)
		return
	for slot in range(PER_GROUP):
		var at := stage.to_global(right*KIND_CELL_M*slot)
		var facing := str(directions[(group*FACING_GROUP_STEP+slot*FACING_SLOT_STEP) % directions.size()])
		var pose := poses/2 if slot==0 else poses-1
		var seed_value := BASE_SEED+group*GROUP_SEED+slot
		var node: Node3D
		if FRAGMENT_KINDS.has(kind):
			var mob := _new_fragment(kind)
			mob.configure(Entity.create("sheets@%s%d_%d" % [kind,group,slot],kind,1,str(FRAGMENT_KINDS[kind]),"wild",FRAGMENT_HEALTH),null,
				Callable(self,"_ground"),seed_value,Vector3.ZERO,1.0 if slot==0 else SECOND_SIZE)
			mob.home = at
			ActorContact.enter(stage,mob,at)
			mob.set_physics_process(false)
			mob.turn_to(facing)
			mob.show_pose(part,pose)
			node = mob
		else:
			var record := Entity.create("sheets@%s%d_%d" % [kind,group,slot],"moosling" if kind=="moosling" else "fadenfuchs",1,BEAST_ELEMENTS[slot],"wild",BEAST_HEALTH)
			var beast: CharacterBody3D
			if kind=="moosling":
				var moosling := Moosling.new()
				ActorContact.enter(stage,moosling,at)
				moosling.configure(record,null,Callable(self,"_ground"),seed_value)
				beast = moosling
			else:
				var fox := Fadenfuchs.new()
				fox.configure(record,null,Callable(self,"_ground"),seed_value,kind=="fadenfuchs_juvenile")
				ActorContact.enter(stage,fox,at)
				beast = fox
			beast.set_physics_process(false)
			beast.set("facing",facing)
			beast.set("shown_clip",part)
			var sprite: AnimatedSprite3D = beast.get("visual")
			sprite.animation = part+"_"+facing
			sprite.pause()
			sprite.frame = pose
			(beast.get("creature_look") as CreatureLook).pivot(facing)
			node = beast
		shown.append(node)
		items.append({"name":kind,"kind":"creature","node":node,"shadow":node.get("contact_shadow"),"model_m":-1.0,
			"width_m":KIND_CELL_M,"screen_m":KIND_CELL_M,"below_m":0.0,"true_m":1.0,"elevation":0.0})

## Whether `kind` is a fish of the fish palette (its row in fish.json).
static func _is_fish(kind: String) -> bool:
	return kind.begins_with(FISH_PREFIX) and not Fish.traits_of(kind).is_empty()

## The forms of the fish `kind`, its first morph first ([] without its library).
static func _fish_forms(kind: String) -> Array[String]:
	var forms: Array[String] = []
	for form: Variant in Creature.library_of(Fish.root_of(kind,"")).get("data",{}).get("forms",{}): forms.append(str(form))
	return forms

## The forms of a fish group: as many as fit the texel view side by side, a
## frame's width each and PER_GROUP of each, a frame's room left for the player.
static func _fish_forms_per_row(library: Dictionary) -> int:
	var frames := floori(float(VIEWPORT.x-2*FRAME_MARGIN_PX)/float(library.data.frame_size[0]))-1
	return maxi(1,frames/PER_GROUP)

## The rows a clip of `kind` is shown in: its forms spread over them (1 for
## any kind but a fish).
static func _fish_rows(kind: String, library: Dictionary) -> int:
	if not _is_fish(kind): return 1
	return maxi(1,ceili(float(_fish_forms(kind).size())/float(_fish_forms_per_row(library))))

## Group `group` of the fish `kind`: `part` in two poses and facings for the
## forms of its row, a frame's width apart, each body's middle over the
## ground (its pivot is its middle), its swimming stopped.
func _fish_grid(kind: String, library: Dictionary, part: String, poses: int, group: int) -> void:
	var directions: Array = library.data.directions
	var cell := float(library.data.frame_size[0])*float(library.data.pixel_size)
	var lift := float(Fish.traits_of(kind).belly_m)
	var per_row := _fish_forms_per_row(library)
	var row := group % _fish_rows(kind,library)
	var forms := _fish_forms(kind).slice(row*per_row,(row+1)*per_row)
	for form_index in range(forms.size()):
		for slot in range(PER_GROUP):
			var index := form_index*PER_GROUP+slot
			var fish := Fish.new()
			fish.configure(kind,forms[form_index],null)
			ActorContact.enter(stage,fish,stage.to_global(right*cell*index+Vector3.UP*lift))
			fish.set_physics_process(false)
			fish.turn_to(str(directions[(group*FACING_GROUP_STEP+index*FACING_SLOT_STEP) % directions.size()]))
			fish.show_pose(part,poses/2 if slot==0 else poses-1)
			shown.append(fish)
			items.append({"name":kind,"kind":"creature","node":fish,"shadow":null,"model_m":-1.0,
				"width_m":cell,"screen_m":cell,"below_m":0.0,"true_m":1.0,"elevation":0.0})

## The forms of the thing flung `kind` (PER_GROUP of them) hanging in their
## flight, their physics stopped, side by side.
func _flung(kind: String) -> void:
	var spec := ProjectileSpec.of(kind)
	var element := str(FLUNG[kind])
	for slot in range(PER_GROUP):
		var thing := MobProjectile.made(spec,slot,element,Entity.ELEMENT_TINTS.get(element,Color.WHITE))
		var at := stage.to_global(right*KIND_CELL_M*slot+Vector3.UP*FLUNG_HEIGHT)
		stage.add_child(thing)
		thing.launch(null,at,at+toward*FLUNG_REACH,1.0,[],"sheets",1.0)
		thing.set_physics_process(false)
		if thing.visual!=null:
			thing.visual.pause()
			thing.visual.frame = mini(FLUNG_FRAME,thing.visual.sprite_frames.get_frame_count(thing.visual.animation)-1)
		if dark and thing.light!=null: EffectLights.want(thing.light,0.0)
		shown.append(thing)
		items.append({"name":kind,"kind":"flung","node":thing,"shadow":null,"model_m":-1.0,
			"width_m":KIND_CELL_M,"screen_m":KIND_CELL_M,"below_m":0.0,"true_m":1.0,"elevation":FLUNG_HEIGHT})

func _ground(x: float, z: float, _from_y: float = 0.0) -> Dictionary:
	return {"position":Vector3(x,0.0,z),"normal":Vector3.UP}

static func _texture_megabytes() -> float:
	return Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)/MEGABYTE

## Builds the plain library and every form's (Creature.library_of, on the
## main thread): "<folder> <ms> ms, <n> textures" each.
func _build_forms() -> String:
	# The plain one first: a form's folder is read from its data.
	var rows: PackedStringArray = [_build_timed(SlimeMotion.DATA_ROOT)]
	for element: String in Entity.BASE_ELEMENTS+Entity.SPECIAL_ELEMENTS:
		var form_root := SlimeForm.root(SlimeMotion.DATA_ROOT,element)
		if not Creature._libraries.has(form_root): rows.append(_build_timed(form_root))
	return ", ".join(rows)

func _build_timed(library_root: String) -> String:
	var began := Time.get_ticks_usec()
	var library: Dictionary = Creature.library_of(library_root)
	var took := (Time.get_ticks_usec()-began)/1000.0
	return "%s %.0f ms, %d textures" % [library_root.trim_suffix("/").get_file(),took,_textures(library.frames)]

## The distinct textures a library's frames are drawn from: a sheet's pages,
## or every single frame.
static func _textures(frames: SpriteFrames) -> int:
	var drawn_from := {}
	for clip: String in frames.get_animation_names():
		for index in range(frames.get_frame_count(clip)):
			var texture := frames.get_frame_texture(clip,index)
			drawn_from[(texture as SheetFrame).page if texture is SheetFrame else texture] = true
	return drawn_from.size()

## The views a slime layout is shot in, each the items it frames: the whole
## grid, or (`texel`) TEXEL_VIEW_ELEMENTS columns by TEXEL_VIEW_POSES rows each
## (_slime_grid lays them out element by element, a pose a row).
func _views(texel: bool) -> Array:
	if not texel: return [items.duplicate()]
	var views := {}
	for index in range(items.size()):
		var view := (index/POSES.size()/TEXEL_VIEW_ELEMENTS)*ceili(float(POSES.size())/TEXEL_VIEW_POSES)+(index%POSES.size())/TEXEL_VIEW_POSES
		if not views.has(view): views[view] = []
		(views[view] as Array).append(items[index])
	return views.values()

## The slimes of a pass on the grid; `items` names them for the camera.
func _slime_grid(size_classes: bool) -> void:
	items.clear()
	var elements: Array = [""]+Entity.BASE_ELEMENTS+Entity.SPECIAL_ELEMENTS
	var pitch := CELL_M/sin_e
	for element_index in range(elements.size()):
		for pose_index in range(POSES.size()):
			var pose: Array = POSES[pose_index]
			var slime := SlimeMotion.new()
			stage.add_child(slime)
			slime.set_physics_process(false)
			slime.set_body_scale(SIZE_CLASSES[(element_index+pose_index) % SIZE_CLASSES.size()] if size_classes else 1.0)
			slime.set_element(str(elements[element_index]))
			slime.facing = str(pose[2])
			slime.state = str(pose[0])
			var times: Array = slime.data.timing_ms[slime.state]
			var before := 0.0
			for i in range(int(pose[1])): before += float(times[i])
			slime.time_ms = before+1.0
			slime.height_px = float(slime.data.height_px[slime.state][int(pose[1])])
			slime.position = -toward*pitch*pose_index+right*CELL_M*element_index
			slime.render_pose()
			slimes.append(slime)
			items.append({"name":"slime","kind":"slime","node":slime,"shadow":slime.contact_shadow,"model_m":-1.0,
				"width_m":CELL_M,"screen_m":CELL_M,"below_m":0.0,"true_m":1.0,"elevation":0.0})

## What the three passes of one shot differ by.
func _compare(key: String, passes: Dictionary) -> void:
	var sheets: Image = passes["sheets"]
	var frames: Image = passes["frames"]
	var again: Image = passes["sheets_again"]
	if sheets.get_data()==frames.get_data() and sheets.get_data()==again.get_data():
		print("SHEET COMPARE %s: the three passes are identical" % key)
		return
	differing.append(key)
	var unlike := 0
	var noise := 0
	var own := 0
	var strong := 0
	var marks := Image.create_empty(sheets.get_width(),sheets.get_height(),false,Image.FORMAT_RGBA8)
	for y in range(sheets.get_height()):
		for x in range(sheets.get_width()):
			var a := sheets.get_pixel(x,y)
			var b := frames.get_pixel(x,y)
			var c := again.get_pixel(x,y)
			marks.set_pixel(x,y,Color(a.r*0.3,a.g*0.3,a.b*0.3,1.0))
			if a!=c: noise += 1
			if a==b: continue
			unlike += 1
			if a!=c: continue
			own += 1
			var step := maxf(maxf(absf(a.r-b.r),absf(a.g-b.g)),absf(a.b-b.b))*255.0
			if step>STRONG_STEP: strong += 1
			marks.set_pixel(x,y,Color(1,0,1,1) if step>STRONG_STEP else Color(0,1,1,1))
	marks.save_png("%s/%s_difference.png" % [directory,key])
	print("SHEET COMPARE %s: sheets against frames %d pixels of %d, sheets against sheets again %d; the sheets' own (both sheet passes agree, the frames differ) %d, of them over a step of %d: %d" % [
		key,unlike,sheets.get_width()*sheets.get_height(),noise,own,STRONG_STEP,strong])
