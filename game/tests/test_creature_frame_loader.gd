extends SceneTree
## The creature frame loader (performance package 2, 2026-10-09), on data
## only: it names exactly the frames each creature's library builds from,
## every one of them exists, and a headless run answers a request at once.

const ROOTS: Array[String] = [Moosling.DATA_ROOT,Fadenfuchs.DATA_ROOT,Fadenfuchs.JUVENILE_DATA_ROOT,SlimeMotion.DATA_ROOT,
	Glutkaefer.DATA_ROOT,Eisschnepfe.DATA_ROOT,Kieselmolch.DATA_ROOT]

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
	# The frames a library builds from are the ones the loader names.
	var library: Dictionary = FragmentMob._library(SlimeMotion.DATA_ROOT)
	var built := 0
	for animation: StringName in (library.frames as SpriteFrames).get_animation_names():
		built += (library.frames as SpriteFrames).get_frame_count(animation)
	check(built==CreatureFrameLoader.frame_paths(SlimeMotion.DATA_ROOT).size(),"the slime's library builds from the named frames")
	check(CreatureFrameLoader.frame_paths("res://assets/runtime/creatures/none/").is_empty(),"a missing library names no frames")
	var loader := CreatureFrameLoader.new()
	root.add_child(loader)
	var called := [0]
	loader.request([SlimeMotion.DATA_ROOT],func() -> void: called[0] += 1)
	check(called[0]==1 and loader.loaded(SlimeMotion.DATA_ROOT),"a headless request runs at once")
	loader.queue_free()
	print("CREATURE FRAME LOADER: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)
