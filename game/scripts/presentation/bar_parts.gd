class_name BarParts
extends RefCounted
## The HUD experience bar's pixel art (Codex sheet X1, user 2026-10-15:
## variant A): `assets/runtime/ui/bars/v1`, cut by
## tools/ability_icons/bar_parts.py. A bar is its frame (with the empty track)
## and its fill, which stands in the track at `track(bar)` (texels of the
## frame). A missing part fails closed (null: nothing is drawn). The liquid on
## the fills is the shared shader LIQUID_SHADER. The loading bar's parts
## (load_*.png, sheet L1) left the folder with the loading ring (user
## 2026-10-24/25; backup in ~/Desktop/Duskroot_Archive).

const FOLDER := "res://assets/runtime/ui/bars/v1/"
const INDEX := "index.json"
const LIQUID_SHADER := preload("res://art/shaders/ui/dr_ui_bar_liquid.gdshader")
const XP_FRAME := "xp_frame"
const XP_FILL := "xp_fill"
const PARTS: Array[String] = [XP_FRAME,XP_FILL]
## The bars named in the index's tracks.
const XP := "xp"

static var _parts: Dictionary = {}
static var _tracks: Dictionary = {}

## Part `name` as a texture, or null.
static func part(name: String) -> Texture2D:
	if not _parts.has(name):
		var path := FOLDER+name+".png"
		_parts[name] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _parts[name]

## Loads every part ahead (the loading screen calls it, so nothing is read
## from disk in play when the HUD first shows its bar).
static func load_all() -> void:
	for name: String in PARTS: part(name)
	track(XP)

## Where bar `bar`'s fill stands in its frame (texels), or an empty Rect2i
## when the index is missing or does not fit its parts.
static func track(bar: String) -> Rect2i:
	if bar!=XP: return Rect2i()
	if _tracks.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FOLDER+INDEX)) if FileAccess.file_exists(FOLDER+INDEX) else null
		var tracks: Variant = (parsed as Dictionary).get("tracks",{}) if parsed is Dictionary else {}
		_tracks = {XP:Rect2i()}
		if tracks is Dictionary:
			var values: Variant = (tracks as Dictionary).get(XP)
			if values is Array and (values as Array).size()==4:
				_tracks[XP] = Rect2i(int(values[0]),int(values[1]),int(values[2]),int(values[3]))
	var rect: Rect2i = _tracks.get(bar,Rect2i())
	var frame := part(XP_FRAME)
	var fill := part(XP_FILL)
	# The track must hold the fill and lie inside the frame.
	if frame==null or fill==null or rect.size!=Vector2i(fill.get_size()) or not Rect2i(Vector2i.ZERO,Vector2i(frame.get_size())).encloses(rect):
		return Rect2i()
	return rect

## A fresh material for a bar's liquid (its own uniforms, the shared shader).
static func liquid(tint: Color, sparkle: bool, phase: float = 0.0) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = LIQUID_SHADER
	material.set_shader_parameter("tint",tint)
	material.set_shader_parameter("sparkle",sparkle)
	material.set_shader_parameter("phase",phase)
	return material
