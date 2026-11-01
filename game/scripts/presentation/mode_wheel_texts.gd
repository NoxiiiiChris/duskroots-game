class_name ModeWheelTexts
extends RefCounted
## What the mode wheel's HUD writes under the wheel: the status line of the
## current action, what it charges and the stock it draws on (split from
## ModeWheelHud in A4.8 part 8 by the ~600-line rule).

## What the use button does with the current selection, in few words (it
## does not repeat the entry's label): Graben's width and slope; placing
## shows cost and stock only (A4.8 part 8, build-rework.md §2.11).
static func status_line(tool: RiftTool) -> String:
	var wheel := tool.wheel
	if not wheel.locked().is_empty(): return DuskrootLocale.t("TOOL_LOCKED") % wheel.locked()
	if tool.digging():
		# Graben: its width and slope (rift-tool.md §4.2 row "Graben").
		return "%s · %s · %s" % [DuskrootLocale.t("TOOL_MODE_DIG"),tool.digger.width_text(),tool.digger.slope_text()]
	return ""

## What the current action charges: [material, need, have] rows. What the
## aimed face or the row would place lists its materials; without an aim a
## block or shape shows the stock of its material.
static func costs(tool: RiftTool) -> Array:
	var rows: Array = []
	if not tool.building() or not tool.wheel.locked().is_empty(): return rows
	if not tool.cost_preview.is_empty():
		for id: String in tool.cost_preview: rows.append([id,int(tool.cost_preview[id]),stock(tool,id)])
	elif BuildCatalogue.is_cell(tool.entry): rows.append([tool.material,0,stock(tool,tool.material)])
	return rows

## What the player can build with of material `id`: memory plus feeding chests.
static func stock(tool: RiftTool, id: String) -> int:
	if tool.world!=null and tool.world.builds!=null: return tool.world.builds.supply.available(tool.actor(),id)
	var memory := tool.matter()
	return memory.amount(id) if memory!=null else 0
