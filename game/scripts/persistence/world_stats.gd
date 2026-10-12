class_name WorldStats
extends RefCounted
## Local play statistics of one world (A4.95): `stats.json` beside the
## world's descriptor, holding when it was last played and for how long.
##
## Presentation data of this install, never identity: WorldDescriptor is read
## strictly and stays byte for byte as it is, nothing is migrated, and a
## missing file simply reads as unknown. A file this version cannot read is
## left untouched (never overwritten); the menu then shows no values.

const FILE := "stats.json"
const SCHEMA := 1
const FIELDS := ["schema","last_played_unix","play_seconds"]
const MAX_BYTES := 4096
## Upper bound for a stored play time (a century), so garbage never shows.
const MAX_PLAY_SECONDS := 3155760000.0

enum State { MISSING, KNOWN, UNREADABLE }

var state := State.MISSING
var last_played_unix := 0
var play_seconds := 0.0

static func path_in(world_folder: String) -> String:
	return world_folder+"/"+FILE

## Never null: `state` tells a missing file from an unreadable one.
static func read(path: String) -> WorldStats:
	var result := WorldStats.new()
	if not FileAccess.file_exists(path): return result
	result.state = State.UNREADABLE
	var file := FileAccess.open(path,FileAccess.READ)
	if file==null or file.get_length()>MAX_BYTES: return result
	var text := file.get_as_text()
	file.close()
	var json := JSON.new()
	if json.parse(text)!=OK: return result
	var parsed := from_data(json.data)
	return parsed if parsed!=null else result

## Strict: exactly FIELDS, whole non-negative numbers in range, else null.
static func from_data(data: Variant) -> WorldStats:
	if typeof(data)!=TYPE_DICTIONARY or data.size()!=FIELDS.size(): return null
	for field: String in FIELDS:
		if not data.has(field): return null
		var kind := typeof(data[field])
		if kind!=TYPE_INT and kind!=TYPE_FLOAT: return null
		if is_nan(float(data[field])) or is_inf(float(data[field])) or float(data[field])<0.0: return null
	if float(data.schema)!=float(SCHEMA) or float(data.last_played_unix)!=floorf(float(data.last_played_unix)): return null
	if float(data.play_seconds)>MAX_PLAY_SECONDS: return null
	var result := WorldStats.new()
	result.state = State.KNOWN
	result.last_played_unix = int(data.last_played_unix)
	result.play_seconds = float(data.play_seconds)
	return result

func known() -> bool:
	return state==State.KNOWN

func as_data() -> Dictionary:
	return {"schema":SCHEMA,"last_played_unix":last_played_unix,"play_seconds":snappedf(play_seconds,0.001)}

## Time the world really ran (the session adds it; never while paused or loading).
func add_play(seconds: float) -> void:
	if seconds>0.0: play_seconds = minf(MAX_PLAY_SECONDS,play_seconds+seconds)

## Stamps "last played" and writes the file through a verified temporary
## file. Refuses when the file on disk is one this version cannot read.
func store(path: String, now_unix: int = int(Time.get_unix_time_from_system())) -> Error:
	if state==State.UNREADABLE or read(path).state==State.UNREADABLE: return ERR_FILE_UNRECOGNIZED
	if not DirAccess.dir_exists_absolute(path.get_base_dir()): return ERR_FILE_BAD_PATH
	var previous := last_played_unix
	last_played_unix = maxi(0,now_unix)
	var temporary := path+".tmp"
	var file := FileAccess.open(temporary,FileAccess.WRITE)
	if file==null:
		last_played_unix = previous
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(as_data(),"\t"))
	file.flush()
	var error := file.get_error()
	file.close()
	var check := read(temporary)
	if error==OK and (not check.known() or check.as_data()!=as_data()): error = ERR_FILE_CORRUPT
	if error==OK: error = DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary),ProjectSettings.globalize_path(path))
	if error!=OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temporary))
		last_played_unix = previous
		return error
	state = State.KNOWN
	return OK
