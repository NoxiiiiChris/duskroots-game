class_name WorldSounds
extends Node
## World-change sounds (A8): listens to the GeneratedWorld signals that every
## accepted edit already emits (terrain_edited, structures_changed) and turns
## their results into sounds. Because it reads results instead of tool state,
## the same path works for edits that arrive from other players later.

## Material id -> placement sound family.
const PLACE_FAMILY := {
	"earth": "soft", "sand": "soft", "snow": "soft", "clay": "soft", "fibre": "soft", "crystal_grass": "soft",
	"stone": "hard", "cobblestone": "hard", "stone_brick": "hard", "brick": "hard", "sandstone": "hard",
	"ember_stone": "hard", "obsidian": "hard",
	"wood": "wood", "planks": "wood", "birch_planks": "wood", "dark_planks": "wood",
	"glass": "glass", "ice": "glass", "crystal_stone": "glass",
}
## Material id -> building sound material (the catalogue has wood, stone, metal).
const BUILD_MATERIAL := {"wood": "wood", "planks": "wood", "birch_planks": "wood", "dark_planks": "wood"}
const DEFAULT_BUILD_MATERIAL := "stone"
const SOFT_PIECES := ["bed","rug"]
const STONE_PIECES := ["core","stairs"]
## Kinds that are not built by hand (dropped matter echoes).
const SILENT_PIECES := ["echo"]

var app: Node
var world: GeneratedWorld

func configure(owner_app: Node, generated: GeneratedWorld) -> void:
	app = owner_app
	world = generated
	name = "WorldSounds"
	world.terrain_edited.connect(_on_terrain_edited)
	world.structures_changed.connect(_on_structures_changed)

func _on_terrain_edited(result: Dictionary) -> void:
	# A blow's dent sounds with the blow (Footfalls), not like the rift tool.
	if str(result.get("actor",""))==TerrainEditAuthority.WORLD_ACTOR: return
	var matter: Dictionary = result.get("matter",{})
	var at := _where()
	var built: Dictionary = matter.get("built",{})
	if int(matter.get("raised_steps",0))>0:
		_play(&"sfx_rift_raise",at)
		_play(_place_id(built),at)
	elif int(matter.get("removed_steps",0))>0:
		_play(&"sfx_rift_dissolve",at)
	elif not built.is_empty():
		# A swap re-materialises columns without raising or lowering them.
		_play(&"sfx_rift_template",at)
	if int(matter.get("water",0))>0: _play(&"sfx_rift_water_scoop",at)
	if not (matter.get("props",[]) as Array).is_empty(): _play(&"sfx_act_rock_break",at)

func _on_structures_changed(result: Dictionary) -> void:
	var at := _where()
	var placed: Array = result.get("placed",[])
	var removed: Array = result.get("removed",[])
	var piece: Dictionary = result.get("piece",{})
	if placed.is_empty() and removed.is_empty() and str(piece.get("kind",""))=="door":
		var open := bool((piece.get("data",{}) as Dictionary).get("open",false))
		_play(&"sfx_bld_door_wood_open" if open else &"sfx_bld_door_wood_close",at)
		return
	if not placed.is_empty():
		var kind := str(world.structures.piece(str(placed[0])).get("kind",piece.get("kind","")))
		if not kind in SILENT_PIECES: _play(_piece_id(kind),at)
		return
	if not removed.is_empty():
		_play(StringName("sfx_bld_remove_"+_build_material()),at)
		return
	if not (result.get("plates",[]) as Array).is_empty():
		var refunded := not (result.get("refund",{}) as Dictionary).is_empty()
		_play(StringName(("sfx_bld_remove_" if refunded else "sfx_bld_plate_")+_build_material()),at)

func _piece_id(kind: String) -> StringName:
	if kind in SOFT_PIECES: return &"sfx_bld_furniture_soft"
	if kind in STONE_PIECES: return &"sfx_bld_furniture_stone"
	if kind in StructureLayer.FURNITURE or kind=="chest": return &"sfx_bld_furniture_wood"
	return StringName("sfx_bld_wall_"+_build_material())

func _place_id(built: Dictionary) -> StringName:
	var material := str(built.keys()[0]) if not built.is_empty() else ""
	return StringName("sfx_rift_place_"+str(PLACE_FAMILY.get(material,"soft")))

## Plates and pieces use the tool's selected material.
func _build_material() -> String:
	var material := str(app.tool.material) if app.tool!=null else ""
	return BUILD_MATERIAL.get(material,DEFAULT_BUILD_MATERIAL)

func _where() -> Vector3:
	return app.player.global_position if app.player!=null and is_instance_valid(app.player) else Vector3.ZERO

func _play(id: StringName, at: Vector3) -> void:
	if app.audio!=null: app.audio.play(id,at)
