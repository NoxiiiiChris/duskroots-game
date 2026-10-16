class_name TerrainHollowOps
extends RefCounted
## The hollow part of the terrain edit authority (A4.8 tunnels, world.md §3.2
## row "Tunnels"): the intent op "hollow" and the break-through rule every
## terrain edit follows. Static helpers on a TerrainEditAuthority; the data
## is its TerrainHollows.
##
## A hollow intent is a terrain intent (TerrainEditAuthority.KEYS) with
## op "hollow" and targets [[column x, column z, floor], ...]: every target
## column gets a hollow from `floor` (0.25 m steps) up TerrainHollows.HEIGHT.
## Per column, as lasso strokes do: beyond reach or stale refuses the intent;
## a protected column, a floor at or above the ground, a floor below the
## world's bottom are skipped. Where at least TerrainHollows.ROOF of ground
## stays above the ceiling the ground is left alone; where less would stay
## the column breaks through: its ground falls to the hollow's floor (a hard
## edit, an open cut). A break-through under water is skipped (tunnels stay
## dry until the underground water package). The intent may name props
## (keys, as a lasso stroke does; the tool Graben sends those on its cells):
## a prop is dissolved when a column it stands on breaks through, the others
## stay on the intact ground; a break-through under a prop not named is
## skipped. Spans that touch or leave less than ROOF between them become one.
## Cost (user 2026-10-15): the removed volume, 2.5 m per column on the
## surface, capped per column in a cave (TerrainEditAuthority.yield_cap).

const OP := "hollow"
## The refusal of an intent whose every floor lies at or above its ground.
const NOTHING := "no_ground"
const NEIGHBOURS := TerrainEditAuthority.NEIGHBOURS

## Validates and applies a hollow intent whose schema, actor, gate and centre
## passed (TerrainEditAuthority._submit).
static func submit(authority: TerrainEditAuthority, intent: Dictionary, feet: Vector3) -> Dictionary:
	var hollows := authority.hollows
	var planned := {}
	var dug := {}
	var skipped := "bounds"
	var free: Variant = authority.free_props(intent.get("props",[]),str(intent.actor),feet,int(intent.base_revision))
	if free is String: return TerrainEditAuthority._reject(free)
	var freeing := {}
	for info: Dictionary in free: freeing[info.key] = true
	for entry: Array in intent.targets:
		var column := Vector2i(int(entry[0]),int(entry[1]))
		var middle := (Vector2(column)+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES
		if Vector2(feet.x,feet.z).distance_to(middle)>TerrainEditAuthority.REACH_METRES: return TerrainEditAuthority._reject("range")
		if authority.chunk_revision(TerrainEdits.chunk_of(column))>int(intent.base_revision): return TerrainEditAuthority._reject("stale")
		if dug.has(column): continue
		if authority.locked.call(intent.actor,column):
			skipped = "protected"
			continue
		var floor := int(entry[2])
		var now := authority.height(column)
		if floor<TerrainEdits.MIN_HEIGHT: continue
		if floor>=now:
			# A floor in the air: nothing to dig (told apart from the bounds).
			if skipped=="bounds": skipped = NOTHING
			continue
		var before := hollows.spans(column)
		var held := TerrainHollows.carved(before,floor,floor+TerrainHollows.HEIGHT)
		if held.size()>TerrainHollows.MAX_SPANS*2: continue
		if _opens_to_water(authority,column,floor+TerrainHollows.HEIGHT):
			skipped = "water"
			continue
		var after: Array = TerrainHollows.settled(held,now)
		if int(after[0])<now:
			if wet(authority,column,now):
				skipped = "water"
				continue
			if authority._blocked(column,freeing):
				skipped = "blocked_prop"
				continue
			planned[column] = int(after[0])
		elif after[1]==before: continue
		dug[column] = after[1]
	if dug.is_empty(): return TerrainEditAuthority._reject(skipped)
	# Only a prop over a break-through goes; the rest stand on intact ground.
	var props := (free as Array).filter(func(info: Dictionary) -> bool:
		return (info.columns as Array).any(func(column: Vector2i) -> bool: return planned.has(column)))
	var matter := matter_of(authority,planned,dug,props)
	var reason: String = authority.cost_check.call(intent,planned,matter)
	if not reason.is_empty(): return TerrainEditAuthority._reject(reason)
	var next := authority.edits.revision+1
	var changed: Array[Vector2i] = []
	var hollowed: Array[Vector2i] = []
	for column: Vector2i in dug:
		if planned.has(column):
			var top: int = planned[column]
			var runs := authority._next_layers(column,authority.height(column),top,"")
			authority.edits.set_column(column,Vector3i(top,TerrainEdits.HARD,authority.water(column)),next)
			authority.edits.set_layers(column,runs,next)
			changed.append(column)
		hollows.set_spans(column,dug[column],next)
		hollowed.append(column)
	var removed_props := authority.drop_props(props,planned,next,changed)
	authority.edits.revision = maxi(authority.edits.revision,next)
	square(authority,str(intent.actor),changed,hollowed,next)
	return {"ok":true,"reason":"","revision":next,"changed":changed,"hollowed":hollowed,"flowed":authority.flow(changed),
		"matter":matter,"removed_props":removed_props,"actor":intent.actor}

## The break-through rule for a terrain edit: lowers the planned heights of
## columns whose hollows would be left under less than ROOF of ground to
## their floors (in place) and returns {column: spans left} for them.
static func settle(authority: TerrainEditAuthority, planned: Dictionary) -> Dictionary:
	var opened := {}
	if authority.hollows.is_empty(): return opened
	for column: Vector2i in planned.keys():
		var held := authority.hollows.spans(column)
		if held.is_empty(): continue
		var after: Array = TerrainHollows.settled(held,int(planned[column]))
		if after[1]==held: continue
		# No break-through up into water (until the underground water package).
		if wet(authority,column,authority.height(column)):
			planned.erase(column)
			continue
		planned[column] = int(after[0])
		opened[column] = after[1]
	return opened

## Mouths are cut square: where a hollow meets open air (a neighbour whose
## ground ends below its ceiling: a cliff face, a cave wall, a pit) both
## columns become hard edits at the height they have, so the terrain's wall
## stands on the column edge and TerrainHollowMesh.cut can open it. Looks
## round `changed` and `hollowed`; the columns it hardens join `changed`.
## A mouth with a column protected from `actor` stays as it is.
static func square(authority: TerrainEditAuthority, actor: String, changed: Array[Vector2i], hollowed: Array[Vector2i], at_revision: int) -> void:
	if authority.hollows.is_empty(): return
	var near := {}
	var listed := {}
	for column: Vector2i in changed: listed[column] = true
	for columns: Array[Vector2i] in [changed.duplicate(),hollowed]:
		for column: Vector2i in columns:
			near[column] = true
			for offset: Vector2i in NEIGHBOURS: near[column+offset] = true
	for column: Vector2i in near:
		var held := authority.hollows.spans(column)
		if held.is_empty(): continue
		for offset: Vector2i in NEIGHBOURS:
			var other: Vector2i = column+offset
			if authority.height(other)>=held[held.size()-1] or wet(authority,other,authority.height(other)): continue
			if authority.locked.call(actor,column) or authority.locked.call(actor,other): continue
			for mouth: Vector2i in [column,other]:
				if authority.edits.has_column(mouth) and authority.edits.column(mouth).y==TerrainEdits.HARD: continue
				authority.edits.set_column(mouth,Vector3i(authority.height(mouth),TerrainEdits.HARD,authority.water(mouth)),at_revision)
				if listed.has(mouth): continue
				listed[mouth] = true
				changed.append(mouth)

## A hollow up to `ceiling` in this column would open to a neighbour's water.
static func _opens_to_water(authority: TerrainEditAuthority, column: Vector2i, ceiling: int) -> bool:
	for offset: Vector2i in NEIGHBOURS:
		var other: Vector2i = column+offset
		var ground := authority.height(other)
		if ground<ceiling and wet(authority,other,ground): return true
	return false

## "" when every hollow has its roof under the ground as it stands (after a
## load: the hollows and the ground are separate files), else what is wrong.
static func mismatch(authority: TerrainEditAuthority) -> String:
	for owner: Vector2i in authority.hollows.chunks:
		for local: Vector2i in authority.hollows.chunks[owner].columns:
			var column: Vector2i = owner*TerrainEdits.CHUNK_COLUMNS+local
			if not TerrainHollows.valid(authority.hollows.spans(column),authority.height(column)):
				return "Hollows do not match the ground at column %d, %d" % [column.x,column.y]
	return ""

## Water stands on the column's ground (a lake, a flood, the model's pools
## and streams).
static func wet(authority: TerrainEditAuthority, column: Vector2i, ground: int) -> bool:
	var level := authority.water(column)
	if level!=TerrainEdits.NO_WATER and level>=ground: return true
	return authority.liquids!=null and authority.liquids.at(column)!=null

## Steps of hollow air among the levels (low, high] of `held`.
static func air(held: PackedInt32Array, low: int, high: int) -> int:
	var total := 0
	for i in range(0,held.size(),2): total += maxi(0,mini(high,held[i+1])-maxi(low,held[i]))
	return total

## Matter summary of a hollow intent (TerrainEditAuthority.cost_check): the
## ground the new hollows and the break-throughs remove, air left out (each
## column cut to the authority's yield cap), and the dissolved props' yield.
static func matter_of(authority: TerrainEditAuthority, planned: Dictionary, dug: Dictionary, props: Array = []) -> Dictionary:
	var dissolved := {}
	var removed := 0
	for column: Vector2i in dug:
		var now := authority.height(column)
		var before := authority.hollows.spans(column)
		var after: PackedInt32Array = dug[column]
		var gone: Array[String] = []
		if planned.has(column): gone = authority._cut_materials(column,now,int(planned[column]))
		# Top first, so a cap keeps the upper levels.
		for i in range(after.size()-2,-1,-2):
			if air(before,after[i],after[i+1])==after[i+1]-after[i]: continue
			gone.append_array(authority._cut_materials(column,now,after[i],after[i+1]))
		for id: String in authority.capped(gone):
			dissolved[id] = int(dissolved.get(id,0))+1
			if id!="essence": removed += 1
	for info: Dictionary in props:
		for id: String in info.get("yield",{}): dissolved[id] = int(dissolved.get(id,0))+int(info.yield[id])
	return {"built":{},"dissolved":dissolved,"water":0,"props":props,"removed_steps":removed,"raised_steps":0}
