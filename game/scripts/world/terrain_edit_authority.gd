class_name TerrainEditAuthority
extends RefCounted
## The one world authority for terrain edits (A1, alpha-plan §3/§3.1). Plain
## data and logic, no scene dependencies: it runs in the local host now and in
## the dedicated server later. Every change is an intent
##   {intent_id, actor, op: "raise"|"lower", center: [column x, column z],
##    size: 1..8 (brush diameter in 0.5 m columns), style: "soft"|"hard",
##    base_revision: the world edit revision the sender last saw}
## plus optionally (rift tool, A2) shape: "disc"|"rect"|"ellipse", to: the
## opposite corner column of a rect/ellipse area, steps: 1..MAX_STEPS
## (0.25 m each; a "body" drawn in one go). The rift tool's lasso and
## templates send op "set" with targets: [[column x, column z, height], ...]
## and fit: "fill" (only raise to the target), "cut" (only lower) or "level"
## (both); every target column must lie within reach.
## and is validated for schema, duplicates, rate, actor range, staleness,
## bounds (-8 m .. +48 m), props (edits under a prop are blocked) and
## occupancy (never raise ground into a player or creature). A duplicate or
## stale intent changes nothing. Accepted edits bump the world revision; dug
## columns next to lake water flood their connected dry region once.
## Energy/material costs join in A2/A3 through `cost_check`.
## A4.5 QOL material swap (alpha-plan §15, user 2026-09-28): op "swap" with
## targets (their height is ignored), material and steps turns the top
## `steps` steps of every target column into `material` in place: height and
## shape stay (natural ground becomes a soft edit), what was there comes back
## like dissolving (natural ground included), no energy. Columns whose top
## already is all `material` are left out.
## A3 (matter memory, alpha-plan §5.1): a "set" intent may carry
## material: the buildable material raised steps are built from (stored as
## column layers; dissolving gives back exactly what was built, natural
## ground yields its biome material down to 1 m and stone below), and
## props: keys of props/rift remnants to dissolve in the same stroke (their
## columns are then no longer blocked). Cut strokes over lake water scoop
## water instead of digging the bed (the lake stays). `cost_check` sees the
## matter summary and may trim `planned` (partial builds, stroke order).
## The world itself edits too (WORLD_ACTOR; WorldImpacts: a heavy blow dents
## the ground): only through submit_as_world, which host code calls (never a
## client's intent: submit refuses the name), and only as explicit cuts. They
## cost and yield nothing and reach from their own centre. Props and
## structures stay protected from them, and so does every plot
## (StructureAuthority.terrain_locked).

const KEYS := ["intent_id","actor","op","center","size","style","base_revision"]
const OPTIONAL := ["shape","to","steps","targets","fit","material","props"]
const MAX_PROPS := 64
## Water scooped per submerged column and stroke (0.25 m steps).
const SCOOP_LIMIT := 4
const SCOOP_MIN := 2
const FITS := ["fill","cut","level"]
const SHAPES := ["disc","rect","ellipse"]
const MAX_STEPS := 16
## Largest area one intent may touch (columns).
const MAX_AREA := 1024
const STYLES := {"soft":TerrainEdits.SOFT,"hard":TerrainEdits.HARD}
const MAX_SIZE := 8
const REACH_METRES := 10.0
const FLOOD_CAP := 1024
## Raised ground may reach at most this far above an occupant's feet.
const OCCUPANT_CLEARANCE := 0.05
const NEIGHBOURS := [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]
const WORLD_ACTOR := "world"

var edits: TerrainEdits
var natural: TerrainNaturalField
## (column: Vector2i) -> bool: a prop stands on this column.
var blocked := func(_column: Vector2i) -> bool: return false
## () -> Array of {position: Vector3 (feet), radius: float}.
var occupants := func() -> Array: return []
## (actor: String) -> Vector3 feet position, or null for an unknown actor.
var actor_position := func(_actor: String) -> Variant: return null
## (intent, planned: {column: target height}, matter) -> String: "" when the
## cost is allowed AND charged (atomically), else a rejection reason. Called
## last, right before the edit applies; `height()` still returns the old
## heights. It may lower or erase raised entries of `planned` (partial build);
## it then calls `matter_of(intent, planned, props)` again for the final sums.
## matter: {built: {material: steps}, dissolved: {material: steps},
##   water: int, props: [prop_info...], removed_steps: int, raised_steps: int}
var cost_check := func(_intent: Dictionary, _planned: Dictionary, _matter: Dictionary) -> String: return ""
## (column) -> Array of prop keys standing on it (A3); when set, a prop that
## the intent dissolves no longer blocks its columns.
var prop_keys := func(_column: Vector2i) -> Array: return []
## (key) -> {key, chunk: Vector2i, position: Vector3, columns: Array,
##   yield: {material: amount}, find: Dictionary} or {} when unknown/gone.
var prop_info := func(_key: String) -> Dictionary: return {}
## A4 structures: (actor, column) -> bool: the column may not be edited by
## this actor (a foreign plot, ground under a solid piece); skipped in lasso
## strokes, refused for brushes. (column, from) -> int: the highest height
## ground may rise to (the lowest structure above).
var locked := func(_actor: String, _column: Vector2i) -> bool: return false
var ceiling := func(_column: Vector2i, _from: int) -> int: return TerrainEdits.MAX_HEIGHT
var gate := IntentGate.new()

static func create(source_edits: TerrainEdits, source_natural: TerrainNaturalField) -> TerrainEditAuthority:
	if source_edits==null or source_natural==null: return null
	var authority := TerrainEditAuthority.new()
	authority.edits = source_edits
	authority.natural = source_natural
	return authority

func revision() -> int:
	return edits.revision

## Current height (0.25 m steps) of a column, edits included.
func height(column: Vector2i) -> int:
	return edits.column(column).x if edits.has_column(column) else natural.column(column).x

## Water surface over a column (lake or flood), or NO_WATER.
func water(column: Vector2i) -> int:
	return edits.column(column).z if edits.has_column(column) else natural.column(column).y

## Brush footprint: a disc `size` columns across centred on `center`.
static func brush(center: Vector2i, size: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var radius := size*0.5
	var origin := center-Vector2i(size/2,size/2)
	for dy in range(size):
		for dx in range(size):
			if Vector2(dx+0.5-radius,dy+0.5-radius).length()<=radius+0.01: result.append(origin+Vector2i(dx,dy))
	return result

## Rectangle or inscribed ellipse between two corner columns (inclusive);
## empty beyond MAX_AREA.
static func area(a: Vector2i, b: Vector2i, ellipse: bool) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var low := Vector2i(mini(a.x,b.x),mini(a.y,b.y))
	var high := Vector2i(maxi(a.x,b.x),maxi(a.y,b.y))
	var span := high-low+Vector2i.ONE
	if span.x*span.y>MAX_AREA: return result
	var centre := (Vector2(low)+Vector2(high)+Vector2.ONE)*0.5
	var radius := Vector2(span)*0.5
	for y in range(low.y,high.y+1):
		for x in range(low.x,high.x+1):
			if ellipse:
				var d := (Vector2(x,y)+Vector2(0.5,0.5)-centre)/radius
				if d.length_squared()>1.0+0.01: continue
			result.append(Vector2i(x,y))
	return result

## Validates and applies one intent. Returns {ok, reason, revision, changed
## (Array[Vector2i], flooded columns included), flooded (int)} and, when
## accepted, the matter summary, the removed props and the actor.
func submit(intent: Variant) -> Dictionary:
	return _submit(intent,false)

## An edit by the world itself (see the class notes): explicit cuts only.
func submit_as_world(intent: Dictionary) -> Dictionary:
	if intent.get("actor")!=WORLD_ACTOR or intent.get("op")!="set" or intent.get("fit")!="cut" or intent.has("props"): return _reject("invalid")
	return _submit(intent,true)

func _submit(intent: Variant, by_world: bool) -> Dictionary:
	var reason := _schema(intent)
	if not reason.is_empty(): return _reject(reason)
	var actor: String = intent.actor
	# The world's name is no client's to use.
	if (actor==WORLD_ACTOR)!=by_world: return _reject("unknown_actor")
	var passed := gate.check(str(intent.intent_id),actor)
	if not passed.is_empty(): return _reject(passed)
	var center := Vector2i(int(intent.center[0]),int(intent.center[1]))
	var middle := (Vector2(center)+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES
	var feet: Variant = Vector3(middle.x,0.0,middle.y) if actor==WORLD_ACTOR else actor_position.call(actor)
	if not feet is Vector3: return _reject("unknown_actor")
	if Vector2((feet as Vector3).x,(feet as Vector3).z).distance_to(middle)>REACH_METRES: return _reject("range")
	if intent.op=="set": return _submit_targets(intent,feet as Vector3)
	if intent.op=="swap": return _submit_swap(intent,feet as Vector3)
	var shape: String = intent.get("shape","disc")
	var footprint := brush(center,int(intent.size))
	if shape!="disc":
		var corner := Vector2i(int(intent.to[0]),int(intent.to[1]))
		var far := (Vector2(corner)+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES
		if Vector2((feet as Vector3).x,(feet as Vector3).z).distance_to(far)>REACH_METRES: return _reject("range")
		footprint = area(center,corner,shape=="ellipse")
		if footprint.is_empty(): return _reject("area")
	for column: Vector2i in footprint:
		if edits.chunk_revision(TerrainEdits.chunk_of(column))>int(intent.base_revision): return _reject("stale")
	var delta: int = int(intent.get("steps",1))*(1 if intent.op=="raise" else -1)
	var planned := {}
	for column: Vector2i in footprint:
		if locked.call(intent.actor,column): return _reject("protected")
		var target := clampi(height(column)+delta,TerrainEdits.MIN_HEIGHT,mini(TerrainEdits.MAX_HEIGHT,int(ceiling.call(column,height(column)))))
		if target!=height(column): planned[column] = target
	if planned.is_empty(): return _reject("bounds")
	for column: Vector2i in planned:
		if blocked.call(column): return _reject("blocked_prop")
	if delta>0 and _buries(planned): return _reject("occupied")
	return _apply(intent,planned,STYLES[intent.style])

## Explicit per-column targets (lasso, templates).
func _submit_targets(intent: Dictionary, feet: Vector3) -> Dictionary:
	var fit: String = intent.fit
	var planned := {}
	var raised := {}
	var skipped_prop := false
	var props := []
	var freeing := {}
	for key: Variant in intent.get("props",[]):
		var info: Dictionary = prop_info.call(str(key))
		if info.is_empty() or freeing.has(info.key): continue
		var at: Vector3 = info.position
		if Vector2(feet.x,feet.z).distance_to(Vector2(at.x,at.z))>REACH_METRES: return _reject("range")
		if edits.chunk_revision(info.chunk)>int(intent.base_revision): return _reject("stale")
		if (info.columns as Array).any(func(column: Vector2i) -> bool: return locked.call(intent.actor,column)): continue
		freeing[info.key] = true
		props.append(info)
	var water_scooped := 0
	var skipped_protected := false
	for entry: Array in intent.targets:
		var column := Vector2i(int(entry[0]),int(entry[1]))
		var middle := (Vector2(column)+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES
		if Vector2(feet.x,feet.z).distance_to(middle)>REACH_METRES: return _reject("range")
		if edits.chunk_revision(TerrainEdits.chunk_of(column))>int(intent.base_revision): return _reject("stale")
		if locked.call(intent.actor,column):
			skipped_protected = true
			continue
		var now := height(column)
		var target := clampi(int(entry[2]),TerrainEdits.MIN_HEIGHT,mini(TerrainEdits.MAX_HEIGHT,int(ceiling.call(column,now))))
		if fit=="cut" and water(column)!=TerrainEdits.NO_WATER and water(column)>=now:
			# Dissolving lake water scoops it; the bed stays (A3). Natural lake
			# columns sit at their surface level (the bed shelves visually).
			water_scooped += clampi(water(column)-now,SCOOP_MIN,SCOOP_LIMIT)
			continue
		if (target>now and fit!="cut") or (target<now and fit!="fill"):
			# Columns under a solid prop are skipped (user decision 2026-09-26).
			if _blocked(column,freeing):
				skipped_prop = true
				continue
			planned[column] = target
			if target>now: raised[column] = target
	if planned.is_empty() and props.is_empty() and water_scooped==0: return _reject("blocked_prop" if skipped_prop else ("protected" if skipped_protected else "bounds"))
	if _buries(raised): return _reject("occupied")
	return _apply(intent,planned,STYLES[intent.style],props,water_scooped)

func _submit_swap(intent: Dictionary, feet: Vector3) -> Dictionary:
	var depth := int(intent.steps)
	var material: String = intent.material
	var planned := {}
	var skipped := "bounds"
	for entry: Array in intent.targets:
		var column := Vector2i(int(entry[0]),int(entry[1]))
		if planned.has(column): continue
		var middle := (Vector2(column)+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES
		if Vector2(feet.x,feet.z).distance_to(middle)>REACH_METRES: return _reject("range")
		if edits.chunk_revision(TerrainEdits.chunk_of(column))>int(intent.base_revision): return _reject("stale")
		if locked.call(intent.actor,column):
			skipped = "protected"
			continue
		if _blocked(column,{}):
			skipped = "blocked_prop"
			continue
		var now := height(column)
		# Lake beds stay; a top that already is the material stays too.
		if water(column)!=TerrainEdits.NO_WATER and water(column)>now: continue
		if _cut_materials(column,now,now-depth).all(func(id: String) -> bool: return id==material): continue
		planned[column] = now
	if planned.is_empty(): return _reject(skipped)
	var reason: String = cost_check.call(intent,planned,matter_of(intent,planned))
	if not reason.is_empty(): return _reject(reason)
	if planned.is_empty(): return _reject("material")
	var matter := matter_of(intent,planned)
	var next := edits.revision+1
	var changed: Array[Vector2i] = []
	for column: Vector2i in planned:
		var now := height(column)
		var style := edits.column(column).y if edits.has_column(column) else TerrainEdits.SOFT
		if style==TerrainEdits.WATER_ONLY: style = TerrainEdits.SOFT
		var runs := _stack(_next_layers(column,now,now-depth,""),material,depth)
		edits.set_column(column,Vector3i(now,style,water(column)),next)
		edits.set_layers(column,runs,next)
		changed.append(column)
	return {"ok":true,"reason":"","revision":next,"changed":changed,"flooded":0,"matter":matter,"removed_props":[],"actor":intent.actor}

func _blocked(column: Vector2i, freeing: Dictionary) -> bool:
	if not blocked.call(column): return false
	if freeing.is_empty(): return true
	var keys: Array = prop_keys.call(column)
	if keys.is_empty(): return true
	for key: Variant in keys:
		if not freeing.has(key): return true
	return false

## Matter summary of an intent over `planned` (see cost_check).
func matter_of(intent: Dictionary, planned: Dictionary, props: Array = [], water_scooped: int = 0) -> Dictionary:
	if intent.get("op","")=="swap": return _swap_matter(intent,planned)
	var material: String = str(intent.get("material",""))
	var built := {}
	var dissolved := {}
	var removed := 0
	var raised := 0
	for column: Vector2i in planned:
		var now := height(column)
		var target: int = planned[column]
		if target>now:
			raised += target-now
			if not material.is_empty(): built[material] = int(built.get(material,0))+target-now
		elif target<now:
			removed += now-target
			for id: String in _cut_materials(column,now,target):
				dissolved[id] = int(dissolved.get(id,0))+1
	for info: Dictionary in props:
		for id: String in info.get("yield",{}):
			dissolved[id] = int(dissolved.get(id,0))+int(info.yield[id])
	if water_scooped>0: dissolved["water"] = int(dissolved.get("water",0))+water_scooped
	return {"built":built,"dissolved":dissolved,"water":water_scooped,"props":props,"removed_steps":removed,"raised_steps":raised}

## Swap: `steps` of the material per column built, the old steps dissolved.
func _swap_matter(intent: Dictionary, planned: Dictionary) -> Dictionary:
	var depth := int(intent.steps)
	var dissolved := {}
	for column: Vector2i in planned:
		var now := height(column)
		for id: String in _cut_materials(column,now,now-depth): dissolved[id] = int(dissolved.get(id,0))+1
	var built := {str(intent.material):depth*planned.size()} if not planned.is_empty() else {}
	return {"built":built,"dissolved":dissolved,"water":0,"props":[],"removed_steps":0,"raised_steps":0}

## Materials of the steps a cut from `now` down to `target` removes (top
## first), plus any rift essence found in natural magic ground.
## Material of the level ending at step `step` of a column (the one a cut
## down from `step` would remove first), or "" above the ground.
func material_at(column: Vector2i, step: int) -> String:
	var now := height(column)
	if step>now: return ""
	var runs := edits.layers(column)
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
	return MaterialRegistry.natural(natural.biome(column),natural.column(column).x,step)

func _cut_materials(column: Vector2i, now: int, target: int) -> Array[String]:
	var result: Array[String] = []
	var runs := edits.layers(column)
	var index := runs.size()-2
	var left := int(runs[index+1]) if index>=0 else 0
	var step := now
	while step>target:
		if index>=0:
			result.append(MaterialRegistry.id_of(runs[index]))
			left -= 1
			if left<=0:
				index -= 2
				if index>=0: left = int(runs[index+1])
		else:
			var biome := natural.biome(column)
			result.append(MaterialRegistry.natural(biome,natural.column(column).x,step))
			# Magic ground now and then holds rift essence (A4).
			if MaterialRegistry.natural_essence(biome,column,step): result.append("essence")
		step -= 1
	return result

## Layers after bringing a column from `now` to `target` (raise: `material`).
func _next_layers(column: Vector2i, now: int, target: int, material: String) -> PackedByteArray:
	var runs := edits.layers(column).duplicate()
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
	elif target>now: runs = _stack(runs,material,target-now)
	return runs

## `runs` with `add` steps of a buildable material put on top.
static func _stack(runs: PackedByteArray, material: String, add: int) -> PackedByteArray:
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

func _apply(intent: Dictionary, planned: Dictionary, style: int, props: Array = [], water_scooped: int = 0) -> Dictionary:
	var matter := matter_of(intent,planned,props,water_scooped)
	var reason: String = "" if intent.actor==WORLD_ACTOR else cost_check.call(intent,planned,matter)
	if not reason.is_empty(): return _reject(reason)
	for column: Vector2i in planned.keys():
		if int(planned[column])==height(column): planned.erase(column)
	if planned.is_empty() and props.is_empty() and water_scooped==0: return _reject("material")
	matter = matter_of(intent,planned,props,water_scooped)
	var next := edits.revision+1
	var changed: Array[Vector2i] = []
	var material: String = str(intent.get("material",""))
	for column: Vector2i in planned:
		var top: int = planned[column]
		var surface := water(column)
		# Ground raised to or above the water line is dry.
		if surface!=TerrainEdits.NO_WATER and top>=surface: surface = TerrainEdits.NO_WATER
		var runs := _next_layers(column,height(column),top,material)
		edits.set_column(column,Vector3i(top,style,surface),next)
		edits.set_layers(column,runs,next)
		changed.append(column)
	var removed_props: Array[String] = []
	for info: Dictionary in props:
		edits.remove(info.chunk,info.key,next)
		removed_props.append(info.key)
		# The ground a dissolved prop stood on lies bare (user 2026-09-28): its
		# top step shows the biome's own material there (earth under grass),
		# stored like a built step so it saves and dissolves the same way.
		for column: Vector2i in info.get("columns",[]):
			if planned.has(column) or edits.has_column(column) or natural==null: continue
			var top := height(column)
			var bare := MaterialRegistry.natural(natural.biome(column),natural.column(column).x,top)
			edits.set_column(column,Vector3i(top,TerrainEdits.SOFT,water(column)),next)
			edits.set_layers(column,PackedByteArray([MaterialRegistry.index_of(bare),1]),next)
			changed.append(column)
	var flooded := _flood(changed,next,str(intent.actor))
	changed.append_array(flooded)
	if changed.is_empty() and removed_props.is_empty(): edits.revision = maxi(edits.revision,next)
	return {"ok":true,"reason":"","revision":next,"changed":changed,"flooded":flooded.size(),"matter":matter,"removed_props":removed_props,"actor":intent.actor}

func _schema(intent: Variant) -> String:
	if typeof(intent)!=TYPE_DICTIONARY: return "invalid"
	for key: String in KEYS:
		if not intent.has(key): return "invalid"
	for key: String in intent:
		if key not in KEYS and key not in OPTIONAL: return "invalid"
	if intent.has("shape") and intent.shape not in SHAPES: return "invalid"
	if intent.get("shape","disc")!="disc":
		var to: Variant = intent.get("to")
		if typeof(to)!=TYPE_ARRAY or (to as Array).size()!=2: return "invalid"
		for value: Variant in to:
			if typeof(value)!=TYPE_INT or absi(int(value))>1000000000: return "invalid"
	if intent.has("material") and (typeof(intent.material)!=TYPE_STRING or not MaterialRegistry.buildable(intent.material)): return "invalid"
	if intent.has("props"):
		if typeof(intent.props)!=TYPE_ARRAY or (intent.props as Array).size()>MAX_PROPS or intent.op!="set": return "invalid"
		for key: Variant in intent.props:
			if typeof(key)!=TYPE_STRING or (key as String).is_empty() or (key as String).length()>TerrainEdits.MAX_KEY: return "invalid"
	if intent.has("steps") and (typeof(intent.steps)!=TYPE_INT or int(intent.steps)<1 or int(intent.steps)>MAX_STEPS): return "invalid"
	if typeof(intent.intent_id)!=TYPE_STRING or (intent.intent_id as String).is_empty() or (intent.intent_id as String).length()>96: return "invalid"
	if typeof(intent.actor)!=TYPE_STRING or (intent.actor as String).is_empty() or (intent.actor as String).length()>64: return "invalid"
	if intent.op not in ["raise","lower","set","swap"] or not STYLES.has(intent.style): return "invalid"
	if intent.op=="swap" and (not intent.has("material") or not intent.has("steps")): return "invalid"
	if intent.op in ["set","swap"]:
		if (intent.op=="set" and intent.get("fit","") not in FITS) or typeof(intent.get("targets"))!=TYPE_ARRAY: return "invalid"
		var targets: Array = intent.targets
		if targets.is_empty() or targets.size()>MAX_AREA: return "invalid"
		for entry: Variant in targets:
			if typeof(entry)!=TYPE_ARRAY or (entry as Array).size()!=3: return "invalid"
			for value: Variant in entry:
				if typeof(value)!=TYPE_INT or absi(int(value))>1000000000: return "invalid"
	if typeof(intent.size)!=TYPE_INT or int(intent.size)<1 or int(intent.size)>MAX_SIZE: return "invalid"
	if typeof(intent.base_revision)!=TYPE_INT or int(intent.base_revision)<0: return "invalid"
	var center: Variant = intent.center
	if typeof(center)!=TYPE_ARRAY or (center as Array).size()!=2: return "invalid"
	for value: Variant in center:
		if typeof(value)!=TYPE_INT or absi(int(value))>1000000000: return "invalid"
	return ""

## True when any raised column would rise into an occupant's footprint above its feet.
func _buries(planned: Dictionary) -> bool:
	for occupant: Dictionary in occupants.call():
		var feet: Vector3 = occupant.position
		var radius := float(occupant.get("radius",0.35))
		for column: Vector2i in planned:
			var low := Vector2(column)*TerrainEdits.COLUMN_METRES
			var nearest := Vector2(clampf(feet.x,low.x,low.x+TerrainEdits.COLUMN_METRES),clampf(feet.z,low.y,low.y+TerrainEdits.COLUMN_METRES))
			if nearest.distance_to(Vector2(feet.x,feet.z))>=radius: continue
			if float(planned[column])*TerrainEdits.STEP_METRES>feet.y+OCCUPANT_CLEARANCE: return true
	return false

## Simple flooding: a changed dry column below the surface of adjacent water
## fills, together with every connected dry column below that surface
## (breadth first, at most FLOOD_CAP columns). No ongoing flow. Water the
## world's own edit lets in stops at every plot.
func _flood(changed: Array[Vector2i], at_revision: int, actor: String) -> Array[Vector2i]:
	var filled: Array[Vector2i] = []
	for start: Vector2i in changed:
		if water(start)!=TerrainEdits.NO_WATER: continue
		var surface := TerrainEdits.NO_WATER
		for step: Vector2i in NEIGHBOURS:
			var other := water(start+step)
			if other!=TerrainEdits.NO_WATER and height(start)<other: surface = maxi(surface,other)
		if surface==TerrainEdits.NO_WATER: continue
		var queue: Array[Vector2i] = [start]
		var seen := {start:true}
		while not queue.is_empty() and filled.size()<FLOOD_CAP:
			var column: Vector2i = queue.pop_front()
			if water(column)!=TerrainEdits.NO_WATER or height(column)>=surface or (actor==WORLD_ACTOR and locked.call(actor,column)): continue
			var current := edits.column(column) if edits.has_column(column) else Vector3i(height(column),TerrainEdits.WATER_ONLY,0)
			edits.set_column(column,Vector3i(current.x,current.y,surface),at_revision)
			if not changed.has(column): filled.append(column)
			for step: Vector2i in NEIGHBOURS:
				var next: Vector2i = column+step
				if not seen.has(next):
					seen[next] = true
					queue.append(next)
	return filled

static func _reject(reason: String) -> Dictionary:
	return {"ok":false,"reason":reason,"revision":-1,"changed":[],"flooded":0}
