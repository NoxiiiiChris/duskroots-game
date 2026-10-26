class_name BuildCatalogue
extends RefCounted
## The band of the mode Bauen (A4.8 part 8, build-rework.md §2.2, rift-tool.md
## §4.3): every entry by a stable namespaced id, `block:<material>` for each
## buildable material, `shape:half|stair|slope` (they take the last chosen
## block's material), `piece:<kind>` (the house pieces until the kit of A4.85
## replaces them), `furn:<kind>` (own plot only) and `tool:dig` (Graben).
## Constant data like MaterialRegistry (godot-prompter resource-pattern: the
## entries add no assets and load nothing; the kit's pieces of A4.85 come as
## Resources under ids of their own). The wheel, its HUD and the tool read an
## entry's form, disc, name and cost here instead of a layer's dispatch.

const BLOCK := "block"
const SHAPE := "shape"
const PIECE := "piece"
const FURN := "furn"
const TOOL := "tool"
const KINDS: Array[String] = [BLOCK,SHAPE,PIECE,FURN,TOOL]
const SEPARATOR := ":"
const SHAPES: Array[String] = ["half","stair","slope"]
## The house pieces left in the band (build-rework.md §6.1: the plate and the
## gable and hip roofs left with the lasso; what is built keeps loading).
const PIECES: Array[String] = ["core","door","window","fence","chest","stairs","ladder"]
const TOOLS: Array[String] = ["dig"]
const DIG := "tool:dig"
## A full block is two steps (0.5 m); a shape's thickness and its
## StructureLayer shape.
const BLOCK_STEPS := 2
const SHAPE_FORMS := {"half":Vector2i(1,StructureLayer.SHAPE_NONE),"stair":Vector2i(2,StructureLayer.SHAPE_STAIR),
	"slope":Vector2i(2,StructureLayer.SHAPE_SLOPE)}
## Discs (AbilityIcons). The shapes show stand-ins until their own sheet
## (user 2026-10-25: through the duskroot-icons skill with package 6d).
const SHAPE_DISCS := {"half":"bld_plate","stair":"tpl_stairs","slope":"tpl_ramp"}
const TOOL_DISCS := {"dig":"work_dig"}
const TOOL_LABELS := {"dig":"TOOL_MODE_DIG"}

## The entry `value` of `kind` ("block", "earth" -> "block:earth").
static func id(kind: String, value: String) -> String:
	return kind+SEPARATOR+value

## The kind of entry `entry`, "" for a malformed id.
static func kind_of(entry: String) -> String:
	var at := entry.find(SEPARATOR)
	if at<=0: return ""
	var kind := entry.substr(0,at)
	return kind if kind in KINDS else ""

## What follows the kind ("block:earth" -> "earth").
static func value_of(entry: String) -> String:
	var at := entry.find(SEPARATOR)
	return entry.substr(at+1) if at>0 else ""

## The band in its order (the concept's, tools/ui_concepts/build_rework/works.js):
## a block per material of `materials`, the shapes, the pieces, the furniture,
## the tools.
static func entries(materials: Array[String]) -> Array[String]:
	var result: Array[String] = []
	for material: String in materials: result.append(id(BLOCK,material))
	for shape: String in SHAPES: result.append(id(SHAPE,shape))
	for piece: String in PIECES: result.append(id(PIECE,piece))
	for kind: String in StructureLayer.FURNITURE: result.append(id(FURN,kind))
	for tool: String in TOOLS: result.append(id(TOOL,tool))
	return result

## True for an id the band can hold (restored selections, the pipette).
static func valid(entry: String) -> bool:
	var value := value_of(entry)
	match kind_of(entry):
		BLOCK: return MaterialRegistry.buildable(value)
		SHAPE: return value in SHAPES
		PIECE: return value in PIECES
		FURN: return value in StructureLayer.FURNITURE
		TOOL: return value in TOOLS
	return false

## True for a block or a shape: placed as plate cells on the aimed face.
static func is_cell(entry: String) -> bool:
	return kind_of(entry) in [BLOCK,SHAPE] and valid(entry)

## A cell entry's form: Vector2i(thickness in steps, StructureLayer shape).
static func form(entry: String) -> Vector2i:
	if kind_of(entry)==SHAPE: return SHAPE_FORMS.get(value_of(entry),Vector2i(BLOCK_STEPS,StructureLayer.SHAPE_NONE))
	return Vector2i(BLOCK_STEPS,StructureLayer.SHAPE_NONE)

## The block's material, "" for any other entry.
static func material_of(entry: String) -> String:
	return value_of(entry) if kind_of(entry)==BLOCK else ""

## The piece or furniture kind the entry places, "" for any other entry.
static func build_of(entry: String) -> String:
	return value_of(entry) if kind_of(entry) in [PIECE,FURN] else ""

## The entry that places piece or furniture kind `kind`, "" for none.
static func of_build(kind: String) -> String:
	if kind in PIECES: return id(PIECE,kind)
	if kind in StructureLayer.FURNITURE: return id(FURN,kind)
	return ""

## The disc (AbilityIcons id) of entry `entry`.
static func disc(entry: String) -> String:
	var value := value_of(entry)
	match kind_of(entry):
		BLOCK: return RiftUiArt.ingredient(value)
		SHAPE: return str(SHAPE_DISCS.get(value,""))
		PIECE: return "bld_"+value
		FURN: return "furn_"+value
		TOOL: return str(TOOL_DISCS.get(value,""))
	return ""

## The shown name of entry `entry`.
static func label(entry: String) -> String:
	var value := value_of(entry)
	match kind_of(entry):
		BLOCK: return DuskrootLocale.t("MAT_"+value.to_upper())
		SHAPE: return DuskrootLocale.t("BUILD_SHAPE_"+value.to_upper())
		PIECE: return DuskrootLocale.t("BUILD_"+value.to_upper())
		FURN: return DuskrootLocale.t("FURN_"+value.to_upper())
		TOOL: return DuskrootLocale.t(str(TOOL_LABELS.get(value,"")))
	return ""

## What one cell of a cell entry costs in `material`: a step a unit, as a
## plate (a block two, a half block one).
static func cell_cost(entry: String, material: String) -> Dictionary:
	return {material:form(entry).x} if is_cell(entry) and not material.is_empty() else {}
