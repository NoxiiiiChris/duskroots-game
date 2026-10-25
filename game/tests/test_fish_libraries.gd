extends SceneTree
## The fish runtime exports (stage 1 "living water", F1; user 2026-10-24),
## headless: every kind's plain export and each form folder its `forms`
## names load through the creature library builder without an error, with
## every clip in every direction; the pivot is the body's middle inside the
## frame; `runtime.swim` names a length, the paces in m/s, the loops and the
## jumpers' phases; a glowing morph names its glow colour; the sheets are
## packed and released, each release holding the export's sheets.json and
## library.json (F2b: window A/B passed, user release 2026-10-25).

const RUNTIME := "res://assets/runtime/creatures/"
const KINDS: Array[String] = ["trout","perch","pike","carp","wels","grayling","rudd","sturgeon","bullhead","cave_tetra","cave_loach","veil","lantern"]
const VERSION := "v1"
const GLOWING: Array[String] = ["flame","frost","sun","moon","star"]
const JUMPERS: Array[String] = ["trout","grayling","veil"]
const RESTERS: Array[String] = ["wels","sturgeon","bullhead","cave_loach"]
const RELEASE_FILE := "res://data/creatures/sheet_release.json"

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
	var release_file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RELEASE_FILE))
	var released: Dictionary = release_file.get("released",{})
	var exports := 0
	for kind: String in KINDS:
		var plain := RUNTIME+"fish_%s/%s/" % [kind,VERSION]
		check(Creature.library_exists(plain),"fish_%s has its plain export" % kind)
		if not Creature.library_exists(plain): continue
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(plain+"library.json"))
		var forms: Dictionary = data.get("forms",{})
		check(forms.size()>=2,"fish_%s names its morphs as forms (%d)" % [kind,forms.size()])
		var plains := 0
		for morph: String in forms:
			var row: Dictionary = forms[morph]
			if bool(row.plain): plains += 1
			var root := plain if bool(row.plain) else RUNTIME+"fish_%s/%s_%s/" % [kind,VERSION,morph]
			_check_export(kind,morph,root,released)
			exports += 1
		check(plains==1,"fish_%s has one plain morph" % kind)
	check(exports==30,"30 morphs are exported (%d)" % exports)
	print("FISH LIBRARY TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _check_export(kind: String, morph: String, root: String, released: Dictionary) -> void:
	var name := "fish_%s/%s" % [kind,morph]
	check(Creature.library_exists(root),"%s exists at %s" % [name,root])
	if not Creature.library_exists(root): return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(root+"library.json"))
	var result := CreatureLibraryBuilder.build_library(root)
	check(LookContract.loaded(result),"%s loads (%s)" % [name,str(result.get("errors",[]))])
	if not LookContract.loaded(result): return
	var frames: SpriteFrames = result.frames
	for clip: String in data.timing_ms:
		for direction: String in data.directions:
			var animation := "%s_%s" % [clip,direction]
			check(frames.has_animation(animation) and frames.get_frame_count(animation)==(data.timing_ms[clip] as Array).size(),"%s plays %s" % [name,animation])
	# The body's middle: inside the frame, over the lowest point it stood on.
	var size: Array = data.frame_size
	var pivot: Array = data.pivot
	check(int(pivot[0])>0 and int(pivot[0])<int(size[0]) and int(pivot[1])>0 and int(pivot[1])<int(size[1]),"%s has its pivot inside the frame" % name)
	var swim: Dictionary = data.get("runtime",{}).get("swim",{})
	check(float(swim.get("length_m",0.0))>0.0 and (swim.get("paces_m_s",{}) as Dictionary).has("swim") and "swim" in (swim.get("loops",[]) as Array),"%s has its swim table" % name)
	check((kind in JUMPERS)==swim.has("jump"),"%s: a jump only for the jumpers" % name)
	check((kind in RESTERS)==bool(swim.get("rests",false)),"%s: a rest only for the bottom fish" % name)
	check((str(data.element) in GLOWING)==data.has("glow"),"%s: a glow colour only for a glowing element" % name)
	check(FileAccess.file_exists(root+"sheets.json"),"%s has its sheets" % name)
	check(released.has(root) and CreatureSheets.holds(root),"%s: its sheets are released and the release holds" % name)
