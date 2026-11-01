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
##  - only a released export is read from its sheets, and only with the
##    sheets.json and library.json it was released with; a row that no
##    longer holds fails here, the switch stops them all, and only the tests
##    and tools put an export on trial (sheet system S1, user 2026-10-21).
## What a headless run cannot show is the picture itself (the sprite's quad,
## the halo and the shadow): that is compared in a window
## (tests/capture_sheet_compare.gd).
## Headless: Godot --headless --path game --script res://tests/test_creature_sheets.gd

const RAMP_SHADER := preload("res://art/shaders/character/dr_creature_palette_ramp.gdshader")
const HALO_SHADER := preload("res://art/shaders/character/dr_creature_crack_halo.gdshader")
## Where the exports of this format lie (tools/blender_pixel/creature_sheets.py
## KINDS_UNDER), and the folder a table keeps its pages in.
const RUNTIME_FOLDERS: Array[String] = ["res://assets/runtime/creatures/","res://assets/runtime/ancients/","res://assets/runtime/spells/"]
const SHEETS_FOLDER := "sheets"
const READER_UNIFORMS: Array[String] = ["frame_texture","frame_reader","frame_canvas","frame_page_origin","frame_cell"]
## The size every GLES3 / WebGL2 device takes (tools/blender_pixel/creature_sheets.py PAGE).
const PAGE_MAX := 2048
const IMPORT_PARAMS := {"compress/mode":0,"mipmaps/generate":false,"detect_3d/compress_to":0}
## Images of strips and pages held at once by the layered comparison.
const IMAGES_KEPT := 24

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
## each folder under RUNTIME_FOLDERS that holds a sheets table (any kind:
## every export is packed, user 2026-10-17), and the plain Slime's export and
## each form's own, which must have one.
func _roots() -> Array[String]:
	var roots := _slime_roots()
	for folder: String in RUNTIME_FOLDERS:
		for root: String in _tables(folder):
			if not roots.has(root): roots.append(root)
	return roots

## The plain Slime's export and each form's own.
static func _slime_roots() -> Array[String]:
	var roots: Array[String] = [SlimeMotion.DATA_ROOT]
	for element: String in Entity.BASE_ELEMENTS+Entity.SPECIAL_ELEMENTS:
		var root := SlimeForm.root(SlimeMotion.DATA_ROOT,element)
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

## The table of an export's sheets, by its own library.json, released or not:
## every export is packed and checked (user 2026-10-17); only a released one
## is read from them in the game.
func _table(data_root: String) -> Dictionary:
	return CreatureSheets.table(data_root,JSON.parse_string(FileAccess.get_file_as_string(data_root+"library.json")),false,false)

func _compare(data_root: String) -> void:
	if LookContract.layered(JSON.parse_string(FileAccess.get_file_as_string(data_root+"library.json"))):
		_compare_layered(data_root)
		return
	var sheet := _table(data_root)
	check(not sheet.is_empty(),data_root+": it has sheets")
	if sheet.is_empty(): return
	# Another export's table is not taken (a form's in the plain folder).
	var other: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(data_root+"library.json"))
	other["variant"] = "none"
	check(CreatureSheets.table(data_root,other).is_empty(),data_root+": a table packed from another export is refused")
	var forms: Dictionary = Creature.library_of(SlimeMotion.DATA_ROOT).data.get("forms",{})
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
	# The loader names the pages of an export the game reads from its sheets
	# (released, or on trial), the frames of any other, and the frames without the sheets.
	if not CreatureSheets.holds(data_root):
		check(CreatureFrameLoader.frame_paths(data_root).size()==frames,data_root+": an export not released loads its frames")
	CreatureSheets.trial[data_root] = true
	var named := CreatureFrameLoader.frame_paths(data_root)
	check(named==CreatureSheets.page_paths(data_root,sheet) and named.size()==pages.size(),data_root+": the loader names the pages the frames read")
	CreatureSheets.enabled = false
	check(CreatureFrameLoader.frame_paths(data_root).size()==frames,data_root+": without the sheets the loader names every frame")
	CreatureSheets.enabled = true
	CreatureSheets.trial.erase(data_root)
	print("%s: %d frames, %d pages" % [data_root,frames,pages.size()])

## A layered export of coded pages alone (coded_sheets.py; its release checks them against its archived strips and a
## window reads them, capture_firnhauer_pages): every load unit has its table, its pages are imported as one byte a
## texel, lossless, without mipmaps, and the loader names them; it has no strips to fall back to.
func _check_coded(data_root: String, data: Dictionary) -> void:
	check(not LookContract.loaded(CreatureLibraryBuilder.build_library(data_root,LookContract.Backend.FRAMES)),data_root+": without its pages it cannot be shown")
	for unit: String in CreatureSheets.units(data):
		var key := data_root if unit.is_empty() else CreatureLibraries.part(data_root,unit)
		var sheet := CreatureSheets.table(key,data,false,false)
		check(not sheet.is_empty(),key+": its unit has a table")
		if sheet.is_empty(): continue
		var paths := CreatureSheets.page_paths(key,sheet)
		check(CreatureFrameLoader.frame_paths_of(key,data,LookContract.Backend.SHEETS)==paths,key+": the loader names its pages")
		for path: String in paths:
			var settings := ConfigFile.new()
			var imported := settings.load(path+".import")==OK
			for param: String in IMPORT_PARAMS: imported = imported and settings.get_value("params",param)==IMPORT_PARAMS[param]
			var image := (load(path) as Texture2D).get_image()
			check(imported and image.get_format()==Image.FORMAT_L8 and not image.has_mipmaps() and maxi(image.get_width(),image.get_height())<=PAGE_MAX,
				path+": imported as one byte a texel, lossless, without mipmaps, 3D detection off, no larger than %d" % PAGE_MAX)

## A layered export packed as a version of its own (creature package 7c):
## each load unit (its base, each further ground set) has its table, and
## every channel built from its pages is the one built from its strips frame
## for frame: the same animations, loops, speeds and durations, every frame
## a cell on the same canvas at the same place, pixel for pixel; the pages
## imported as every page is; the loader names a unit's pages on trial and
## its strips otherwise and without the sheets.
func _compare_layered(data_root: String) -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(data_root+"library.json"))
	if LookContract.coded(data):
		_check_coded(data_root,data)
		return
	var keys: Array[String] = [data_root]
	for ground: Variant in data.fx.grounds:
		if str(ground)!=str(data.fx.default_ground): keys.append(LookContract.set_key(data_root,str(ground)))
	for key: String in keys:
		var sheet := CreatureSheets.table(key,data,false,false)
		check(not sheet.is_empty(),key+": its unit has a table")
		if sheet.is_empty(): continue
		check(float(sheet.margin)>=_hint_max(HALO_SHADER,"halo_radius"),key+": a cell's margin holds the widest halo")
		for path: String in CreatureSheets.page_paths(key,sheet):
			var settings := ConfigFile.new()
			var imported := settings.load(path+".import")==OK
			for param: String in IMPORT_PARAMS: imported = imported and settings.get_value("params",param)==IMPORT_PARAMS[param]
			var image := (load(path) as Texture2D).get_image()
			check(imported and image.get_format()==Image.FORMAT_RGBA8 and not image.has_mipmaps() and maxi(image.get_width(),image.get_height())<=PAGE_MAX,
				path+": imported lossless, without mipmaps, 3D detection off, no larger than %d" % PAGE_MAX)
		var strips := CreatureLibraryBuilder.build_library(key,LookContract.Backend.FRAMES)
		var packed := CreatureLibraryBuilder.build_library(key,LookContract.Backend.SHEETS)
		check(LookContract.loaded(strips) and LookContract.loaded(packed),key+": its strips and its pages build (%s)" % ", ".join(packed.get("errors",PackedStringArray())))
		if not (LookContract.loaded(strips) and LookContract.loaded(packed)): continue
		var images := {}
		var frames := 0
		var unlike: Array[String] = []
		for channel: String in strips.channel_frames:
			var theirs: SpriteFrames = strips.channel_frames[channel]
			var ours: SpriteFrames = packed.channel_frames.get(channel)
			if ours==null or ours.get_animation_names()!=theirs.get_animation_names():
				unlike.append(channel)
				continue
			for animation: StringName in theirs.get_animation_names():
				if ours.get_frame_count(animation)!=theirs.get_frame_count(animation) or ours.get_animation_loop(animation)!=theirs.get_animation_loop(animation) \
						or not is_equal_approx(ours.get_animation_speed(animation),theirs.get_animation_speed(animation)):
					unlike.append("%s/%s" % [channel,animation])
					continue
				for index in range(theirs.get_frame_count(animation)):
					var strip := theirs.get_frame_texture(animation,index) as SheetFrame
					var page := ours.get_frame_texture(animation,index) as SheetFrame
					var label := "%s/%s/%d" % [channel,animation,index]
					if strip==null and page==null: continue
					frames += 1
					if strip==null or page==null or page.canvas!=strip.canvas or page.at!=strip.at or page.region.size!=strip.region.size \
							or not is_equal_approx(ours.get_frame_duration(animation,index),theirs.get_frame_duration(animation,index)):
						unlike.append(label)
						continue
					# The images read are kept a few at a time (an Ancient's base is over a gigabyte of texels).
					if not (images.has(strip.page) and images.has(page.page)) and images.size()>=IMAGES_KEPT: images.clear()
					for texture: Texture2D in [strip.page,page.page]:
						if not images.has(texture): images[texture] = texture.get_image()
					if _visible((images[strip.page] as Image).get_region(strip.region))!=_visible((images[page.page] as Image).get_region(page.region)): unlike.append(label)
		check(unlike.is_empty() and frames>0,key+": every frame of every channel read from its pages is its strip's cell, pixel for pixel (%d frames, %d unlike: %s)" % [
			frames,unlike.size(),str(unlike.slice(0,5))])
		CreatureSheets.trial[data_root] = true
		check(CreatureFrameLoader.frame_paths(key)==CreatureSheets.page_paths(key,sheet),key+": the loader names its unit's pages")
		CreatureSheets.enabled = false
		var named := CreatureFrameLoader.frame_paths(key)
		check(not named.is_empty() and Array(named).all(func(path: String) -> bool: return path.begins_with(str(data.strips))),key+": without the sheets the loader names its strips")
		CreatureSheets.enabled = true
		CreatureSheets.trial.erase(data_root)
		print("%s: %d frames, %d pages" % [key,frames,CreatureSheets.page_paths(key,sheet).size()])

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

## The frame readers that follow `sprite` (one per sprite: its look's).
static func _readers(sprite: AnimatedSprite3D) -> int:
	return sprite.frame_changed.get_connections().filter(func(connection: Dictionary) -> bool: return (connection.callable as Callable).get_object() is FrameReader).size()

## A Slime of every element hands its body, halo and shadow twin the frame it shows.
func _shown(sheets: bool) -> void:
	CreatureSheets.enabled = sheets
	var candidates := _slime_roots()
	for candidate: String in candidates: CreatureSheets.trial[candidate] = true
	Creature._libraries.clear()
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
		# Handed by its look's one reader from the start: the twin's guard heals nothing.
		ok = ok and _readers(slime.visual)==1 and slime.sun_shadow._healed==null
		if not ok: wrong.append(element)
	var how := "with the sheets" if sheets else "without the sheets"
	check(wrong.is_empty(),"a Slime's body, halo and shadow twin read the shown frame through its look's one reader %s %s" % [how,str(wrong)])
	check(read==Entity.BASE_ELEMENTS.size()+Entity.SPECIAL_ELEMENTS.size(),"every element's Slime shows a %s %s" % ["cell of a sheet" if sheets else "frame of its own",how])
	slime.queue_free()
	Creature._libraries.clear()
	CreatureSheets.enabled = true
	for candidate: String in candidates: CreatureSheets.trial.erase(candidate)

## The release (sheet system S1): every row holds (a re-pack or a changed
## library after the release fails here until it is released again); an
## export is read from its sheets only released with its very table and
## library, or on trial, and never with the switch off; only tests and tools
## put an export on trial, switch or reset the release.
func _release() -> void:
	for root_path: String in CreatureSheets.rows():
		check(FileAccess.file_exists(root_path+CreatureSheets.TABLE) and Creature.library_exists(root_path),root_path+": a release names an export with its sheets")
		check(CreatureSheets.holds(root_path),root_path+": its release holds the sheets.json and library.json it was released with")
	check(ProjectSettings.has_setting(CreatureSheets.SWITCH_SETTING) and ProjectSettings.get_setting(CreatureSheets.SWITCH_SETTING) is bool,"the emergency stop is a project setting")
	var root_path := SlimeMotion.DATA_ROOT
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(root_path+"library.json"))
	var real := {"sheets_sha256":FileAccess.get_sha256(root_path+CreatureSheets.TABLE),"library_sha256":FileAccess.get_sha256(root_path+"library.json")}
	var cases := [[{},false,false,"not released"],[{root_path:real},true,true,"released"],[{root_path:real},false,false,"released, the switch off"],
		[{root_path:{"sheets_sha256":"0".repeat(64),"library_sha256":real.library_sha256}},true,false,"released with another table (a re-pack)"],
		[{root_path:{"sheets_sha256":real.sheets_sha256,"library_sha256":"0".repeat(64)}},true,false,"released with another library"]]
	for case: Array in cases:
		CreatureSheets.reset(case[0])
		CreatureSheets.enabled = case[1]
		check((LookContract.backend(root_path,data)==LookContract.Backend.SHEETS)==bool(case[2]),"%s: the job's backend is %s" % [case[3],"sheets" if case[2] else "frames"])
	CreatureSheets.reset({})
	CreatureSheets.enabled = true
	CreatureSheets.trial[root_path] = true
	check(LookContract.backend(root_path,data)==LookContract.Backend.SHEETS,"on trial: the sheets without a release")
	CreatureSheets.enabled = false
	check(LookContract.backend(root_path,data)==LookContract.Backend.FRAMES,"on trial, the switch off: the frames")
	CreatureSheets.trial.erase(root_path)
	CreatureSheets.enabled = true
	CreatureSheets.reset()
	# The game never puts an export on trial, switches or resets the release.
	var setters := RegEx.create_from_string("CreatureSheets\\.(trial\\b|reset\\(|enabled\\s*=[^=])")
	var found: Array[String] = []
	for path: String in _scripts("res://scripts/"):
		if setters.search(FileAccess.get_file_as_string(path))!=null: found.append(path)
	check(found.is_empty(),"no game script puts an export on trial, switches or resets the sheets (%s)" % str(found))
	var packer := FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://../tools/blender_pixel/creature_sheets.py"))
	check(packer.contains('RELEASE_FILE = GAME / "data" / "creatures" / "sheet_release.json"') and CreatureSheets.RELEASE_FILE=="res://data/creatures/sheet_release.json","the packer writes the release file the game reads")

## A layered export's pages fail closed (creature package 7c): a strip cell
## its unit's table lacks, one of another size or place, one on a page that
## is not there; a unit's table read for another unit; a release row whose
## unit table changed, or a layered row that pins no unit tables at all.
func _layered_fail_closed() -> void:
	var root_path := AncientActor.data_root("sylvaroth")
	if not Creature.library_exists(root_path): return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(root_path+"library.json"))
	var key := LookContract.set_key(root_path,"stone")
	var stone := CreatureSheets.table(key,data,false,false)
	check(str(stone.get("unit",""))=="set:stone" and CreatureSheets.table(LookContract.set_key(root_path,"snow"),data,false,false).get("unit")=="set:snow",
		"each unit reads its own table")
	var channel := LookContract.channel(LookContract.channels_of(key,data),LookContract.FX)
	var entry: Dictionary = {}
	for clip: String in channel.poses:
		for direction: String in channel.poses[clip]:
			for pose: Variant in channel.poses[clip][direction]:
				if entry.is_empty() and LookContract.pose_kind(pose)==LookContract.Pose.CELL: entry = pose
	var strips := LookContract.strips_of(root_path,data)
	var path := str(entry[LookContract.STRIP]).trim_prefix(strips)
	var x := str(int(entry[LookContract.CELL][0]))
	var good: Array = stone.cells[path][x]
	var canvas := Vector2(float(channel.canvas[0]),float(channel.canvas[1]))
	var pages := CreatureSheets.pages(key,stone)
	for case: Array in [[{},"a cell its table lacks"],[{path:{x:[good[0],good[1],good[2],good[3]+1,good[4],good[5],good[6]]}},"a cell of another size"],
			[{path:{x:[good[0],good[1],good[2],good[3],good[4],good[5]+1,good[6]]}},"a cell at another place"],[{path:{x:[pages.size(),good[1],good[2],good[3],good[4],good[5],good[6]]}},"a cell on no page"]]:
		var errors := PackedStringArray()
		var read := CreatureLibraryBuilder._page_cell(entry,canvas,{"cells":case[0],"pages":pages,"strips":strips},errors)
		check(read==null and errors.size()==1,"%s fails the build (%s)" % [case[1],", ".join(errors)])
	var errors := PackedStringArray()
	check(CreatureLibraryBuilder._page_cell(entry,canvas,{"cells":{path:{x:good}},"pages":pages,"strips":strips},errors) is SheetFrame and errors.is_empty(),"its own cell builds")
	var row: Dictionary = CreatureSheets.rows().get(root_path,{}).duplicate(true)
	if row.is_empty(): return
	var changed := row.duplicate(true)
	changed.tables["set:stone"] = "0".repeat(64)
	var bare := row.duplicate(true)
	bare.erase("tables")
	var empty := row.duplicate(true)
	empty.tables = {}
	var base_only := row.duplicate(true)
	base_only.tables = {"":row.tables[""]}
	check(Array(CreatureSheets.units(data))==row.tables.keys(),"its row pins the table of every unit its library names")
	for case: Array in [[row,true,"its row as released holds"],[changed,false,"a row whose stone table changed holds nothing"],[bare,false,"a layered row that pins no unit tables holds nothing"],
			[empty,false,"a layered row with an empty table map holds nothing"],[base_only,false,"a layered row that pins only its base holds nothing (its sets' tables would go unpinned)"]]:
		CreatureSheets.reset({root_path:case[0]})
		check(CreatureSheets.holds(root_path)==bool(case[1]),case[2])
	CreatureSheets.reset()

## A part of a split clip (the fox's sit and sleep) and a source pose show on
## the sheets the cell of the frame they name, as on the frames; a pose the
## sheets hold no cell of fails the build (sheet system S1; before it a part
## was looked up as a sheet clip of its own and failed).
func _parts_and_sources() -> void:
	var root_path := SlimeMotion.DATA_ROOT
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(root_path+"library.json"))
	var clip := "idle"
	var count: int = (data.timing_ms[clip] as Array).size()
	data["phases"] = {clip:{"enter":[0],"loop":range(1,count)}}
	var sheet := CreatureSheets.table(root_path,data,false,false)
	var built := CreatureLibraryBuilder.build_library_from(root_path,data,LookContract.Backend.SHEETS)
	check(LookContract.loaded(built),"a clip split into parts builds on the sheets (%s)" % str(built.errors))
	if not LookContract.loaded(built): return
	var single := CreatureLibraryBuilder.build_library_from(root_path,data,LookContract.Backend.FRAMES)
	var ours := built.frames as SpriteFrames
	var wrong: Array[String] = []
	for part: String in ["enter","loop"]:
		var indices: Array = data.phases[clip][part]
		for direction: String in data.directions:
			var animation := "%s_%s_%s" % [clip,part,direction]
			if not ours.has_animation(animation) or ours.get_frame_count(animation)!=indices.size() or ours.get_animation_loop(animation)!=(part=="loop"):
				wrong.append(animation)
				continue
			for index in range(indices.size()):
				var cell := ours.get_frame_texture(animation,index) as SheetFrame
				var packed: Array = sheet.frames[clip][direction][int(indices[index])]
				if cell==null or cell.region!=Rect2i(int(packed[1]),int(packed[2]),int(packed[3]),int(packed[4])) or cell.at!=Vector2i(int(packed[5]),int(packed[6])) \
						or not is_equal_approx(ours.get_frame_duration(animation,index),(single.frames as SpriteFrames).get_frame_duration(animation,index)):
					wrong.append("%s/%d" % [animation,index])
	check(wrong.is_empty(),"every part's pose is its clip's cell, with its duration (%s)" % str(wrong.slice(0,5)))
	# An export of the contract's own channels: a source pose and an empty one.
	var channel: Dictionary = LookContract.channels_of(root_path,data)[0].duplicate(true)
	channel.poses[clip+"_enter"]["south"][0] = {LookContract.SOURCE:[clip+"_loop",0]}
	var own := data.duplicate(true)
	own["channels"] = [channel]
	own[LookContract.SCHEMA_KEY] = LookContract.SCHEMA
	built = CreatureLibraryBuilder.build_library_from(root_path,own,LookContract.Backend.SHEETS)
	var shown: SheetFrame = (built.frames as SpriteFrames).get_frame_texture(clip+"_enter_south",0) as SheetFrame if LookContract.loaded(built) else null
	var named: Array = sheet.frames[clip]["south"][1]
	check(shown!=null and shown.region.position==Vector2i(int(named[1]),int(named[2])),"a source pose shows the cell of the frame it names (%s)" % str(built.errors))
	channel.poses[clip+"_enter"]["west"][0] = {LookContract.EMPTY:true}
	built = CreatureLibraryBuilder.build_library_from(root_path,own,LookContract.Backend.SHEETS)
	check(not LookContract.loaded(built) and LookContract.loaded(CreatureLibraryBuilder.build_library_from(root_path,own,LookContract.Backend.FRAMES)),
		"an empty pose has no cell: the sheets fail, the frames build")

## The GDScript files under `folder` (and below).
static func _scripts(folder: String) -> Array[String]:
	var found: Array[String] = []
	for file: String in DirAccess.get_files_at(folder):
		if file.ends_with(".gd"): found.append(folder+file)
	for child: String in DirAccess.get_directories_at(folder): found.append_array(_scripts(folder+child+"/"))
	return found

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
	_release()
	_layered_fail_closed()
	_parts_and_sources()
	for root_path: String in _roots(): _compare(root_path)
	_shown(true)
	_shown(false)
	CreatureSheets.enabled = default_enabled
	print("CREATURE SHEETS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)
