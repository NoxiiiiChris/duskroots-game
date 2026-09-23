class_name DuskrootsAssetContract
extends RefCounted

const DIRECTIONS := ["north","north-east","east","south-east","south","south-west","west","north-west"]
const STATUSES := ["legacy","staging","approved","rejected"]
const FORMATS := ["image_sequences","atlas","atlas_region"]

static func safe_id(value: String) -> bool:
	if value.length()<2 or value.length()>64:
		return false
	for character: String in value:
		if character.to_lower() not in "abcdefghijklmnopqrstuvwxyz0123456789_-":
			return false
	return value==value.to_lower()

static func safe_resource_path(value: String, status: String) -> bool:
	var remainder := value.trim_prefix("res://")
	if not value.begins_with("res://") or value.contains("\\") or remainder.contains("//") or value.contains("/../") or value.ends_with("/.."):
		return false
	if status=="legacy":
		return value.begins_with("res://art/2d/") or value.begins_with("res://assets/runtime/legacy/")
	if status=="staging":
		return value.begins_with("res://assets/staging/")
	if status=="approved":
		return value.begins_with("res://assets/runtime/")
	return false

static func entry_errors(key: String, entry: Dictionary) -> PackedStringArray:
	var errors := PackedStringArray()
	var asset_id := str(entry.get("id",""))
	var category := str(entry.get("category",""))
	var status := str(entry.get("status",""))
	var format := str(entry.get("format",""))
	if key!="%s:%s" % [category,asset_id] or not safe_id(asset_id):
		errors.append("Invalid registry key or asset id: "+key)
	if category not in ["characters","animals","npcs","creatures","items"]:
		errors.append("Invalid asset category: "+key)
	if status not in STATUSES:
		errors.append("Invalid asset status: "+key)
	if format not in FORMATS:
		errors.append("Invalid asset format: "+key)
	if not entry.get("runtime_compatible",false) is bool:
		errors.append("runtime_compatible must be boolean: "+key)
	if format=="image_sequences":
		var frame = entry.get("frame",{})
		var clips = entry.get("clips",{})
		if not frame is Dictionary or not clips is Dictionary or clips.is_empty():
			errors.append("Image sequence needs frame metadata and clips: "+key)
		else:
			var width = frame.get("width",0)
			var height = frame.get("height",0)
			var anchor = frame.get("anchor",[])
			if not width is float and not width is int or not height is float and not height is int or float(width)<=0 or float(height)<=0:
				errors.append("Invalid frame dimensions: "+key)
			if not anchor is Array or anchor.size()!=2:
				errors.append("Invalid frame anchor: "+key)
			for clip_name: String in clips:
				var clip = clips[clip_name]
				if not clip is Dictionary or not clip.get("frames",[]) is Array or clip.frames.is_empty():
					errors.append("Invalid clip: %s/%s" % [key,clip_name])
					continue
				for path: String in clip.frames:
					if not safe_resource_path(path,status):
						errors.append("Unsafe frame path: "+path)
	elif format in ["atlas","atlas_region"]:
		var sheet := str(entry.get("sheet",""))
		if not safe_resource_path(sheet,status):
			errors.append("Unsafe sheet path: "+key)
	return errors

static func registry_errors(registry: Dictionary) -> PackedStringArray:
	var errors := PackedStringArray()
	if int(registry.get("schema_version",0))!=1:
		errors.append("Unsupported asset registry schema")
	var style_id := str(registry.get("active_style_profile",""))
	if not safe_id(style_id) or not FileAccess.file_exists("res://assets/registry/styles/%s.json" % style_id):
		errors.append("Missing or unsafe active Duskroots style profile")
	var assets = registry.get("assets",{})
	if not assets is Dictionary:
		errors.append("Registry assets must be a dictionary")
		return errors
	for key: String in assets:
		errors.append_array(entry_errors(key,assets[key]))
	return errors
