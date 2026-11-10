extends SceneTree
## The coded pages' read in a window (a tool for the art gate of the Firnhauer's release, not a test): the renderer
## must hand the shader a coded page's byte as it lies in the file, whatever the sampler's colour hint. A sample of
## cells of every drawn unit is drawn twice through the one reader, the sprite and the pass unchanged: once from its
## coded page and palette, once from the same pixels decoded on the CPU into a page of colours. Prints the differing
## pixels of each cell and exits 1 on any, or on a cell that drew nothing (two empty pictures are equal too). `--out=<png>`
## saves the last cell's coded picture. Windowed, with the coord lock `measuring`.
## Usage: Godot --path game --script res://tests/capture_firnhauer_pages.gd [-- --kind=firnhauer_juvenile] [--out=<png>]

const KIND := "firnhauer"
const TABLES: Array[String] = ["sheets.json","sheets_group_fight.json","sheets_set_stone.json"]
const CELLS_A_TABLE := 12
## The largest canvas of the export's cells, its effects' (library.json fx.canvas_size), drawn one texel a pixel.
const VIEW_PX := 1792
const SETTLE_FRAMES := 3
const SEED_VALUE := 7
const CELL_FIELDS := 7

var _rng := RandomNumberGenerator.new()
var _viewport: SubViewport
var _sprite: Sprite3D
var _material: ShaderMaterial

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	_rng.seed = SEED_VALUE
	var kind := KIND
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--kind="): kind = argument.trim_prefix("--kind=")
	var root_path := str(FirnhauerActor.KINDS[kind])
	# A background window stops drawing on macOS: keep this one on top.
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	_stage()
	var differing := 0
	var drawn := 0
	var empty := 0
	var last: Image = null
	for file: String in TABLES:
		var sheet: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(root_path+file))
		var palettes := CreatureSheets.palettes(sheet)
		var lit := CreatureSheets.lit_pages(sheet)
		var cells: Array = _cells(sheet.cells)
		for index in range(CELLS_A_TABLE):
			var cell: Array = cells[_rng.randi_range(0,cells.size()-1)]
			var page_index := int(cell[0])
			var path: String = root_path+str(sheet.pages[page_index].file)
			var page := load(path) as Texture2D
			if index==0: print("%s: %s, imported as image format %d" % [file,path.get_file(),page.get_image().get_format()])
			var raw := Image.load_from_file(ProjectSettings.globalize_path(path))
			var region := Rect2i(int(cell[1]),int(cell[2]),int(cell[3]),int(cell[4]))
			var at := Vector2i(int(cell[5]),int(cell[6]))
			var canvas := Vector2i(VIEW_PX,VIEW_PX)
			var coded := await _shot(SheetFrame.new(page,region,at,canvas,palettes[page_index],lit[page_index]))
			var plain := await _shot(SheetFrame.new(_decoded(raw,palettes[page_index]),region,at,canvas))
			var count := _difference(coded,plain)
			var seen := _opaque(coded)
			if seen==0: empty += 1
			last = coded
			drawn += 1
			differing += count
			print("  %s page %d cell %s: %d opaque, %d pixels differ" % [file,page_index,str(region),seen,count])
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out=") and last!=null: last.save_png(argument.trim_prefix("--out="))
	print("FIRNHAUER PAGES of %s: %d cells, %d drew nothing, %d pixels differ" % [kind,drawn,empty,differing])
	quit(1 if differing>0 or empty>0 else 0)

## Every cell of a table's nested cells, the empty ones left out.
func _cells(from: Variant) -> Array:
	var found: Array = []
	if from is Dictionary:
		for value: Variant in from.values(): found.append_array(_cells(value))
	elif from is Array:
		if (from as Array).size()==CELL_FIELDS and not from[0] is Array: found.append(from)
		else:
			for value: Variant in from: found.append_array(_cells(value))
	return found

## The page's pixels in colours, as the palette says.
func _decoded(raw: Image, palette: Texture2D) -> Texture2D:
	var colours := palette.get_image()
	var out := Image.create(raw.get_width(),raw.get_height(),false,Image.FORMAT_RGBA8)
	raw.convert(Image.FORMAT_L8)
	for y in range(raw.get_height()):
		for x in range(raw.get_width()):
			var code := raw.get_pixel(x,y).r8
			if code>0: out.set_pixel(x,y,colours.get_pixel(code,0))
	return ImageTexture.create_from_image(out)

func _stage() -> void:
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(VIEW_PX,VIEW_PX)
	_viewport.transparent_bg = true
	_viewport.own_world_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_viewport)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.0
	camera.position = Vector3(0.0,0.0,2.0)
	_viewport.add_child(camera)
	camera.make_current()
	_sprite = Sprite3D.new()
	_sprite.pixel_size = 1.0/float(VIEW_PX)
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_material = ShaderMaterial.new()
	_material.shader = CreatureLookProfile.UNLIT_SHADER
	_sprite.material_override = _material
	_viewport.add_child(_sprite)

func _shot(frame: SheetFrame) -> Image:
	_sprite.texture = frame
	SpriteAnimationSystem.read_frame(_material,frame)
	for index in range(SETTLE_FRAMES): await process_frame
	await RenderingServer.frame_post_draw
	return _viewport.get_texture().get_image()

func _opaque(image: Image) -> int:
	var count := 0
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			if image.get_pixel(x,y).a>0.5: count += 1
	return count

func _difference(a: Image, b: Image) -> int:
	var count := 0
	for y in range(a.get_height()):
		for x in range(a.get_width()):
			if a.get_pixel(x,y)!=b.get_pixel(x,y): count += 1
	return count
