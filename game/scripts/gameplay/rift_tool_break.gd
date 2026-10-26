class_name RiftToolBreak
extends RefCounted
## The rift tool's breaking (A4.8 part 8, build-rework.md §2.5): right click in
## Bauen breaks the face anchor aimed at the press, through the op its owner
## needs, each validated and charged by its authority:
## - an echo lying by the aimed column, or a piece: structure "remove" (the
##   piece's materials come back);
## - a plate's band: structure "cut" [low, high) (rift energy per step, the
##   material back whole);
## - the ground's top band, or any band of a column under lake or stream water:
##   terrain "set" with the fit "cut" down to the band's low step, the props on
##   the column with it (Dissolve's charge and yield, the cave's yield cap; a
##   hollow left under too thin a roof breaks through; water is scooped and
##   the bed stays, A3);
## - a band under the ground's top (a niche in a wall, a hollow's floor or
##   ceiling): a hollow target [x, z, low, high] (TerrainHollowOps: the band
##   joins a hollow closer than its roof, a roof too thin falls).
## The tool opens and closes the undo step around it.

## The authority a planned break goes to (`plan`).
const STRUCTURE := "structure"
const TERRAIN := "terrain"

var tool: RiftTool

## Breaks what `anchor` names (one intent).
func submit(anchor: FaceAnchor) -> void:
	var authority := tool.world.authority
	var column := anchor.column
	var under_water := authority.water(column)!=TerrainEdits.NO_WATER and authority.water(column)>=authority.height(column)
	var planned := plan(anchor,_echo_near(anchor),under_water,authority.height(column))
	if planned.has(STRUCTURE): _structure(planned[STRUCTURE])
	else: _terrain(planned[TERRAIN],column)

## What breaking `anchor` sends, before the intent's id, actor and revision:
## {STRUCTURE: {op, ...}} or {TERRAIN: {op, ...}}. `echo`: an echo lying by
## the aimed top ("" for none); `under_water`: the column lies under lake or
## stream water; `height`: its ground top.
static func plan(anchor: FaceAnchor, echo: String, under_water: bool, height: int) -> Dictionary:
	if not echo.is_empty(): return {STRUCTURE:{"op":"remove","ids":[echo]}}
	var column := anchor.column
	match anchor.owner:
		FaceAnchor.PIECE: return {STRUCTURE:{"op":"remove","ids":[anchor.piece]}}
		FaceAnchor.PLATE: return {STRUCTURE:{"op":"cut","cells":[[column.x,column.y,anchor.band.x,anchor.band.y]]}}
	if under_water: return {TERRAIN:{"op":"set","fit":"cut","targets":[[column.x,column.y,height]]}}
	if anchor.top_band(): return {TERRAIN:{"op":"set","fit":"cut","targets":[[column.x,column.y,anchor.band.x]]}}
	# A niche, a hollow's floor or ceiling: the props stay unless the column
	# breaks through.
	return {TERRAIN:{"op":TerrainHollowOps.OP,"targets":[[column.x,column.y,anchor.band.x,anchor.band.y]]}}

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
