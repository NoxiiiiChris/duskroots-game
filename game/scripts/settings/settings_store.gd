class_name SettingsStore
extends RefCounted
## Settings persistence, separate from every world save.
##
## `user://duskroot/settings.cfg`, a versioned ConfigFile. Reading validates
## field by field (a bad field falls back, valid fields survive). A file that
## cannot be parsed as a whole, or that has an unknown version, is never
## treated as parsed and never silently overwritten: before the next commit
## it is moved aside next to the new file. Commits write a temporary file and
## rename it over the old one, so a failed write leaves the last good file.

const DEFAULT_PATH := "user://duskroot/settings.cfg"
const MAX_BYTES := 65536

var path: String
## What the last load found: "missing", "ok", "recovered" (some fields fell
## back), "unreadable" or "future_version". The last two are preserved.
var status := "missing"
var issues := PackedStringArray()
var _preserve_before_write := false

func _init(file_path: String = DEFAULT_PATH) -> void:
	path = file_path

## Returns the sanitised values (defaults where nothing valid was stored).
func load_values() -> Dictionary:
	issues = PackedStringArray()
	_preserve_before_write = false
	if not FileAccess.file_exists(path):
		status = "missing"
		return SettingsSchema.defaults()
	var file := FileAccess.open(path,FileAccess.READ)
	if file==null or file.get_length()>MAX_BYTES:
		return _unreadable("Settings file could not be read; defaults are active and the file is kept.")
	var text := file.get_as_text()
	file.close()
	var config := ConfigFile.new()
	if config.parse(text)!=OK:
		return _unreadable("Settings file is damaged; defaults are active and the file is kept.")
	var version: Variant = config.get_value("meta","version",null)
	if typeof(version)!=TYPE_INT or version<1:
		return _unreadable("Settings file has no valid version; defaults are active and the file is kept.")
	if version>SettingsSchema.VERSION:
		status = "future_version"
		_preserve_before_write = true
		issues.append("Settings come from a newer version (%d); defaults are active and the file is kept." % version)
		return SettingsSchema.defaults()
	var raw := {}
	for section: String in config.get_sections():
		if section=="meta": continue
		for key: String in config.get_section_keys(section):
			raw[section+"/"+key] = config.get_value(section,key)
	var result: Array = SettingsSchema.sanitize(raw)
	issues.append_array(result[1])
	status = "recovered" if not issues.is_empty() else "ok"
	return result[0]

## Atomically commits validated values. Returns OK or the failing Error.
func save_values(values: Dictionary) -> Error:
	var config := ConfigFile.new()
	config.set_value("meta","version",SettingsSchema.VERSION)
	for id: String in SettingsSchema.ids():
		var clean: Variant = SettingsSchema.validate(id,values.get(id))
		if clean==null: return ERR_INVALID_DATA
		var parts := id.split("/")
		config.set_value(parts[0],parts[1],clean)
	var folder := path.get_base_dir()
	if not DirAccess.dir_exists_absolute(folder):
		var made := DirAccess.make_dir_recursive_absolute(folder)
		if made!=OK: return made
	if _preserve_before_write and FileAccess.file_exists(path):
		var kept := "%s.%s-%d" % [path,status,int(Time.get_unix_time_from_system())]
		var moved := DirAccess.rename_absolute(path,kept)
		if moved!=OK: return moved
		_preserve_before_write = false
	var temporary := path+".tmp"
	var written := config.save(temporary)
	if written!=OK:
		DirAccess.remove_absolute(temporary)
		return written
	var renamed := DirAccess.rename_absolute(temporary,path)
	if renamed!=OK:
		DirAccess.remove_absolute(temporary)
		return renamed
	status = "ok"
	return OK

func _unreadable(message: String) -> Dictionary:
	status = "unreadable"
	_preserve_before_write = true
	issues.append(message)
	return SettingsSchema.defaults()
