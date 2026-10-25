extends "res://tests/capture_sheet_compare.gd"
## The picture of the spells' sheets against the picture of their single
## frames (bolt v2 step 2; the art gate of their release, a tool, not a
## test): every spell library the game plays or is to play (SPELL_ROOTS) a
## group a clip, its clip in two poses and facings on SpellSprites' pooled
## sprites with the depth and the passes the game gives it (plain, the fire
## pair, a bolt's aura), drawn in one process with the clocks stopped, first
## from the sheets, then from the single frames, then from the sheets again,
## by day and by night (capture_sheet_compare's passes and comparison). The
## candidates are read from their sheets on trial (CreatureSheets.trial),
## and a pass that shows another backend than its own fails.
## A library the bolt flies with (its ProjectileSpec, element_bolt) also
## shows a group FLIGHT_GROUP: two bolts hanging in their flight, drawn by
## MobProjectile's own look as the game draws the core.
## Usage: Godot --path game --script res://tests/capture_spell_sheet_compare.gd [-- --only=<library>] [--no-effect-lights]
## (`--only=bolt_flame` keeps the libraries whose folder name it is; `--flight-only` shows the flight
## groups alone.)
## Writes artifacts/sheet-compare/spells/<library>_<version>_<clip>_<shot>_sheets.png, the other passes'
## pictures and a difference picture where passes differ, and prints the counts. Exits 1 when any shot
## differs between its passes, a pass shows another backend, a shot does not show its whole group or a
## library shows nothing. Windowed, with the coord lock `measuring`.

const SPELLS := "res://assets/runtime/spells/"
const ELEMENT_LIBRARIES: Array[String] = ["bolt_%s/v1/","bolt_%s/v2/","impact_%s/v1/"]
const OWN_LIBRARIES: Array[String] = ["erdstoss_spikes/v2/","glutatem/v1/","rift_smoke/v1/","break_dust/v1/"]
## The kinds whose clips rise from the ground (sorted at their base in the game).
const GROUNDED_KINDS: Array[String] = ["impact","spikes","smoke","dust"]
## Where a clip in the air hangs (m), as a bolt at the hand.
const AIR_HEIGHT := 0.6
## The shares of a clip's poses shown, one a slot.
const POSE_SHARES: Array[float] = [0.34,0.67]
## The group of a library's bolts in flight (MobProjectile's look).
const FLIGHT_GROUP := "flight"

## The spell libraries compared, `--only` kept.
static func spell_roots(only: String) -> Array[String]:
	var roots: Array[String] = []
	for library: String in ELEMENT_LIBRARIES:
		for element: String in Entity.BASE_ELEMENTS+Entity.SPECIAL_ELEMENTS: roots.append(SPELLS+library % element)
	for library: String in OWN_LIBRARIES: roots.append(SPELLS+library)
	return roots.filter(func(root_path: String) -> bool: return only.is_empty() or root_path.trim_prefix(SPELLS).get_slice("/",0)==only)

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
	var only := ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--only="): only = argument.trim_prefix("--only=")
	dark = "--no-effect-lights" in OS.get_cmdline_user_args()
	var flight_only := "--flight-only" in OS.get_cmdline_user_args()
	directory = ProjectSettings.globalize_path("res://../artifacts/sheet-compare/spells")
	DirAccess.make_dir_recursive_absolute(directory)
	var candidates := spell_roots(only)
	if flight_only: candidates = candidates.filter(func(root_path: String) -> bool: return not _bolt_element(root_path).is_empty())
	if candidates.is_empty():
		print("SPELL_SHEET_COMPARE FAIL: no library %s" % only)
		quit(1)
		return
	var default_enabled := CreatureSheets.enabled
	for candidate: String in candidates:
		if not FileAccess.file_exists(candidate+CreatureSheets.TABLE): differing.append(candidate+" (no sheets)")
		CreatureSheets.trial[candidate] = true
	var loader := CreatureFrameLoader.of(root)
	var framings := {"game":float(app.camera.size),"texel":0.0}
	for i in range(SETTLE_FRAMES): await process_frame
	# The clocks stand from here on: the shaders' TIME and every node's delta.
	Engine.time_scale = 0.0
	var groups := 0
	for candidate: String in candidates:
		var clips: Array[String] = [FLIGHT_GROUP]
		if not flight_only: clips = _clips_of(candidate)
		if clips.is_empty(): differing.append(candidate+" (nothing shown: its library did not load)")
		for clip: String in clips:
			groups += 1
			var name_of := "%s_%s" % [candidate.trim_prefix(SPELLS).trim_suffix("/").replace("/","_"),clip]
			var shots := {}
			for index in range(PASSES.size()):
				var pass_name: String = PASSES[index][0]
				CreatureSheets.enabled = bool(PASSES[index][1])
				Creature._libraries.clear()
				for i in range(FREE_FRAMES): await process_frame
				var holder := Node3D.new()
				stage.add_child(holder)
				var sprites := SpellSprites.of(holder,loader)
				var shown_sprites := _flight(holder,candidate) if clip==FLIGHT_GROUP else _clip_grid(sprites,candidate,clip)
				if floor_node==null: _add_floor()
				for i in range(SPAWN_FRAMES): await process_frame
				framings["texel"] = VIEWPORT.y*shown_sprites[0].pixel_size if not shown_sprites.is_empty() else VIEWPORT.y*SlimeMotion.PIXEL_SIZE
				var cells := 0
				for sprite: AnimatedSprite3D in shown_sprites:
					if FrameReader.shown_by(sprite) is SheetFrame: cells += 1
				# A pass that does not show what it compares fails (three passes of frames would match each other).
				if shown_sprites.size()!=POSE_SHARES.size() or cells!=(shown_sprites.size() if bool(PASSES[index][1]) else 0):
					differing.append("%s_%s shows the wrong backend (%d of %d cells)" % [name_of,pass_name,cells,shown_sprites.size()])
				for framing: String in framings:
					forced_size = float(framings[framing])
					clipped = false
					_frame_camera()
					for night: float in [DAY,NIGHT]:
						_atmosphere(night)
						var key := "%s_%s_%s" % [name_of,framing,"night" if night>0.5 else "day"]
						# A shot that does not show its whole group proves nothing: the gate fails.
						if clipped and index==0: differing.append(key+" (clipped)")
						var image := await _frame_image()
						if index==0: image.save_png("%s/%s_%s.png" % [directory,key,pass_name])
						if not shots.has(key): shots[key] = {}
						shots[key][pass_name] = image
				holder.queue_free()
				items.clear()
				for i in range(SPAWN_FRAMES): await process_frame
			for key: String in shots:
				var before := differing.size()
				_compare(key,shots[key])
				# The other passes' pictures are kept where they differ.
				if differing.size()>before:
					for pass_name: String in ["frames","sheets_again"]: (shots[key][pass_name] as Image).save_png("%s/%s_%s.png" % [directory,key,pass_name])
	CreatureSheets.enabled = default_enabled
	for candidate: String in candidates: CreatureSheets.trial.erase(candidate)
	Creature._libraries.clear()
	Engine.time_scale = 1.0
	print("SPELL_SHEET_COMPARE %s (%d libraries, %d groups)" % ["PASS" if differing.is_empty() else "FAIL: "+", ".join(differing),candidates.size(),groups])
	quit(0 if differing.is_empty() else 1)

## The clips of the library in `library_root`, sorted ([] when it does not load).
func _clips_of(library_root: String) -> Array[String]:
	var library: Dictionary = Creature.library_of(library_root)
	var clips: Array[String] = []
	if not LookContract.loaded(library): return clips
	for clip: String in (library.data.get("timing_ms",{}) as Dictionary): clips.append(clip)
	clips.sort()
	if not _bolt_element(library_root).is_empty(): clips.append(FLIGHT_GROUP)
	return clips

## The element whose bolt flies with the library in `library_root` ("": none).
static func _bolt_element(library_root: String) -> String:
	var spec := BoltSpell.bolt_spec()
	for element: String in Entity.BASE_ELEMENTS+Entity.SPECIAL_ELEMENTS:
		if spec!=null and spec.root_for(element)==library_root: return element
	return ""

## Two bolts of the library in `library_root` hanging in their flight under
## `holder`, their physics stopped, side by side; `items` names them. Their
## sprites, as the game draws the core (MobProjectile's look).
func _flight(holder: Node3D, library_root: String) -> Array[AnimatedSprite3D]:
	items.clear()
	var placed: Array[AnimatedSprite3D] = []
	var element := _bolt_element(library_root)
	for slot in range(POSE_SHARES.size()):
		var at := stage.to_global(right*KIND_CELL_M*slot+Vector3.UP*AIR_HEIGHT)
		var bolt := MobProjectile.made(BoltSpell.bolt_spec())
		holder.add_child(bolt)
		var heading := toward.rotated(Vector3.UP,TAU*float(slot*FACING_SLOT_STEP)/float(OctantFacing.DIRECTIONS.size()))
		bolt.fly(BoltSpell.launch_for(SpellBook.spec("element_bolt"),holder,at,heading,at+heading*KIND_CELL_M,element))
		bolt.set_physics_process(false)
		if bolt.visual!=null and bolt.visual.sprite_frames!=null:
			bolt.visual.pause()
			var count := bolt.visual.sprite_frames.get_frame_count(bolt.visual.animation)
			bolt.visual.frame = mini(floori(POSE_SHARES[slot]*count),count-1)
			placed.append(bolt.visual)
		if dark and bolt.light!=null: EffectLights.want(bolt.light,0.0)
		items.append({"name":FLIGHT_GROUP,"kind":"flung","node":bolt,"shadow":null,"model_m":-1.0,
			"width_m":KIND_CELL_M,"screen_m":KIND_CELL_M,"below_m":0.0,"true_m":1.0,"elevation":AIR_HEIGHT})
	return placed

## `clip` of `library_root` on two of `sprites`' pooled sprites side by side,
## each in its own pose and facing, stopped there; `items` names them.
func _clip_grid(sprites: SpellSprites, library_root: String, clip: String) -> Array[AnimatedSprite3D]:
	items.clear()
	var placed: Array[AnimatedSprite3D] = []
	var library: Dictionary = Creature.library_of(library_root)
	if not LookContract.loaded(library): return placed
	var data: Dictionary = library.data
	var runtime: Dictionary = data.get("runtime",{})
	var aura := clip==str(runtime.get("aura_clip",""))
	var depth := SpellSprites.Depth.UPRIGHT
	if clip==str(runtime.get("mark_clip","")): depth = SpellSprites.Depth.FLAT
	elif str(data.get("kind","")) in GROUNDED_KINDS: depth = SpellSprites.Depth.GROUNDED
	var height := AIR_HEIGHT if depth==SpellSprites.Depth.UPRIGHT else 0.0
	var directions: Array = data.directions
	for slot in range(POSE_SHARES.size()):
		var at := stage.to_global(right*KIND_CELL_M*slot+Vector3.UP*height)
		var facing := str(directions[(slot*FACING_SLOT_STEP) % directions.size()])
		var sprite := sprites.start_clip(library_root,clip,at,toward,depth,true,aura)
		if sprite==null: continue
		var animation := clip+"_"+facing
		if sprite.sprite_frames.has_animation(animation): sprite.animation = animation
		sprite.pause()
		sprite.frame = mini(floori(POSE_SHARES[slot]*sprite.sprite_frames.get_frame_count(sprite.animation)),sprite.sprite_frames.get_frame_count(sprite.animation)-1)
		if aura: sprite.modulate.a = float(runtime.get("aura_alpha",1.0))
		var light: OmniLight3D = sprite.get_meta(SpellSprites.LIGHT_META) if sprite.has_meta(SpellSprites.LIGHT_META) else null
		if dark and light!=null: EffectLights.want(light,0.0)
		placed.append(sprite)
		items.append({"name":clip,"kind":"flung","node":sprite,"shadow":null,"model_m":-1.0,
			"width_m":KIND_CELL_M,"screen_m":KIND_CELL_M,"below_m":0.0,"true_m":1.0,"elevation":height})
	return placed
