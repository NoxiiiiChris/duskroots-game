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
##   props on a broken top go with it; under water the bed breaks too and the
##   water fills the hole (user 2026-10-27: Shift + right click scoops the
##   water instead, RiftTool.scoop, TerrainScoop). The authority charges and
##   yields the removed volume (the cave's yield cap) and holds the locks by
##   interval.
## A held right click breaks on and on (RiftToolHold, A4.8 part 8 package
## 8, user 2026-10-27; it replaced the row a drag broke): each cell is one
## intent here, inside the hold's undo step and its held water.

## The authority a planned break goes to (`plan`).
const STRUCTURE := "structure"
const TERRAIN := "terrain"

var tool: RiftTool

## Breaks what `anchor` names (one intent); `speak` says a refusal.
func submit(anchor: FaceAnchor, speak: bool = true) -> void:
	var planned := plan(anchor,echo_near(anchor))
	if planned.has(STRUCTURE): _structure(planned[STRUCTURE],speak)
	else: _terrain(planned[TERRAIN],[anchor.column],speak)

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

## What scooping at `anchor` sends (RiftTool.scoop): the air cell the face
## opens onto, the step under a ceiling (a hollow's upper bound is rock, its
## water lies below it), else the air cell's bottom.
static func scoop_plan(anchor: FaceAnchor) -> Dictionary:
	return {"op":TerrainScoop.OP,"targets":[[anchor.air_column.x,anchor.air_column.y,anchor.place_bottom(1)]]}

## An echo (no collider of its own) on or next to the column a top face
## belongs to, "" for none (the preview asks it too).
func echo_near(anchor: FaceAnchor) -> String:
	if anchor.face!=FaceAnchor.Face.UP: return ""
	for dy in range(-1,2):
		for dx in range(-1,2):
			for value: Dictionary in tool.world.structures.pieces_at(anchor.column+Vector2i(dx,dy)):
				if value.kind=="echo": return str(value.id)
	return ""

## Submits a structure part; `speak` says its refusal (a hold says a reason once).
func _structure(fields: Dictionary, speak: bool = true) -> void:
	tool.last_result = tool.world.submit_structure(tool.strokes.structure_intent(str(fields.op),fields))
	if not tool.last_result.ok:
		if speak: tool.say(tool.reason_text(str(tool.last_result.reason)))
		return
	var notes: Array[String] = []
	for material: String in tool.last_result.get("refund",{}):
		if fields.op=="remove": notes.append("+%d %s" % [int(tool.last_result.refund[material]),DuskrootLocale.t("MAT_"+material.to_upper())])
	if not notes.is_empty(): tool.say(" · ".join(notes.slice(0,3)))
	tool.ledger.build_effects(tool.last_result)

## The terrain intent of a planned part on `columns`, naming the props on
## them (they may go with a broken top); the preview checks the same.
func terrain_intent(fields: Dictionary, columns: Array[Vector2i]) -> Dictionary:
	var intent := {"intent_id":tool.intent_id("tool"),"actor":tool.actor(),"center":[columns[0].x,columns[0].y],"size":1,"style":"hard",
		"base_revision":tool.world.authority.revision()}
	intent.merge(fields)
	var keys := tool.world.prop_field.props_on(columns)
	if not keys.is_empty(): intent["props"] = keys.slice(0,TerrainEditAuthority.MAX_PROPS)
	return intent

## Submits a terrain part on `columns` (the props on them may go with a
## broken top); `speak` says its refusal.
func _terrain(fields: Dictionary, columns: Array[Vector2i], speak: bool = true) -> void:
	var intent := terrain_intent(fields,columns)
	tool.ledger.fx_props = []
	tool.last_result = tool.world.submit_edit(intent)
	if not tool.last_result.ok:
		if speak: tool.say(tool.reason_text(str(tool.last_result.reason)))
		return
	tool.ledger.effects(tool.last_result,"cut")
