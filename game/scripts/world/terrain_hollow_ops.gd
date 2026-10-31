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
## A target may name its ceiling, [x, z, floor, ceiling] (A4.8 part 8,
## build-rework.md §2.5): a niche broken out of a face, a tunnel's floor
## lowered or its ceiling raised by a block. Plot protection holds for every
## column; the floor of a solid piece is never taken (`takes_floor`).
## Per column, as lasso strokes do: beyond reach or stale refuses the intent;
## a protected column, a floor at or above the ground, a floor below the
## world's bottom are skipped. Where at least TerrainHollows.ROOF of ground
## stays above the ceiling the ground is left alone; where less would stay
## the column breaks through: its ground falls to the hollow's floor (a hard
## edit, an open cut). Water and lava come in where a hollow opens to them
## (A4.8 underground water: TerrainWater walks the hollows; a break-through
## under water and a mouth into a lake or a stream are dug like any other).
## The intent may name props
## (keys, as a lasso stroke does; the tool Graben sends those on its cells):
## a prop is dissolved when a column it stands on breaks through, the others
## stay on the intact ground; a break-through under a prop not named is
## skipped. Spans that touch or leave less than ROOF between them become one.
## Cost (user 2026-10-15): the removed volume, 2.5 m per column on the
## surface, capped per column in a cave (TerrainEditAuthority.yield_cap).
## The op "break" (A4.8 part 8, build-rework.md §2.5: the rift tool's right
## click on the ground) takes one band [x, z, low, high] per column by the
## same rule: a band under the top is a niche or deepens a hollow, a band
## reaching the top takes it (its ceiling is the top, so the top falls to the
## band's low step and a roof left thinner than ROOF breaks through), also
## under lake or stream water: the bed breaks and the water fills the hole
## (user 2026-10-27; the A3 rule, the band scooping the water and the bed
## staying, went to the op of its own, TerrainScoop). Locks hold by
## interval: plot protection, and the floor a solid piece stands on.

const OP := "hollow"
const BREAK := "break"
## The refusal of an intent whose every floor lies at or above its ground.
const NOTHING := "no_ground"
const NEIGHBOURS := TerrainEditAuthority.NEIGHBOURS

## Validates and applies a hollow or break intent whose schema, actor, gate
## and centre passed (TerrainEditAuthority._submit).
static func submit(authority: TerrainEditAuthority, intent: Dictionary, feet: Vector3) -> Dictionary:
	var found := plan(authority,intent,feet)
	if not str(found.reason).is_empty(): return TerrainEditAuthority._reject(found.reason)
	var planned: Dictionary = found.planned
	var dug: Dictionary = found.dug
	var props: Array = found.props
	var matter: Dictionary = found.matter
	var reason: String = authority.cost_check.call(intent,planned,matter)
	if not reason.is_empty(): return TerrainEditAuthority._reject(reason)
	var next := authority.edits.revision+1
	var changed: Array[Vector2i] = []
	var hollowed: Array[Vector2i] = []
	var opened: Array[Vector2i] = []
	for column: Vector2i in dug:
		if planned.has(column):
			var top: int = planned[column]
			# The top falls into a hollow that was there before: its roof is gone.
			var before := authority.hollows.spans(column)
			if not before.is_empty() and top<before[before.size()-1]: opened.append(column)
			var runs := TerrainMatter.next_layers(authority,column,authority.height(column),top,"")
			authority.edits.set_column(column,Vector3i(top,TerrainEdits.HARD,authority.water(column)),next)
			authority.edits.set_layers(column,runs,next)
			changed.append(column)
		authority.hollows.set_spans(column,dug[column],next)
		hollowed.append(column)
	var removed_props := authority.drop_props(props,planned,next,changed)
	authority.edits.revision = maxi(authority.edits.revision,next)
	square(authority,str(intent.actor),changed,hollowed,next)
	# The water walks the hollows too: a new tunnel may open to it.
	return {"ok":true,"reason":"","revision":next,"changed":changed,"hollowed":hollowed,"opened":opened,"flowed":authority.flow(changed+hollowed),
		"matter":matter,"removed_props":removed_props,"actor":intent.actor}

## What a hollow or break intent would do, read only (shared by `submit` and
## the tool's preview, A4.8 part 8 package 8; TerrainEditAuthority.check):
## {reason: a refusal, else "" with planned (column: the top it falls to
## where it breaks through), dug (column: its spans after), props (those that
## go) and matter (matter_of)}. The cost hook is the submit's.
static func plan(authority: TerrainEditAuthority, intent: Dictionary, feet: Vector3) -> Dictionary:
	var hollows := authority.hollows
	var breaking := str(intent.op)==BREAK
	var planned := {}
	var dug := {}
	var skipped := "bounds"
	var free: Variant = authority.free_props(intent.get("props",[]),str(intent.actor),feet,int(intent.base_revision))
	if free is String: return {"reason":free}
	var freeing := {}
	for info: Dictionary in free: freeing[info.key] = true
	for entry: Array in intent.targets:
		var column := Vector2i(int(entry[0]),int(entry[1]))
		var middle := (Vector2(column)+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES
		if Vector2(feet.x,feet.z).distance_to(middle)>TerrainEditAuthority.REACH_METRES: return {"reason":"range"}
		if authority.chunk_revision(TerrainEdits.chunk_of(column))>int(intent.base_revision): return {"reason":"stale"}
		if dug.has(column): continue
		if authority.guards(intent.actor,column):
			skipped = "protected"
			continue
		var floor := int(entry[2])
		var ceiling := int(entry[3]) if entry.size()>3 else floor+TerrainHollows.HEIGHT
		var now := authority.height(column)
		# Under water the bed breaks like any ground and the water fills the
		# hole (user 2026-10-27); water is gathered by its own op (TerrainScoop).
		if breaking: ceiling = mini(ceiling,now)
		if floor<TerrainEdits.MIN_HEIGHT: continue
		if floor>=now:
			# A floor in the air: nothing to dig (told apart from the bounds).
			if skipped=="bounds": skipped = NOTHING
			continue
		var before := hollows.spans(column)
		# The span limit holds for what is left: a top band's span goes at once
		# with the break-through (Codex 2026-10-26).
		var after: Array = TerrainHollows.settled(TerrainHollows.carved(before,floor,ceiling),now)
		if (after[1] as PackedInt32Array).size()>TerrainHollows.MAX_SPANS*2: continue
		# The floor of a solid piece never goes (Codex 2026-10-20).
		if takes_floor(authority,str(intent.actor),column,before,now,after[1],int(after[0])):
			skipped = "protected"
			continue
		if int(after[0])<now:
			if authority._blocked(column,freeing):
				skipped = "blocked_prop"
				continue
			planned[column] = int(after[0])
		elif after[1]==before: continue
		dug[column] = after[1]
	if dug.is_empty(): return {"reason":skipped}
	# Only a prop over a break-through goes; the rest stand on intact ground.
	var props := (free as Array).filter(func(info: Dictionary) -> bool:
		return (info.columns as Array).any(func(column: Vector2i) -> bool: return planned.has(column)))
	return {"reason":"","planned":planned,"dug":dug,"props":props,"matter":matter_of(authority,planned,dug,props)}

## True when the hollow takes a ground top a solid piece stands on: a top of
## the ground before (a span's floor, the land's top) that is gone after (A4.8
## part 8: a niche under a chest on a tunnel's floor, a break-through under a
## piece on the land). Without `bears` any taken top asks `locked`.
static func takes_floor(authority: TerrainEditAuthority, actor: String, column: Vector2i, before: PackedInt32Array, top: int, after: PackedInt32Array, top_after: int) -> bool:
	var kept := {top_after:true}
	for i in range(0,after.size(),2): kept[after[i]] = true
	var taken: Array[int] = []
	if not kept.has(top): taken.append(top)
	for i in range(0,before.size(),2):
		if not kept.has(before[i]): taken.append(before[i])
	if taken.is_empty(): return false
	if not authority.bears.is_valid(): return bool(authority.locked.call(actor,column))
	for floor: int in taken:
		if bool(authority.bears.call(column,floor)): return true
	return false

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
			if authority.height(other)>=held[held.size()-1]: continue
			if authority.locked.call(actor,column) or authority.locked.call(actor,other): continue
			for mouth: Vector2i in [column,other]:
				if authority.edits.has_column(mouth) and authority.edits.column(mouth).y==TerrainEdits.HARD: continue
				authority.edits.set_column(mouth,Vector3i(authority.height(mouth),TerrainEdits.HARD,authority.water(mouth)),at_revision)
				if listed.has(mouth): continue
				listed[mouth] = true
				changed.append(mouth)

## "" when every hollow has its roof under the ground as it stands (after a
## load: the hollows and the ground are separate files), else what is wrong.
static func mismatch(authority: TerrainEditAuthority) -> String:
	for owner: Vector2i in authority.hollows.chunks:
		for local: Vector2i in authority.hollows.chunks[owner].columns:
			var column: Vector2i = owner*TerrainEdits.CHUNK_COLUMNS+local
			if not TerrainHollows.valid(authority.hollows.spans(column),authority.height(column)):
				return "Hollows do not match the ground at column %d, %d" % [column.x,column.y]
	return ""

## Steps of hollow air among the levels (low, high] of `held`.
static func air(held: PackedInt32Array, low: int, high: int) -> int:
	var total := 0
	for i in range(0,held.size(),2): total += maxi(0,mini(high,held[i+1])-maxi(low,held[i]))
	return total

## Matter summary of a hollow intent (TerrainEditAuthority.cost_check): the
## ground the new hollows and the break-throughs remove, air left out (each
## column cut to the authority's yield cap), the dissolved props' yield and
## the water a scoop gathers (TerrainScoop).
static func matter_of(authority: TerrainEditAuthority, planned: Dictionary, dug: Dictionary, props: Array = [], water_scooped: int = 0) -> Dictionary:
	var dissolved := {}
	var removed := 0
	for column: Vector2i in dug:
		var now := authority.height(column)
		var before := authority.hollows.spans(column)
		var after: PackedInt32Array = dug[column]
		var gone: Array[String] = []
		if planned.has(column): gone = TerrainMatter.cut_materials(authority,column,now,int(planned[column]))
		# Top first, so a cap keeps the upper levels.
		for i in range(after.size()-2,-1,-2):
			if air(before,after[i],after[i+1])==after[i+1]-after[i]: continue
			gone.append_array(TerrainMatter.cut_materials(authority,column,now,after[i],after[i+1]))
		for id: String in authority.capped(gone):
			dissolved[id] = int(dissolved.get(id,0))+1
			if id!="essence": removed += 1
	for info: Dictionary in props:
		for id: String in info.get("yield",{}): dissolved[id] = int(dissolved.get(id,0))+int(info.yield[id])
	if water_scooped>0: dissolved["water"] = int(dissolved.get("water",0))+water_scooped
	return {"built":{},"dissolved":dissolved,"water":water_scooped,"props":props,"removed_steps":removed,"raised_steps":0}
