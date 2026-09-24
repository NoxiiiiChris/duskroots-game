extends RefCounted

const Schema = preload("res://scripts/gameplay/save_schema.gd")
const MAX_BYTES := 2097152
## One save per catalogue world (WorldCatalogue.save_path); there is no
## global slot and no import of older formats (user decision 2026-09-24).
var base_path: String
var last_duration_ms := 0

func _init(path: String) -> void:
	base_path = path

func has_save() -> bool:
	for suffix: String in ["",".bak1",".bak2"]:
		if FileAccess.file_exists(base_path+suffix):
			return true
	return false

func read_file(path: String) -> Dictionary:
	var file := FileAccess.open(path,FileAccess.READ)
	if file==null:
		return failure("Save file could not be opened.")
	if file.get_length()>MAX_BYTES:
		return failure("Save file exceeds the size limit.")
	var text := file.get_as_text()
	file.close()
	var json := JSON.new()
	if json.parse(text)!=OK or not json.data is Dictionary:
		return failure("Save is incomplete or malformed.")
	var envelope: Dictionary = json.data
	if envelope.get("format")!="duskroot" or not envelope.get("data") is String or not envelope.get("checksum") is String:
		return failure("Save envelope is invalid.")
	if envelope.data.sha256_text()!=envelope.checksum:
		return failure("Save checksum mismatch.")
	if json.parse(envelope.data)!=OK:
		return failure("Save payload is malformed.")
	var migrated := Schema.migrate(json.data)
	if not migrated.ok:
		return migrated
	if not Schema.validate(migrated.state):
		return failure("Save values failed validation.")
	Schema.normalize(migrated.state)
	return migrated

func load_game() -> Dictionary:
	var start := Time.get_ticks_msec()
	for suffix: String in ["",".bak1",".bak2"]:
		var candidate := read_file(base_path+suffix)
		if candidate.get("code")=="INCOMPATIBLE_SCHEMA":
			return candidate
		if candidate.ok:
			candidate.recovered = not suffix.is_empty()
			candidate.message = "Recovered a verified Duskroot backup. The latest unsaved changes may be missing." if candidate.recovered else "Duskroot session loaded."
			last_duration_ms = Time.get_ticks_msec()-start
			return candidate
	last_duration_ms = Time.get_ticks_msec()-start
	return failure("No valid save or backup found for this world. Existing files were preserved.")

func save_game(state: Dictionary) -> Dictionary:
	var start := Time.get_ticks_msec()
	if not Schema.validate(state):
		return failure("Refused to save invalid world state.")
	if FileAccess.file_exists(base_path):
		var existing := read_file(base_path)
		if existing.get("code")=="INCOMPATIBLE_SCHEMA":
			return failure("Refused to replace an incompatible existing save.")
	var directory := ProjectSettings.globalize_path(base_path.get_base_dir())
	var error := DirAccess.make_dir_recursive_absolute(directory)
	if error!=OK:
		return failure("Cannot create save directory: "+error_string(error))
	var serialized := JSON.stringify(state)
	var envelope := JSON.stringify({"format":"duskroot","checksum":serialized.sha256_text(),"data":serialized})
	var temporary := base_path+".tmp"
	var file := FileAccess.open(temporary,FileAccess.WRITE)
	if file==null:
		return failure("Cannot write temporary save; previous save retained.")
	file.store_string(envelope)
	file.flush()
	error = file.get_error()
	file.close()
	if error!=OK or not read_file(temporary).ok:
		return failure("Temporary save verification failed; previous save retained.")
	# Copy only verified generations. A corrupt primary must never displace a
	# good recovery backup. Every destination is replaced by same-directory rename.
	if read_file(base_path).ok:
		if read_file(base_path+".bak1").ok:
			error = copy_atomic(base_path+".bak1",base_path+".bak2")
			if error!=OK:
				return failure("Backup rotation failed; previous save retained.")
		error = copy_atomic(base_path,base_path+".bak1")
		if error!=OK:
			return failure("Backup creation failed; previous save retained.")
	error = DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary),ProjectSettings.globalize_path(base_path))
	last_duration_ms = Time.get_ticks_msec()-start
	if error!=OK:
		return failure("Save commit failed; previous save retained: "+error_string(error))
	return {"ok":true,"message":"Duskroot saved · %d ms" % last_duration_ms}

func copy_atomic(source: String, destination: String) -> Error:
	var staging := destination+".tmp"
	var error := DirAccess.copy_absolute(ProjectSettings.globalize_path(source),ProjectSettings.globalize_path(staging))
	if error!=OK:
		return error
	if not read_file(staging).ok:
		return ERR_FILE_CORRUPT
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(staging),ProjectSettings.globalize_path(destination))

func failure(message: String) -> Dictionary:
	return {"ok":false,"message":message}
