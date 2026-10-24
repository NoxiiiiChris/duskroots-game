class_name TerrainMatter
extends RefCounted
## The materials of terrain columns for the TerrainEditAuthority (split out
## in A4.8 part 8, no behaviour change): what a level is made of, what a cut
## removes (hollow air yields nothing, a cave caps the yield), the matter
## summary an intent costs and yields, and a column's layer runs after an
## edit. Static functions over the authority; pure data, runs headless.

## Matter summary of an intent over `planned` (see the authority's cost_check).
static func matter_of(authority: TerrainEditAuthority, intent: Dictionary, planned: Dictionary, props: Array = [], water_scooped: int = 0) -> Dictionary:
	if intent.get("op","")=="swap": return _swap_matter(authority,intent,planned)
	var material: String = str(intent.get("material",""))
	var built := {}
	var dissolved := {}
	var removed := 0
	var raised := 0
	for column: Vector2i in planned:
		var now := authority.height(column)
		var target: int = planned[column]
		if target>now:
			raised += target-now
			if not material.is_empty(): built[material] = int(built.get(material,0))+target-now
		elif target<now:
			for id: String in capped(authority,cut_materials(authority,column,now,target)):
				dissolved[id] = int(dissolved.get(id,0))+1
				if id!="essence": removed += 1
	for info: Dictionary in props:
		for id: String in info.get("yield",{}):
			dissolved[id] = int(dissolved.get(id,0))+int(info.yield[id])
	if water_scooped>0: dissolved["water"] = int(dissolved.get("water",0))+water_scooped
	return {"built":built,"dissolved":dissolved,"water":water_scooped,"props":props,"removed_steps":removed,"raised_steps":raised}

## Swap: `steps` of the material per column built, the old steps dissolved.
static func _swap_matter(authority: TerrainEditAuthority, intent: Dictionary, planned: Dictionary) -> Dictionary:
	var depth := int(intent.steps)
	var dissolved := {}
	for column: Vector2i in planned:
		var now := authority.height(column)
		for id: String in cut_materials(authority,column,now,now-depth): dissolved[id] = int(dissolved.get(id,0))+1
	var built := {str(intent.material):depth*planned.size()} if not planned.is_empty() else {}
	return {"built":built,"dissolved":dissolved,"water":0,"props":[],"removed_steps":0,"raised_steps":0}

## Material of the level ending at step `step` of a column (the one a cut
## down from `step` would remove first), or "" above the ground.
static func material_at(authority: TerrainEditAuthority, column: Vector2i, step: int) -> String:
	var now := authority.height(column)
	if step>now: return ""
	var runs := authority.edits.layers(column)
	var index := runs.size()-2
	var left := int(runs[index+1]) if index>=0 else 0
	var at := now
	while at>step:
		if index>=0:
			left -= 1
			if left<=0:
				index -= 2
				if index>=0: left = int(runs[index+1])
		at -= 1
	if index>=0: return MaterialRegistry.id_of(runs[index])
	return MaterialRegistry.natural(authority.natural.biome(column),authority.natural.column(column).x,step)

## Materials of the steps a cut from `now` down to `target` removes (top
## first), plus any rift essence found in natural magic ground.
## Hollow air yields nothing; only the levels at or below `below` count.
## The levels above `below` are passed over in one go (with the layer runs
## they lie in), and the column's hollows, biome and natural height are read
## once: a 1024-column hollow walked every level of every column down from
## the top before (2026-10-16, the bulk of its click frame).
static func cut_materials(authority: TerrainEditAuthority, column: Vector2i, now: int, target: int, below: int = TerrainEdits.MAX_HEIGHT) -> Array[String]:
	var result: Array[String] = []
	var runs := authority.edits.layers(column)
	var index := runs.size()-2
	var left := int(runs[index+1]) if index>=0 else 0
	var step := now
	var at := [index,left]
	if below<now:
		step -= _pass_runs(runs,at,now-maxi(below,target))
	index = int(at[0])
	left = int(at[1])
	var held := authority.hollows.spans(column)
	var biome := ""
	var base := 0
	while step>target:
		# A hollow's air is passed in one go, its layer runs with it.
		var in_air := false
		var air_floor := target
		for i in range(0,held.size(),2):
			if step>held[i] and step<=held[i+1]:
				in_air = true
				air_floor = maxi(held[i],target)
				break
		if in_air:
			at = [index,left]
			step -= _pass_runs(runs,at,step-air_floor)
			index = int(at[0])
			left = int(at[1])
			continue
		if index>=0:
			result.append(MaterialRegistry.id_of(runs[index]))
			left -= 1
			if left<=0:
				index -= 2
				if index>=0: left = int(runs[index+1])
		else:
			if biome.is_empty():
				biome = authority.natural.biome(column)
				base = authority.natural.column(column).x
			result.append(MaterialRegistry.natural(biome,base,step))
			# Magic ground now and then holds rift essence (A4).
			if MaterialRegistry.natural_essence(biome,column,step): result.append("essence")
		step -= 1
	return result

## Passes `levels` levels down through the layer runs from `at` ([index of
## the run, levels left in it], updated in place); returns `levels`.
static func _pass_runs(runs: PackedByteArray, at: Array, levels: int) -> int:
	var skip := levels
	while skip>0 and int(at[0])>=0:
		if int(at[1])>skip:
			at[1] = int(at[1])-skip
			skip = 0
		else:
			skip -= int(at[1])
			at[0] = int(at[0])-2
			if int(at[0])>=0: at[1] = int(runs[int(at[0])+1])
	return levels

## One column's dissolved materials (top first) cut to the authority's
## `yield_cap` steps: the essence a kept step holds stays, nothing beyond the
## cap counts.
static func capped(authority: TerrainEditAuthority, gone: Array[String]) -> Array[String]:
	if authority.yield_cap<=0: return gone
	var result: Array[String] = []
	var steps := 0
	for id: String in gone:
		if id!="essence":
			if steps>=authority.yield_cap: break
			steps += 1
		result.append(id)
	return result

## Layers after bringing a column from `now` to `target` (raise: `material`).
static func next_layers(authority: TerrainEditAuthority, column: Vector2i, now: int, target: int, material: String) -> PackedByteArray:
	var runs := authority.edits.layers(column).duplicate()
	if target<now:
		var cut := now-target
		while cut>0 and runs.size()>=2:
			var count := int(runs[runs.size()-1])
			if count>cut:
				runs[runs.size()-1] = count-cut
				cut = 0
			else:
				cut -= count
				runs.resize(runs.size()-2)
	elif target>now: runs = stack(runs,material,target-now)
	return runs

## `runs` with `add` steps of a buildable material put on top.
static func stack(runs: PackedByteArray, material: String, add: int) -> PackedByteArray:
	if not MaterialRegistry.buildable(material): return runs
	var id := MaterialRegistry.index_of(material)
	while add>0:
		if runs.size()>=2 and runs[runs.size()-2]==id and runs[runs.size()-1]<255:
			var room := mini(add,255-int(runs[runs.size()-1]))
			runs[runs.size()-1] = int(runs[runs.size()-1])+room
			add -= room
		else:
			var take := mini(add,255)
			runs.append(id)
			runs.append(take)
			add -= take
	return runs
