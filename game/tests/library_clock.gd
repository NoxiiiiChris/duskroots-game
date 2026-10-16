extends Node
## How long every creature library of the app's director takes from its
## request to ready, for the measuring tools (measure_play.gd,
## measure_streaming.gd; performance package 6s): the loader's own state,
## read each frame, so a time runs from the frame its request is first seen.
## A library released and asked for again is a load of its own (its
## generation). Its textures are counted when it is ready: the loader names
## its paths only once its library.json has loaded on a thread. A headless
## run loads nothing ahead and times nothing.

const CREATURES := "res://assets/runtime/creatures/"

var app: Node
## "<root>#<generation>" -> {root, asked msec, ready msec (-1: not yet),
## textures, failed}.
var seen := {}

func _process(_delta: float) -> void:
	var loader: CreatureFrameLoader = app.mobs.frame_loader if app!=null and app.get("mobs")!=null and app.mobs!=null else null
	if loader==null: return
	for library_root: String in loader._libraries:
		var library: Dictionary = loader._libraries[library_root]
		var key := "%s#%d" % [library_root,int(library.generation)]
		if not seen.has(key): seen[key] = {"root":library_root,"asked":Time.get_ticks_msec(),"ready":-1,"textures":0,"failed":false}
		var entry: Dictionary = seen[key]
		if int(entry.ready)>=0 or not bool(library.ready): continue
		entry.ready = Time.get_ticks_msec()
		entry.textures = library.paths.size()
		entry.failed = bool(library.failed)

## Every load in the order it was seen: "<library> <ms> ms (<n> textures)".
func report() -> String:
	var rows := PackedStringArray()
	var textures := 0
	for key: String in seen:
		var entry: Dictionary = seen[key]
		textures += int(entry.textures)
		var took := "%d ms" % (int(entry.ready)-int(entry.asked)) if int(entry.ready)>=0 else "unfinished"
		rows.append("%s %s (%d textures%s)" % [str(entry.root).trim_prefix(CREATURES),took,int(entry.textures),", failed" if bool(entry.failed) else ""])
	return "%d loads, %d textures: %s" % [seen.size(),textures,", ".join(rows)]
