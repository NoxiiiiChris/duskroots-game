extends SceneTree
## The creature frame loader (performance package 2, 2026-10-09), on data
## only: it names exactly the textures each creature's library builds from
## (its frames, or the pages of its sheets), every one of them exists, and a
## headless run answers a request at once. What a creature flings is loaded
## with it: a projectile's library was built in the tick of its first launch.
## The rule for every creature (user 2026-10-13): a library comes through a
## request. A class's own build on the main thread is noted, a root no
## request named is kept as unannounced; a cave's plan names every kind's
## library and its fling's; an Elemental's and an Ancient's library is
## built by the one builder (every channel; an Ancient's further ground sets
## as units of their own, package 7); and
## no script outside the known builders makes sprite frames of its own.
## Since 2026-10-15 every request names its owner and a library has one
## lifetime (CreatureLibraries): kept while owned, released after the grace;
## a build of a released generation is never adopted; a library that fails
## to load is FAILED and built nowhere; its paths come from the library.json
## its thread loaded.

const ROOTS: Array[String] = [Moosling.DATA_ROOT,Fadenfuchs.DATA_ROOT,Fadenfuchs.JUVENILE_DATA_ROOT,SlimeMotion.DATA_ROOT,
	Glutkaefer.DATA_ROOT,Eisschnepfe.DATA_ROOT,Kieselmolch.DATA_ROOT,
	"res://assets/runtime/creatures/slime_lump/v1/","res://assets/runtime/creatures/eisschnepfe_shard/v1/","res://assets/runtime/creatures/erzknacker_splinter/v1/","res://assets/runtime/creatures/hohlspinne_lump/v1/"]
## The scripts that build a library's SpriteFrames: `true` where a creature's
## class builds on first use and so must say it to the loader. A new builder
## belongs in one of these, or here with its request path. The loader and the
## director only hand a class's builder on (`false`, like the shared makers).
const BUILDERS := {"res://scripts/entities/creature/creature.gd":true,
	"res://scripts/presentation/sprite_animation_system.gd":false,
	"res://scripts/assets/asset_loader.gd":false,"res://scripts/entities/mobs/creature_frame_loader.gd":false,
	"res://scripts/entities/mobs/mob_director.gd":false,"res://scripts/presentation/creature_look/creature_library_builder.gd":true}
## What makes sprite frames: the shared makers, a class's own builder called,
## and one named to be called elsewhere.
const BUILDER_CALLS: Array[String] = ["SpriteFrames.new(","build_image_sequences(","build_sheet_sequences(","build_atlas(","_add_strip(","layer_frames_of(","fx_frames_of(",
	"build_library(",".build_library"]
## The functions that are a library's build itself: a maker called in one of
## them is that build; called in any other function it is a build on use.
const BUILD_FUNCTIONS: Array[String] = ["build_library","build_set","fx_frames_of","layer_frames_of","_add_strip","build_atlas","build_image_sequences","build_sheet_sequences",
	"build_library_from","_frame_channel","_sheet_channel"]
const BUILT_ON_USE := "CreatureFrameLoader.built_on_use("
const SCRIPTS := "res://scripts"
## The kind that flings each projectile (FragmentSpawner.KINDS).
const FLUNG := {"eisschnepfe":"res://assets/runtime/creatures/eisschnepfe_shard/v1/",Erzknacker.KIND:"res://assets/runtime/creatures/erzknacker_splinter/v1/",Hohlspinne.KIND:"res://assets/runtime/creatures/hohlspinne_lump/v1/"}

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

## A failure probe provokes the engine error `start` on purpose: announced
## for tools/check.py, which allows one matching error line per announcement.
func expect_engine_error(start: String) -> void:
	print("EXPECTED ERROR: "+start)

## A build with no request before it is kept; one after a request is not.
func guard(loader: CreatureFrameLoader) -> void:
	if Creature.library_exists("res://assets/runtime/creatures/eisschnepfe_shard/v1/"):
		check(not CreatureFrameLoader.unannounced.has("res://assets/runtime/creatures/eisschnepfe_shard/v1/"),"a library nobody built is not noted")
		Creature.library_of("res://assets/runtime/creatures/eisschnepfe_shard/v1/")
		check(CreatureFrameLoader.unannounced.has("res://assets/runtime/creatures/eisschnepfe_shard/v1/"),"a library a class builds with no request before it is kept as unannounced")
	if Creature.library_exists("res://assets/runtime/creatures/hohlspinne_lump/v1/"):
		loader.request(["res://assets/runtime/creatures/hohlspinne_lump/v1/"] as Array[String],func() -> void: pass,self,"guard")
		Creature.library_of("res://assets/runtime/creatures/hohlspinne_lump/v1/")
		check(not CreatureFrameLoader.unannounced.has("res://assets/runtime/creatures/hohlspinne_lump/v1/") and not CreatureFrameLoader.late.has("res://assets/runtime/creatures/hohlspinne_lump/v1/"),"a library built after its request is not (a run without threads builds it there)")
	var plan: Array[Dictionary] = []
	for kind: String in FragmentSpawner.KINDS: plan.append({"kind":kind})
	plan.append({"kind":"none"})
	var needed := FragmentSpawner.plan_roots(plan)
	var named := true
	for kind: String in FragmentSpawner.KINDS:
		for root: String in FragmentSpawner.roots(kind): named = named and needed.count(root)==1
	check(named and needed.has("res://assets/runtime/creatures/erzknacker_splinter/v1/") and needed.has("res://assets/runtime/creatures/hohlspinne_lump/v1/"),"a cave's plan names each kind's library and its fling's once (%d)" % needed.size())

## An Elemental's library (package 6): the loader names each of its strips
## once and every one exists, the one builder makes every channel (the body,
## its effects in their default ground set, each hand's layer) with every
## clip in every direction it has, and a figure then builds nothing.
func elementals() -> void:
	for element: String in ElementalActor.VERSIONS:
		var root := ElementalActor.data_root(element)
		if not Creature.library_exists(root): continue
		var paths := CreatureFrameLoader.frame_paths(root)
		# Its strips lie in its source version (library.json `strips`, package 7c), its pages in its own folder.
		var source := LookContract.strips_of(root,JSON.parse_string(FileAccess.get_file_as_string(root+CreatureFrameLoader.LIBRARY_FILE)))
		check(not paths.is_empty() and Array(paths).all(func(path: String) -> bool: return (path.begins_with(source) or path.begins_with(root)) and ResourceLoader.exists(path))
			and Array(paths).all(func(path: String) -> bool: return paths.count(path)==1),root+": its strips or pages are named once each and exist (%d)" % paths.size())
		var built := CreatureLibraryBuilder.build_library(root)
		var data: Dictionary = built.data
		check(LookContract.loaded(built),root+": the one builder shows it (%s)" % ", ".join(built.get("errors",PackedStringArray())))
		if not LookContract.loaded(built): continue
		var wanted := {"body":(data.body as Dictionary).size()*(data.directions as Array).size(),"fx":(data.fx.clips as Dictionary).size()*(data.directions as Array).size()}
		for layer: String in data.layers.names:
			wanted[layer] = 0
			for clip: String in data.layers.frames: wanted[layer] += (data.layers.frames[clip].get(layer,{}) as Dictionary).size()
		var counts := {}
		for channel: String in wanted: counts[channel] = (built.channel_frames[channel] as SpriteFrames).get_animation_names().size() if built.channel_frames.get(channel) is SpriteFrames else -1
		check(counts==wanted,root+": every channel holds its clips in every direction (%s, wanted %s)" % [str(counts),str(wanted)])
		Creature.adopt_library(root,built)
		check(Creature.library_of(root)==built and not CreatureFrameLoader.unannounced.has(root),root+": a figure takes the adopted library and builds nothing itself")
		Creature._drop(root)

## An Ancient's library (package 7): the one builder makes its base (the
## body and its effects in the default ground set) from strips the loader
## names once each, every further ground set is a unit of its own that names
## and builds its set alone (the base loads none of its strips), a figure
## then builds nothing, and one built on use is noted, its set too.
func figures() -> void:
	for id: String in AncientActor.VERSIONS:
		var root := AncientActor.data_root(id)
		if not Creature.library_exists(root): continue
		var paths := CreatureFrameLoader.frame_paths(root)
		# Its strips lie in its source version (library.json `strips`, package 7c), its pages in its own folder.
		var source := LookContract.strips_of(root,JSON.parse_string(FileAccess.get_file_as_string(root+CreatureFrameLoader.LIBRARY_FILE)))
		check(not paths.is_empty() and Array(paths).all(func(path: String) -> bool: return (path.begins_with(source) or path.begins_with(root)) and ResourceLoader.exists(path))
			and Array(paths).all(func(path: String) -> bool: return paths.count(path)==1),root+": its strips or pages are named once each and exist (%d)" % paths.size())
		var built := CreatureLibraryBuilder.build_library(root)
		check(LookContract.loaded(built),root+": the one builder shows it (%s)" % ", ".join(built.get("errors",PackedStringArray())))
		if not LookContract.loaded(built): continue
		var data: Dictionary = built.data
		var default_ground := str(data.fx.default_ground)
		var clips := (data.fx.clips as Dictionary).size()*(data.directions as Array).size()
		check((built.channel_frames as Dictionary).size()==2 and (built.frames as SpriteFrames).get_animation_names().size()==(data.body as Dictionary).size()*(data.directions as Array).size()
			and (built.channel_frames[LookContract.FX] as SpriteFrames).get_animation_names().size()==clips,root+": its base holds the body and its effects in every clip and direction")
		check(not Array(paths).any(func(path: String) -> bool: return path.contains("/fx/") and not path.contains("/"+default_ground+"/") and not path.contains("/own/")),
			root+": the base loads no strip of a further ground set")
		check(not Array(paths).any(func(path: String) -> bool: return path.contains("/sheets/set_")),root+": the base loads no page of a further ground set")
		for ground: Variant in data.fx.grounds:
			if str(ground)==default_ground: continue
			var key := LookContract.set_key(root,str(ground))
			var set_paths := CreatureFrameLoader.frame_paths(key)
			var unit := CreatureLibraryBuilder.build_library(key)
			check(LookContract.loaded(unit) and (unit.frames as SpriteFrames).get_animation_names().size()==clips and not set_paths.is_empty()
				and Array(set_paths).all(func(path: String) -> bool: return ResourceLoader.exists(path) and ((path.contains("/fx/") and (path.contains("/"+str(ground)+"/") or path.contains("/own/")))
					or path.contains("/sheets/set_"+str(ground)+"/"))),
				key+": a ground set's unit names its strips and builds every effects clip")
		Creature.adopt_library(root,built)
		check(Creature.library_of(root)==built and not CreatureFrameLoader.unannounced.has(root),root+": a figure takes the adopted library and builds nothing itself")
		Creature._drop(root)
		# Built on use (a figure spawned past the loader, a set where it first stands): noted.
		Creature.library_of(root)
		var key := LookContract.set_key(root,str((data.fx.grounds as Array).filter(func(ground: Variant) -> bool: return str(ground)!=default_ground)[0]))
		Creature.library_of(key)
		check(_noted(root) and _noted(key),root+": a library built on use and a ground set built after it are both noted")
		Creature._drop(root)
		Creature._drop(key)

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

## Whether two shown frames are the same: one texture, or two sheet frames
## of one page, cell and canvas (each build makes its own SheetFrames).
static func _same_frame(a: Texture2D, b: Texture2D) -> bool:
	if a is SheetFrame and b is SheetFrame:
		return (a as SheetFrame).page==(b as SheetFrame).page and (a as SheetFrame).region==(b as SheetFrame).region \
			and (a as SheetFrame).at==(b as SheetFrame).at and a.get_size()==b.get_size()
	return a==b

## The distinct textures `frames` are drawn from: a sheet frame's page, or each frame.
static func _drawn_from(frames: SpriteFrames) -> int:
	var textures := {}
	for animation: StringName in frames.get_animation_names():
		for index in range(frames.get_frame_count(animation)):
			var texture := frames.get_frame_texture(animation,index)
			textures[(texture as SheetFrame).page if texture is SheetFrame else texture] = true
	return textures.size()

## A loader's state for `root` whose library.json and frames are loaded, as
## its threads leave it.
func _loaded_state(root: String, paths: PackedStringArray, kept: Array) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(root+"library.json"))
	return {"generation":CreatureLibraries.generation(root),"data":parsed if parsed is Dictionary else {},"paths":paths,"next":paths.size(),
		"kept":kept,"open":0,"failed":false,"task":CreatureFrameLoader.NO_TASK,"built":[null],"ready":false,"json":true}

## One lifetime for every creature library (CreatureLibraries, 2026-10-15):
## kept while owned, released after the grace once no owner is left (an
## owner freed without a word too), its class told to drop it and every
## loader its textures; a build of a released generation is never adopted.
func lifetime() -> void:
	var key := "res://assets/runtime/creatures/lifetime_probe/"
	var dropped: Array[String] = []
	CreatureLibraries.on_release(key,func(released_key: String) -> void: dropped.append(released_key))
	var owner := Node.new()
	CreatureLibraries.own(key,owner,"probe")
	var now := 1000.0
	CreatureLibraries.sweep(now,true)
	CreatureLibraries.sweep(now+CreatureLibraries.GRACE_S*2.0,true)
	check(dropped.is_empty() and CreatureLibraries.held(key) and CreatureLibraries.owners(key)==1,"an owned library is kept")
	owner.free()
	CreatureLibraries.sweep(now+CreatureLibraries.GRACE_S*3.0,true)
	check(dropped.is_empty() and CreatureLibraries.owners(key)==0,"a library whose owner was freed is kept for the grace")
	var before := CreatureLibraries.generation(key)
	CreatureLibraries.sweep(now+CreatureLibraries.GRACE_S*4.0+1.0,true)
	check(dropped==([key] as Array[String]) and not CreatureLibraries.held(key) and CreatureLibraries.released.has(key) and CreatureLibraries.generation(key)==before+1,
		"after the grace it is released: its class drops it and its generation goes up")
	# Dropped by name: a chunk that leaves.
	var chunk_owner := Node.new()
	CreatureLibraries.on_release(key,func(released_key: String) -> void: dropped.append(released_key))
	CreatureLibraries.own(key,chunk_owner,"chunk:1,1")
	CreatureLibraries.own(key,chunk_owner,"chunk:1,2")
	CreatureLibraries.disown_role(chunk_owner,"chunk:1,1")
	check(CreatureLibraries.owners(key)==1,"a role dropped by name leaves the others")
	CreatureLibraries.disown_role(chunk_owner,"chunk:1,2")
	CreatureLibraries.sweep(now+CreatureLibraries.GRACE_S*5.0,true)
	CreatureLibraries.sweep(now+CreatureLibraries.GRACE_S*6.0+1.0,true)
	check(dropped.size()==2 and not CreatureLibraries.held(key),"the last role dropped, it goes after the grace")
	chunk_owner.free()
	# A build of a released generation is drained, never adopted; whoever
	# waited for the released key no longer waits.
	if not Creature.library_exists(Glimmfalter.DATA_ROOT) or CreatureLibraries.held(Glimmfalter.DATA_ROOT): return
	var loader := CreatureFrameLoader.new()
	root.add_child(loader)
	loader.threaded = true
	var paths := CreatureFrameLoader.frame_paths(Glimmfalter.DATA_ROOT)
	var kept := []
	for path: String in paths: kept.append(load(path))
	loader._libraries[Glimmfalter.DATA_ROOT] = _loaded_state(Glimmfalter.DATA_ROOT,paths,kept)
	var asker := Node.new()
	var answered := [false]
	loader.request([Glimmfalter.DATA_ROOT],func() -> void: answered[0] = true,asker,"probe")
	await process_frame
	var started := int(loader._libraries[Glimmfalter.DATA_ROOT].task)!=CreatureFrameLoader.NO_TASK
	asker.free()
	CreatureLibraries.release(Glimmfalter.DATA_ROOT)
	var waited := Time.get_ticks_msec()
	while not loader._draining.is_empty() and Time.get_ticks_msec()-waited<20000: await process_frame
	for frame in range(3): await process_frame
	check(started and not loader._libraries.has(Glimmfalter.DATA_ROOT) and loader._draining.is_empty() and not Creature._libraries.has(Glimmfalter.DATA_ROOT) and not answered[0],
		"a build of a released generation is drained, not adopted, and nobody waits for it")
	loader.queue_free()

## A build of the one builder that fails (here a frame of another size than
## its canvas) is FAILED: never adopted, its root noted, its spawns skipped
## (creature look package 1; Codex, read q).
func failed_build() -> void:
	var frame := Glimmfalter.DATA_ROOT+"death/south/frame_00.png"
	if not ResourceLoader.exists(frame): return
	var probe := "user://creature_build_probe_%d/" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(probe)
	FileAccess.open(probe+"library.json",FileAccess.WRITE).store_string(JSON.stringify({"character":"build_probe","frame_size":[8,8],"directions":["south"],
		"timing_ms":{"death":[100]},"loop":{"death":false},"pivot":[4,8],"channels":[{"name":"body","role":"body","canvas":[8,8],"pivot":[4,8],"ground":"own",
		"poses":{"death":{"south":[frame]}}}],"look_schema":LookContract.SCHEMA}))
	var loader := CreatureFrameLoader.new()
	root.add_child(loader)
	loader.threaded = true
	var paths := PackedStringArray([frame])
	loader._libraries[probe] = _loaded_state(probe,paths,[load(frame)])
	var asker := Node.new()
	loader.request([probe] as Array[String],func() -> void: pass,asker,"probe")
	var waited := Time.get_ticks_msec()
	while not bool(loader._libraries[probe].ready) and Time.get_ticks_msec()-waited<20000: await process_frame
	check(loader.failed(probe) and CreatureFrameLoader.failed_roots.has(probe) and not Creature._libraries.has(probe),
		"a build that fails (a frame of another size) is FAILED, not adopted")
	CreatureFrameLoader.failed_roots.erase(probe)
	asker.free()
	loader.queue_free()
	DirAccess.remove_absolute(probe+"library.json")
	DirAccess.remove_absolute(probe)

## A loader taken out of the tree with a load running (a cave parks the
## overworld's director with its loader) finishes it once it is back
## (Codex, read m): a library.json on a thread, of a library that names no
## frame (so it settles as FAILED once its json is in, with no texture loaded
## on a thread).
func parking() -> void:
	var probe := "user://creature_parking_probe_%d/" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(probe)
	FileAccess.open(probe+CreatureFrameLoader.LIBRARY_FILE,FileAccess.WRITE).store_string(JSON.stringify({"character":"parking_probe","frame_size":[8,8],"directions":["south"],
		"timing_ms":{},"pivot":[4,8]}))
	var loader := CreatureFrameLoader.new()
	root.add_child(loader)
	loader.threaded = true
	var asker := Node.new()
	var answered := [false]
	loader.request([probe] as Array[String],func() -> void: answered[0] = true,asker,"probe")
	var waited := Time.get_ticks_msec()
	while loader._flying.is_empty() and Time.get_ticks_msec()-waited<20000: await process_frame
	var flying := loader._flying.size()
	root.remove_child(loader)
	for frame in range(10): await process_frame
	root.add_child(loader)
	waited = Time.get_ticks_msec()
	while not answered[0] and Time.get_ticks_msec()-waited<20000: await process_frame
	check(flying>0 and answered[0] and loader.loaded(probe) and loader.failed(probe) and loader._flying.is_empty(),
		"a loader parked with a load running finishes it once it is back")
	CreatureFrameLoader.failed_roots.erase(probe)
	asker.free()
	loader.queue_free()
	CreatureLibraries.release(probe)
	DirAccess.remove_absolute(probe+CreatureFrameLoader.LIBRARY_FILE)
	DirAccess.remove_absolute(probe)

## A load that fails on its thread is taken all the same (its token goes only
## with the get, Codex read m); the library is FAILED and its failure goes with
## its release, so a later request tries again.
func failed_load() -> void:
	var folder := "user://creature_loader_probe_%d/" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(folder)
	var file := FileAccess.open(folder+CreatureFrameLoader.LIBRARY_FILE,FileAccess.WRITE)
	file.store_string("not a library")
	file.close()
	var loader := CreatureFrameLoader.new()
	root.add_child(loader)
	loader.threaded = true
	var asker := Node.new()
	var answered := [false]
	expect_engine_error("Error parsing JSON file at '%s%s'" % [folder,CreatureFrameLoader.LIBRARY_FILE])
	expect_engine_error("Failed loading resource: %s%s." % [folder,CreatureFrameLoader.LIBRARY_FILE])
	loader.request([folder] as Array[String],func() -> void: answered[0] = true,asker,"probe")
	var waited := Time.get_ticks_msec()
	while not answered[0] and Time.get_ticks_msec()-waited<20000: await process_frame
	var status := ResourceLoader.load_threaded_get_status(folder+CreatureFrameLoader.LIBRARY_FILE)
	check(answered[0] and loader.failed(folder) and CreatureFrameLoader.failed_roots.has(folder) and status==ResourceLoader.THREAD_LOAD_INVALID_RESOURCE,
		"a load that failed on its thread is taken, and its library is FAILED")
	CreatureLibraries.release(folder)
	check(not CreatureFrameLoader.failed_roots.has(folder) and not loader._libraries.has(folder),"a released failure is forgotten: the next request tries again")
	asker.free()
	loader.queue_free()
	DirAccess.remove_absolute(folder+CreatureFrameLoader.LIBRARY_FILE)
	DirAccess.remove_absolute(folder)

## A failed library is read by no spawn path (Codex, read m): a swarm's moths
## and a saved companion stay away without building it on the main thread.
func failed_spawns() -> void:
	CreatureLibraries.release(Glimmfalter.DATA_ROOT)
	CreatureFrameLoader.failed_roots.append(Glimmfalter.DATA_ROOT)
	var spawner := FragmentSpawner.new()
	spawner._spawn_swarm("probe",{"spawn_id":"glimmfalter@0,0:0","count":2,"rng":7,"x":0.0,"z":0.0})
	check(not Creature._libraries.has(Glimmfalter.DATA_ROOT) and spawner.swarms.is_empty(),"a swarm whose library failed reads it not and spawns nothing")
	spawner.free()
	CreatureFrameLoader.failed_roots.erase(Glimmfalter.DATA_ROOT)
	CreatureLibraries.release(Moosling.DATA_ROOT)
	CreatureFrameLoader.failed_roots.append(Moosling.DATA_ROOT)
	var director := MobDirector.new()
	director.authority = DuskrootWorld.new()
	director.authority.set_companion("moosling@1,1:0",Entity.BASE_ELEMENTS[0])
	director.player = CharacterBody3D.new()
	director.restore_companion()
	check(director.companion==null and director.get_child_count()==0 and not Creature._libraries.has(Moosling.DATA_ROOT),"a saved companion whose library failed does not rejoin, and nothing is built")
	check(not director.authority.companion().is_empty(),"its save is left as it is")
	CreatureFrameLoader.failed_roots.erase(Moosling.DATA_ROOT)
	director.player.free()
	# A director that never entered the tree never took its parts in.
	for part: Node in [director.frame_loader,director.fragments,director.fishes]:
		if part.get_parent()==null: part.free()
	director.free()

func run() -> void:
	for root: String in ROOTS:
		if not Creature.library_exists(root): continue
		var paths := CreatureFrameLoader.frame_paths(root)
		check(not paths.is_empty(),root+": the library names frames")
		var missing := 0
		for path: String in paths:
			if not ResourceLoader.exists(path): missing += 1
		check(missing==0,root+": every named frame exists (%d missing)" % missing)
	# The textures a library builds from are the ones the loader names: the
	# pages of its sheets (package 6s; on trial, released or not), and a file
	# a frame without them.
	var default_enabled := CreatureSheets.enabled
	CreatureSheets.trial[SlimeMotion.DATA_ROOT] = true
	for sheets: bool in [true,false]:
		CreatureSheets.enabled = sheets
		var library: Dictionary = Creature.build_library(SlimeMotion.DATA_ROOT)
		var built := 0
		var read := {}
		for animation: StringName in (library.frames as SpriteFrames).get_animation_names():
			for index in range((library.frames as SpriteFrames).get_frame_count(animation)):
				built += 1
				var texture := (library.frames as SpriteFrames).get_frame_texture(animation,index)
				read[(texture as SheetFrame).page.resource_path if texture is SheetFrame else texture.resource_path] = true
		var named := CreatureFrameLoader.frame_paths(SlimeMotion.DATA_ROOT)
		check(built>0 and named.size()==read.size() and Array(named).all(func(path: String) -> bool: return read.has(path)),
			"the slime's library builds from the named textures (%s)" % ("its sheets" if sheets else "its single frames"))
		check((named.size()<built)==sheets,"the loader names %s" % ("pages, fewer than the frames" if sheets else "a file a frame"))
	CreatureSheets.enabled = default_enabled
	CreatureSheets.trial.erase(SlimeMotion.DATA_ROOT)
	check(CreatureFrameLoader.frame_paths("res://assets/runtime/creatures/none/").is_empty(),"a missing library names no frames")
	for kind: String in FragmentSpawner.KINDS:
		var needed := FragmentSpawner.roots(kind)
		check(needed[0]==str(FragmentSpawner.KINDS[kind].root) and needed.size()==(2 if FLUNG.has(kind) else 1) and (not FLUNG.has(kind) or needed[1]==FLUNG[kind]),
			kind+": its library is asked for with that of what it flings (%s)" % str(needed))
	var slime: Array[String] = ["",""]
	var slimes := MobDirector.slime_roots(slime)
	check(slimes==([SlimeMotion.DATA_ROOT,"res://assets/runtime/creatures/slime_lump/v1/"] as Array[String]),"a Slime group's libraries are each form's once and the lump it spits (%s)" % str(slimes))
	var loader := CreatureFrameLoader.new()
	root.add_child(loader)
	var called := [0]
	loader.request([SlimeMotion.DATA_ROOT],func() -> void: called[0] += 1,self,"run")
	check(called[0]==1 and loader.loaded(SlimeMotion.DATA_ROOT),"a headless request runs at once")
	check(CreatureLibraries.owners(SlimeMotion.DATA_ROOT)>0,"a request names the owner that keeps its libraries")
	# A library is built on a worker once its frames are loaded and adopted
	# on the main thread: the waiting call runs with the creature's class
	# holding it (package 5b). The frames are loaded here, as the loader's
	# threads would have.
	var kept := []
	var named := CreatureFrameLoader.frame_paths(Kieselmolch.DATA_ROOT)
	for path: String in named: kept.append(load(path))
	check(not Creature._libraries.has(Kieselmolch.DATA_ROOT),"the Kieselmolch's library is not built yet")
	loader.threaded = true
	loader._libraries[Kieselmolch.DATA_ROOT] = _loaded_state(Kieselmolch.DATA_ROOT,named,kept)
	var ran := [false,false]
	loader.request([Kieselmolch.DATA_ROOT],func() -> void:
		ran[0] = true
		ran[1] = Creature._libraries.has(Kieselmolch.DATA_ROOT),self,"run")
	check(not ran[0],"the call waits for the library's build")
	var waited := Time.get_ticks_msec()
	while not ran[0] and Time.get_ticks_msec()-waited<20000: await process_frame
	check(ran[0] and ran[1],"the call runs once the library is adopted")
	var worker_built: Dictionary = Creature.library_of(Kieselmolch.DATA_ROOT)
	var direct: Dictionary = Creature.build_library(Kieselmolch.DATA_ROOT)
	var theirs := worker_built.frames as SpriteFrames
	var ours := direct.frames as SpriteFrames
	var same: bool = worker_built.data==direct.data and worker_built.cycle_seconds==direct.cycle_seconds and theirs.get_animation_names()==ours.get_animation_names()
	for animation: StringName in ours.get_animation_names():
		same = same and theirs.has_animation(animation) and theirs.get_frame_count(animation)==ours.get_frame_count(animation)
		for index in range(ours.get_frame_count(animation)):
			same = same and _same_frame(theirs.get_frame_texture(animation,index),ours.get_frame_texture(animation,index)) and is_equal_approx(theirs.get_frame_duration(animation,index),ours.get_frame_duration(animation,index))
	check(same,"the worker's library equals one built on the main thread, frame for frame")
	Creature.adopt_library(Kieselmolch.DATA_ROOT,direct)
	check(Creature.library_of(Kieselmolch.DATA_ROOT)==worker_built,"a library held already is not replaced")
	# A library a class holds already is neither loaded nor built again: a
	# cave's director finds what the app's loader brought in during the
	# passage, and lets the player in at once (2026-10-14).
	var second := CreatureFrameLoader.new()
	root.add_child(second)
	second.threaded = true
	var at_once := [false]
	second.request([Kieselmolch.DATA_ROOT],func() -> void: at_once[0] = true,self,"run")
	check(at_once[0] and second.loaded(Kieselmolch.DATA_ROOT) and not second._libraries.has(Kieselmolch.DATA_ROOT),"a library a class holds already is not loaded again")
	second.queue_free()
	# A library with a failed frame is FAILED (2026-10-15): not built on a
	# worker, not on the main thread either; the call that waited for it runs,
	# and its spawns are skipped (failed_roots).
	var ember := CreatureFrameLoader.frame_paths(Glutkaefer.DATA_ROOT)
	var ember_state := _loaded_state(Glutkaefer.DATA_ROOT,ember,[])
	ember_state.failed = true
	loader._libraries[Glutkaefer.DATA_ROOT] = ember_state
	var left := [false]
	loader.request([Glutkaefer.DATA_ROOT],func() -> void: left[0] = true,self,"run")
	waited = Time.get_ticks_msec()
	while not left[0] and Time.get_ticks_msec()-waited<20000: await process_frame
	check(left[0] and int(loader._libraries[Glutkaefer.DATA_ROOT].task)==CreatureFrameLoader.NO_TASK and not Creature._libraries.has(Glutkaefer.DATA_ROOT)
		and loader.failed(Glutkaefer.DATA_ROOT) and CreatureFrameLoader.failed_roots.has(Glutkaefer.DATA_ROOT),"a library with a failed frame is FAILED: no build, its spawns skipped")
	CreatureFrameLoader.failed_roots.erase(Glutkaefer.DATA_ROOT)
	# A library whose library.json is missing fails too, from its thread's
	# answer (nothing is read from a file on the main thread at a request).
	var nowhere := "res://assets/runtime/creatures/none/"
	var gone := [false]
	expect_engine_error("Failed loading resource: %s%s." % [nowhere,CreatureFrameLoader.LIBRARY_FILE])
	loader.request([nowhere] as Array[String],func() -> void: gone[0] = true,self,"run")
	waited = Time.get_ticks_msec()
	while not gone[0] and Time.get_ticks_msec()-waited<20000: await process_frame
	check(gone[0] and loader.failed(nowhere) and CreatureFrameLoader.failed_roots.has(nowhere),"a library without its library.json fails, and the call that waited runs")
	CreatureFrameLoader.failed_roots.erase(nowhere)
	# The Moosling's and the fox's libraries are the one builder's (no builder of their own).
	var moosling := CreatureLibraryBuilder.build_library(Moosling.DATA_ROOT)
	check(LookContract.loaded(moosling) and _drawn_from(moosling.frames)==CreatureFrameLoader.frame_paths(Moosling.DATA_ROOT).size(),"the Moosling's library is the one builder's and takes every named texture (its frames or its pages)")
	var fox := CreatureLibraryBuilder.build_library(Fadenfuchs.DATA_ROOT)
	Creature.adopt_library(Fadenfuchs.DATA_ROOT,fox)
	check(Creature.library_of(Fadenfuchs.DATA_ROOT)==fox and LookContract.loaded(fox),"the fox's library is held once adopted")
	check(loader.held(Fadenfuchs.DATA_ROOT),"an adopted root counts as held: no loader loads it again")
	# The paths a request names from its thread's library.json are the ones the file names.
	for named_root: String in [Kieselmolch.DATA_ROOT,Moosling.DATA_ROOT,SlimeMotion.DATA_ROOT]:
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(named_root+"library.json"))
		check(CreatureFrameLoader.frame_paths_of(named_root,parsed)==CreatureFrameLoader.frame_paths(named_root),named_root+": the paths from the loaded data are the file's")
	guard(loader)
	figures()
	elementals()
	sources()
	await lifetime()
	await parking()
	await failed_build()
	await failed_load()
	failed_spawns()
	loader.queue_free()
	print("CREATURE FRAME LOADER: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)
