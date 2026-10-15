extends SceneTree
## The creature frame loader (performance package 2, 2026-10-09), on data
## only: it names exactly the textures each creature's library builds from
## (its frames, or the pages of its sheets), every one of them exists, and a
## headless run answers a request at once. What a creature flings is loaded
## with it: a projectile's library was built in the tick of its first launch.
## The rule for every creature (user 2026-10-13): a library comes through a
## request. A class's own build on the main thread is noted, a root no
## request named is kept as unannounced; a cave's plan names every kind's
## library and its fling's; an Ancient's and an Elemental's library is
## built whole by the loader's builder (every ground set, every layer); and
## no script outside the known builders makes sprite frames of its own.

const ROOTS: Array[String] = [Moosling.DATA_ROOT,Fadenfuchs.DATA_ROOT,Fadenfuchs.JUVENILE_DATA_ROOT,SlimeMotion.DATA_ROOT,
	Glutkaefer.DATA_ROOT,Eisschnepfe.DATA_ROOT,Kieselmolch.DATA_ROOT,
	GelLump.DATA_ROOT,IceShard.DATA_ROOT,RockSplinter.DATA_ROOT,WebLump.DATA_ROOT]
## The scripts that build a library's SpriteFrames: `true` where a creature's
## class builds on first use and so must say it to the loader. A new builder
## belongs in one of these, or here with its request path. The loader and the
## director only hand a class's builder on (`false`, like the shared makers).
const BUILDERS := {"res://scripts/entities/mobs/fragment_mob.gd":true,"res://scripts/entities/mobs/moosling.gd":true,
	"res://scripts/entities/mobs/fadenfuchs.gd":true,"res://scripts/entities/ancients/ancient_look.gd":true,
	"res://scripts/entities/elementals/elemental_piece.gd":true,"res://scripts/presentation/sprite_animation_system.gd":false,
	"res://scripts/assets/asset_loader.gd":false,"res://scripts/entities/mobs/creature_frame_loader.gd":false,
	"res://scripts/entities/mobs/mob_director.gd":false}
## What makes sprite frames: the shared makers, a class's own builder called,
## and one named to be called elsewhere.
const BUILDER_CALLS: Array[String] = ["SpriteFrames.new(","build_image_sequences(","build_sheet_sequences(","build_atlas(","_add_strip(","layer_frames_of(","fx_frames_of(",
	"build_library(","build_sprite_set(",".build_library",".build_sprite_set"]
## The functions that are a library's build itself: a maker called in one of
## them is that build; called in any other function it is a build on use.
const BUILD_FUNCTIONS: Array[String] = ["build_library","build_sprite_set","fx_frames_of","layer_frames_of","_add_strip","build_atlas","build_image_sequences","build_sheet_sequences"]
const BUILT_ON_USE := "CreatureFrameLoader.built_on_use("
const SCRIPTS := "res://scripts"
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

## A build with no request before it is kept; one after a request is not.
func guard(loader: CreatureFrameLoader) -> void:
	if FragmentMob.library_exists(IceShard.DATA_ROOT):
		check(not CreatureFrameLoader.unannounced.has(IceShard.DATA_ROOT),"a library nobody built is not noted")
		FragmentMob._library(IceShard.DATA_ROOT)
		check(CreatureFrameLoader.unannounced.has(IceShard.DATA_ROOT),"a library a class builds with no request before it is kept as unannounced")
	if FragmentMob.library_exists(WebLump.DATA_ROOT):
		loader.request([WebLump.DATA_ROOT] as Array[String],func() -> void: pass)
		FragmentMob._library(WebLump.DATA_ROOT)
		check(not CreatureFrameLoader.unannounced.has(WebLump.DATA_ROOT) and not CreatureFrameLoader.late.has(WebLump.DATA_ROOT),"a library built after its request is not (a run without threads builds it there)")
	var plan: Array[Dictionary] = []
	for kind: String in FragmentSpawner.KINDS: plan.append({"kind":kind})
	plan.append({"kind":"none"})
	var needed := FragmentSpawner.plan_roots(plan)
	var named := true
	for kind: String in FragmentSpawner.KINDS:
		for root: String in FragmentSpawner.roots(kind): named = named and needed.count(root)==1
	check(named and needed.has(RockSplinter.DATA_ROOT) and needed.has(WebLump.DATA_ROOT),"a cave's plan names each kind's library and its fling's once (%d)" % needed.size())

## An Ancient's and an Elemental's library: its strips exist, the loader's
## builder makes all of it, and a figure then builds nothing.
func figures() -> void:
	var roots := {}
	for id: String in AncientActor.VERSIONS: roots[AncientActor.data_root(id)] = AncientActor.SCHEMA
	for element: String in ElementalActor.VERSIONS: roots[ElementalActor.data_root(element)] = ElementalActor.SCHEMA
	for root: String in roots:
		if not FileAccess.file_exists(root+"library.json"): continue
		var paths := AncientLook.strip_paths(root)
		check(not paths.is_empty() and Array(paths).all(func(path: String) -> bool: return ResourceLoader.exists(path)),root+": its strips are named and exist (%d)" % paths.size())
		var built := AncientLook.build_library(root,int(roots[root]),true)
		var data: Dictionary = built.data
		var grounds: Array = data.fx.grounds
		var layers := {}
		if data.has("layers"):
			for clip_key: String in data.layers.frames:
				for layer: String in data.layers.frames[clip_key]: layers[layer] = true
		check(built.body!=null and grounds.all(func(ground: Variant) -> bool: return built.fx.has(str(ground))) and built.layers.size()==layers.size(),
			root+": the loader's builder makes the body, every ground set and every layer (%d, %d)" % [built.fx.size(),built.layers.size()])
		AncientLook.adopt_library(root,built)
		var held := AncientLook.library(root,int(roots[root]))
		var shown := true
		for layer: String in layers: shown = shown and ElementalPiece._frames_of(root,data,layer)==built.layers[layer]
		check(held==built and shown and not CreatureFrameLoader.unannounced.has(root),root+": a figure takes the adopted library and builds nothing itself")
		# A figure that spawned past the loader holds the body alone and builds
		# each ground set where it first stands: both are noted, and a library
		# built ahead completes the one held.
		AncientLook._libraries.erase(root)
		var partial := AncientLook.library(root,int(roots[root]))
		var first_use := _noted(root)
		var look := AncientLook.new()
		look.root = root
		look.data = partial.data
		look._fx_frames(str(grounds[0]) if not grounds.is_empty() else str(data.fx.default_ground))
		for part: Node in [look.visual,look.fx_visual,look.light,look]: part.free()
		check(first_use and partial.fx.size()==1 and _noted(root),root+": a library built on first use and a ground set built after it are both noted")
		AncientLook.adopt_library(root,built)
		check(AncientLook.library(root,int(roots[root]))==partial and partial.fx.size()==built.fx.size() and partial.layers.size()==built.layers.size(),
			root+": a library built ahead completes the one a figure holds (%d, %d)" % [partial.fx.size(),partial.layers.size()])

## Whether `root` is on the list of builds with no request before them; taken off it.
func _noted(root: String) -> bool:
	var at := CreatureFrameLoader.unannounced.find(root)
	if at>=0: CreatureFrameLoader.unannounced.remove_at(at)
	return at>=0

## No script but the known builders makes a library's sprite frames, and a
## creature's class says so to the loader in every function that builds on
## first use (a marker somewhere in its file is not enough: AncientLook built
## a ground set in play unnoted, 2026-10-13).
func sources() -> void:
	var strangers := PackedStringArray()
	var silent := PackedStringArray()
	for path: String in _scripts(SCRIPTS):
		var functions := _functions(FileAccess.get_file_as_string(path))
		var builds := functions.values().any(_builds)
		if builds and not BUILDERS.has(path): strangers.append(path)
		if not BUILDERS.get(path,false): continue
		for function: String in functions:
			if not BUILD_FUNCTIONS.has(function) and _builds(functions[function]) and not str(functions[function]).contains(BUILT_ON_USE):
				silent.append("%s: %s" % [path.get_file(),function])
	check(strangers.is_empty(),"no script outside the known builders builds sprite frames (%s): a creature's library goes through CreatureFrameLoader" % ", ".join(strangers))
	check(silent.is_empty(),"a class says so to the loader wherever it builds its library on first use (%s)" % ", ".join(silent))
	# The scan tells a build on use from the build itself; a marker in a
	# line's comment does not count (Codex, read j of 2026-10-14), a # in a
	# string does not end the code. It reads the whole file, not line by line:
	# a string may run over lines and hide nothing, and neither a build nor
	# the marker counts inside a string (Codex, read k1 of 2026-10-15).
	var probe := _functions("static func build_library(root: String) -> void:\n\tSpriteFrames.new()\nfunc show() -> void:\n\t# fx_frames_of(a,b,c)\n\tpass\nfunc late() -> void:\n\tfx_frames_of(a,b,c)\n"
		+"func noted() -> void:\n\tfx_frames_of(a,b,c) # CreatureFrameLoader.built_on_use(root)\nfunc tinted() -> void:\n\tvar tint := \"#fff\"; fx_frames_of(a,b,c)\n"
		+"func hidden() -> void:\n\tvar text := \"\"\"\n#\"\"\"; SpriteFrames.new()\n"
		+"func quoted() -> void:\n\tfx_frames_of(a,b,c); push_warning(\"CreatureFrameLoader.built_on_use(root)\")\n"
		+"func named() -> void:\n\tprint('SpriteFrames.new() and fx_frames_of(a,b,c)')\n"
		+"func multi() -> void:\n\tvar t := \"\"\"\n# no comment\nfunc fake() -> void:\n\"\"\"\n\tfx_frames_of(a,b,c)\n")
	check(_builds(probe["build_library"]) and not _builds(probe["show"]) and _builds(probe["late"]) and _builds(probe["noted"]) and not str(probe["noted"]).contains(BUILT_ON_USE)
		and _builds(probe["tinted"]),"the scan reads a file function by function, comment lines and a line's comment left out")
	check(_builds(probe.get("hidden","")) and _builds(probe.get("quoted","")) and not str(probe.get("quoted","")).contains(BUILT_ON_USE) and not _builds(probe.get("named",""))
		and _builds(probe.get("multi","")) and not probe.has("fake") and probe.size()==9,
		"a string over lines hides no build, and neither a build nor the marker counts inside a string (%s)" % ", ".join(PackedStringArray(probe.keys())))

func _builds(code: String) -> bool:
	return BUILDER_CALLS.any(func(call: String) -> bool: return code.contains(call))

## A script's code by function (what stands before the first one under ""),
## without its comments and with its strings' text blanked (_code_of).
static func _functions(code: String) -> Dictionary:
	var found := {"":""}
	var current := ""
	for line: String in _code_of(code).split("\n"):
		if line.strip_edges().is_empty(): continue
		var head := line.trim_prefix("static ")
		if head.begins_with("func "):
			current = head.trim_prefix("func ").get_slice("(",0)
			found[current] = ""
		found[current] += line+"\n"
	if str(found[""]).is_empty(): found.erase("")
	return found

## The tokens of a script that are not code, in the order a reader meets
## them: a string over lines ("""...""" or '''...'''), a string on one line
## (its escapes read), a comment.
static var _not_code: RegEx

## A script's code without its comments and with every string's text
## blanked (its quotes and line breaks kept), read over the whole file: a
## string may run over lines, a # inside one ends nothing, and neither a
## build nor the marker counts inside a string.
static func _code_of(code: String) -> String:
	if _not_code==null:
		_not_code = RegEx.new()
		var tokens: Array[String] = [r'"""[\s\S]*?"""',r"'''[\s\S]*?'''",r'"(?:\\[\s\S]|[^"\\\n])*"',r"'(?:\\[\s\S]|[^'\\\n])*'",r"#[^\n]*"]
		_not_code.compile("|".join(tokens))
	var parts := PackedStringArray()
	var last := 0
	for found: RegExMatch in _not_code.search_all(code):
		parts.append(code.substr(last,found.get_start()-last))
		var token := found.get_string()
		if not token.begins_with("#"):
			var quote := token.substr(0,3) if token.begins_with("\"\"\"") or token.begins_with("'''") else token.substr(0,1)
			var text := token.substr(quote.length(),token.length()-2*quote.length())
			var blank := PackedStringArray()
			for piece: String in text.split("\n"): blank.append(" ".repeat(piece.length()))
			parts.append(quote+"\n".join(blank)+quote)
		last = found.get_end()
	parts.append(code.substr(last))
	return "".join(parts)

static func _scripts(folder: String) -> PackedStringArray:
	var found := PackedStringArray()
	for file: String in DirAccess.get_files_at(folder):
		if file.get_extension()=="gd": found.append(folder+"/"+file)
	for sub: String in DirAccess.get_directories_at(folder): found.append_array(_scripts(folder+"/"+sub))
	return found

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
	# A library a class holds already is neither loaded nor built again: a
	# cave's director finds what the app's loader brought in during the
	# passage, and lets the player in at once (2026-10-14).
	var second := CreatureFrameLoader.new()
	root.add_child(second)
	second.threaded = true
	var at_once := [false]
	second.request([Kieselmolch.DATA_ROOT],func() -> void: at_once[0] = true)
	check(at_once[0] and second.loaded(Kieselmolch.DATA_ROOT) and not second._libraries.has(Kieselmolch.DATA_ROOT),"a library a class holds already is not loaded again")
	second.queue_free()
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
	guard(loader)
	figures()
	sources()
	loader.queue_free()
	print("CREATURE FRAME LOADER: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)
