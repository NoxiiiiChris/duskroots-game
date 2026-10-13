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
## a check at run time. What shows a sheet's frame through a shader reads it
## by SpriteAnimationSystem.frame_grid.

const TABLE := "sheets.json"
const SCHEMA := 1
## What a table names of the export it was packed from (library.json).
const IDENTITY: Array[String] = ["character","version","variant","frame_size"]

## Off: every library reads its single frames (the measuring tools and the
## pixel-equality test compare both ways). Set before a library is built.
## Off until the sheets' picture is compared with the frames' in a window
## (the art gate of package 6s).
static var enabled := false

## The table of the sheets in `root`, packed from the export `library_data`
## ({}: none, switched off, another schema, or another export's).
static func table(root: String, library_data: Dictionary) -> Dictionary:
	if not enabled or not FileAccess.file_exists(root+TABLE): return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(root+TABLE))
	if not parsed is Dictionary or int(parsed.get("schema_version",0))!=SCHEMA: return {}
	if not parsed.get("pages") is Array or not parsed.get("frames") is Dictionary: return {}
	for key: String in IDENTITY:
		if parsed.get(key)!=library_data.get(key): return {}
	return parsed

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

## A clip's cells in one direction, a cell a pose (null: the table has none).
static func cells(sheet: Dictionary, clip: String, direction: String) -> Variant:
	var by_direction: Variant = sheet.get("frames",{}).get(clip)
	return by_direction.get(direction) if by_direction is Dictionary else null
