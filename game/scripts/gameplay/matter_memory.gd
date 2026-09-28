class_name MatterMemory
extends RefCounted
## The rift tool's matter memory of one player (A3, alpha-plan §5/§5.1): no
## items, no slots. Materials are learned by dissolving them once; afterwards
## their amounts live in the tool without a cap. Known fusion recipes and
## tool shapes are remembered too. Personal in co-op; persisted in the
## player's save record as {amounts, known, recipes, shapes, lore}. `lore`
## (A3 Ancient teaser) counts the tier-1 lines seen per Ancient; records
## written before it load with none seen. Only the world authority
## (DuskrootWorld) mutates it.

const FIELDS := ["amounts","known","recipes","shapes"]
## "pieces" (A4.5): special furniture learned from shape splinters.
const OPTIONAL := ["lore","pieces"]
## Tier-1 lines per Ancient (ancient-teaser-lines.md).
const LORE_LINES := 3
const MAX_AMOUNT := 2147483647

var amounts := {}
var known: Array[String] = []
var recipes: Array[String] = []
var shapes: Array[String] = []
var lore := {}
var pieces: Array[String] = []
var revision := 0

static func create() -> MatterMemory:
	var memory := MatterMemory.new()
	memory.shapes.assign(MaterialRegistry.OPEN_SHAPES)
	return memory

static func valid_data(value: Variant) -> bool:
	if not value is Dictionary or not value.has_all(FIELDS): return false
	for key: Variant in value:
		if not key in FIELDS and not key in OPTIONAL: return false
	var seen: Variant = value.get("lore",{})
	if not seen is Dictionary: return false
	for id: Variant in seen:
		var count: Variant = seen[id]
		if not id is String or AncientRegistry.data(id).is_empty() or not (count is int or count is float) or float(count)!=floor(float(count)) or count<0 or count>LORE_LINES: return false
	if not value.amounts is Dictionary or not value.known is Array or not value.recipes is Array or not value.shapes is Array: return false
	for id: Variant in value.amounts:
		if not id is String or not MaterialRegistry.valid(id): return false
		var amount: Variant = value.amounts[id]
		if not (amount is int or amount is float) or float(amount)!=floor(float(amount)) or amount<0 or amount>MAX_AMOUNT: return false
	for id: Variant in value.known:
		if not id is String or not MaterialRegistry.valid(id): return false
	for id: Variant in value.recipes:
		if not id is String or not MaterialRegistry.RECIPES.has(id): return false
	for id: Variant in value.shapes:
		if not id is String or not (id in MaterialRegistry.OPEN_SHAPES or id in MaterialRegistry.DISCOVERABLE_SHAPES): return false
	var learned: Variant = value.get("pieces",[])
	if not learned is Array: return false
	for id: Variant in learned:
		if not id is String or not id in MaterialRegistry.SPECIAL_PIECES: return false
	return true

static func from_data(value: Variant) -> MatterMemory:
	if not valid_data(value): return null
	var memory := MatterMemory.new()
	for id: String in value.amounts: memory.amounts[id] = int(value.amounts[id])
	for id: String in value.known: if not id in memory.known: memory.known.append(id)
	for id: String in value.recipes: if not id in memory.recipes: memory.recipes.append(id)
	for id: String in MaterialRegistry.OPEN_SHAPES+Array(value.shapes): if not id in memory.shapes: memory.shapes.append(id)
	var seen: Dictionary = value.get("lore",{})
	for id: String in seen: memory.lore[id] = int(seen[id])
	for id: String in value.get("pieces",[]): if not id in memory.pieces: memory.pieces.append(id)
	return memory

func as_data() -> Dictionary:
	var data := {"amounts":amounts.duplicate(),"known":known.duplicate(),"recipes":recipes.duplicate(),"shapes":shapes.duplicate(),"lore":lore.duplicate()}
	if not pieces.is_empty(): data["pieces"] = pieces.duplicate()
	return data

func amount(id: String) -> int:
	return int(amounts.get(id,0))

func knows(id: String) -> bool:
	return id in known

func has_shape(id: String) -> bool:
	return id in shapes

func has_recipe(id: String) -> bool:
	return id in recipes

## Adds amounts; returns the materials learned by it (first time seen).
func credit(gains: Dictionary) -> Array[String]:
	var learned: Array[String] = []
	for id: String in gains:
		var gain := int(gains[id])
		if gain<=0 or not MaterialRegistry.valid(id): continue
		amounts[id] = mini(amount(id)+gain,MAX_AMOUNT)
		if not id in known:
			known.append(id)
			learned.append(id)
	if not gains.is_empty(): revision += 1
	return learned

## Takes amounts only when all of them are there (all or nothing).
func try_debit(costs: Dictionary) -> bool:
	for id: String in costs:
		if int(costs[id])<0 or amount(id)<int(costs[id]): return false
	for id: String in costs:
		amounts[id] = amount(id)-int(costs[id])
	if not costs.is_empty(): revision += 1
	return true

func has_piece(id: String) -> bool:
	return id in pieces

## Learns a special furniture piece (A4.5); false when known or unknown.
func learn_piece(id: String) -> bool:
	if id in pieces or not id in MaterialRegistry.SPECIAL_PIECES: return false
	pieces.append(id)
	revision += 1
	return true

## Learns a shape or recipe; false when already known or unknown id.
func learn_shape(id: String) -> bool:
	if id in shapes or not id in MaterialRegistry.DISCOVERABLE_SHAPES: return false
	shapes.append(id)
	revision += 1
	return true

## Next unseen tier-1 line of an Ancient (1..LORE_LINES), or 0 when all
## are known (or the id is unknown).
func learn_lore(ancient: String) -> int:
	if AncientRegistry.data(ancient).is_empty(): return 0
	var count := int(lore.get(ancient,0))
	if count>=LORE_LINES: return 0
	lore[ancient] = count+1
	revision += 1
	return count+1

func learn_recipe(id: String) -> bool:
	if id in recipes or not MaterialRegistry.RECIPES.has(id): return false
	recipes.append(id)
	revision += 1
	return true
