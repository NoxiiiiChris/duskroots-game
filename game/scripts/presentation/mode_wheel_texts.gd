class_name ModeWheelTexts
extends RefCounted
## What the mode wheel's HUD writes under the wheel: the status line of the
## current action, what it charges and the stock it draws on (split from
## ModeWheelHud in A4.8 part 8 by the ~600-line rule).

## What the use button does with the current selection (it does not repeat
## the entry's label in fight mode).
static func status_line(tool: RiftTool) -> String:
	var wheel := tool.wheel
	if not wheel.locked().is_empty(): return DuskrootLocale.t("TOOL_LOCKED") % wheel.locked()
	if not tool.terrain_mode(): return ""
	if tool.digging():
		# Graben: its width and slope (rift-tool.md §4.2 row "Graben").
		return "%s · %s · %s" % [DuskrootLocale.t("TOOL_MODE_DIG"),tool.digger.width_text(),tool.digger.slope_text()]
	var template :=RiftToolWheel.entry_name(ModeWheel.TEMPLATE,tool.current_template())
	if not tool.dial.blocked(ModeWheel.TEMPLATE,tool.current_template()).is_empty(): template = DuskrootLocale.t("WHEEL_UNKNOWN_SHAPE")
	var status := ""
	if tool.current_mode()==ModeWheel.DISSOLVE:
		status = "%s · %s · %s" % [DuskrootLocale.t("TOOL_MODE_DISSOLVE"),template,height_text(tool)]
	elif tool.build=="":
		status = "%s · %s · %s" % [template,height_text(tool),DuskrootLocale.t("TOOL_STYLE_"+tool.style.to_upper())]
	else:
		status = RiftTool.build_name(tool.build)
		if tool.build in RiftTool.LIDS: status += " · %s m" % DuskrootLocale.decimal((tool.steps-RiftTool.MIN_STEPS)*TerrainEdits.STEP_METRES,2,true)
	if tool.level_lock: status += " · "+DuskrootLocale.t("TOOL_LEVEL_TAG") % DuskrootLocale.decimal(float(tool.lock_level)*TerrainEdits.STEP_METRES,2,true)
	return status

## What the current action charges: [material, need, have] rows. A piece
## lists its materials; a stroke the chosen material (need known while drawing).
static func costs(tool: RiftTool) -> Array:
	var rows: Array = []
	if tool.current_mode()!=ModeWheel.SHAPE or not tool.wheel.locked().is_empty(): return rows
	if not tool.cost_preview.is_empty():
		for id: String in tool.cost_preview: rows.append([id,int(tool.cost_preview[id]),stock(tool,id)])
	elif tool.build=="" or tool.build in RiftTool.LIDS:
		var charged := tool.using and tool.need>0
		rows.append([tool.material,tool.need if charged else 0,tool.have if charged else stock(tool,tool.material)])
	return rows

## What the player can build with of material `id`: memory plus feeding chests.
static func stock(tool: RiftTool, id: String) -> int:
	if tool.world!=null and tool.world.builds!=null: return tool.world.builds.supply.available(tool.actor(),id)
	var memory := tool.matter()
	return memory.amount(id) if memory!=null else 0

## The stroke's height (Shape) or depth (Dissolve) as the status line names it.
static func height_text(tool: RiftTool) -> String:
	var metres := tool.steps*TerrainEdits.STEP_METRES
	if tool.current_mode()==ModeWheel.SHAPE and not tool.swapping(): return "%s %s m" % [DuskrootLocale.t("TOOL_HEIGHT"),DuskrootLocale.decimal(metres,2,true)]
	return "%s −%s m" % [DuskrootLocale.t("WHEEL_DEPTH"),DuskrootLocale.decimal(metres,2)]
