class_name CreatureLibraryBuilder
extends RefCounted
## The one library builder of the creature look part (Documentation/plan/
## creature-architecture.md section 6.2.2, first package): turns a creature
## export into its load result (LookContract.load_result), the SpriteFrames of
## each channel with the frames of the backend the job was given. Grown from
## FragmentMob.build_library; the kinds move onto it one by one and their own
## builders go with the kind that last needs them.
##
## It touches no shared state: CreatureFrameLoader runs it on a worker and
## hands the result to its owner's adopt on the main thread; holding stays
## with CreatureLibraries and the owner's keys.
##
## Fails closed (bruchsicher): a frame that is missing or of another size, a
## pose that names nothing, a sheet cell that does not fit, all leave the
## result without frames and with its errors; nothing falls back to another
## backend or loads on the main thread in its place.

## Nominal clip rate; library.json timing_ms holds the real frame durations.
const CLIP_FPS := 10.0
## A channel's frames per animation at most (SpriteAnimationSystem's limit).
const MAX_POSES := 256
## A frame's longest duration (ms; SpriteAnimationSystem's limit).
const MAX_DURATION_MS := 10000.0

## The load result of the export in `root`, or of one of its load units (a
## ground set's key, LookContract.set_key: its library.json is its root's).
## `with_backend` is the backend the load job chose before it loaded anything
## (LookContract.backend); -1 lets the builder choose it here (a build on use,
## a tool). `load_frame` (path -> Texture2D) is the frame source; fixtures
## hand their own.
static func build_library(root: String, with_backend: int = -1, load_frame: Callable = Callable()) -> Dictionary:
	var file := CreatureLibraries.root_of(root)+CreatureFrameLoader.LIBRARY_FILE
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(file)) if FileAccess.file_exists(file) else null
	var data: Dictionary = parsed if parsed is Dictionary else {}
	if data.is_empty():
		var none: Array[Dictionary] = []
		return LookContract.load_result(data,null,{},none,LookContract.Backend.FRAMES,PackedStringArray(["no library.json in "+CreatureLibraries.root_of(root)]))
	var chosen: LookContract.Backend = LookContract.backend(root,data) if with_backend<0 else with_backend as LookContract.Backend
	return build_library_from(root,data,chosen,load_frame)

## As `build_library`, from a parsed library.json.
static func build_library_from(root: String, data: Dictionary, with_backend: LookContract.Backend, load_frame: Callable = Callable()) -> Dictionary:
	var channels := LookContract.channels_of(root,data)
	var cycle_seconds := {}
	for clip: String in data.get("timing_ms",{}):
		var durations: Variant = data.timing_ms[clip]
		# A duration that is no number is refused below; here it counts nothing.
		if durations is Array: cycle_seconds[clip] = (durations as Array).reduce(func(sum: float, ms: Variant) -> float: return sum+(float(ms)/1000.0 if SpriteAnimationSystem.number(ms) else 0.0),0.0)
	var errors := LookContract.library_errors(channels,data)
	if channels.is_empty(): errors.append("no channels in "+root)
	# A coded export has no frames to fall back to (fails closed: the kind stays away until it is released).
	if LookContract.coded(data) and with_backend!=LookContract.Backend.SHEETS: errors.append("%s: its coded pages are not released" % root)
	if not errors.is_empty(): return LookContract.load_result(data,null,cycle_seconds,channels,with_backend,errors)
	var by_channel := {}
	var effects := {}
	# A layered unit on its pages (package 7c): each strip cell's page cell.
	var pages := {}
	if with_backend==LookContract.Backend.SHEETS and LookContract.layered(data):
		pages = _layered_pages(root,data,errors)
		if not errors.is_empty(): return LookContract.load_result(data,null,cycle_seconds,channels,with_backend,errors)
	for channel: Dictionary in channels:
		if bool(channel.get(LookContract.PROCEDURAL,false)): continue
		var built: Dictionary
		if not pages.is_empty(): built = _frame_channel(data,channel,load_frame,pages)
		elif with_backend==LookContract.Backend.SHEETS: built = _sheet_channel(root,data,channel)
		else: built = _frame_channel(data,channel,load_frame)
		if not built.errors.is_empty():
			errors.append_array(built.errors)
			continue
		by_channel[str(channel.name)] = built.frames
		# The old effect coordinates belong to the poses, whatever backend draws them.
		var origins := _effects_of(channel)
		if not origins.is_empty(): effects[str(channel.name)] = origins
	# A unit's first channel: a base's body, a ground set's effects.
	var body: Variant = by_channel.get(LookContract.unit_channel(root))
	if body==null and errors.is_empty(): errors.append("no %s channel in %s" % [LookContract.unit_channel(root),root])
	var result := LookContract.load_result(data,body if errors.is_empty() else null,cycle_seconds,channels,with_backend,errors)
	result["channel_frames"] = by_channel
	result["effects"] = effects
	return result

## An animation's playback as SpriteAnimationSystem reads it: a part of a
## split clip (LookContract.parts_of) its own frames' durations and its loop.
static func _clip(data: Dictionary, clip: String) -> Dictionary:
	var parts := LookContract.parts_of(data)
	if parts.has(clip) and str(parts[clip].clip)!=clip:
		var durations: Array = data.timing_ms[parts[clip].clip]
		return {"fps":CLIP_FPS,"loop":bool(parts[clip].loop),"frame_durations_ms":(parts[clip].frames as Array).map(func(index: int) -> Variant: return durations[index])}
	return {"fps":CLIP_FPS,"loop":bool(data.get("loop",{}).get(clip,true)),"frame_durations_ms":data.get("timing_ms",{}).get(clip,[])}

## A channel from frames of their own: each pose its frame, an empty pose
## none, a source the frame of the pose it names (shared, not loaded twice).
## A strip's cell is read from the strip, or from its unit's page where
## `pages` holds them (_layered_pages: the same poses, sources and empty
## poses, only the texels' place differs).
static func _frame_channel(data: Dictionary, channel: Dictionary, load_frame: Callable, pages: Dictionary = {}) -> Dictionary:
	var loader := load_frame if load_frame.is_valid() else Callable(CreatureLibraryBuilder,"_load")
	var canvas := Vector2(float(channel.canvas[0]),float(channel.canvas[1]))
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	var poses: Dictionary = channel.poses
	var loaded := {}
	var errors := PackedStringArray()
	for clip: String in poses:
		var playback := _clip(data,clip)
		var durations: Array = playback.frame_durations_ms
		for direction: String in poses[clip]:
			var row: Array = poses[clip][direction]
			var animation := clip+"_"+direction
			if row.size()>MAX_POSES or (not durations.is_empty() and durations.size()!=row.size()):
				errors.append("%s: %d poses for %d durations" % [animation,row.size(),durations.size()])
				continue
			var bad: Array = durations.filter(func(ms: Variant) -> bool: return not SpriteAnimationSystem.number(ms) or float(ms)<=0.0 or float(ms)>MAX_DURATION_MS)
			if not bad.is_empty():
				errors.append("%s: frame durations out of range %s" % [animation,str(bad)])
				continue
			frames.add_animation(animation)
			frames.set_animation_loop(animation,bool(playback.loop))
			frames.set_animation_speed(animation,float(playback.fps))
			for index in range(row.size()):
				var texture: Texture2D = null
				var entry: Variant = row[index]
				var kind := LookContract.pose_kind(entry)
				if kind==LookContract.Pose.FRAME: texture = _frame(LookContract.pose_path(entry),canvas,loader,loaded,errors)
				elif kind==LookContract.Pose.SOURCE:
					var source := LookContract.pose_source(entry,direction)
					var target: Variant = poses[source[0]][source[1]][int(source[2])]
					# The pose it plays, built as what it is (a frame of its own or a strip's cell).
					if LookContract.pose_kind(target)==LookContract.Pose.CELL: texture = _cell(target,canvas,loader,loaded,errors) if pages.is_empty() else _page_cell(target,canvas,pages,errors)
					else: texture = _frame(LookContract.pose_path(target),canvas,loader,loaded,errors)
				elif kind==LookContract.Pose.CELL: texture = _cell(entry,canvas,loader,loaded,errors) if pages.is_empty() else _page_cell(entry,canvas,pages,errors)
				var duration := 1.0 if durations.is_empty() else float(durations[index])*frames.get_animation_speed(animation)/1000.0
				frames.add_frame(animation,texture,duration)
	return {"frames":frames,"errors":errors}

## Animation -> the effect coordinates of its poses (LookContract.effect_origin,
## null where a pose has none), for the animations that carry any.
static func _effects_of(channel: Dictionary) -> Dictionary:
	var effects := {}
	for clip: String in channel.poses:
		for direction: String in channel.poses[clip]:
			var origins: Array = (channel.poses[clip][direction] as Array).map(func(entry: Variant) -> Variant: return LookContract.effect_origin(entry))
			if origins.any(func(origin: Variant) -> bool: return origin!=null): effects[clip+"_"+direction] = origins
	return effects

## The frame at `path`, loaded once per build; a missing one or one of
## another size is an error.
static func _frame(path: String, canvas: Vector2, loader: Callable, loaded: Dictionary, errors: PackedStringArray) -> Texture2D:
	if loaded.has(path): return loaded[path]
	var texture: Texture2D = loader.call(path)
	if texture==null: errors.append("missing frame "+path)
	elif texture.get_size()!=canvas: errors.append("frame %s is %s, not its canvas %s" % [path,str(texture.get_size()),str(canvas)])
	loaded[path] = texture
	return texture

## A cell of a strip on its canvas (package 7b): a SheetFrame whose page is
## the strip, its region the cell and its place the cell's on the canvas, so
## it is drawn on the whole canvas and read through the one texel reader like
## every other kind's frame (creature-architecture.md 13.2; the cropped
## AtlasTexture it was before drew a quad of its region only). The strip is
## loaded once per build. A strip that is missing, or a cell outside its
## strip or its canvas, is an error.
static func _cell(entry: Dictionary, canvas: Vector2, loader: Callable, loaded: Dictionary, errors: PackedStringArray) -> Texture2D:
	var path := LookContract.pose_path(entry)
	if not loaded.has(path):
		loaded[path] = loader.call(path)
		if loaded[path]==null: errors.append("missing strip "+path)
	var strip: Texture2D = loaded[path]
	if strip==null: return null
	var region := LookContract.cell_region(entry)
	var at := LookContract.cell_at(entry)
	if region.end.x>float(strip.get_width()) or region.end.y>float(strip.get_height()) or at.x+region.size.x>canvas.x or at.y+region.size.y>canvas.y:
		errors.append("a cell of %s at %s is outside its strip or its canvas %s" % [path,str(region),str(canvas)])
		return null
	return SheetFrame.new(strip,Rect2i(region),Vector2i(at),Vector2i(canvas))

## A layered unit's pages (package 7c): its table's cells by strip (its path
## below the source's strips folder) and x, the pages loaded, the strips'
## folder. A table that is missing or names a page that does not load is an
## error ({}: the build fails, it never falls back to the strips).
static func _layered_pages(root: String, data: Dictionary, errors: PackedStringArray) -> Dictionary:
	# The job chose the sheets before it loaded: the switch acts at the next load.
	var sheet := CreatureSheets.table(root,data,false,false)
	if sheet.is_empty():
		errors.append("%s: no sheets for its unit" % root)
		return {}
	var loaded := CreatureSheets.pages(root,sheet)
	if loaded.is_empty() or loaded.has(null):
		errors.append("%s: a page of its unit is missing" % root)
		return {}
	return {"cells":sheet.cells,"pages":loaded,"palettes":CreatureSheets.palettes(sheet),"lit":CreatureSheets.lit_pages(sheet),"strips":LookContract.strips_of(CreatureLibraries.root_of(root),data)}

## A strip's cell read from its unit's page: the page's region the table
## names, at the strip cell's place on the canvas. A cell the table lacks, or
## one that is not the strip cell's size and place or leaves its page, is an
## error (fails closed).
static func _page_cell(entry: Dictionary, canvas: Vector2, pages: Dictionary, errors: PackedStringArray) -> Texture2D:
	var path := LookContract.pose_path(entry).trim_prefix(str(pages.strips))
	var region := LookContract.cell_region(entry)
	var at := LookContract.cell_at(entry)
	var found: Variant = (pages.cells.get(path,{}) as Dictionary).get(str(int(region.position.x)))
	if not found is Array or (found as Array).size()!=7 or int(found[0])<0 or int(found[0])>=(pages.pages as Array).size():
		errors.append("%s@%d: no cell on a page" % [path,int(region.position.x)])
		return null
	var page: Texture2D = pages.pages[int(found[0])]
	var cell := Rect2i(int(found[1]),int(found[2]),int(found[3]),int(found[4]))
	if cell.size!=Vector2i(region.size) or Vector2i(int(found[5]),int(found[6]))!=Vector2i(at) or not Rect2i(Vector2i.ZERO,Vector2i(page.get_size())).encloses(cell) \
			or at.x+region.size.x>canvas.x or at.y+region.size.y>canvas.y:
		errors.append("%s@%d: its page cell %s is not the strip's cell" % [path,int(region.position.x),str(found)])
		return null
	var palettes: Array = pages.get("palettes",[])
	var coded := int(found[0])<palettes.size()
	return SheetFrame.new(page,cell,Vector2i(at),Vector2i(canvas),palettes[int(found[0])] if coded else null,coded and pages.lit[int(found[0])])

static func _load(path: String) -> Texture2D:
	return load(path) as Texture2D if ResourceLoader.exists(path) else null

## The body channel from the export's sheets (CreatureSheets): each pose the
## cell of the frame it shows, a part of a split clip or a source the cell
## of the frame it names, so the sheets build what the single frames build.
## A pose the table holds no cell of (an empty pose, a strip's cell, a frame
## not packed) or a cell that does not fit fails the build. Layers and
## effects on pages come with the packages that repack them.
static func _sheet_channel(root: String, data: Dictionary, channel: Dictionary) -> Dictionary:
	# The job chose the sheets before it loaded: the switch acts at the next load.
	var sheet := CreatureSheets.table(root,data,false,false)
	if str(channel.role)!=LookContract.BODY or sheet.is_empty():
		return {"frames":null,"errors":PackedStringArray(["%s: no sheets for channel %s" % [root,str(channel.name)]])}
	var by_path := _cells_by_path(root,sheet)
	var poses: Dictionary = channel.poses
	var clips := {}
	var cells := {}
	var errors := PackedStringArray()
	for clip: String in poses:
		for direction: String in poses[clip]:
			var animation := clip+"_"+direction
			clips[animation] = _clip(data,clip)
			var row := []
			for entry: Variant in poses[clip][direction]:
				var shown: Variant = entry
				if LookContract.pose_kind(entry)==LookContract.Pose.SOURCE:
					var source := LookContract.pose_source(entry,direction)
					shown = poses[source[0]][source[1]][int(source[2])]
				var cell: Variant = by_path.get(LookContract.pose_path(shown)) if LookContract.pose_kind(shown)==LookContract.Pose.FRAME else null
				if cell==null: errors.append("%s: a pose of %s has no cell in the sheets" % [root,animation])
				row.append(cell)
			cells[animation] = row
	if not errors.is_empty(): return {"frames":null,"errors":errors}
	var canvas := Vector2(float(channel.canvas[0]),float(channel.canvas[1]))
	var pages := CreatureSheets.pages(root,sheet)
	errors = SpriteAnimationSystem.sheet_validation_errors(clips,cells,pages,canvas)
	if not errors.is_empty(): return {"frames":null,"errors":errors}
	return {"frames":SpriteAnimationSystem.build_sheet_sequences(clips,cells,pages,canvas),"errors":PackedStringArray()}

## Frame path (as LookContract.channels_of names an export's frames) -> its
## cell, for every pose the table packed.
static func _cells_by_path(root: String, sheet: Dictionary) -> Dictionary:
	var by_path := {}
	for clip: String in sheet.frames:
		var by_direction: Variant = sheet.frames[clip]
		if not by_direction is Dictionary: continue
		for direction: String in by_direction:
			var row: Variant = by_direction[direction]
			if not row is Array: continue
			for index in range((row as Array).size()):
				by_path[root+clip+"/"+direction+"/frame_%02d.png" % index] = row[index]
	return by_path
