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
## A held right click dragged over several columns breaks the row at the
## start face's band (package 6b, §2.5 "a drag breaks every anchor it passes
## at the start band"): the plates in that band go through one structure
## "cut", the ground in it through one terrain "break" (pieces and echoes
## only by a single click); the water is held back while both parts are
## submitted and solved once over both afterwards (WorldEditing.hold_water),
## so a plate cut out of a stream's barrier lets no water onto the ground
## the terrain part breaks. The tool opens and closes the undo step around it.

## The authority a planned break goes to (`plan`).
const STRUCTURE := "structure"
const TERRAIN := "terrain"

var tool: RiftTool

## Breaks what `anchor` names (one intent).
func submit(anchor: FaceAnchor) -> void:
	var planned := plan(anchor,echo_near(anchor))
	if planned.has(STRUCTURE): _structure(planned[STRUCTURE])
	else: _terrain(planned[TERRAIN],[anchor.column])

## Breaks the row `columns` at `start`'s band: at most one structure and one
## terrain intent; `last_result` is the first accepted part, else the last
## refusal.
func submit_row(start: FaceAnchor, columns: Array[Vector2i]) -> void:
	var planned := plan_row(tool.world.builds.space,start.band,columns)
	var results: Array[Dictionary] = []
	WorldEditing.hold_water(tool.world)
	if planned.has(STRUCTURE):
		_structure(planned[STRUCTURE],false)
		results.append(tool.last_result)
	if planned.has(TERRAIN):
		var cells: Array[Vector2i] = []
		for target: Array in planned[TERRAIN].targets: cells.append(Vector2i(int(target[0]),int(target[1])))
		_terrain(planned[TERRAIN],cells,false)
		results.append(tool.last_result)
	WorldEditing.release_water(tool.world)
	if results.is_empty():
		tool.say(DuskrootLocale.t("TOOL_DIG_NOTHING"))
		return
	tool.last_result = results[-1]
	for result: Dictionary in results:
		if result.ok:
			tool.last_result = result
			return
	tool.say(tool.reason_text(str(tool.last_result.reason)))

## What breaking the row `columns` at `band` [low, high) sends: {STRUCTURE:
## a "cut" of every column with a plate in the band, TERRAIN: a "break" of
## every column with ground in it}, each only when it has cells.
static func plan_row(space: BuildSpace, band: Vector2i, columns: Array[Vector2i]) -> Dictionary:
	var cuts := []
	var breaks := []
	for column: Vector2i in columns.slice(0,TerrainEditAuthority.MAX_AREA):
		var cell := [column.x,column.y,band.x,band.y]
		for bottom: int in space.plate_levels(column):
			if bottom<band.y and bottom+space.plate(column,bottom).y>band.x:
				cuts.append(cell)
				break
		if space.in_ground(column,band.x,band.y): breaks.append(cell.duplicate())
	var result := {}
	if not cuts.is_empty(): result[STRUCTURE] = {"op":"cut","cells":cuts.slice(0,StructureAuthority.MAX_CELLS)}
	if not breaks.is_empty(): result[TERRAIN] = {"op":TerrainHollowOps.BREAK,"targets":breaks}
	return result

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
## belongs to, "" for none (the preview asks it too).
func echo_near(anchor: FaceAnchor) -> String:
	if anchor.face!=FaceAnchor.Face.UP: return ""
	for dy in range(-1,2):
		for dx in range(-1,2):
			for value: Dictionary in tool.world.structures.pieces_at(anchor.column+Vector2i(dx,dy)):
				if value.kind=="echo": return str(value.id)
	return ""

## Submits a structure part; `speak` says its refusal (a row speaks once).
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
