class_name SpriteAnimationSystem
extends RefCounted

## Builds deterministic AtlasTexture clips for AnimatedSprite3D/AnimatedSprite2D.
## The atlas layout is intentionally data-driven so art replacements keep the
## runtime animation contract stable.

## Upper bound of image-sequence clips per asset (a sanity guard against
## broken registry data): the Rifthollow ships 1224 (157 clips, most in 8
## directions) while its 4- and 6-pose gaits exist side by side.
const MAX_SEQUENCE_CLIPS := 1536

static func build_atlas(texture: Texture2D, frame_size: Vector2, clips: Dictionary, atlas_scale: float = 1.0) -> SpriteFrames:
	var frames := SpriteFrames.new()
	if frames.has_animation("default"):
		frames.remove_animation("default")
	if not validation_errors(texture,frame_size,clips,atlas_scale).is_empty():
		return frames
	for animation_name: String in clips:
		var clip: Dictionary = clips[animation_name]
		var authored_frames: Array = clip.get("frames",[])
		var count := authored_frames.size() if not authored_frames.is_empty() else int(clip.get("count",clip.get("frame_count",1)))
		frames.add_animation(animation_name)
		frames.set_animation_loop(animation_name,bool(clip.get("loop",true)))
		frames.set_animation_speed(animation_name,float(clip.get("speed",clip.get("fps",8.0))))
		var row := int(clip.get("row",0))
		for column in range(count):
			var atlas := AtlasTexture.new()
			atlas.atlas = texture
			if column < authored_frames.size():
				var authored: Dictionary = authored_frames[column]
				atlas.region = Rect2(
					Vector2(float(authored.get("x",0))*atlas_scale,float(authored.get("y",0))*atlas_scale),
					Vector2(float(authored.get("w",frame_size.x))*atlas_scale,float(authored.get("h",frame_size.y))*atlas_scale)
				)
			else:
				atlas.region = Rect2(Vector2(column*frame_size.x*atlas_scale,row*frame_size.y*atlas_scale),frame_size*atlas_scale)
			frames.add_frame(animation_name,atlas)
	return frames

static func build_image_sequences(clips: Dictionary, paths_by_animation: Dictionary, frame_size: Vector2) -> SpriteFrames:
	var frames := SpriteFrames.new()
	if frames.has_animation("default"):
		frames.remove_animation("default")
	if not sequence_validation_errors(clips,paths_by_animation,frame_size).is_empty():
		return frames
	for animation_name: String in clips:
		var clip: Dictionary = clips[animation_name]
		var frame_paths: Array = paths_by_animation[animation_name]
		frames.add_animation(animation_name)
		frames.set_animation_loop(animation_name,bool(clip.get("loop",true)))
		frames.set_animation_speed(animation_name,float(clip.get("speed",clip.get("fps",8.0))))
		var durations: Array = clip.get("frame_durations_ms",[])
		for index in range(frame_paths.size()):
			var duration := 1.0 if durations.is_empty() else float(durations[index])*frames.get_animation_speed(animation_name)/1000.0
			frames.add_frame(animation_name,load(frame_paths[index]) as Texture2D,duration)
	return frames

static func validation_errors(texture: Texture2D, frame_size: Vector2, clips: Dictionary, atlas_scale: float = 1.0) -> PackedStringArray:
	if texture==null or not frame_size.is_finite() or frame_size.x<=0 or frame_size.y<=0 or not is_finite(atlas_scale) or atlas_scale<=0:
		return PackedStringArray(["Invalid texture or frame dimensions."])
	if clips.is_empty() or clips.size()>128:
		return PackedStringArray(["Missing or excessive animation clips."])
	var bounds := Rect2(Vector2.ZERO,texture.get_size())
	for name in clips:
		if not name is String or name.is_empty() or not clips[name] is Dictionary:
			return PackedStringArray(["Invalid clip definition."])
		var clip: Dictionary = clips[name]
		var fps = clip.get("speed",clip.get("fps",8.0))
		if not number(fps) or fps<=0 or fps>120 or not clip.get("loop",true) is bool:
			return PackedStringArray(["Invalid playback metadata: "+name])
		var authored = clip.get("frames",[])
		if not authored is Array:
			return PackedStringArray(["Invalid frame list: "+name])
		var count = authored.size() if not authored.is_empty() else clip.get("count",clip.get("frame_count",1))
		var row = clip.get("row",0)
		if not number(count) or count!=floor(count) or count<1 or count>256 or not number(row) or row!=floor(row) or row<0:
			return PackedStringArray(["Invalid frame count or row: "+name])
		for column in range(int(count)):
			var region := Rect2(Vector2(column*frame_size.x,row*frame_size.y)*atlas_scale,frame_size*atlas_scale)
			if not authored.is_empty():
				var frame = authored[column]
				if not frame is Dictionary or not frame.has_all(["x","y","w","h"]):
					return PackedStringArray(["Incomplete frame region: "+name])
				for field: String in ["x","y","w","h"]:
					if not number(frame[field]):
						return PackedStringArray(["Invalid frame coordinate: "+name])
				region = Rect2(Vector2(frame.x,frame.y)*atlas_scale,Vector2(frame.w,frame.h)*atlas_scale)
			if region.size.x<=0 or region.size.y<=0 or not bounds.encloses(region):
				return PackedStringArray(["Frame lies outside its sheet: "+name])
	return PackedStringArray()

static func sequence_validation_errors(clips: Dictionary, paths_by_animation: Dictionary, frame_size: Vector2) -> PackedStringArray:
	if not frame_size.is_finite() or frame_size.x<=0 or frame_size.y<=0:
		return PackedStringArray(["Invalid sequence frame dimensions."])
	if clips.is_empty() or clips.size()>MAX_SEQUENCE_CLIPS:
		return PackedStringArray(["Missing or excessive sequence clips."])
	for animation_name: String in clips:
		if not animation_name is String or animation_name.is_empty() or not clips[animation_name] is Dictionary:
			return PackedStringArray(["Invalid sequence clip definition."])
		var clip: Dictionary = clips[animation_name]
		var fps = clip.get("speed",clip.get("fps",8.0))
		if not number(fps) or fps<=0 or fps>120 or not clip.get("loop",true) is bool:
			return PackedStringArray(["Invalid sequence playback metadata: "+animation_name])
		if not paths_by_animation.has(animation_name) or not paths_by_animation[animation_name] is Array:
			return PackedStringArray(["Missing sequence frames: "+animation_name])
		var frame_paths: Array = paths_by_animation[animation_name]
		if frame_paths.is_empty() or frame_paths.size()>256:
			return PackedStringArray(["Invalid sequence frame count: "+animation_name])
		var durations = clip.get("frame_durations_ms",[])
		if not durations is Array or (not durations.is_empty() and durations.size()!=frame_paths.size()):
			return PackedStringArray(["Invalid frame durations: "+animation_name])
		for duration in durations:
			if not number(duration) or duration<=0 or duration>10000:
				return PackedStringArray(["Invalid frame duration: "+animation_name])
		for resource_path: String in frame_paths:
			if not ResourceLoader.exists(resource_path):
				return PackedStringArray(["Missing sequence frame: "+resource_path])
			var texture := load(resource_path) as Texture2D
			if texture==null or texture.get_size()!=frame_size:
				return PackedStringArray(["Invalid sequence frame dimensions: "+resource_path])
	return PackedStringArray()

static func number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(float(value))
