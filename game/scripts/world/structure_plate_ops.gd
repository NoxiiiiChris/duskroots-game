class_name StructurePlateOps
extends RefCounted
## Plate intents of the StructureAuthority (split out in A4.5): building
## plates (floors, roofs, lids, plate strokes) with support and overhang, and
## carving plate steps: "cut" dissolves them (rift energy), "swap" turns them
## into another material in place (QOL, the old steps back 1:1).

var auth: StructureAuthority

func plates(intent: Dictionary, feet: Vector3) -> Dictionary:
	var actor: String = intent.actor
	var material: String = intent.material
	var index := MaterialRegistry.index_of(material)
	var soft := str(intent.get("style","hard"))=="soft"
	var wanted := {}
	# A block shape and its direction per column (A4.8 part 8): Vector2i(shape, dir).
	var shapes := {}
	var order: Array[Vector2i] = []
	var skipped := ""
	for entry: Array in intent.cells:
		var column := Vector2i(int(entry[0]),int(entry[1]))
		var bottom := int(entry[2])
		var thickness := int(entry[3])
		var shape := Vector2i(int(entry[4]),int(entry[5])) if entry.size()==6 else Vector2i(StructureLayer.SHAPE_NONE,0)
		if wanted.has(column): continue
		if not auth.in_reach(feet,column): return StructureAuthority.reject("range")
		if auth.stale(intent,column): return StructureAuthority.reject("stale")
		if not auth.may_build(actor,column):
			skipped = "protected"
			continue
		# A plate lies on or above the ground, never inside it or a piece.
		if bottom<auth.terrain.height(column) or bottom+thickness>TerrainEdits.MAX_HEIGHT or auth.layer.occupied(column,bottom,bottom+thickness) or auth.prop_blocked.call(column):
			skipped = "occupied_structure"
			continue
		wanted[column] = Vector2i(bottom,thickness)
		shapes[column] = shape
		order.append(column)
	var supported := _supported(wanted)
	var cells: Array[Vector2i] = []
	for column: Vector2i in order:
		if supported.has(column): cells.append(column)
		else: skipped = "unsupported"
	for column: Vector2i in cells:
		var slab: Vector2i = wanted[column]
		if auth.buries([column],slab.x,slab.x+slab.y): return StructureAuthority.reject("occupied")
	# As much as the matter memory holds, in stroke order (like shaping).
	var left := auth.supply.available(actor,material)
	var built: Array[Vector2i] = []
	var cost := 0
	for column: Vector2i in cells:
		var thickness: int = (wanted[column] as Vector2i).y
		if left<thickness:
			skipped = "material"
			break
		left -= thickness
		cost += thickness
		built.append(column)
	if built.is_empty(): return StructureAuthority.reject(skipped if not skipped.is_empty() else "bounds")
	if not auth.supply.pay(actor,{material:cost}): return StructureAuthority.reject("material")
	var next := auth.revision()+1
	var keys := []
	for column: Vector2i in built:
		var slab: Vector2i = wanted[column]
		var shape: Vector2i = shapes[column]
		auth.layer.put_plate(column,slab.x,StructureLayer.make_plate(index,slab.y,next,soft,shape.x,shape.y),next)
		keys.append(Vector3i(column.x,slab.x,column.y))
	auth.terrain.edits.revision = maxi(auth.terrain.edits.revision,next)
	return auth.accept(next,{"plates":keys,"costs":{material:cost},"partial":built.size()<order.size(),"skipped":skipped})

## Cells of `wanted` {column: Vector2i(bottom, thickness)} that are held,
## with their overhang in columns: 0 resting on the ground, a column or
## piece top or a plate below; 1 touching a wall or plate from the side;
## then up to MAX_OVERHANG through the stroke's own cells.
func _supported(wanted: Dictionary) -> Dictionary:
	var result := {}
	var queue: Array[Vector2i] = []
	for rest: int in [0,1]:
		for column: Vector2i in wanted:
			var slab: Vector2i = wanted[column]
			if not result.has(column) and _held(column,slab.x,slab.y)==rest:
				result[column] = rest
				queue.append(column)
	while not queue.is_empty():
		var column: Vector2i = queue.pop_front()
		var distance: int = result[column]
		if distance>=StructureAuthority.MAX_OVERHANG: continue
		for step: Vector2i in StructureAuthority.NEIGHBOURS:
			var next: Vector2i = column+step
			if wanted.has(next) and (not result.has(next) or int(result[next])>distance+1):
				result[next] = distance+1
				queue.append(next)
	return result

## 0: resting on something, 1: held from the side, -1: not held.
func _held(column: Vector2i, bottom: int, thickness: int) -> int:
	if auth.terrain.height(column)>=bottom or auth.piece_top(column)==bottom: return 0
	for other: int in auth.layer.plate_levels(column):
		var slab := auth.layer.plate(column,other)
		if other+slab.y==bottom or other==bottom+thickness: return 0
	for step: Vector2i in StructureAuthority.NEIGHBOURS:
		var side: Vector2i = column+step
		if auth.terrain.height(side)>=bottom: return 1
		for other: int in auth.layer.plate_levels(side):
			var slab := auth.layer.plate(side,other)
			if other<=bottom+thickness and other+slab.y>=bottom: return 1
	return -1

## Partial dissolve (A4.5): the plate steps inside [low, high) of every
## column go, from the top of each plate down; a plate reaching above the
## cut keeps its upper part as a plate of its own (same material, style and
## group). Returns the dissolved materials 1:1.
## "cut" and "swap": the plate steps in each cell's [low, high) are taken
## out, or (swap) replaced by the intent's material within the same group.
func carve(intent: Dictionary, feet: Vector3) -> Dictionary:
	var actor: String = intent.actor
	var swap := str(intent.get("material",""))
	var spans := {}
	var skipped := ""
	for entry: Array in intent.cells:
		var column := Vector2i(int(entry[0]),int(entry[1]))
		var low := int(entry[2])
		var high := int(entry[3])
		if spans.has(column) or high<=low: continue
		if not auth.in_reach(feet,column): return StructureAuthority.reject("range")
		if auth.stale(intent,column): return StructureAuthority.reject("stale")
		if not auth.may_build(actor,column):
			skipped = "protected"
			continue
		spans[column] = Vector2i(low,high)
	var gains := {}
	var steps := 0
	var cuts := []
	var left := auth.supply.available(actor,swap) if not swap.is_empty() else 0
	for column: Vector2i in spans:
		var span: Vector2i = spans[column]
		var parts := []
		var need := 0
		for bottom: int in auth.layer.plate_levels(column).duplicate():
			var value := auth.layer.plate(column,bottom)
			var from := maxi(bottom,span.x)
			var to := mini(bottom+value.y,span.y)
			if to<=from or MaterialRegistry.id_of(value.x)==swap: continue
			parts.append([column,bottom,from,to,MaterialRegistry.id_of(value.x)])
			need += to-from
		if not swap.is_empty():
			if left<need:
				skipped = "material"
				break
			left -= need
		for part: Array in parts:
			cuts.append(part)
			steps += int(part[3])-int(part[2])
			gains[part[4]] = int(gains.get(part[4],0))+int(part[3])-int(part[2])
	if cuts.is_empty(): return StructureAuthority.reject(skipped if not skipped.is_empty() else "bounds")
	if swap.is_empty():
		if not auth.energy.call(actor,steps): return StructureAuthority.reject("energy")
	elif not auth.supply.pay(actor,{swap:steps}): return StructureAuthority.reject("material")
	var next := auth.revision()+1
	var keys := []
	for cut: Array in cuts:
		var column: Vector2i = cut[0]
		var bottom: int = cut[1]
		var from: int = cut[2]
		var to: int = cut[3]
		var value := auth.layer.remove_plate(column,bottom,next)
		keys.append(Vector3i(column.x,bottom,column.y))
		# A shaped block cut or swapped in part leaves plain plates (A4.8 part 8).
		var flags := value.w if from==bottom and to==bottom+value.y else StructureLayer.unshaped(value).w
		if from>bottom: auth.layer.put_plate(column,bottom,Vector4i(value.x,from-bottom,value.z,flags),next)
		if not swap.is_empty():
			# The new steps are built: same group and look, no longer natural.
			var index := MaterialRegistry.index_of(swap)
			auth.layer.put_plate(column,from,Vector4i(index,to-from,value.z,flags&~StructureLayer.FLAG_NATURAL),next)
			if from>bottom: keys.append(Vector3i(column.x,from,column.y))
		if to<bottom+value.y:
			auth.layer.put_plate(column,to,Vector4i(value.x,bottom+value.y-to,value.z,flags),next)
			keys.append(Vector3i(column.x,to,column.y))
	auth.terrain.edits.revision = maxi(auth.terrain.edits.revision,next)
	auth.credit.call(actor,gains)
	var fields := {"plates":keys,"refund":gains,"steps":steps,"skipped":skipped}
	if not swap.is_empty(): fields["costs"] = {swap:steps}
	return auth.accept(next,fields)
