class_name DuskrootsAssetLoader
extends RefCounted

const Registry := preload("res://scripts/assets/asset_registry.gd")
const Contract := preload("res://scripts/assets/asset_contract.gd")
const AnimationSystem := preload("res://scripts/presentation/sprite_animation_system.gd")

static func entry(category: String, asset_id: String) -> Dictionary:
	return Registry.entry(category,asset_id)

static func is_image_sequence(asset: Dictionary) -> bool:
	return str(asset.get("format",""))=="image_sequences"

static func frame_metadata(asset: Dictionary) -> Dictionary:
	var frame = asset.get("frame",{})
	return frame if frame is Dictionary else {}

static func sequence_frame_paths(asset: Dictionary) -> Dictionary:
	var result := {}
	if not is_image_sequence(asset):
		return result
	for clip_name: String in asset.get("clips",{}):
		result[clip_name] = asset.clips[clip_name].get("frames",[])
	return result

static func relative_asset_path(value: String) -> String:
	var normalized := value.strip_edges().replace("\\","/")
	if normalized.is_empty() or normalized.begins_with("/") or normalized.begins_with("res://") or normalized.contains(":") or normalized.contains("//") or normalized==".." or normalized.begins_with("../") or normalized.ends_with("/..") or normalized.contains("/../"):
		return ""
	return normalized

static func asset_exists(category: String, asset_id: String) -> bool:
	var asset := entry(category,asset_id)
	if asset.is_empty() or not bool(asset.get("runtime_compatible",false)):
		return false
	if not Contract.entry_errors(Registry.key(category,str(asset.id)),asset).is_empty():
		return false
	if str(asset.get("format",""))=="image_sequences":
		for clip_name: String in asset.get("clips",{}):
			for path: String in asset.clips[clip_name].get("frames",[]):
				if not ResourceLoader.exists(path):
					return false
		return true
	var sheet := str(asset.get("sheet",""))
	return ResourceLoader.exists(sheet)

static func texture(category: String, asset_id: String) -> Texture2D:
	var asset := entry(category,asset_id)
	if not asset_exists(category,asset_id):
		return null
	if str(asset.get("format",""))=="image_sequences":
		for clip_name: String in asset.clips:
			var paths: Array = asset.clips[clip_name].get("frames",[])
			if not paths.is_empty():
				return load(paths[0]) as Texture2D
		return null
	return load(str(asset.sheet)) as Texture2D

static func sprite_frames(category: String, asset_id: String) -> SpriteFrames:
	var asset := entry(category,asset_id)
	if not asset_exists(category,asset_id):
		return AnimationSystem.build_atlas(null,Vector2.ZERO,{})
	var frame: Dictionary = asset.get("frame",{})
	var frame_size := Vector2(float(frame.get("width",64)),float(frame.get("height",64)))
	var format := str(asset.get("format",""))
	if format=="image_sequences":
		var paths := {}
		for clip_name: String in asset.clips:
			paths[clip_name] = asset.clips[clip_name].get("frames",[])
		var result := AnimationSystem.build_image_sequences(asset.clips,paths,frame_size)
		add_character_aliases(result,asset)
		return result
	if format!="atlas":
		return AnimationSystem.build_atlas(null,Vector2.ZERO,{})
	var sheet := texture(category,asset_id)
	var columns := maxf(1.0,float(asset.get("columns",1)))
	var logical_width := frame_size.x*columns
	var scale := float(sheet.get_width())/logical_width if sheet!=null and logical_width>0 else 1.0
	var result := AnimationSystem.build_atlas(sheet,frame_size,asset.get("clips",{}),scale)
	add_character_aliases(result,asset)
	return result

static func add_character_aliases(frames: SpriteFrames, asset: Dictionary) -> void:
	var directions = asset.get("directions",[])
	if directions is Array and not directions.is_empty():
		for direction: String in directions:
			add_alias(frames,"run_"+direction,"walk_"+direction)
			add_one_shot_alias(frames,"action_"+direction,"idle_"+direction)
			add_one_shot_alias(frames,"gather_"+direction,"action_"+direction)
		for state: String in ["idle","walk","run","action","gather"]:
			add_alias(frames,state,state+"_south")
		return
	add_alias(frames,"idle","idle_front")
	add_alias(frames,"idle","idle_side")
	add_alias(frames,"walk","walk_front")
	add_alias(frames,"walk","walk_side")
	add_alias(frames,"run","walk_front",16.0)
	add_one_shot_alias(frames,"action","hoe_front")
	add_one_shot_alias(frames,"gather","gather_front")

static func add_alias(frames: SpriteFrames, alias: String, source: String, speed_override: float = -1.0) -> void:
	if frames.has_animation(alias) or not frames.has_animation(source):
		return
	frames.add_animation(alias)
	frames.set_animation_loop(alias,frames.get_animation_loop(source))
	frames.set_animation_speed(alias,frames.get_animation_speed(source) if speed_override<0 else speed_override)
	for index in range(frames.get_frame_count(source)):
		frames.add_frame(alias,frames.get_frame_texture(source,index),frames.get_frame_duration(source,index))

static func add_one_shot_alias(frames: SpriteFrames, alias: String, source: String) -> void:
	# Preserve the short legacy tool placeholder; breathing is not a tool action.
	if not frames.has_animation(alias) and frames.has_animation(source) and source.begins_with("idle"):
		frames.add_animation(alias)
		frames.set_animation_speed(alias,8.0)
		frames.add_frame(alias,frames.get_frame_texture(source,0))
	else:
		add_alias(frames,alias,source,8.0)
	if frames.has_animation(alias):
		frames.set_animation_loop(alias,false)

static func frame_scale(category: String, asset_id: String) -> float:
	var asset := entry(category,asset_id)
	var sheet := texture(category,asset_id)
	var frame: Dictionary = asset.get("frame",{})
	var width := float(frame.get("width",64))
	if sheet==null or width<=0:
		return 1.0
	if str(asset.get("format",""))=="image_sequences":
		return float(sheet.get_width())/width
	return float(sheet.get_width())/(width*maxf(1.0,float(asset.get("columns",1))))

static func render_pixel_size(category: String, asset_id: String, target_logical_height: float = 1.8) -> float:
	var asset := entry(category,asset_id)
	var sheet := texture(category,asset_id)
	var frame: Dictionary = asset.get("frame",{})
	var height := float(frame.get("height",64))
	if sheet==null or height<=0:
		return 0.02
	if str(asset.get("format",""))=="image_sequences":
		return target_logical_height/float(sheet.get_height())
	var rows := maxf(1.0,float(asset.get("rows",1)))
	var scale := float(sheet.get_height())/(height*rows)
	return target_logical_height/(height*scale)

static func apply_pivot(sprite: SpriteBase3D, category: String, asset_id: String) -> void:
	var asset := entry(category,asset_id)
	var frame: Dictionary = asset.get("frame",{})
	var width := float(frame.get("width",64))
	var height := float(frame.get("height",64))
	var anchor: Array = frame.get("anchor",[width/2,float(frame.get("baselineY",height))])
	var scale := frame_scale(category,asset_id)
	sprite.centered = true
	sprite.offset = Vector2(width/2-float(anchor[0]),float(anchor[1])-height/2)*scale
	# Feet on the ground exactly (a former 6 cm lift read as floating).
	sprite.position.y = 0.0

static func locomotion_speed(category: String, asset_id: String, key: String, fallback: float) -> float:
	var locomotion = entry(category,asset_id).get("locomotion",{})
	var configured = locomotion.get(key,fallback) if locomotion is Dictionary else fallback
	return float(configured) if (configured is int or configured is float) and float(configured)>0 and float(configured)<=100 else fallback

## The motion data a character's planned gaits bring (registry "motion": the
## feet and the body's travel per pose, the gait table; GaitMotion,
## PlayerStride). Empty for a character without them.
static func motion(category: String, asset_id: String) -> Dictionary:
	var path := str(entry(category,asset_id).get("motion",""))
	if path.is_empty() or not FileAccess.file_exists(path): return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}

## Optional per-state frame phases of a character (e.g. "jump", "fall"): which
## frames play on the ground, which are held in the air, which land. Empty when
## the registry entry has none; callers then use their legacy layout.
static func clip_phases(category: String, asset_id: String, state: String) -> Dictionary:
	var phases = entry(category,asset_id).get("clip_phases",{})
	var value = phases.get(state,{}) if phases is Dictionary else {}
	return value if value is Dictionary else {}

static func available_ids(category: String, include_staging: bool = false) -> Array[String]:
	return Registry.available_ids(category,include_staging)
