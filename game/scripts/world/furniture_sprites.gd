class_name FurnitureSprites
extends RefCounted
## Furniture in the binding C+ prop look (user 2026-09-29, batch 1: bed,
## table, chair, lamp): one sprite per placement rotation from
## tools/blender_pixel/props/furniture_props.py, drawn like the world props
## (WorldPropScatter.sprite: true depth, sun and contact shadow, glowing lamp
## shade and rift crystal). The anchor is the footprint centre on the floor.
## Pieces without sprites keep StructurePieces' block look until they are
## built; a broken manifest or sprite is reported, never silent.

const MANIFEST := "res://assets/runtime/structures/furniture/furniture.json"
const TEXTURE_ROOT := "res://assets/runtime/structures/furniture/"
const DEPTH_STRENGTH := 1.0
## A read-only asset cache (pure data, same for every peer).
static var _props: Dictionary = {}
static var _loaded := false

## The prop dictionary for WorldPropScatter.sprite, {} without a sprite.
static func prop(kind: String, rot: int) -> Dictionary:
	if not _loaded: _load()
	return _props.get(kind+"/"+str(posmod(rot,4)),{})

## The manifest's rows as catalogue entries through WorldPropCatalog.validated
## (the world props' own checks), plus the glow mask; a row whose footprint
## differs from StructureLayer.KINDS is refused (the sprite's pivot would miss).
static func _load() -> void:
	_loaded = true
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST)) if FileAccess.file_exists(MANIFEST) else null
	if not data is Dictionary or not (data as Dictionary).get("pieces") is Dictionary:
		push_error("Furniture sprites: missing or invalid "+MANIFEST)
		return
	var px_per_m := float(data.get("px_per_metre",24.0))
	var problems: Array[String] = []
	for kind: String in data.pieces:
		var size: Vector2i = (StructureLayer.KINDS.get(kind,{}) as Dictionary).get("size",Vector2i.ONE)
		for row: Dictionary in data.pieces[kind]:
			var id := "furniture_%s_r%d" % [kind,int(row.get("rot",0))]
			var footprint: Array = row.get("size",[])
			if footprint.size()!=2 or Vector2i(int(footprint[0]),int(footprint[1]))!=size:
				problems.append("Footprint differs from StructureLayer.KINDS: "+id)
				continue
			var pixels: Array = row.get("size_px",[0,0])
			var prop := WorldPropCatalog.validated({"id":id,"status":"approved","category":"prop","layer":"main","weight":0,
				"texture":row.get("texture",""),"anchor_px":row.get("anchor_px"),"world_height_m":float(pixels[1])/px_per_m,
				"normal_texture":row.get("normal_texture",""),"depth_strength":DEPTH_STRENGTH,
				"depth_m":row.get("depth_m"),"depth_origin_m":row.get("depth_origin_m")},TEXTURE_ROOT,problems)
			if prop.is_empty(): continue
			if row.has("glow_mask"):
				var glow := load(str(row.glow_mask)) as Texture2D
				if glow==null or glow.get_size()!=(prop.texture as Texture2D).get_size():
					problems.append("Invalid glow mask: "+id)
					continue
				prop["glow_mask"] = glow
			_props[kind+"/"+str(int(row.rot))] = prop
	if not problems.is_empty(): push_error("Furniture sprites: "+"; ".join(problems))
