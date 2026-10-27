class_name StructurePlateOps
extends RefCounted
## Plate intents of the StructureAuthority (split out in A4.5): building
## plates (blocks, shapes and rows, A4.8 part 8) with support and overhang,
## and "cut", which dissolves plate steps (rift energy, the material back).

var auth: StructureAuthority

func plates(intent: Dictionary, feet: Vector3) -> Dictionary:
	var found := plan_plates(intent,feet)
	if not str(found.reason).is_empty(): return StructureAuthority.reject(found.reason)
	var actor: String = intent.actor
	var material: String = intent.material
	var index := MaterialRegistry.index_of(material)
	var soft := str(intent.get("style","hard"))=="soft"
	var cost: int = found.cost
	if not auth.supply.pay(actor,{material:cost}): return StructureAuthority.reject("material")
	var next := auth.revision()+1
	var keys := []
	for column: Vector2i in found.built:
		var slab: Vector2i = found.wanted[column]
		var shape: Vector2i = found.shapes[column]
		auth.layer.put_plate(column,slab.x,StructureLayer.make_plate(index,slab.y,next,soft,shape.x,shape.y),next)
		keys.append(Vector3i(column.x,slab.x,column.y))
	auth.terrain.edits.revision = maxi(auth.terrain.edits.revision,next)
	return auth.accept(next,{"plates":keys,"costs":{material:cost},"partial":found.partial,"skipped":found.skipped})

## What a plates intent would build, read only (shared by `plates` and the
## tool's preview, A4.8 part 8 package 8; StructureAuthority.check):
## {reason: a refusal, else "" with built (the columns, in stroke order),
## wanted (column: Vector2i(bottom, thickness)), shapes, cost, partial (part
## of the row refused) and skipped (why)}.
func plan_plates(intent: Dictionary, feet: Vector3) -> Dictionary:
	var actor: String = intent.actor
	var material: String = intent.material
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
		if not auth.in_reach(feet,column): return {"reason":"range"}
		if auth.stale(intent,column): return {"reason":"stale"}
		if not auth.may_build(actor,column):
			skipped = "protected"
			continue
		# A plate lies in air, never inside the ground (a tunnel's air counts,
		# A4.8 part 8) or a piece; a prop on the land blocks what is built on
		# the land, not a block in a tunnel under it.
		var prop_here: bool = auth.prop_blocked.call(column) and not auth.space.in_hollow(column,bottom+1)
		if auth.space.in_ground(column,bottom,bottom+thickness) or bottom+thickness>TerrainEdits.MAX_HEIGHT or auth.layer.occupied(column,bottom,bottom+thickness) or prop_here:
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
		if auth.buries([column],slab.x,slab.x+slab.y): return {"reason":"occupied"}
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
	if built.is_empty(): return {"reason":skipped if not skipped.is_empty() else "bounds"}
	return {"reason":"","built":built,"wanted":wanted,"shapes":shapes,"cost":cost,"partial":built.size()<order.size(),"skipped":skipped}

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
			# Support passes on only where two cells of the stroke touch.
			if wanted.has(next) and _touches(wanted[column],wanted[next]) and (not result.has(next) or int(result[next])>distance+1):
				result[next] = distance+1
				queue.append(next)
	return result

## True when two cells' steps [bottom, bottom + thickness] touch or overlap.
static func _touches(a: Vector2i, b: Vector2i) -> bool:
	return a.x<=b.x+b.y and b.x<=a.x+a.y

## 0: resting on something (a solid run ends at its bottom) or hanging under
## it (one starts at its top); 1: held from the side (a neighbour's solid run
## meets its steps, touching counts); -1: not held. Solid runs are the ground
## with its hollows cut out, the plates and the solid pieces (BuildSpace,
## A4.8 part 8): a block holds in a tunnel as it does on the land.
func _held(column: Vector2i, bottom: int, thickness: int) -> int:
	var top := bottom+thickness
	for run: Vector2i in auth.space.solid(column):
		if run.y==bottom or run.x==top: return 0
	for step: Vector2i in StructureAuthority.NEIGHBOURS:
		for run: Vector2i in auth.space.solid(column+step):
			if run.x<=top and run.y>=bottom: return 1
	return -1

## Partial dissolve (A4.5, "cut"): the plate steps inside [low, high) of
## every column go, from the top of each plate down; a plate reaching above
## the cut keeps its upper part as a plate of its own (same material, style
## and group). Returns the dissolved materials 1:1.
func carve(intent: Dictionary, feet: Vector3) -> Dictionary:
	var found := plan_carve(intent,feet)
	if not str(found.reason).is_empty(): return StructureAuthority.reject(found.reason)
	var actor: String = intent.actor
	if not auth.energy.call(actor,int(found.steps)): return StructureAuthority.reject("energy")
	var next := auth.revision()+1
	var keys := []
	for cut: Array in found.cuts:
		var column: Vector2i = cut[0]
		var bottom: int = cut[1]
		var from: int = cut[2]
		var to: int = cut[3]
		var value := auth.layer.remove_plate(column,bottom,next)
		keys.append(Vector3i(column.x,bottom,column.y))
		# A shaped block cut in part leaves plain plates (A4.8 part 8).
		var flags := value.w if from==bottom and to==bottom+value.y else StructureLayer.unshaped(value).w
		if from>bottom: auth.layer.put_plate(column,bottom,Vector4i(value.x,from-bottom,value.z,flags),next)
		if to<bottom+value.y:
			auth.layer.put_plate(column,to,Vector4i(value.x,bottom+value.y-to,value.z,flags),next)
			keys.append(Vector3i(column.x,to,column.y))
	auth.terrain.edits.revision = maxi(auth.terrain.edits.revision,next)
	auth.credit.call(actor,found.gains)
	return auth.accept(next,{"plates":keys,"refund":found.gains,"steps":found.steps,"skipped":found.skipped})

## What a cut would dissolve, read only (shared by `carve` and the tool's
## preview; StructureAuthority.check): {reason: a refusal, else "" with cuts
## ([column, bottom, from, to, material]), steps (what the rift energy pays
## for, `energy`, the submit's), gains and skipped}.
func plan_carve(intent: Dictionary, feet: Vector3) -> Dictionary:
	var actor: String = intent.actor
	var spans := {}
	var skipped := ""
	for entry: Array in intent.cells:
		var column := Vector2i(int(entry[0]),int(entry[1]))
		var low := int(entry[2])
		var high := int(entry[3])
		if spans.has(column) or high<=low: continue
		if not auth.in_reach(feet,column): return {"reason":"range"}
		if auth.stale(intent,column): return {"reason":"stale"}
		if not auth.may_build(actor,column):
			skipped = "protected"
			continue
		spans[column] = Vector2i(low,high)
	var gains := {}
	var steps := 0
	var cuts := []
	for column: Vector2i in spans:
		var span: Vector2i = spans[column]
		for bottom: int in auth.layer.plate_levels(column).duplicate():
			var value := auth.layer.plate(column,bottom)
			var from := maxi(bottom,span.x)
			var to := mini(bottom+value.y,span.y)
			if to<=from: continue
			cuts.append([column,bottom,from,to,MaterialRegistry.id_of(value.x)])
			steps += to-from
			gains[cuts[-1][4]] = int(gains.get(cuts[-1][4],0))+to-from
	if cuts.is_empty(): return {"reason":skipped if not skipped.is_empty() else "bounds"}
	return {"reason":"","cuts":cuts,"steps":steps,"gains":gains,"skipped":skipped}
