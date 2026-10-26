class_name WorldCatalogue
extends RefCounted
## Local world catalogue: one folder per world under `root`, named by its
## world_id, holding `world.json` (the WorldDescriptor) and the world's own
## save (`save.json` plus verified backups).
##
## Creation is atomic: the folder is prepared under a temporary name and
## renamed into place only after the descriptor verifies. Deletion (final, by
## user decision 2026-09-24) needs a valid world_id that resolves to a folder
## directly inside `root`, and removes only that folder's own files.

const DEFAULT_ROOT := "user://duskroot/worlds"
const DESCRIPTOR_FILE := "world.json"
const SAVE_FILE := "save.json"
## Terrain edit and structure region files, the only allowed subfolder.
const EDITS_FOLDER := "edits"
## A world's caves (A4.8): one folder per rift id beside the edits.
const CAVES_FOLDER := "caves"
## What a world writes into its edits folder: terrain regions (TerrainEdits),
## structure regions (StructureLayer) and their interrupted temp files.
const EDITS_SUFFIXES: Array[String] = [".dked",".dked.tmp",".dkst",".dkst.tmp",".dkhl",".dkhl.tmp",".dkcommit",".dkcommit.tmp"]
const MAX_DESCRIPTOR_BYTES := 16384
const MAX_WORLDS := 200

var root: String
## Folders that exist but could not be read as worlds: {folder, reason}.
var broken: Array[Dictionary] = []

func _init(root_path: String = DEFAULT_ROOT) -> void:
	root = root_path

func folder_for(world_id: String) -> String:
	return root+"/"+world_id

func save_path(descriptor: WorldDescriptor) -> String:
	return folder_for(descriptor.world_id)+"/"+SAVE_FILE

func stats_path(descriptor: WorldDescriptor) -> String:
	return WorldStats.path_in(folder_for(descriptor.world_id))

## The world's local play statistics (never null; read only).
func stats(descriptor: WorldDescriptor) -> WorldStats:
	return WorldStats.read(stats_path(descriptor))

## Valid worlds, most recently created first. Unreadable folders are listed
## in `broken` and never touched.
func list() -> Array[WorldDescriptor]:
	broken.clear()
	var result: Array[WorldDescriptor] = []
	if not DirAccess.dir_exists_absolute(root): return result
	var folders := DirAccess.get_directories_at(root)
	var seen := {}
	for folder: String in folders:
		if folder.ends_with(".tmp"): continue
		if result.size()>=MAX_WORLDS: break
		var descriptor := read_descriptor(root+"/"+folder+"/"+DESCRIPTOR_FILE)
		if descriptor==null:
			broken.append({"folder":folder,"reason":DuskrootLocale.t("WORLD_BROKEN_UNREADABLE")})
		elif descriptor.world_id!=folder or seen.has(descriptor.world_id):
			broken.append({"folder":folder,"reason":DuskrootLocale.t("WORLD_BROKEN_IDENTITY")})
		else:
			seen[descriptor.world_id] = true
			result.append(descriptor)
	result.sort_custom(func(a: WorldDescriptor, b: WorldDescriptor) -> bool:
		return a.created_unix>b.created_unix if a.created_unix!=b.created_unix else a.world_id<b.world_id)
	return result

func find(world_id: String) -> WorldDescriptor:
	if not WorldDescriptor.valid_world_id(world_id): return null
	var descriptor := read_descriptor(folder_for(world_id)+"/"+DESCRIPTOR_FILE)
	return descriptor if descriptor!=null and descriptor.world_id==world_id else null

static func read_descriptor(path: String) -> WorldDescriptor:
	if not FileAccess.file_exists(path): return null
	var file := FileAccess.open(path,FileAccess.READ)
	if file==null or file.get_length()>MAX_DESCRIPTOR_BYTES: return null
	var text := file.get_as_text()
	file.close()
	var json := JSON.new()
	if json.parse(text)!=OK: return null
	return WorldDescriptor.from_data(json.data)

## Next free "World N" default name (`word` is the menu language's "World").
func default_name(word: String = "World") -> String:
	var used := {}
	for descriptor: WorldDescriptor in list(): used[descriptor.display_name] = true
	var number := 1
	while used.has("%s %d" % [word,number]): number += 1
	return "%s %d" % [word,number]

## Creates and stores a new world. Returns {ok, descriptor, message}.
func create(name: String, seed_text: String) -> Dictionary:
	if list().size()>=MAX_WORLDS: return _failure(DuskrootLocale.t("MSG_WORLD_FULL"))
	var descriptor := WorldDescriptor.create(name,seed_text)
	if descriptor==null: return _failure(DuskrootLocale.t("MSG_WORLD_INPUT"))
	var final_folder := folder_for(descriptor.world_id)
	if DirAccess.dir_exists_absolute(final_folder): return _failure(DuskrootLocale.t("MSG_WORLD_EXISTS"))
	var staging := final_folder+".tmp"
	var error := DirAccess.make_dir_recursive_absolute(staging)
	if error!=OK: return _failure(DuskrootLocale.t("MSG_WORLD_FOLDER") % error_string(error))
	var file := FileAccess.open(staging+"/"+DESCRIPTOR_FILE,FileAccess.WRITE)
	if file==null:
		_remove_folder(staging)
		return _failure(DuskrootLocale.t("MSG_WORLD_WRITE"))
	file.store_string(JSON.stringify(descriptor.as_data(),"\t"))
	file.close()
	var check := read_descriptor(staging+"/"+DESCRIPTOR_FILE)
	if check==null or check.as_data()!=descriptor.as_data():
		_remove_folder(staging)
		return _failure(DuskrootLocale.t("MSG_WORLD_VERIFY"))
	error = DirAccess.rename_absolute(staging,final_folder)
	if error!=OK:
		_remove_folder(staging)
		return _failure(DuskrootLocale.t("MSG_WORLD_FINISH") % error_string(error))
	return {"ok":true,"descriptor":descriptor,"message":DuskrootLocale.t("MSG_WORLD_CREATED")}

## Final deletion of one catalogue world after the UI's explicit confirmation.
func delete(world_id: String) -> Dictionary:
	if not WorldDescriptor.valid_world_id(world_id): return _failure(DuskrootLocale.t("MSG_WORLD_ID"))
	var folder := folder_for(world_id)
	var inside := ProjectSettings.globalize_path(folder).simplify_path()
	var parent := ProjectSettings.globalize_path(root).simplify_path()
	if inside.get_base_dir()!=parent or not DirAccess.dir_exists_absolute(folder): return _failure(DuskrootLocale.t("MSG_WORLD_NOT_FOUND"))
	if find(world_id)==null: return _failure(DuskrootLocale.t("MSG_WORLD_UNREADABLE"))
	for sub: String in DirAccess.get_directories_at(folder):
		if sub==CAVES_FOLDER and _only_caves(folder+"/"+sub): continue
		if sub!=EDITS_FOLDER or not DirAccess.get_directories_at(folder+"/"+sub).is_empty(): return _failure(DuskrootLocale.t("MSG_WORLD_CONTENT"))
	# Everything is checked before anything is removed.
	if DirAccess.dir_exists_absolute(folder+"/"+EDITS_FOLDER):
		for file: String in DirAccess.get_files_at(folder+"/"+EDITS_FOLDER):
			if not _own_edits_file(file): return _failure(DuskrootLocale.t("MSG_WORLD_CONTENT"))
	var error := OK
	if DirAccess.dir_exists_absolute(folder+"/"+CAVES_FOLDER):
		for cave: String in DirAccess.get_directories_at(folder+"/"+CAVES_FOLDER):
			error = _remove_folder(folder+"/"+CAVES_FOLDER+"/"+cave)
			if error!=OK: return _failure(DuskrootLocale.t("MSG_WORLD_DELETE_PARTIAL") % error_string(error))
		error = _remove_folder(folder+"/"+CAVES_FOLDER)
		if error!=OK: return _failure(DuskrootLocale.t("MSG_WORLD_DELETE_PARTIAL") % error_string(error))
	if DirAccess.dir_exists_absolute(folder+"/"+EDITS_FOLDER):
		error = _remove_folder(folder+"/"+EDITS_FOLDER)
		if error!=OK: return _failure(DuskrootLocale.t("MSG_WORLD_DELETE_PARTIAL") % error_string(error))
	error = _remove_folder(folder)
	if error!=OK: return _failure(DuskrootLocale.t("MSG_WORLD_DELETE_PARTIAL") % error_string(error))
	return {"ok":true,"message":DuskrootLocale.t("MSG_WORLD_DELETED")}

## Whether `folder` holds nothing but the world's own caves: one flat folder
## per rift id with region files of edits and structures and the cave's
## memory (and interrupted temp files) only.
static func _only_caves(folder: String) -> bool:
	if not DirAccess.get_files_at(folder).is_empty(): return false
	for cave: String in DirAccess.get_directories_at(folder):
		if TerrainRifts.region_from_id(cave)==null or not DirAccess.get_directories_at(folder+"/"+cave).is_empty(): return false
		for file: String in DirAccess.get_files_at(folder+"/"+cave):
			if not _own_edits_file(file) and not CaveMemory.own_file(file) and not CaveVersion.own_file(file): return false
	return true

## Removes the files of one flat folder, the descriptor last so an
## interrupted delete stays listable, then the folder itself.
func _remove_folder(folder: String) -> Error:
	var files := Array(DirAccess.get_files_at(folder))
	if files.has(DESCRIPTOR_FILE):
		files.erase(DESCRIPTOR_FILE)
		files.append(DESCRIPTOR_FILE)
	for file: String in files:
		var error := DirAccess.remove_absolute(folder+"/"+file)
		if error!=OK: return error
	return DirAccess.remove_absolute(folder)

static func _own_edits_file(file: String) -> bool:
	for suffix: String in EDITS_SUFFIXES:
		if file.ends_with(suffix): return true
	return false

static func _failure(message: String) -> Dictionary:
	return {"ok":false,"message":message}
