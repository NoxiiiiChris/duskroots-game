class_name CaveVersion
extends RefCounted
## The layout version a cave is built at (A4.8 boss rooms, user 2026-10-18:
## caves never entered get the boss hall, entered ones keep their layout).
## It is saved in the cave's folder `caves/<rift id>/` as FILE the first time
## the cave is written, before its edits and its memory, so no saved edit
## ever lies on a cave whose version is missing. A folder that holds anything
## else of the cave but not the file is version 1 (caves saved before
## versions existed: missing metadata never means the newest); no folder, or
## one with nothing saved in it (a cave never saved, an unsaved world, a first
## write cut short), is the newest; a version this game does not know refuses
## the cave (UNKNOWN), and nothing is written over it.

const FILE := "cave.json"
const ASIDE := FILE+".tmp"
const KEY := "layout"
const UNKNOWN := -1

## The version the cave whose folder is `folder` is built at ("" for an
## unsaved world).
static func of(folder: String) -> int:
	if folder.is_empty() or not DirAccess.dir_exists_absolute(folder): return CaveLayout.VERSION
	var path := folder+"/"+FILE
	if not FileAccess.file_exists(path):
		for file: String in DirAccess.get_files_at(folder):
			if not own_file(file): return CaveLayout.FIRST_VERSION
		return CaveLayout.VERSION
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path))!=OK: return UNKNOWN
	var parsed: Variant = json.data
	if not parsed is Dictionary or not (parsed as Dictionary).get(KEY) is float: return UNKNOWN
	var number: float = (parsed as Dictionary)[KEY]
	if number!=floorf(number) or number<CaveLayout.FIRST_VERSION or number>CaveLayout.VERSION: return UNKNOWN
	return int(number)

## Writes the version into the cave's folder unless the file stands there
## already (a cave keeps the version it was first saved with). `store` puts
## the text into the opened file (FileAccess, text); a test cuts it short to
## see that a short write is never moved in. {ok, message}.
static func write(folder: String, version: int, store: Callable = Callable()) -> Dictionary:
	if folder.is_empty() or FileAccess.file_exists(folder+"/"+FILE): return {"ok":true,"message":""}
	if version<CaveLayout.FIRST_VERSION or version>CaveLayout.VERSION: return _failed(ERR_INVALID_DATA)
	var error := DirAccess.make_dir_recursive_absolute(folder)
	if error!=OK: return _failed(error)
	# Written aside, read back and only then moved in (as CaveMemory.flush), so
	# a broken or short write never stands as the cave's version.
	var aside := folder+"/"+ASIDE
	var text := JSON.stringify({KEY:version})
	var file := FileAccess.open(aside,FileAccess.WRITE)
	if file==null: return _failed(FileAccess.get_open_error())
	if store.is_valid(): store.call(file,text)
	else: file.store_string(text)
	file.close()
	if FileAccess.get_file_as_string(aside)!=text:
		DirAccess.remove_absolute(aside)
		return _failed(ERR_FILE_CORRUPT)
	error = DirAccess.rename_absolute(aside,folder+"/"+FILE)
	return {"ok":true,"message":""} if error==OK else _failed(error)

## Whether a file of a cave's folder is this one or its unfinished write
## (world deletion takes them).
static func own_file(file: String) -> bool:
	return file==FILE or file==ASIDE

static func _failed(error: Error) -> Dictionary:
	return {"ok":false,"message":"Cave version file: "+error_string(error)}
