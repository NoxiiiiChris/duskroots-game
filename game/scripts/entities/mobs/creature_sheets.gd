class_name CreatureSheets
extends RefCounted
## A creature export's sheets (performance package 6s, 2026-10-11): every
## frame cropped to its figure and packed into a few pages, written beside
## the single frames by tools/blender_pixel/creature_sheets.py (`sheets.json`
## and `sheets/page_N.png` in the export's folder). A Slime form of 1,320
## frames is one or two textures in place of 1,320, with a third of the
## texels; the pixels are the frames' own.
##
## An export without sheets, or with a table that is not its own or does
## not fit it, is read from its single frames as before. That the pixels are
## the frames' is the packer's check and tests/test_creature_sheets.gd, not
## a check at run time. A sheet's frame is a SheetFrame: it has no texture
## of its own, and every shader that shows it reads it through
## SpriteAnimationSystem.read_frame (body, halo and shadow twin).
##
## Which exports the game reads from their sheets is a release per export
## (sheet_release.json, its verified output pinned), and a project setting
## stops them all (sheet system S1, user 2026-10-21).
##
## A layered export packed as a new version (the Ancients, the Elementals;
## creature package 7c) has a table per load unit (LookContract.set_key):
## `sheets.json` for its base, `sheets_set_<ground>.json` for each further
## ground set, each with pages of its own and a cell per strip cell (its path
## below the source's strips and its x). Its release row pins every unit's
## table; a unit is read from its pages only while all of them hold.

const TABLE := "sheets.json"
const SCHEMA := 1
## A layered export's unit tables (tools/blender_pixel/layered_sheets.py).
const LAYERED_SCHEMA := 2
## A coded table's version (tools/blender_pixel/coded_sheets.py), and what a palette holds.
const CODED_SCHEMA := 1
const PALETTE_SIZE := 256
const RGBA_BYTES := 4
## What a table names of the export it was packed from (library.json).
const IDENTITY: Array[String] = ["character","version","variant","frame_size"]
## The exports the game reads from their sheets (sheet system S1, user
## 2026-10-21): a row per export folder, released when its window comparison
## of sheets against frames was identical in every pass. A row pins the
## verified output, the sha256 of the export's sheets.json (which names every
## page's sha256 and every cell) and of its library.json; a table or library
## that is no longer the one released is read from its single frames.
## Rows are written by tools/blender_pixel/creature_sheets.py --release.
const RELEASE_FILE := "res://data/creatures/sheet_release.json"
const RELEASE_SCHEMA := 1
## The emergency stop (user 2026-10-21: a project setting, developers only):
## false reads every export from its single frames, released or not. Acts at
## the next load of a library (a job keeps the backend it chose).
const SWITCH_SETTING := "duskroot/creatures/sheets"

## The switch the loads read: the project setting, set again by the tools
## and tests that compare both ways. Set before a library is built.
static var enabled: bool = bool(ProjectSettings.get_setting(SWITCH_SETTING,true))
## Export folders read from their sheets without a release: the window
## comparison and the tests that check a candidate before it is released.
## The game never sets it (test_creature_sheets.gd holds its scripts to it).
static var trial: Dictionary = {}

## Folder -> whether its release holds (hashed once per export and process).
static var _held: Dictionary = {}
## The release rows (null until read).
static var _rows: Variant = null
## The release check may run on a loader's worker as well as the main thread
## (Godot's Mutex is recursive: `holds` reads `rows` under it).
static var _lock := Mutex.new()

## The table of the sheets in `root`, packed from the export `library_data`
## ({}: none, switched off, not released, another schema, or another
## export's).
## `switched` off: read whatever the switch says (a load job that chose the
## sheets before it loaded keeps them; the switch acts at the next load).
## `released` off: whether released or not (a job that chose the sheets,
## which only a released or trial export can; the pixel check of every
## packed export, user 2026-10-17).
## `root` may be a unit's key (LookContract.set_key): its table is the
## unit's, its release the export folder's.
static func table(root: String, library_data: Dictionary, switched: bool = true, released: bool = true) -> Dictionary:
	var folder := CreatureLibraries.root_of(root)
	var file := folder+table_file(root)
	if (switched and not enabled) or not FileAccess.file_exists(file): return {}
	if released and not (trial.has(folder) or holds(folder)): return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	if not parsed is Dictionary or not parsed.get("pages") is Array: return {}
	if LookContract.coded(library_data):
		var unit := LookContract.unit_of_key(root)
		if int(parsed.get("schema_version",0))!=CODED_SCHEMA or not parsed.get("cells") is Dictionary or str(parsed.get("unit",""))!=unit \
				or not unit in units(library_data): return {}
	elif LookContract.layered(library_data):
		var unit := LookContract.SET_PART+LookContract.set_of_key(root) if not LookContract.set_of_key(root).is_empty() else ""
		# A unit its library does not name has no table its release pins.
		if int(parsed.get("schema_version",0))!=LAYERED_SCHEMA or not parsed.get("cells") is Dictionary or str(parsed.get("unit",""))!=unit \
				or not unit in units(library_data): return {}
	elif int(parsed.get("schema_version",0))!=SCHEMA or not parsed.get("frames") is Dictionary or root!=folder: return {}
	for key: String in IDENTITY:
		if parsed.get(key)!=library_data.get(key): return {}
	return parsed

## The file of the table of `root`'s unit: the base's, or a further ground
## set's (`sheets_set_<ground>.json`).
static func table_file(root: String) -> String:
	var unit := LookContract.unit_of_key(root)
	return TABLE if unit.is_empty() else "sheets_%s.json" % unit.replace(":","_")

## Whether the export in `root` is released and its sheets.json and
## library.json are the ones released. A row that no longer holds is noted
## once and read as unreleased.
static func holds(root: String) -> bool:
	_lock.lock()
	if not _held.has(root):
		var row: Variant = rows().get(root)
		var ok := row is Dictionary
		if ok:
			ok = FileAccess.get_sha256(root+TABLE)==str(row.get("sheets_sha256","")) \
				and FileAccess.get_sha256(root+CreatureFrameLoader.LIBRARY_FILE)==str(row.get("library_sha256",""))
			# A layered version's row pins the table of every unit its library names
			# (`tables`: unit -> sha256); one that misses a unit holds nothing (that
			# set's table would go unpinned).
			var tables: Variant = row.get("tables")
			if ok and tables is Dictionary:
				for unit: String in tables:
					var key := root if unit.is_empty() else CreatureLibraries.part(root,unit)
					ok = ok and FileAccess.get_sha256(root+table_file(key))==str(tables[unit])
			if ok:
				for unit: String in _library_units(root):
					ok = ok and tables is Dictionary and (tables as Dictionary).has(unit)
			if not ok: push_warning("CreatureSheets: %s is released but its sheets or library are no longer the ones released; it reads its single frames" % root)
		_held[root] = ok
	var held: bool = _held[root]
	_lock.unlock()
	return held

## The load units of the export in `root` (its library.json read once here,
## under the release lock).
static func _library_units(root: String) -> PackedStringArray:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(root+CreatureFrameLoader.LIBRARY_FILE)) if FileAccess.file_exists(root+CreatureFrameLoader.LIBRARY_FILE) else null
	return units(parsed) if parsed is Dictionary else PackedStringArray()

## A layered export's load units, as tools/blender_pixel/layered_sheets.py
## packs them: its base (""), and one a further ground set ("set:<ground>");
## none for any other export.
static func units(library_data: Dictionary) -> PackedStringArray:
	var found := PackedStringArray()
	if LookContract.coded(library_data): return PackedStringArray(library_data.load_units.get("units",[]))
	if not LookContract.layered(library_data): return found
	found.append("")
	var fx: Variant = library_data.get("fx")
	if fx is Dictionary and (fx as Dictionary).get("grounds") is Array:
		for ground: Variant in fx.grounds:
			if str(ground)!=str(fx.get("default_ground","")): found.append(LookContract.SET_PART+str(ground))
	return found

## The release rows by export folder ({} when the file is missing or not its
## schema: nothing released).
static func rows() -> Dictionary:
	_lock.lock()
	if _rows==null:
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(RELEASE_FILE)) if FileAccess.file_exists(RELEASE_FILE) else null
		var valid := parsed is Dictionary and int(parsed.get("schema_version",0))==RELEASE_SCHEMA and parsed.get("released") is Dictionary
		_rows = parsed.released if valid else {}
	var read: Dictionary = _rows
	_lock.unlock()
	return read

## What the loads read, for the measuring tools' reports.
static func summary() -> String:
	if not enabled: return "their single frames (the sheets switched off)"
	var held := rows().keys().filter(func(root: String) -> bool: return holds(root))
	return "the sheets of %d released exports (%d rows), single frames elsewhere" % [held.size(),rows().size()]

## Forgets what was read and hashed (tests that write their own rows).
static func reset(with_rows: Variant = null) -> void:
	_lock.lock()
	_held.clear()
	_rows = with_rows
	_lock.unlock()

## The pages' resource paths, in the table's order.
static func page_paths(root: String, sheet: Dictionary) -> PackedStringArray:
	var paths := PackedStringArray()
	for page: Variant in sheet.get("pages",[]):
		paths.append(CreatureLibraries.root_of(root)+str(page.get("file","")) if page is Dictionary else "")
	return paths

## A coded table's palettes, one 256 x 1 texture a page in the table's order: each code's colour, a lit page's codes
## from the table's `glow` first_code up its tone of the ramp (coded_sheets.py). Empty for any other table.
static func palettes(sheet: Dictionary) -> Array[Texture2D]:
	var made: Array[Texture2D] = []
	if str(sheet.get("coding",""))!="palette": return made
	var glow: Dictionary = sheet.get("glow",{})
	for page: Variant in sheet.get("pages",[]):
		var bytes := PackedByteArray()
		bytes.resize(PALETTE_SIZE*RGBA_BYTES)
		var codes: Array = page.get("palette",[]) if page is Dictionary else []
		for code in range(mini(codes.size(),PALETTE_SIZE)):
			for channel in range(RGBA_BYTES): bytes[code*RGBA_BYTES+channel] = int(codes[code][channel])
		if not glow.is_empty() and bool(page.get("lit",true)):
			var ramp: Array = glow.get("ramp",[])
			for code in range(int(glow.get("first_code",PALETTE_SIZE)),PALETTE_SIZE):
				var tone: int = (code-int(glow.first_code))%int(glow.group_step)
				if tone>=ramp.size(): continue
				for channel in range(RGBA_BYTES-1): bytes[code*RGBA_BYTES+channel] = int(ramp[tone][channel])
				bytes[code*RGBA_BYTES+RGBA_BYTES-1] = 255
		made.append(ImageTexture.create_from_image(Image.create_from_data(PALETTE_SIZE,1,false,Image.FORMAT_RGBA8,bytes)))
	return made

## A coded table's pages that hold pixels lit from inside, in the table's order: a page is lit unless it says not, in
## a table that has a `glow`.
static func lit_pages(sheet: Dictionary) -> Array[bool]:
	var lit: Array[bool] = []
	for page: Variant in sheet.get("pages",[]):
		lit.append(sheet.has("glow") and page is Dictionary and bool(page.get("lit",true)))
	return lit

## The pages as textures (null for one that is missing).
static func pages(root: String, sheet: Dictionary) -> Array[Texture2D]:
	var loaded: Array[Texture2D] = []
	for path: String in page_paths(root,sheet):
		loaded.append(load(path) as Texture2D if ResourceLoader.exists(path) else null)
	return loaded
