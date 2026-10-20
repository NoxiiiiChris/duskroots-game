class_name StructureIntentSchema
extends RefCounted
## Schema of StructureAuthority intents (split out in A4.5): the keys each
## op requires or allows and the type and range checks; "" or "invalid".

const OP_KEYS := {
	"place":[["kind","rot"],["column","cells","level","rise"]],
	"plates":[["cells","material"],["style"]],
	"cut":[["cells"],[]],
	"swap":[["cells","material"],[]],
	"remove":[[],["ids","plates"]],
	"door":[["id"],[]],
	"chest":[["id","material","amount"],[]],
	"stash":[["id","keep","nearby"],[]],
	"upgrade":[["id"],[]],
	"trust":[["id","target","trusted"],[]],
	"bed":[["id"],[]],
}

static func check(intent: Variant) -> String:
	if typeof(intent)!=TYPE_DICTIONARY: return "invalid"
	for key: String in StructureAuthority.KEYS:
		if not intent.has(key): return "invalid"
	if not OP_KEYS.has(intent.op): return "invalid"
	var required: Array = OP_KEYS[intent.op][0]
	var optional: Array = OP_KEYS[intent.op][1]
	for key: String in required:
		if not intent.has(key): return "invalid"
	for key: String in intent:
		if key not in StructureAuthority.KEYS and key not in required and key not in optional: return "invalid"
	if typeof(intent.intent_id)!=TYPE_STRING or (intent.intent_id as String).is_empty() or (intent.intent_id as String).length()>96: return "invalid"
	if typeof(intent.actor)!=TYPE_STRING or (intent.actor as String).is_empty() or (intent.actor as String).length()>64: return "invalid"
	if typeof(intent.base_revision)!=TYPE_INT or int(intent.base_revision)<0: return "invalid"
	for key: String in ["id","target","material"]:
		if intent.has(key) and (typeof(intent[key])!=TYPE_STRING or (intent[key] as String).length()>StructureLayer.MAX_ID): return "invalid"
	match str(intent.op):
		"place":
			if intent.has("level") and (typeof(intent.level)!=TYPE_INT or int(intent.level)<TerrainEdits.MIN_HEIGHT or int(intent.level)>TerrainEdits.MAX_HEIGHT): return "invalid"
			if intent.has("rise") and (typeof(intent.rise)!=TYPE_INT or int(intent.rise)<0 or int(intent.rise)>StructureLayer.MAX_LADDER_RISE): return "invalid"
			if intent.kind in ["stairs","ladder"] and not intent.has("column"): return "invalid"
			if not intent.kind in StructureAuthority.PLACEABLE or typeof(intent.rot)!=TYPE_INT or int(intent.rot)<0 or int(intent.rot)>3: return "invalid"
			if intent.has("column")==intent.has("cells"): return "invalid"
			if intent.has("column") and not _ints(intent.column,2): return "invalid"
			if intent.has("cells"):
				if typeof(intent.cells)!=TYPE_ARRAY or (intent.cells as Array).is_empty() or (intent.cells as Array).size()>StructureAuthority.MAX_CELLS: return "invalid"
				for entry: Variant in intent.cells:
					if not _ints(entry,2): return "invalid"
		"plates":
			if not MaterialRegistry.buildable(intent.material): return "invalid"
			if intent.has("style") and not intent.style in ["soft","hard"]: return "invalid"
			if typeof(intent.cells)!=TYPE_ARRAY or (intent.cells as Array).is_empty() or (intent.cells as Array).size()>StructureAuthority.MAX_CELLS: return "invalid"
			for entry: Variant in intent.cells:
				# [x, z, bottom, thickness] or with a block shape and its
				# direction (A4.8 part 8): [..., shape, dir], hard only.
				if not (_ints(entry,4) or _ints(entry,6)) or int(entry[3])<1 or int(entry[3])>StructureLayer.MAX_THICKNESS: return "invalid"
				if (entry as Array).size()==6:
					var shape := int(entry[4])
					if not shape in StructureLayer.SHAPES or int(entry[5])<0 or int(entry[5])>=StructureLayer.DIRS.size(): return "invalid"
					if shape!=StructureLayer.SHAPE_NONE and (int(entry[3])!=StructureLayer.SHAPE_THICKNESS or str(intent.get("style","hard"))=="soft"): return "invalid"
		"cut","swap":
			if intent.op=="swap" and not MaterialRegistry.buildable(intent.material): return "invalid"
			if typeof(intent.cells)!=TYPE_ARRAY or (intent.cells as Array).is_empty() or (intent.cells as Array).size()>StructureAuthority.MAX_CELLS: return "invalid"
			for entry: Variant in intent.cells:
				if not _ints(entry,4) or int(entry[3])-int(entry[2])>TerrainEdits.MAX_HEIGHT-TerrainEdits.MIN_HEIGHT: return "invalid"
		"remove":
			if not intent.has("ids") and not intent.has("plates"): return "invalid"
			if intent.has("ids"):
				if typeof(intent.ids)!=TYPE_ARRAY or (intent.ids as Array).size()>StructureAuthority.MAX_IDS: return "invalid"
				for value: Variant in intent.ids:
					if typeof(value)!=TYPE_STRING or (value as String).length()>StructureLayer.MAX_ID: return "invalid"
			if intent.has("plates"):
				if typeof(intent.plates)!=TYPE_ARRAY or (intent.plates as Array).size()>StructureAuthority.MAX_CELLS: return "invalid"
				for entry: Variant in intent.plates:
					if not _ints(entry,3): return "invalid"
		"chest":
			if typeof(intent.amount)!=TYPE_INT: return "invalid"
		"stash":
			if typeof(intent.keep)!=TYPE_INT or int(intent.keep)<0 or int(intent.keep)>StructureAuthority.MAX_MOVE or typeof(intent.nearby)!=TYPE_BOOL: return "invalid"
		"trust":
			if typeof(intent.trusted)!=TYPE_BOOL: return "invalid"
	return ""

static func _ints(value: Variant, count: int) -> bool:
	if typeof(value)!=TYPE_ARRAY or (value as Array).size()!=count: return false
	for entry: Variant in value:
		if typeof(entry)!=TYPE_INT or absi(int(entry))>1000000000: return false
	return true
