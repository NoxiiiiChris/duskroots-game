extends SceneTree
## A creature's sheets show what its single frames show (performance package
## 6s, 2026-10-11), on the imported textures as the game reads them. For the
## plain Slime, every form with an export of its own and every other export
## that holds a sheets table (found by itself; a kind that the game does not
## read from its sheets yet is checked all the same, user 2026-10-17):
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
##  - the loader names the pages, and a Slime hands its body, halo and shadow
##    twin the frame it shows through the one texel reader
##    (SpriteAnimationSystem.read_frame): a sheet's page and cell, or the frame
##    itself with the sheets off;
##  - only kinds whose code reads frames that way read sheets
##    (CreatureSheets.READERS).
## What a headless run cannot show is the picture itself (the sprite's quad,
## the halo and the shadow): that is compared in a window
## (tests/capture_sheet_compare.gd).
## Headless: Godot --headless --path game --script res://tests/test_creature_sheets.gd

const RAMP_SHADER := preload("res://art/shaders/character/dr_creature_palette_ramp.gdshader")
const HALO_SHADER := preload("res://art/shaders/character/dr_creature_crack_halo.gdshader")
## Where the creature exports lie, and the folder a table keeps its pages in.
const CREATURES := "res://assets/runtime/creatures/"
const SHEETS_FOLDER := "sheets"
const READER_UNIFORMS: Array[String] = ["frame_texture","frame_reader","frame_canvas","frame_page_origin","frame_cell"]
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

## Every export to check, found by itself (creature look part, package 1):
## each folder under CREATURES that holds a sheets table (any kind: every
## export is packed, user 2026-10-17), and the plain Slime's export and each
## form's own, which must have one.
func _roots() -> Array[String]:
	var roots: Array[String] = [SlimeMotion.DATA_ROOT]
	for element: String in Entity.BASE_ELEMENTS+Entity.SPECIAL_ELEMENTS:
		var root := SlimeForm.root(SlimeMotion.DATA_ROOT,element)
		if not roots.has(root): roots.append(root)
	for root: String in _tables(CREATURES):
		if not roots.has(root): roots.append(root)
	return roots

## The folders under `folder` (and below) that hold a sheets table.
static func _tables(folder: String) -> Array[String]:
	var found: Array[String] = []
	if FileAccess.file_exists(folder+CreatureSheets.TABLE): found.append(folder)
	for child: String in DirAccess.get_directories_at(folder):
		if child!=SHEETS_FOLDER: found.append_array(_tables(folder+child+"/"))
	return found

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

## An export's library from its single frames, or from its sheets whatever
## its kind (the one builder given the sheets as its job's backend).
func _library(data_root: String, sheets: bool) -> Dictionary:
	return CreatureLibraryBuilder.build_library(data_root,LookContract.Backend.SHEETS if sheets else LookContract.Backend.FRAMES)

## The table of an export's sheets, by its own library.json, whatever its kind:
## every export is packed and checked (user 2026-10-17); only a kind in
## READERS is read from them in the game.
func _table(data_root: String) -> Dictionary:
	return CreatureSheets.table(data_root,JSON.parse_string(FileAccess.get_file_as_string(data_root+"library.json")),false,false)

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
			var cell := ours.get_frame_texture(animation,index) as SheetFrame
			var label := "%s/%d" % [animation,index]
			if cell==null or cell.page==null or not is_equal_approx(ours.get_frame_duration(animation,index),theirs.get_frame_duration(animation,index)):
				unlike.append(label)
				continue
			cropped += 1
			var at := Rect2i(cell.at,cell.region.size)
			if Vector2i(cell.get_size())!=canvas or Vector2i(frame.get_size())!=canvas or not Rect2i(Vector2i.ZERO,canvas).encloses(at) \
					or not Rect2i(Vector2i.ZERO,Vector2i(cell.page.get_size())).encloses(cell.region):
				misplaced.append(label)
				continue
			if not pages.has(cell.page): pages[cell.page] = cell.page.get_image()
			var rebuilt := Image.create_empty(canvas.x,canvas.y,false,Image.FORMAT_RGBA8)
			rebuilt.blit_rect(pages[cell.page],cell.region,at.position)
			if _visible(rebuilt)!=_visible(frame.get_image()): unlike.append(label)
	check(unlike.is_empty(),data_root+": every frame read from the sheets is the single frame, pixel for pixel (%d unlike: %s)" % [unlike.size(),str(unlike.slice(0,5))])
	check(misplaced.is_empty(),data_root+": every frame keeps its canvas, so its pivot (%d off: %s)" % [misplaced.size(),str(misplaced.slice(0,5))])
	check(frames>0 and cropped==frames,data_root+": all %d frames are read from the sheets (%d)" % [frames,cropped])
	# The loader names the pages of a kind the game reads from its sheets
	# (CreatureSheets.READERS), the frames of any other, and the frames without the sheets.
	var named := CreatureFrameLoader.frame_paths(data_root)
	if CreatureSheets.READERS.has(str(single.data.get("character",""))):
		check(named==CreatureSheets.page_paths(data_root,sheet) and named.size()==pages.size(),data_root+": the loader names the pages the frames read")
	else:
		check(named.size()==frames,data_root+": a kind the game does not read from its sheets yet loads its frames")
	CreatureSheets.enabled = false
	check(CreatureFrameLoader.frame_paths(data_root).size()==frames,data_root+": without the sheets the loader names every frame")
	CreatureSheets.enabled = true
	print("%s: %d frames, %d pages" % [data_root,frames,pages.size()])

## Whether `material` reads `shown` through the reader as read_frame hands it:
## a sheet's page and cell, or the frame itself on its own canvas.
static func _reads(material: ShaderMaterial, shown: Texture2D) -> bool:
	if material==null or shown==null or material.get_shader_parameter("frame_reader")!=true: return false
	var sheet := shown as SheetFrame
	var canvas := Vector2i(shown.get_size())
	var texture: Texture2D = sheet.page if sheet!=null else shown
	var origin := sheet.region.position-sheet.at if sheet!=null else Vector2i.ZERO
	var cell := Vector4i(sheet.at.x,sheet.at.y,sheet.region.size.x,sheet.region.size.y) if sheet!=null else Vector4i(0,0,canvas.x,canvas.y)
	return material.get_shader_parameter("frame_texture")==texture and material.get_shader_parameter("frame_canvas")==Vector2(canvas) \
		and material.get_shader_parameter("frame_page_origin")==origin and material.get_shader_parameter("frame_cell")==cell

## A Slime of every element hands its body, halo and shadow twin the frame it shows.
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
		if (shown is SheetFrame)==sheets: read += 1
		var ok := _reads(slime.eye_material,shown) and slime.sun_shadow.reads_frames() and _reads(slime.sun_shadow.material_override as ShaderMaterial,shown)
		if slime.form.halo_material!=null:
			ok = ok and _reads(slime.form.halo_material,shown) and slime.form.halo_material.get_shader_parameter("texel_size")==Vector2.ONE/shown.get_size()
		if not ok: wrong.append(element)
	var how := "with the sheets" if sheets else "without the sheets"
	check(wrong.is_empty(),"a Slime's body, halo and shadow twin read the shown frame through the reader %s %s" % [how,str(wrong)])
	check(read==Entity.BASE_ELEMENTS.size()+Entity.SPECIAL_ELEMENTS.size(),"every element's Slime shows a %s %s" % ["cell of a sheet" if sheets else "frame of its own",how])
	slime.queue_free()
	FragmentMob._libraries.clear()
	CreatureSheets.enabled = true

func run() -> void:
	var default_enabled := CreatureSheets.enabled
	CreatureSheets.enabled = true
	for shader: Shader in [RAMP_SHADER,HALO_SHADER,SpriteSunShadow.READER_SHADER]:
		check(READER_UNIFORMS.all(func(name: String) -> bool: return _uniforms(shader).has(name)),"%s reads its frame through the texel reader" % shader.resource_path.get_file())
	check(_uniforms(HALO_SHADER).has("texel_size") and _hint_max(HALO_SHADER,"halo_radius")<INF,"the halo shader takes the texel size and bounds its radius")
	var page := ImageTexture.create_from_image(Image.create_empty(8,6,false,Image.FORMAT_RGBA8))
	var probe := ShaderMaterial.new()
	SpriteAnimationSystem.read_frame(probe,page)
	check(_reads(probe,page) and probe.get_shader_parameter("frame_cell")==Vector4i(0,0,8,6),"a frame of its own is read whole, from itself")
	var cell := SheetFrame.new(page,Rect2i(3,2,4,3),Vector2i(10,20),Vector2i(32,32))
	SpriteAnimationSystem.read_frame(probe,cell)
	check(cell.get_size()==Vector2(32,32) and probe.get_shader_parameter("frame_texture")==page and probe.get_shader_parameter("frame_page_origin")==Vector2i(-7,-18) \
		and probe.get_shader_parameter("frame_cell")==Vector4i(10,20,4,3),"a sheet's frame keeps its canvas and is read from its page's cell")
	# The packer packs only the kinds the game reads sheets of.
	var packer := FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://../tools/blender_pixel/creature_sheets.py"))
	var packed_kinds := RegEx.create_from_string("SHEET_READERS = \\{([^}]*)\\}").search(packer)
	var kinds: Array[String] = []
	if packed_kinds!=null:
		for kind: String in packed_kinds.get_string(1).split(",",false): kinds.append(kind.strip_edges().trim_prefix("\"").trim_suffix("\""))
	kinds.sort()
	var readers := CreatureSheets.READERS.duplicate()
	readers.sort()
	check(not kinds.is_empty() and kinds==readers,"the packer packs the kinds the game reads sheets of (%s, %s)" % [str(kinds),str(readers)])
	for root_path: String in _roots(): _compare(root_path)
	_shown(true)
	_shown(false)
	CreatureSheets.enabled = default_enabled
	print("CREATURE SHEETS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)
