class_name RiftToolPick
extends RefCounted
## The rift tool's pipette (A4.5 QOL, user 2026-09-28; moved out of RiftTool
## in A4.8 tunnel package 3, the file stood at 600 lines): a piece gives the
## piece and its rotation; a plate its material, thickness (height) and
## soft/hard; a terrain column the material of its top step, soft/hard and its
## built height above the natural ground (unbuilt or dug ground keeps the
## height). Plates and columns switch to the Shape stroke with the current
## template.

var tool: RiftTool

func pick() -> void:
	if tool.using or tool.target_column==null: return
	# Graben aims into the ground: there is nothing to take over.
	if tool.digging():
		tool.say(DuskrootLocale.t("TOOL_PICK_NONE"))
		return
	var world := tool.world
	if tool.pointed.has("piece"):
		var value := world.structures.piece(str(tool.pointed.piece))
		var kind := str(value.get("kind",""))
		if not kind in RiftTool.BUILDS and not kind in RiftTool.FURNISH:
			tool.say(DuskrootLocale.t("TOOL_PICK_NONE"))
			return
		tool.set_build(kind)
		if tool.build!=kind: return
		tool.build_rot = int(value.get("rot",0))
		tool.say(DuskrootLocale.t("TOOL_PICKED") % RiftTool.build_name(kind))
		tool.changed.emit()
		return
	var id := ""
	var look := tool.style
	var height := tool.steps
	if tool.pointed.has("plate"):
		var key: Vector3i = tool.pointed.plate
		var slab := world.structures.plate(Vector2i(key.x,key.z),key.y)
		id = MaterialRegistry.id_of(slab.x)
		look = "soft" if StructureLayer.is_soft(slab) else "hard"
		height = slab.y
	else:
		var column: Vector2i = tool.target_column
		var top := world.authority.height(column)
		id = world.authority.material_at(column,top)
		if world.edits.has_column(column):
			look = "soft" if world.edits.column(column).y==TerrainEdits.SOFT else "hard"
			var built := top-world.authority.natural.column(column).x
			if built>0: height = built
	var memory := tool.matter()
	if not MaterialRegistry.buildable(id) or (memory!=null and not memory.knows(id)):
		tool.say(DuskrootLocale.t("TOOL_PICK_UNKNOWN"))
		return
	tool.dial.choose(ModeWheel.WORK,ModeWheel.SHAPE)
	tool.set_material(id)
	tool.dial.choose(ModeWheel.TEMPLATE,tool.current_template())
	tool.style = look
	tool.steps = clampi(height,RiftTool.MIN_STEPS,RiftTool.MAX_STEPS)
	tool.say(DuskrootLocale.t("TOOL_PICKED") % DuskrootLocale.t("MAT_"+id.to_upper()))
	tool.changed.emit()
