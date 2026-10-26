class_name RiftToolBreak
extends RefCounted
## The rift tool's breaking (A4.8 part 8, build-rework.md §2.5): right click in
## Bauen breaks the face anchor aimed at the press, through the op its owner
## needs, each validated and charged by its authority:
## - an echo lying by the aimed column, or a piece: structure "remove" (the
##   piece's materials come back);
## - a plate's band: structure "cut" [low, high) (rift energy per step, the
##   material back whole);
## - a band of the ground: the terrain op "break" [x, z, low, high]
##   (TerrainHollowOps, package 4b): the top band lowers the column, a band
##   under it is a niche or deepens a hollow, a roof left too thin falls, the
##   props on a broken top go with it; under lake or stream water the band
##   scoops the water and the bed stays (A3). The authority charges and
##   yields the removed volume (the cave's yield cap) and holds the locks by
##   interval.
## The tool opens and closes the undo step around it.

## The authority a planned break goes to (`plan`).
const STRUCTURE := "structure"
const TERRAIN := "terrain"

var tool: RiftTool

## Breaks what `anchor` names (one intent).
func submit(anchor: FaceAnchor) -> void:
	var planned := plan(anchor,_echo_near(anchor))
	if planned.has(STRUCTURE): _structure(planned[STRUCTURE])
	else: _terrain(planned[TERRAIN],anchor.column)

## What breaking `anchor` sends, before the intent's id, actor and revision:
## {STRUCTURE: {op, ...}} or {TERRAIN: {op, ...}}. `echo`: an echo lying by
## the aimed top ("" for none).
static func plan(anchor: FaceAnchor, echo: String) -> Dictionary:
	if not echo.is_empty(): return {STRUCTURE:{"op":"remove","ids":[echo]}}
	var column := anchor.column
	var band := [column.x,column.y,anchor.band.x,anchor.band.y]
	match anchor.owner:
		FaceAnchor.PIECE: return {STRUCTURE:{"op":"remove","ids":[anchor.piece]}}
		FaceAnchor.PLATE: return {STRUCTURE:{"op":"cut","cells":[band]}}
	return {TERRAIN:{"op":TerrainHollowOps.BREAK,"targets":[band]}}

## An echo (no collider of its own) on or next to the column a top face
## belongs to, "" for none.
func _echo_near(anchor: FaceAnchor) -> String:
	if anchor.face!=FaceAnchor.Face.UP: return ""
	for dy in range(-1,2):
		for dx in range(-1,2):
			for value: Dictionary in tool.world.structures.pieces_at(anchor.column+Vector2i(dx,dy)):
				if value.kind=="echo": return str(value.id)
	return ""

func _structure(fields: Dictionary) -> void:
	tool.last_result = tool.world.submit_structure(tool.strokes.structure_intent(str(fields.op),fields))
	if not tool.last_result.ok:
		tool.say(tool.reason_text(str(tool.last_result.reason)))
		return
	var notes: Array[String] = []
	for material: String in tool.last_result.get("refund",{}):
		if fields.op=="remove": notes.append("+%d %s" % [int(tool.last_result.refund[material]),DuskrootLocale.t("MAT_"+material.to_upper())])
	if not notes.is_empty(): tool.say(" · ".join(notes.slice(0,3)))
	tool.ledger.build_effects(tool.last_result)

func _terrain(fields: Dictionary, column: Vector2i) -> void:
	var intent := {"intent_id":tool.intent_id("tool"),"actor":tool.actor(),"center":[column.x,column.y],"size":1,"style":"hard",
		"base_revision":tool.world.authority.revision()}
	intent.merge(fields)
	var keys := tool.world.prop_field.props_on([column])
	if not keys.is_empty(): intent["props"] = keys.slice(0,TerrainEditAuthority.MAX_PROPS)
	tool.ledger.fx_props = []
	tool.last_result = tool.world.submit_edit(intent)
	if not tool.last_result.ok:
		tool.say(tool.reason_text(str(tool.last_result.reason)))
		return
	tool.ledger.effects(tool.last_result,"cut")
