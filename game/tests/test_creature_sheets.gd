extends SceneTree
## A creature's sheets show what its single frames show (performance package
## 6s, 2026-10-11), on the imported textures as the game reads them. For the
## plain Slime and every form with an export of its own:
##  - the library built from the sheets has the same animations, loops,
##    speeds, frame counts and durations as the one built from the frames;
##  - every frame of every clip and direction, read from its page and laid
##    on the frame's canvas, is the single frame pixel for pixel (the colour
##    under alpha 0 aside: the import's alpha border rewrites it and no
##    shader reads it), on a canvas of the same size, so with the same pivot
##    and offset;
##  - the pages are imported as the frames are (lossless RGBA8, no mipmaps),
##    with the editor's 3D detection off, and none is larger than PAGE_MAX;
##  - a cell's margin is at least the widest halo the shader can draw and
##    every form's halo, so no halo is clipped or reads the next cell;
##  - the loader names the pages, and a Slime hands its shaders the page's
##    texel grid (the frame's own with the sheets off).
## What a headless run cannot show is the picture itself (the sprite's quad,
## its UVs, the halo and the shadow): that is compared in a window.
## Headless: Godot --headless --path game --script res://tests/test_creature_sheets.gd

const RAMP_SHADER := preload("res://art/shaders/character/dr_creature_palette_ramp.gdshader")
const HALO_SHADER := preload("res://art/shaders/character/dr_creature_crack_halo.gdshader")
## The size every GLES3 / WebGL2 device takes (tools/blender_pixel/creature_sheets.py PAGE).
const PAGE_MAX := 2048
const IMPORT_PARAMS := {"compress/mode":0,"mipmaps/generate":false,"detect_3d/compress_to":0}

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)
		print("FAIL: "+message)

## The plain Slime's export and each form's own.
func _roots() -> Array[String]:
	var roots: Array[String] = [SlimeMotion.DATA_ROOT]
	for element: String in Entity.BASE_ELEMENTS+Entity.SPECIAL_ELEMENTS:
		var root := SlimeForm.root(SlimeMotion.DATA_ROOT,element)
		if not roots.has(root): roots.append(root)
	return roots

## A uniform's upper bound by its range hint ("min,max,step").
func _hint_max(shader: Shader, uniform: String) -> float:
	for entry: Dictionary in shader.get_shader_uniform_list():
		if str(entry.name)==uniform: return float(str(entry.hint_string).split(",")[1])
	return INF

func _uniforms(shader: Shader) -> Array:
	return shader.get_shader_uniform_list().map(func(entry: Dictionary) -> String: return str(entry.name))

## The pixels with the colour under alpha 0 dropped (alpha is 0 or 255).
func _visible(image: Image) -> PackedByteArray:
	var copy := image.duplicate() as Image
	copy.premultiply_alpha()
	return copy.get_data()

func _library(data_root: String, sheets: bool) -> Dictionary:
	CreatureSheets.enabled = sheets
	var library := FragmentMob.build_library(data_root)
	CreatureSheets.enabled = true
	return library

## The table of an export's sheets, by its own library.json.
func _table(data_root: String) -> Dictionary:
	return CreatureSheets.table(data_root,JSON.parse_string(FileAccess.get_file_as_string(data_root+"library.json")))

func _compare(data_root: String) -> void:
	var sheet := _table(data_root)
	check(not sheet.is_empty(),data_root+": it has sheets")
	if sheet.is_empty(): return
	# Another export's table is not taken (a form's in the plain folder).
	var other: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(data_root+"library.json"))
	other["variant"] = "none"
	check(CreatureSheets.table(data_root,other).is_empty(),data_root+": a table packed from another export is refused")
	var forms: Dictionary = FragmentMob._library(SlimeMotion.DATA_ROOT).data.get("forms",{})
	var widest := 0.0
	for form: Dictionary in forms.values(): widest = maxf(widest,float(form.get("halo",{}).get("radius",0.0)))
	check(float(sheet.margin)>=_hint_max(HALO_SHADER,"halo_radius") and float(sheet.margin)>=widest,data_root+": a cell's margin holds the widest halo")
	for path: String in CreatureSheets.page_paths(data_root,sheet):
		var settings := ConfigFile.new()
		var imported := settings.load(path+".import")==OK
		for key: String in IMPORT_PARAMS: imported = imported and settings.get_value("params",key)==IMPORT_PARAMS[key]
		var image := (load(path) as Texture2D).get_image()
		check(imported and image.get_format()==Image.FORMAT_RGBA8 and not image.has_mipmaps(),path+": imported lossless, without mipmaps, 3D detection off")
		check(maxi(image.get_width(),image.get_height())<=PAGE_MAX,path+": no larger than %d" % PAGE_MAX)
	var single := _library(data_root,false)
	var packed := _library(data_root,true)
	var theirs := single.frames as SpriteFrames
	var ours := packed.frames as SpriteFrames
	check(packed.data==single.data and packed.cycle_seconds==single.cycle_seconds,data_root+": the same library data")
	check(ours.get_animation_names()==theirs.get_animation_names() and theirs.get_animation_names().size()>0,data_root+": the same animations")
	var canvas := Vector2i(int(single.data.frame_size[0]),int(single.data.frame_size[1]))
	var pages := {}
	var frames := 0
	var cropped := 0
	var unlike: Array[String] = []
	var misplaced: Array[String] = []
	for animation: StringName in theirs.get_animation_names():
		var same := ours.has_animation(animation) and ours.get_frame_count(animation)==theirs.get_frame_count(animation)
		same = same and ours.get_animation_loop(animation)==theirs.get_animation_loop(animation) and is_equal_approx(ours.get_animation_speed(animation),theirs.get_animation_speed(animation))
		if not same:
			unlike.append(str(animation))
			continue
		for index in range(theirs.get_frame_count(animation)):
			frames += 1
			var frame := theirs.get_frame_texture(animation,index)
			var cell := ours.get_frame_texture(animation,index) as AtlasTexture
			var label := "%s/%d" % [animation,index]
			if cell==null or cell.atlas==null or not is_equal_approx(ours.get_frame_duration(animation,index),theirs.get_frame_duration(animation,index)):
				unlike.append(label)
				continue
			cropped += 1
			var at := Rect2i(Vector2i(cell.margin.position),Vector2i(cell.region.size))
			var grid := SpriteAnimationSystem.frame_grid(cell)
			if Vector2i(cell.get_size())!=canvas or Vector2i(frame.get_size())!=canvas or not Rect2i(Vector2i.ZERO,canvas).encloses(at) \
					or grid.size!=cell.atlas.get_size() or grid.position+cell.margin.position!=cell.region.position:
				misplaced.append(label)
				continue
			if not pages.has(cell.atlas): pages[cell.atlas] = cell.atlas.get_image()
			var rebuilt := Image.create_empty(canvas.x,canvas.y,false,Image.FORMAT_RGBA8)
			rebuilt.blit_rect(pages[cell.atlas],Rect2i(cell.region),at.position)
			if _visible(rebuilt)!=_visible(frame.get_image()): unlike.append(label)
	check(unlike.is_empty(),data_root+": every frame read from the sheets is the single frame, pixel for pixel (%d unlike: %s)" % [unlike.size(),str(unlike.slice(0,5))])
	check(misplaced.is_empty(),data_root+": every frame keeps its canvas, so its pivot (%d off: %s)" % [misplaced.size(),str(misplaced.slice(0,5))])
	check(frames>0 and cropped==frames,data_root+": all %d frames are read from the sheets (%d)" % [frames,cropped])
	# The loader names the pages, and the frames without the sheets.
	var named := CreatureFrameLoader.frame_paths(data_root)
	check(named==CreatureSheets.page_paths(data_root,sheet) and named.size()==pages.size(),data_root+": the loader names the pages the frames read")
	CreatureSheets.enabled = false
	check(CreatureFrameLoader.frame_paths(data_root).size()==frames,data_root+": without the sheets the loader names every frame")
	CreatureSheets.enabled = true
	print("%s: %d frames, %d pages" % [data_root,frames,pages.size()])

## A Slime of every element hands its shaders the grid of the frame it shows.
func _shown(sheets: bool) -> void:
	CreatureSheets.enabled = sheets
	FragmentMob._libraries.clear()
	var slime := SlimeMotion.new()
	root.add_child(slime)
	var wrong: Array[String] = []
	var read := 0
	for element: String in Entity.BASE_ELEMENTS+Entity.SPECIAL_ELEMENTS:
		slime.set_element(element)
		var shown := slime.visual.sprite_frames.get_frame_texture(slime.visual.animation,slime.visual.frame)
		var grid := SpriteAnimationSystem.frame_grid(shown)
		if (shown is AtlasTexture)==sheets: read += 1
		var material := slime.eye_material
		var ok: bool = material.get_shader_parameter("frame_texture")==shown and material.get_shader_parameter("frame_px")==grid.size and material.get_shader_parameter("frame_origin")==grid.position
		if not sheets: ok = ok and grid==Rect2(Vector2.ZERO,shown.get_size())
		if slime.form.halo_material!=null:
			ok = ok and slime.form.halo_material.get_shader_parameter("frame_texture")==shown and slime.form.halo_material.get_shader_parameter("texel_size")==Vector2.ONE/grid.size
		if not ok: wrong.append(element)
	var how := "with the sheets" if sheets else "without the sheets"
	check(wrong.is_empty(),"a Slime's shaders read the shown frame's texel grid %s %s" % [how,str(wrong)])
	check(read==Entity.BASE_ELEMENTS.size()+Entity.SPECIAL_ELEMENTS.size(),"every element's Slime shows a %s %s" % ["cell of a sheet" if sheets else "frame of its own",how])
	slime.queue_free()
	FragmentMob._libraries.clear()
	CreatureSheets.enabled = true

func run() -> void:
	var default_enabled := CreatureSheets.enabled
	CreatureSheets.enabled = true
	check(_uniforms(RAMP_SHADER).has("frame_px") and _uniforms(RAMP_SHADER).has("frame_origin"),"the ramp shader takes the frame's texel grid")
	check(_uniforms(HALO_SHADER).has("texel_size") and _hint_max(HALO_SHADER,"halo_radius")<INF,"the halo shader takes the texel size and bounds its radius")
	var plain := Image.create_empty(8,6,false,Image.FORMAT_RGBA8)
	check(SpriteAnimationSystem.frame_grid(ImageTexture.create_from_image(plain))==Rect2(0,0,8,6),"a frame of its own is its own grid")
	var cell := SpriteAnimationSystem.cropped_frame(ImageTexture.create_from_image(plain),Rect2(3,2,4,3),Vector2(10,20),Vector2(32,32))
	check(cell.get_size()==Vector2(32,32) and SpriteAnimationSystem.frame_grid(cell)==Rect2(-7,-18,8,6),"a cropped frame keeps its canvas and names its grid")
	for root_path: String in _roots(): _compare(root_path)
	_shown(true)
	_shown(false)
	CreatureSheets.enabled = default_enabled
	print("CREATURE SHEETS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)
