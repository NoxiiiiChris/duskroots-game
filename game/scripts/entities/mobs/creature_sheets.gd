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

const TABLE := "sheets.json"
const SCHEMA := 1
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
static func table(root: String, library_data: Dictionary, switched: bool = true, released: bool = true) -> Dictionary:
	if (switched and not enabled) or not FileAccess.file_exists(root+TABLE): return {}
	if released and not (trial.has(root) or holds(root)): return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(root+TABLE))
	if not parsed is Dictionary or int(parsed.get("schema_version",0))!=SCHEMA: return {}
	if not parsed.get("pages") is Array or not parsed.get("frames") is Dictionary: return {}
	for key: String in IDENTITY:
		if parsed.get(key)!=library_data.get(key): return {}
	return parsed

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
			if not ok: push_warning("CreatureSheets: %s is released but its sheets or library are no longer the ones released; it reads its single frames" % root)
		_held[root] = ok
	var held: bool = _held[root]
	_lock.unlock()
	return held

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
		paths.append(root+str(page.get("file","")) if page is Dictionary else "")
	return paths

## The pages as textures (null for one that is missing).
static func pages(root: String, sheet: Dictionary) -> Array[Texture2D]:
	var loaded: Array[Texture2D] = []
	for path: String in page_paths(root,sheet):
		loaded.append(load(path) as Texture2D if ResourceLoader.exists(path) else null)
	return loaded
