extends SceneTree
## Deleting a world the player built in, headless on a throwaway catalogue:
##   * a world whose `edits/` folder holds structure regions (written by the
##     real StructureLayer flush) can be deleted, and nothing is left behind;
##   * an interrupted structure temp file does not block the deletion;
##   * a file in `edits/` that is not the world's own still blocks it, and
##     the refused deletion removes nothing.

const ROOT := "user://duskroot_test_runs/world_delete"
const REVISION := 1
const PLATE_MATERIAL := 1
const PLATE_THICKNESS := 1
const PLATE_GROUP := 1
const PLATE_COLUMN := Vector2i(3,5)
const PLATE_BOTTOM := 4
const FOREIGN_FILE := "notes.txt"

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
	DuskrootLocale.forced = "en"
	DuskrootLocale.apply("en")
	_clear_root()
	var catalogue := WorldCatalogue.new(ROOT)

	# A built world: one plate, flushed the way GeneratedWorld.flush_edits does.
	var built := _built_world(catalogue,"Built World","4821937")
	var region_file := StructureRegionCodec.region_name(StructureLayer.region_of(StructureLayer.chunk_of(PLATE_COLUMN)))
	check(FileAccess.file_exists(built+"/"+region_file),"the flush wrote the structure region into the edits folder")
	var read_back := StructureLayer.new()
	check(read_back.load_folder(built).ok and read_back.has_plate(PLATE_COLUMN,PLATE_BOTTOM),"the structure region reads back")
	var deleted: Dictionary = catalogue.delete(built.get_base_dir().get_file())
	check(deleted.ok,"a world with structures can be deleted (got: %s)" % deleted.message)
	check(not DirAccess.dir_exists_absolute(built.get_base_dir()),"the deleted world leaves no folder behind")

	# An interrupted flush leaves a temp file beside the region.
	var interrupted := _built_world(catalogue,"Interrupted World","77120458")
	_write(interrupted+"/"+region_file+".tmp","half a region")
	deleted = catalogue.delete(interrupted.get_base_dir().get_file())
	check(deleted.ok and not DirAccess.dir_exists_absolute(interrupted.get_base_dir()),"an interrupted structure temp file does not block the deletion (got: %s)" % deleted.message)

	# Anything else in the edits folder is not the world's own: fail closed.
	var foreign := _built_world(catalogue,"Foreign World","5550123")
	_write(foreign+"/"+FOREIGN_FILE,"not ours")
	deleted = catalogue.delete(foreign.get_base_dir().get_file())
	check(not deleted.ok and deleted.message==DuskrootLocale.t("MSG_WORLD_CONTENT"),"a foreign file in the edits folder blocks the deletion")
	check(FileAccess.file_exists(foreign+"/"+FOREIGN_FILE) and FileAccess.file_exists(foreign+"/"+region_file) and FileAccess.file_exists(foreign.get_base_dir()+"/"+WorldCatalogue.DESCRIPTOR_FILE),"the refused deletion removed nothing")
	_clear_root()
	print("WORLD DELETE TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

## Creates a world with one flushed plate; returns its edits folder.
func _built_world(catalogue: WorldCatalogue, world_name: String, seed_text: String) -> String:
	var created: Dictionary = catalogue.create(world_name,seed_text)
	check(created.ok,"the test world %s is created" % world_name)
	var folder := catalogue.folder_for(created.descriptor.world_id)+"/"+WorldCatalogue.EDITS_FOLDER
	var layer := StructureLayer.new()
	layer.put_plate(PLATE_COLUMN,PLATE_BOTTOM,StructureLayer.make_plate(PLATE_MATERIAL,PLATE_THICKNESS,PLATE_GROUP),REVISION)
	var flushed := layer.flush(folder)
	check(flushed.ok,"the structures of %s are flushed (got: %s)" % [world_name,flushed.message])
	return folder

func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string(text)
	file.close()

## Removes what an earlier, interrupted run may have left (test folder only).
func _clear_root() -> void:
	if not DirAccess.dir_exists_absolute(ROOT): return
	for folder: String in DirAccess.get_directories_at(ROOT):
		for sub: String in DirAccess.get_directories_at(ROOT+"/"+folder):
			for file: String in DirAccess.get_files_at(ROOT+"/"+folder+"/"+sub): DirAccess.remove_absolute(ROOT+"/"+folder+"/"+sub+"/"+file)
			DirAccess.remove_absolute(ROOT+"/"+folder+"/"+sub)
		for file: String in DirAccess.get_files_at(ROOT+"/"+folder): DirAccess.remove_absolute(ROOT+"/"+folder+"/"+file)
		DirAccess.remove_absolute(ROOT+"/"+folder)
	DirAccess.remove_absolute(ROOT)
