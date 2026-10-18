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
## bounds (-16 m .. +48 m, TerrainEdits.MIN_HEIGHT / MAX_HEIGHT), props
## (edits under a prop are blocked) and occupancy (never raise ground into a
## player or creature). A duplicate or stale intent changes nothing. Accepted
## edits bump the world revision and move the water (A4.8: `liquids`, the
## TerrainWater computed from the terrain, solved again with every accepted
## edit; a result's `flowed` lists the columns whose water changed; the A1
## one-time flooding is gone).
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
## A4.8 tunnels: `hollows` holds the roofed hollows under the ground; the op
## "hollow" digs them and every edit that leaves less than
## TerrainHollows.ROOF of ground over one breaks through (TerrainHollowOps).
## A result's `hollowed` lists the columns whose hollows changed.
## A4.8 tunnels, package 3 (user 2026-10-10): in a cave every dissolved
## column costs and yields at most `yield_cap` steps (CAVE_YIELD_STEPS, 2 m;
## 0 = the real volume, the overworld), for Dissolve and Graben alike.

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
## Raised ground may reach at most this far above an occupant's feet.
const OCCUPANT_CLEARANCE := 0.05
const NEIGHBOURS := [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]
const WORLD_ACTOR := "world"
## Steps a dissolved column of a cave costs and yields at most (2 m).
const CAVE_YIELD_STEPS := 8

var edits: TerrainEdits
## Steps one column of an intent costs and yields at most; 0: no cap.
var yield_cap := 0
## The tunnels; the water model walks them too (TerrainWater.hollows).
var hollows := TerrainHollows.new():
	set(value):
		hollows = value
		if liquids!=null: liquids.hollows = value
var natural: TerrainNaturalField
## The water model of this world (TerrainWater), or null (tests of the
## terrain alone); it is handed this authority's hollows.
var liquids: TerrainWater:
	set(value):
		liquids = value
		if value!=null: value.hollows = hollows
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

## The world revision of a chunk's last change, ground or hollows.
func chunk_revision(chunk: Vector2i) -> int:
	return maxi(edits.chunk_revision(chunk),hollows.chunk_revision(chunk))

## Current height (0.25 m steps) of a column, edits included.
func height(column: Vector2i) -> int:
	return height_of(edits,natural,column)

static func height_of(source_edits: TerrainEdits, source_natural: TerrainNaturalField, column: Vector2i) -> int:
	return source_edits.column(column).x if source_edits.has_column(column) else source_natural.column(column).x

## The water moved by a change of `columns` (terrain edits, solid pieces):
## the columns whose water changed (TerrainWater.update), for the re-mesh.
func flow(columns: Array) -> Array[Vector2i]:
	var none: Array[Vector2i] = []
	return liquids.update(columns) if liquids!=null else none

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
## (Array[Vector2i]), flowed (Array[Vector2i]: columns whose water changed)}
## and, when accepted, the matter summary, the removed props and the actor.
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
	if intent.op==TerrainHollowOps.OP: return TerrainHollowOps.submit(self,intent,feet as Vector3)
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
		if chunk_revision(TerrainEdits.chunk_of(column))>int(intent.base_revision): return _reject("stale")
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
	var free: Variant = free_props(intent.get("props",[]),str(intent.actor),feet,int(intent.base_revision))
	if free is String: return _reject(free)
	var props: Array = free
	var freeing := {}
	for info: Dictionary in props: freeing[info.key] = true
	var water_scooped := 0
	var skipped_protected := false
	for entry: Array in intent.targets:
		var column := Vector2i(int(entry[0]),int(entry[1]))
		var middle := (Vector2(column)+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES
		if Vector2(feet.x,feet.z).distance_to(middle)>REACH_METRES: return _reject("range")
		if chunk_revision(TerrainEdits.chunk_of(column))>int(intent.base_revision): return _reject("stale")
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
		if chunk_revision(TerrainEdits.chunk_of(column))>int(intent.base_revision): return _reject("stale")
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
		var runs := _stack(_next_layers(column,now,now-depth,""),material,depth)
		edits.set_column(column,Vector3i(now,style,water(column)),next)
		edits.set_layers(column,runs,next)
		changed.append(column)
	return {"ok":true,"reason":"","revision":next,"changed":changed,"hollowed":[],"flowed":[],"matter":matter,"removed_props":[],"actor":intent.actor}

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
			for id: String in capped(_cut_materials(column,now,target)):
				dissolved[id] = int(dissolved.get(id,0))+1
				if id!="essence": removed += 1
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

## Hollow air yields nothing; only the levels at or below `below` count.
## The levels above `below` are passed over in one go (with the layer runs
## they lie in), and the column's hollows, biome and natural height are read
## once: a 1024-column hollow walked every level of every column down from
## the top before (2026-10-16, the bulk of its click frame).
func _cut_materials(column: Vector2i, now: int, target: int, below: int = TerrainEdits.MAX_HEIGHT) -> Array[String]:
	var result: Array[String] = []
	var runs := edits.layers(column)
	var index := runs.size()-2
	var left := int(runs[index+1]) if index>=0 else 0
	var step := now
	var at := [index,left]
	if below<now:
		step -= _pass_runs(runs,at,now-maxi(below,target))
	index = int(at[0])
	left = int(at[1])
	var held := hollows.spans(column)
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
				biome = natural.biome(column)
				base = natural.column(column).x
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

## One column's dissolved materials (top first) cut to `yield_cap` steps:
## the essence a kept step holds stays, nothing beyond the cap counts.
func capped(gone: Array[String]) -> Array[String]:
	if yield_cap<=0: return gone
	var result: Array[String] = []
	var steps := 0
	for id: String in gone:
		if id!="essence":
			if steps>=yield_cap: break
			steps += 1
		result.append(id)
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
	var opened := TerrainHollowOps.settle(self,planned)
	var matter := matter_of(intent,planned,props,water_scooped)
	var reason: String = "" if intent.actor==WORLD_ACTOR else cost_check.call(intent,planned,matter)
	if not reason.is_empty(): return _reject(reason)
	for column: Vector2i in planned.keys():
		if int(planned[column])==height(column): planned.erase(column)
	if planned.is_empty() and props.is_empty() and water_scooped==0: return _reject("material")
	matter = matter_of(intent,planned,props,water_scooped)
	var next := edits.revision+1
	var changed: Array[Vector2i] = []
	var hollowed: Array[Vector2i] = []
	var material: String = str(intent.get("material",""))
	for column: Vector2i in planned:
		var top: int = planned[column]
		var surface := water(column)
		# Ground raised to or above the water line is dry.
		if surface!=TerrainEdits.NO_WATER and top>=surface: surface = TerrainEdits.NO_WATER
		var runs := _next_layers(column,height(column),top,material)
		# A break-through is an open cut: a hard edit (TerrainHollowOps).
		edits.set_column(column,Vector3i(top,TerrainEdits.HARD if opened.has(column) else style,surface),next)
		edits.set_layers(column,runs,next)
		changed.append(column)
		if opened.has(column):
			hollows.set_spans(column,opened[column],next)
			hollowed.append(column)
	var removed_props := drop_props(props,planned,next,changed)
	if changed.is_empty() and removed_props.is_empty(): edits.revision = maxi(edits.revision,next)
	TerrainHollowOps.square(self,str(intent.actor),changed,hollowed,next)
	return {"ok":true,"reason":"","revision":next,"changed":changed,"hollowed":hollowed,"flowed":flow(changed),"matter":matter,"removed_props":removed_props,"actor":intent.actor}

## Something of the world gone for good without an edit (a cave's warden
## slain, user 2026-10-16): `key` joins `chunk`'s removed set, saved with
## the edits. It keeps the chunk's revision (no edit in flight turns stale)
## and stays out of any open undo step (nothing undoes a death).
func retire(chunk: Vector2i, key: String) -> bool:
	if key.is_empty() or key.length()>TerrainEdits.MAX_KEY or key.to_utf8_buffer().size()!=key.length(): return false
	if edits.is_removed(chunk,key): return true
	var open: Variant = edits.journal
	edits.journal = null
	edits.remove(chunk,key,edits.chunk_revision(chunk))
	edits.journal = open
	return true

## Removes the dissolved `props` at revision `next` and returns their keys.
## The ground a dissolved prop stood on lies bare (user 2026-09-28): its top
## step shows the biome's own material there (earth under grass), stored like
## a built step so it saves and dissolves the same way; those columns join
## `changed`.
func drop_props(props: Array, planned: Dictionary, next: int, changed: Array[Vector2i]) -> Array[String]:
	var removed_props: Array[String] = []
	for info: Dictionary in props:
		edits.remove(info.chunk,info.key,next)
		removed_props.append(info.key)
		for column: Vector2i in info.get("columns",[]):
			if planned.has(column) or edits.has_column(column) or natural==null: continue
			var top := height(column)
			var bare := MaterialRegistry.natural(natural.biome(column),natural.column(column).x,top)
			edits.set_column(column,Vector3i(top,TerrainEdits.SOFT,water(column)),next)
			edits.set_layers(column,PackedByteArray([MaterialRegistry.index_of(bare),1]),next)
			changed.append(column)
	return removed_props

## The props of `keys` an intent of `actor` with feet at `feet` may dissolve
## (in reach, fresh, not on a column protected from the actor), each once:
## [prop_info, ...], or a rejection reason ("range", "stale") as a String.
func free_props(keys: Array, actor: String, feet: Vector3, base_revision: int) -> Variant:
	var props := []
	var freeing := {}
	for key: Variant in keys:
		var info: Dictionary = prop_info.call(str(key))
		if info.is_empty() or freeing.has(info.key): continue
		var at: Vector3 = info.position
		if Vector2(feet.x,feet.z).distance_to(Vector2(at.x,at.z))>REACH_METRES: return "range"
		if chunk_revision(info.chunk)>base_revision: return "stale"
		if (info.columns as Array).any(func(column: Vector2i) -> bool: return locked.call(actor,column)): continue
		freeing[info.key] = true
		props.append(info)
	return props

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
		if typeof(intent.props)!=TYPE_ARRAY or (intent.props as Array).size()>MAX_PROPS or intent.op not in ["set",TerrainHollowOps.OP]: return "invalid"
		for key: Variant in intent.props:
			if typeof(key)!=TYPE_STRING or (key as String).is_empty() or (key as String).length()>TerrainEdits.MAX_KEY: return "invalid"
	if intent.has("steps") and (typeof(intent.steps)!=TYPE_INT or int(intent.steps)<1 or int(intent.steps)>MAX_STEPS): return "invalid"
	if typeof(intent.intent_id)!=TYPE_STRING or (intent.intent_id as String).is_empty() or (intent.intent_id as String).length()>96: return "invalid"
	if typeof(intent.actor)!=TYPE_STRING or (intent.actor as String).is_empty() or (intent.actor as String).length()>64: return "invalid"
	if intent.op not in ["raise","lower","set","swap",TerrainHollowOps.OP] or not STYLES.has(intent.style): return "invalid"
	if intent.op==TerrainHollowOps.OP:
		for key: String in OPTIONAL:
			if key not in ["targets","props"] and intent.has(key): return "invalid"
	if intent.op=="swap" and (not intent.has("material") or not intent.has("steps")): return "invalid"
	if intent.op in ["set","swap",TerrainHollowOps.OP]:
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

static func _reject(reason: String) -> Dictionary:
	return {"ok":false,"reason":reason,"revision":-1,"changed":[],"hollowed":[],"flowed":[]}
