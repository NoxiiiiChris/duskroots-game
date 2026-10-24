class_name SpriteAnimationSystem
extends RefCounted

## Builds deterministic AtlasTexture clips for AnimatedSprite3D/AnimatedSprite2D.
## The atlas layout is intentionally data-driven so art replacements keep the
## runtime animation contract stable.

## Upper bound of image-sequence clips per asset (a sanity guard against
## broken registry data): the Rifthollow ships 1096 (141 clips, most in 8
## directions; raised from 1024 for the spells' cast clips, user 2026-10-16).
const MAX_SEQUENCE_CLIPS := 2048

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

## A frame cropped to its figure: `region` of `sheet` shown at `at` inside a
## canvas of `canvas` texels. The margin restores the canvas, so the frame's
## size, pivot and offset are the uncropped frame's.
static func cropped_frame(sheet: Texture2D, region: Rect2, at: Vector2, canvas: Vector2) -> AtlasTexture:
	var frame := AtlasTexture.new()
	frame.atlas = sheet
	frame.region = region
	frame.margin = Rect2(at,canvas-region.size)
	return frame

## Hands `material` the frame `texture` through the one texel reader
## (dr_frame_texel.gdshaderinc): a SheetFrame's page and cell, or a frame of its
## own as its whole texture, on the frame's canvas either way. Every shader of a
## creature that shows sheets (body, halo, shadow twin) is handed its frame
## here (performance package 6s). A cell of a cropped strip (an AtlasTexture:
## the layered exports until their repack) is drawn as a quad of its region
## with the strip's UV, so it is handed on the sampler path, the strip's own
## texels, as AncientLook handed it before package 7 (creature-architecture.md
## 10.2.3); an atlas-less one is handed nothing.
static func read_frame(material: ShaderMaterial, texture: Texture2D) -> void:
	if material==null or texture==null: return
	var cell := texture as AtlasTexture
	if cell!=null:
		if cell.atlas==null: return
		material.set_shader_parameter("frame_reader",false)
		material.set_shader_parameter("frame_texture",cell)
		return
	var canvas := Vector2i(texture.get_size())
	var sheet := texture as SheetFrame
	material.set_shader_parameter("frame_reader",true)
	material.set_shader_parameter("frame_texture",sheet.page if sheet!=null else texture)
	material.set_shader_parameter("frame_canvas",Vector2(canvas))
	material.set_shader_parameter("frame_page_origin",sheet.region.position-sheet.at if sheet!=null else Vector2i.ZERO)
	material.set_shader_parameter("frame_cell",Vector4i(sheet.at.x,sheet.at.y,sheet.region.size.x,sheet.region.size.y) if sheet!=null else Vector4i(0,0,canvas.x,canvas.y))

## As build_image_sequences, from sheets of cropped frames (performance
## package 6s): per animation one cell a frame, [page, x, y, w, h, frame_x,
## frame_y]: the region of `pages[page]` and where it lies in the frame. Each
## frame is a SheetFrame of the frame's canvas, read by read_frame (a cropped
## AtlasTexture would draw a quad of its region only and pick other texels).
## Null when the cells do not fit the clips, the pages or the frame.
static func build_sheet_sequences(clips: Dictionary, cells_by_animation: Dictionary, pages: Array[Texture2D], frame_size: Vector2) -> SpriteFrames:
	if not sheet_validation_errors(clips,cells_by_animation,pages,frame_size).is_empty(): return null
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for animation_name: String in clips:
		var clip: Dictionary = clips[animation_name]
		frames.add_animation(animation_name)
		frames.set_animation_loop(animation_name,bool(clip.get("loop",true)))
		frames.set_animation_speed(animation_name,float(clip.get("speed",clip.get("fps",8.0))))
		var durations: Array = clip.frame_durations_ms
		var cells: Array = cells_by_animation[animation_name]
		for index in range(cells.size()):
			var cell: Array = cells[index]
			frames.add_frame(animation_name,SheetFrame.new(pages[int(cell[0])],Rect2i(int(cell[1]),int(cell[2]),int(cell[3]),int(cell[4])),Vector2i(int(cell[5]),int(cell[6])),Vector2i(frame_size)),
				float(durations[index])*frames.get_animation_speed(animation_name)/1000.0)
	return frames

static func sheet_validation_errors(clips: Dictionary, cells_by_animation: Dictionary, pages: Array[Texture2D], frame_size: Vector2) -> PackedStringArray:
	if not frame_size.is_finite() or frame_size.x<=0 or frame_size.y<=0 or pages.is_empty() or pages.has(null):
		return PackedStringArray(["Invalid sheet pages or frame dimensions."])
	if clips.is_empty() or clips.size()>MAX_SEQUENCE_CLIPS:
		return PackedStringArray(["Missing or excessive sheet clips."])
	var canvas := Rect2(Vector2.ZERO,frame_size)
	for animation_name: String in clips:
		var clip: Dictionary = clips[animation_name]
		var fps = clip.get("speed",clip.get("fps",8.0))
		if not number(fps) or fps<=0 or fps>120 or not clip.get("loop",true) is bool:
			return PackedStringArray(["Invalid sheet playback metadata: "+animation_name])
		var durations = clip.get("frame_durations_ms",[])
		var cells = cells_by_animation.get(animation_name)
		if not durations is Array or not cells is Array or cells.is_empty() or cells.size()>256 or cells.size()!=durations.size():
			return PackedStringArray(["Sheet cells do not match the clip's frames: "+animation_name])
		for index in range(cells.size()):
			var cell = cells[index]
			if not number(durations[index]) or durations[index]<=0 or durations[index]>10000:
				return PackedStringArray(["Invalid frame duration: "+animation_name])
			if not cell is Array or cell.size()!=7 or not cell.all(func(value: Variant) -> bool: return number(value) and value==floor(value)):
				return PackedStringArray(["Invalid sheet cell: "+animation_name])
			if cell[0]<0 or cell[0]>=pages.size() or cell[3]<=0 or cell[4]<=0:
				return PackedStringArray(["Invalid sheet cell: "+animation_name])
			if not Rect2(Vector2.ZERO,pages[int(cell[0])].get_size()).encloses(Rect2(cell[1],cell[2],cell[3],cell[4])) or not canvas.encloses(Rect2(cell[5],cell[6],cell[3],cell[4])):
				return PackedStringArray(["Sheet cell lies outside its page or its frame: "+animation_name])
	return PackedStringArray()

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
