class_name FishHabitat
extends RefCounted
## Where wild fish live (fish F3, creatures.md §8.1c; user 2026-10-24/25): a
## chunk's natural water, read from its world's generator (the seed alone:
## nothing spawns in water the player dug or filled, though a fish may swim
## in where it joins its water), carries 0 to MAX_GROUPS groups by its share
## of the chunk. A group's kind fits the water its anchor cell lies in
## (fish.json, the waters table: the waters, the climates round them, deep
## water for the large predators) and is drawn by weight, a rare kind
## seldom; it wears one form, its kind's first about half the time, the
## others sharing the rest; each fish has its own size within SIZE_SPREAD of
## its kind's. Never in frozen water or lava; natural ponds stay without
## fish (a film on flat ground, user 2026-10-25). Pure: a chunk plans the
## same fish on every machine and every visit; wild fish are not saved.

## The waters a cell is planned as (fish.json's names).
const STREAM := "stream"
const RIVER := "river"
const LAKE := "lake"
const SPECIAL := "special"
const CAVE := "cave"
## A chunk with fewer water cells holds no fish; one holds up to MAX_GROUPS
## groups by its share of water (user 2026-10-25: per chunk, 0 to 3).
const MIN_WATER_CELLS := 3
const MAX_GROUPS := 3
## A rare kind's weight against a common one's (1).
const RARE_WEIGHT := 0.15
## The first form's share of a kind's groups (user 2026-10-25: about half).
const FIRST_FORM_SHARE := 0.5
## A fish's size: its kind's, up to this share either way (user 2026-10-25).
const SIZE_SPREAD := 0.15
## A school's members lie within this of its anchor, a group's within the other (m),
## and at least CHUNK_EDGE inside their chunk (its residency is theirs: a
## neighbour's ground may not be built yet).
const SCHOOL_SPREAD := 0.6
const GROUP_SPREAD := 1.2
const CHUNK_EDGE := 0.25
## The generator's digest domain of the plan, and how its digests are read.
const DOMAIN := "fish"
const HEX_DIGITS := 4
const HEX_SCALE := 65536.0
## Plans made are kept (the ring ahead reads a chunk's plan and its residency
## again, the same each time: a water scan of every cell, about 2 ms a chunk;
## user 2026-10-26, Codex) for at most PLAN_MEMORY chunks, then forgotten all
## at once; each caller gets its own copy. The memory is the main thread's;
## a worker makes a plan without it (make_into) and the main thread keeps it
## (keep; the ring ahead, FishSpawner.prepare).
const PLAN_MEMORY := 512

## "<generator>|<cave>|<climate>|<chunk key>" -> the groups planned there.
static var _plans := {}

## The groups of fish chunk `coord` of `generator`'s world holds: [{id, kind,
## form, cell (its anchor), water, members: [{spawn_id, x, z, size}]}] (x, z
## in metres).
static func plan(generator: TerracedWorldGenerator, coord: ChunkCoord) -> Array[Dictionary]:
	var groups: Array[Dictionary] = []
	if not _plannable(generator,coord): return groups
	var key := _key(generator,coord)
	var held: Variant = _plans.get(key)
	if held==null:
		held = _plan(generator,coord)
		_keep(key,held)
	for group: Dictionary in held: groups.append(group.duplicate(true))
	return groups

## Whether plan() answers chunk `coord` without a water scan (its plan kept,
## or nothing to plan).
static func kept(generator: TerracedWorldGenerator, coord: ChunkCoord) -> bool:
	return not _plannable(generator,coord) or _plans.has(_key(generator,coord))

## Makes chunk `coord`'s plan into `out` without the memory: pure (its own
## field, fish.json only read), so a worker makes it. Fish.kinds() is read
## on the main thread before (its table is read once, on first use).
static func make_into(generator: TerracedWorldGenerator, coord: ChunkCoord, out: Array[Dictionary]) -> void:
	if _plannable(generator,coord): out.append_array(_plan(generator,coord))

## Keeps a plan make_into made for chunk `coord` (on the main thread).
static func keep(generator: TerracedWorldGenerator, coord: ChunkCoord, groups: Array[Dictionary]) -> void:
	if _plannable(generator,coord): _keep(_key(generator,coord),groups)

static func _plannable(generator: TerracedWorldGenerator, coord: ChunkCoord) -> bool:
	return generator!=null and generator.valid() and coord!=null and coord.valid()

static func _key(generator: TerracedWorldGenerator, coord: ChunkCoord) -> String:
	return "%d|%s|%s|%s" % [generator.get_instance_id(),generator.cave_id,generator.forced_climate,coord.key()]

static func _keep(key: String, groups: Array[Dictionary]) -> void:
	if _plans.size()>=PLAN_MEMORY: _plans.clear()
	_plans[key] = groups

static func _plan(generator: TerracedWorldGenerator, coord: ChunkCoord) -> Array[Dictionary]:
	var groups: Array[Dictionary] = []
	var waters := waters_of(generator,coord)
	if waters.size()<MIN_WATER_CELLS: return groups
	var cells := generator.chunk_cells()
	var count := clampi(ceili(float(waters.size())/float(cells*cells)*MAX_GROUPS),1,MAX_GROUPS)
	var chunk_m := float(cells)*generator.cell_metres()
	var low := Vector2(coord.x,coord.y)*chunk_m+Vector2.ONE*CHUNK_EDGE
	var high := low+Vector2.ONE*(chunk_m-2.0*CHUNK_EDGE)
	for index in range(count):
		var digest := generator.digest(DOMAIN,"%s/%d" % [coord.key(),index])
		var anchor: Dictionary = waters[mini(int(_roll(digest,0)*waters.size()),waters.size()-1)]
		var kind := _pick(kinds_for(anchor),_roll(digest,1))
		if kind.is_empty(): continue
		var traits := Fish.traits_of(kind)
		var span: Array = traits.group
		var number := int(span[0])+mini(int(_roll(digest,3)*(int(span[1])-int(span[0])+1)),int(span[1])-int(span[0]))
		var centre := (Vector2(int(anchor.x),int(anchor.y))+Vector2(0.5,0.5))*generator.cell_metres()
		var members := members_round(generator,"fish@%s:%d" % [coord.key(),index],"%s/%d" % [coord.key(),index],centre,number,bool(traits.school),low,high)
		groups.append({"id":"fish@%s:%d" % [coord.key(),index],"kind":kind,"form":form_of(traits.forms,_roll(digest,2)),
			"cell":Vector2i(int(anchor.x),int(anchor.y)),"water":anchor.water,"members":members})
	return groups

## A group's `number` members round `centre` (m), as a chunk's plan lays them
## (FishStage too): within the spread of a school or a group, clamped to
## [`low`, `high`], each its own size within SIZE_SPREAD; spawn ids
## `<id_prefix>:<member>`, rolled from the digest of `<roll_prefix>/<member>`.
static func members_round(generator: TerracedWorldGenerator, id_prefix: String, roll_prefix: String, centre: Vector2, number: int, school: bool, low: Vector2, high: Vector2) -> Array:
	var members := []
	var spread := (SCHOOL_SPREAD if school else GROUP_SPREAD) if number>1 else 0.0
	for member in range(number):
		var own := generator.digest(DOMAIN,"%s/%d" % [roll_prefix,member])
		var at := (centre+Vector2.from_angle(_roll(own,0)*TAU)*sqrt(_roll(own,1))*spread).clamp(low,high)
		members.append({"spawn_id":"%s:%d" % [id_prefix,member],"x":at.x,"z":at.y,"size":1.0+SIZE_SPREAD*(2.0*_roll(own,2)-1.0)})
	return members

## The libraries of the fish a cave's waters hold (`generator` set to the
## cave): its whole plan, asked for before the player is let in.
static func cave_roots(generator: TerracedWorldGenerator) -> Array[String]:
	var roots: Array[String] = []
	if generator==null or generator.cave==null: return roots
	var chunks := {}
	for cell: Vector2i in generator.cave.cells():
		chunks[Vector2i(floori(float(cell.x)/generator.chunk_cells()),floori(float(cell.y)/generator.chunk_cells()))] = true
	for chunk: Vector2i in chunks:
		for group: Dictionary in plan(generator,ChunkCoord.create(chunk.x,chunk.y)):
			var root := Fish.root_of(str(group.kind),str(group.form))
			if not roots.has(root): roots.append(root)
	return roots

## The water cells of a chunk ({x, y, water, climate, deep}), in rows.
static func waters_of(generator: TerracedWorldGenerator, coord: ChunkCoord) -> Array[Dictionary]:
	var field := TerracedWorldGenerator.Field.new(generator)
	var cells := generator.chunk_cells()
	var found: Array[Dictionary] = []
	for gy in range(coord.y*cells,(coord.y+1)*cells):
		for gx in range(coord.x*cells,(coord.x+1)*cells):
			var water := water_of(field,gx,gy)
			if not water.is_empty(): found.append(water)
	return found

## The water of a cell a fish may live in ({} for none): a cave's lake or
## brook; else a crater, sinkhole or mountain lake, open water that flows,
## still open water, or a brook above the lakes' level. Not ice, not a
## frozen brook, not lava.
static func water_of(field: TerracedWorldGenerator.Field, x: int, y: int) -> Dictionary:
	var cave := field.owner.cave!=null
	var water := ""
	var deep := false
	if field.is_water(x,y):
		if field.frozen(x,y): return {}
		deep = field.is_deep(x,y)
		if cave: water = CAVE
		elif _special(field,x,y): water = SPECIAL
		elif TerrainRivers.current(field,x,y)!=Vector2.ZERO: water = RIVER
		else: water = LAKE
	elif field.stream(x,y)>0:
		if field.stream_info(x,y).has("lava") or TerrainContourStream.frozen({"biome":field.biome(x,y)}): return {}
		water = CAVE if cave else STREAM
	else: return {}
	return {"x":x,"y":y,"water":water,"climate":field.climate(x,y),"deep":deep}

## Whether a water cell lies in a crater, a sinkhole or a mountain lake
## (TerrainDepths: its own water level, or inside a round form).
static func _special(field: TerracedWorldGenerator.Field, x: int, y: int) -> bool:
	if field.form_at(x,y).z!=TerrainDepths.NO_TABLE: return true
	return field.owner.depth_sites().round_share(field.owner,x,y,field.depth_sites,0.0)>0.0

## The kinds that live in `water` (water_of's) and their weights.
static func kinds_for(water: Dictionary) -> Dictionary:
	var weights := {}
	for kind: String in Fish.kinds():
		var traits := Fish.traits_of(kind)
		var climates: Array = traits.get("climates",[])
		if not (traits.get("waters",[]) as Array).has(water.water): continue
		if not climates.is_empty() and not climates.has(water.climate): continue
		if bool(traits.get("deep",false)) and not bool(water.deep): continue
		weights[kind] = RARE_WEIGHT if bool(traits.get("rare",false)) else 1.0
	return weights

## A group's form for a roll in [0, 1): the first below FIRST_FORM_SHARE,
## the others sharing the rest.
static func form_of(forms: Array, roll: float) -> String:
	if forms.is_empty(): return ""
	if forms.size()==1 or roll<FIRST_FORM_SHARE: return str(forms[0])
	var share := (roll-FIRST_FORM_SHARE)/(1.0-FIRST_FORM_SHARE)
	return str(forms[1+mini(int(share*(forms.size()-1)),forms.size()-2)])

## The kind a roll in [0, 1) draws from `weights` ("" for none).
static func _pick(weights: Dictionary, roll: float) -> String:
	var total := 0.0
	for weight: float in weights.values(): total += weight
	var left := roll*total
	for kind: String in weights:
		left -= float(weights[kind])
		if left<0.0: return kind
	return "" if weights.is_empty() else str(weights.keys()[-1])

## The `index`th roll in [0, 1) of a hex digest.
static func _roll(digest: String, index: int) -> float:
	return digest.substr(index*HEX_DIGITS,HEX_DIGITS).hex_to_int()/HEX_SCALE
