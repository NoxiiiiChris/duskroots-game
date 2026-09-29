class_name DuskrootsAssetRegistry
extends RefCounted

const REGISTRY_PATH := "res://assets/registry/assets.json"
const STYLE_ROOT := "res://assets/registry/styles/"
const STAGING_ROOT := "res://assets/staging/"
const Contract := preload("res://scripts/assets/asset_contract.gd")
static var _registry: Dictionary = {}

static func reload() -> void:
	_registry = {}

static func data() -> Dictionary:
	if _registry.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(REGISTRY_PATH))
		if parsed is Dictionary and Contract.registry_errors(parsed).is_empty():
			_registry = parsed
	return _registry

static func validation_errors() -> PackedStringArray:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(REGISTRY_PATH))
	if not parsed is Dictionary:
		return PackedStringArray(["Asset registry is missing or invalid JSON"])
	return Contract.registry_errors(parsed)

static func key(category: String, asset_id: String) -> String:
	return category+":"+asset_id

static func registered_entry(category: String, asset_id: String) -> Dictionary:
	var result = data().get("assets",{}).get(key(category,asset_id),{})
	return result if result is Dictionary else {}

static func staging_entries(category: String = "") -> Dictionary:
	var result := {}
	# The staging folder is untracked and only exists while candidates wait.
	if not DirAccess.dir_exists_absolute(STAGING_ROOT): return result
	for directory: String in DirAccess.get_directories_at(STAGING_ROOT):
		var path := STAGING_ROOT+directory+"/candidate.json"
		if not FileAccess.file_exists(path):
			continue
		var candidate = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not candidate is Dictionary or str(candidate.get("status",""))!="staging":
			continue
		if not category.is_empty() and str(candidate.get("category",""))!=category:
			continue
		var normalized: Dictionary = candidate.duplicate(true)
		normalized["id"] = directory
		normalized["runtime_compatible"] = str(candidate.get("status",""))=="staging"
		var clips: Dictionary = normalized.get("clips",{})
		for clip_name: String in clips:
			var clip: Dictionary = clips[clip_name]
			var paths: Array = clip.get("frames",[])
			for index in range(paths.size()):
				paths[index] = STAGING_ROOT+directory+"/"+str(paths[index])
			clip["frames"] = paths
			clips[clip_name] = clip
		normalized["clips"] = clips
		result[key(str(normalized.get("category","")),directory)] = normalized
	return result

static func entry(category: String, asset_id: String) -> Dictionary:
	var registered := registered_entry(category,asset_id)
	if not registered.is_empty():
		return registered
	return staging_entries(category).get(key(category,asset_id),{})

static func available_ids(category: String, include_staging: bool = false) -> Array[String]:
	var result: Array[String] = []
	for entry_key: String in data().get("assets",{}):
		var value: Dictionary = data().assets[entry_key]
		if value.get("category","")==category and bool(value.get("runtime_compatible",false)) and str(value.get("status","")) in ["legacy","approved"]:
			result.append(str(value.id))
	if include_staging:
		for entry_key: String in staging_entries(category):
			result.append(str(staging_entries(category)[entry_key].id))
	result.sort()
	return result

static func active_asset(domain: String, fallback: String = "") -> String:
	return str(data().get("active_assets",{}).get(domain,fallback))

static func style_profile(style_id: String = "") -> Dictionary:
	var resolved := style_id if not style_id.is_empty() else str(data().get("active_style_profile",""))
	if not Contract.safe_id(resolved):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(STYLE_ROOT+resolved+".json"))
	return parsed if parsed is Dictionary and str(parsed.get("id",""))==resolved else {}
