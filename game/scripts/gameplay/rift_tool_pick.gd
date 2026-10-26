class_name RiftToolPick
extends RefCounted
## The rift tool's pipette (A4.5 QOL, user 2026-09-28; moved out of RiftTool
## in A4.8 tunnel package 3, the file stood at 600 lines): picks what the
## aimed face shows into the band, as Minecraft's pick block (A4.8 part 8,
## build-rework.md §2.10): a piece or furniture its entry and rotation, a
## plate its material's block (a stair step or slope its shape, a one-step
## plate the half block), the ground the block of its material at the band.

var tool: RiftTool

func pick() -> void:
	if tool.using: return
	# Graben aims into the ground: there is nothing to take over.
	if tool.digging() or tool.anchor==null:
		if tool.digging(): tool.say(DuskrootLocale.t("TOOL_PICK_NONE"))
		return
	var world := tool.world
	var face := tool.anchor
	if face.owner==FaceAnchor.PIECE:
		var kind := str(world.structures.piece(face.piece).get("kind",""))
		if BuildCatalogue.of_build(kind).is_empty():
			tool.say(DuskrootLocale.t("TOOL_PICK_NONE"))
			return
		tool.set_build(kind)
		if tool.build!=kind: return
		tool.build_rot = int(world.structures.piece(face.piece).get("rot",0))
		tool.say(DuskrootLocale.t("TOOL_PICKED") % RiftTool.build_name(kind))
		tool.changed.emit()
		return
	var id := ""
	var shape := ""
	if face.owner==FaceAnchor.PLATE:
		var slab := world.structures.plate(Vector2i(face.plate.x,face.plate.z),face.plate.y)
		id = MaterialRegistry.id_of(slab.x)
		match StructureLayer.shape_of(slab):
			StructureLayer.SHAPE_STAIR: shape = "stair"
			StructureLayer.SHAPE_SLOPE: shape = "slope"
			_: shape = "half" if slab.y==1 else ""
	else: id = world.authority.material_at(face.column,face.band.y)
	var memory := tool.matter()
	if not MaterialRegistry.buildable(id) or (memory!=null and not memory.knows(id)):
		tool.say(DuskrootLocale.t("TOOL_PICK_UNKNOWN"))
		return
	tool.set_material(id)
	if not shape.is_empty(): tool.set_shape(shape)
	tool.say(DuskrootLocale.t("TOOL_PICKED") % BuildCatalogue.label(tool.entry))
	tool.changed.emit()
