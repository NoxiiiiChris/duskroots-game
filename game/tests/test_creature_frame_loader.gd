extends SceneTree
## The creature frame loader (performance package 2, 2026-10-09), on data
## only: it names exactly the textures each creature's library builds from
## (its frames, or the pages of its sheets), every one of them exists, and a
## headless run answers a request at once. What a creature flings is loaded
## with it: a projectile's library was built in the tick of its first launch.

const ROOTS: Array[String] = [Moosling.DATA_ROOT,Fadenfuchs.DATA_ROOT,Fadenfuchs.JUVENILE_DATA_ROOT,SlimeMotion.DATA_ROOT,
	Glutkaefer.DATA_ROOT,Eisschnepfe.DATA_ROOT,Kieselmolch.DATA_ROOT,
	GelLump.DATA_ROOT,IceShard.DATA_ROOT,RockSplinter.DATA_ROOT,WebLump.DATA_ROOT]
## The kind that flings each projectile (FragmentSpawner.KINDS).
const FLUNG := {"eisschnepfe":IceShard.DATA_ROOT,Erzknacker.KIND:RockSplinter.DATA_ROOT,Hohlspinne.KIND:WebLump.DATA_ROOT}

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	for root: String in ROOTS:
		if not FragmentMob.library_exists(root): continue
		var paths := CreatureFrameLoader.frame_paths(root)
		check(not paths.is_empty(),root+": the library names frames")
		var missing := 0
		for path: String in paths:
			if not ResourceLoader.exists(path): missing += 1
		check(missing==0,root+": every named frame exists (%d missing)" % missing)
	# The textures a library builds from are the ones the loader names: the
	# pages of its sheets (package 6s), and a file a frame without them.
	var default_enabled := CreatureSheets.enabled
	for sheets: bool in [true,false]:
		CreatureSheets.enabled = sheets
		var library: Dictionary = FragmentMob.build_library(SlimeMotion.DATA_ROOT)
		var built := 0
		var read := {}
		for animation: StringName in (library.frames as SpriteFrames).get_animation_names():
			for index in range((library.frames as SpriteFrames).get_frame_count(animation)):
				built += 1
				var texture := (library.frames as SpriteFrames).get_frame_texture(animation,index)
				read[(texture as AtlasTexture).atlas.resource_path if texture is AtlasTexture else texture.resource_path] = true
		var named := CreatureFrameLoader.frame_paths(SlimeMotion.DATA_ROOT)
		check(built>0 and named.size()==read.size() and Array(named).all(func(path: String) -> bool: return read.has(path)),
			"the slime's library builds from the named textures (%s)" % ("its sheets" if sheets else "its single frames"))
		check((named.size()<built)==sheets,"the loader names %s" % ("pages, fewer than the frames" if sheets else "a file a frame"))
	CreatureSheets.enabled = default_enabled
	check(CreatureFrameLoader.frame_paths("res://assets/runtime/creatures/none/").is_empty(),"a missing library names no frames")
	for kind: String in FragmentSpawner.KINDS:
		var needed := FragmentSpawner.roots(kind)
		check(needed[0]==str(FragmentSpawner.KINDS[kind].root) and needed.size()==(2 if FLUNG.has(kind) else 1) and (not FLUNG.has(kind) or needed[1]==FLUNG[kind]),
			kind+": its library is asked for with that of what it flings (%s)" % str(needed))
	var slime: Array[String] = ["",""]
	var slimes := MobDirector.slime_roots(slime)
	check(slimes==([SlimeMotion.DATA_ROOT,GelLump.DATA_ROOT] as Array[String]),"a Slime group's libraries are each form's once and the lump it spits (%s)" % str(slimes))
	var loader := CreatureFrameLoader.new()
	root.add_child(loader)
	var called := [0]
	loader.request([SlimeMotion.DATA_ROOT],func() -> void: called[0] += 1)
	check(called[0]==1 and loader.loaded(SlimeMotion.DATA_ROOT),"a headless request runs at once")
	# A library is built on a worker once its frames are loaded and adopted
	# on the main thread: the waiting call runs with the creature's class
	# holding it (package 5b). The frames are loaded here, as the loader's
	# threads would have.
	var kept := []
	var named := CreatureFrameLoader.frame_paths(Kieselmolch.DATA_ROOT)
	for path: String in named: kept.append(load(path))
	check(not FragmentMob._libraries.has(Kieselmolch.DATA_ROOT),"the Kieselmolch's library is not built yet")
	loader.threaded = true
	loader._libraries[Kieselmolch.DATA_ROOT] = {"paths":named,"next":named.size(),"kept":kept,"open":0,"failed":false,"task":CreatureFrameLoader.NO_TASK,"built":[null],"ready":false}
	var ran := [false,false]
	loader.request([Kieselmolch.DATA_ROOT],func() -> void:
		ran[0] = true
		ran[1] = FragmentMob._libraries.has(Kieselmolch.DATA_ROOT))
	check(not ran[0],"the call waits for the library's build")
	var waited := Time.get_ticks_msec()
	while not ran[0] and Time.get_ticks_msec()-waited<20000: await process_frame
	check(ran[0] and ran[1],"the call runs once the library is adopted")
	var worker_built: Dictionary = FragmentMob._library(Kieselmolch.DATA_ROOT)
	var direct: Dictionary = FragmentMob.build_library(Kieselmolch.DATA_ROOT)
	var theirs := worker_built.frames as SpriteFrames
	var ours := direct.frames as SpriteFrames
	var same: bool = worker_built.data==direct.data and worker_built.cycle_seconds==direct.cycle_seconds and theirs.get_animation_names()==ours.get_animation_names()
	for animation: StringName in ours.get_animation_names():
		same = same and theirs.has_animation(animation) and theirs.get_frame_count(animation)==ours.get_frame_count(animation)
		for index in range(ours.get_frame_count(animation)):
			same = same and theirs.get_frame_texture(animation,index)==ours.get_frame_texture(animation,index) and is_equal_approx(theirs.get_frame_duration(animation,index),ours.get_frame_duration(animation,index))
	check(same,"the worker's library equals one built on the main thread, frame for frame")
	FragmentMob.adopt_library(Kieselmolch.DATA_ROOT,direct)
	check(FragmentMob._library(Kieselmolch.DATA_ROOT)==worker_built,"a library held already is not replaced")
	# A library with a failed frame is not built on a worker: its class
	# builds it on the main thread, failing closed as before.
	var ember := CreatureFrameLoader.frame_paths(Glutkaefer.DATA_ROOT)
	loader._libraries[Glutkaefer.DATA_ROOT] = {"paths":ember,"next":ember.size(),"kept":[],"open":0,"failed":true,"task":CreatureFrameLoader.NO_TASK,"built":[null],"ready":false}
	var left := [false]
	loader.request([Glutkaefer.DATA_ROOT],func() -> void: left[0] = true)
	waited = Time.get_ticks_msec()
	while not left[0] and Time.get_ticks_msec()-waited<20000: await process_frame
	check(left[0] and int(loader._libraries[Glutkaefer.DATA_ROOT].task)==CreatureFrameLoader.NO_TASK and not FragmentMob._libraries.has(Glutkaefer.DATA_ROOT),"a library with a failed frame is left to its class")
	# The Moosling's and the fox's builders give what their classes hold.
	var moosling: Array = Moosling.build_library(Moosling.DATA_ROOT)
	var counted := 0
	for animation: StringName in (moosling[1] as SpriteFrames).get_animation_names(): counted += (moosling[1] as SpriteFrames).get_frame_count(animation)
	check(counted==CreatureFrameLoader.frame_paths(Moosling.DATA_ROOT).size(),"the Moosling's builder takes every named frame")
	var fox := Fadenfuchs.build_sprite_set(Fadenfuchs.DATA_ROOT)
	Fadenfuchs.adopt_sprite_set(Fadenfuchs.DATA_ROOT,fox)
	check(Fadenfuchs.sprite_set(Fadenfuchs.DATA_ROOT)==fox and fox.frames.get_animation_names().size()>0,"the fox's class holds an adopted sprite set")
	loader.queue_free()
	print("CREATURE FRAME LOADER: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)
