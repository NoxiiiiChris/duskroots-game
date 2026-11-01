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
## Energy/material costs join in A2/A3 through `cost_check`. (The A4.5 QOL
## material swap left with the build rework, A4.8 part 8.)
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
## A4.8 part 8: the op "break" takes one band [x, z, low, high] per column
## (the rift tool's right click; TerrainHollowOps), and a cut asks the locks
## by interval: plot protection (`guards`) and a solid piece standing on the
## top it lowers (`bears`), so the ground over a tunnel that holds a chest
## may be cut.
## A result's `hollowed` lists the columns whose hollows changed, `opened`
## those whose ground broke into a hollow below it (a tunnel's roof gone, the
## ground caving in: WorldSounds; absent from a refusal and an undo).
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
## this actor (a foreign plot, ground under a solid piece at any height);
## skipped in raising and levelling strokes, refused for brushes (a cut asks
## `guards` and `bears` instead, A4.8 part 8). (column, from) -> int: the
## highest height ground may rise to (the lowest structure above).
var locked := func(_actor: String, _column: Vector2i) -> bool: return false
## (actor, column) -> bool: plot protection alone, without the ground under a
## solid piece (A4.8 part 8, build-rework.md §2.5): a hollow that leaves the
## ground over it intact asks only this (`guards`), so a niche may pass under
## a house. Unset (a world that never wires it) `guards` asks `locked`, as
## every hollow did before; an empty Callable, so the authority holds no
## lambda of its own that would keep it alive.
var guarded := Callable()
## (column, top) -> bool: a solid piece stands on step `top` of the column
## (StructureAuthority.terrain_bears): a hollow never takes that floor, be it
## the land's top at a break-through or a tunnel's floor (A4.8 part 8). Unset,
## a hollow that takes a floor asks `locked`, as before.
var bears := Callable()
var ceiling := func(_column: Vector2i, _from: int) -> int: return TerrainEdits.MAX_HEIGHT
var gate := IntentGate.new()
## Who holds the water back (`hold_flow`: a gesture's owner -> true), and
## the columns held parts touched meanwhile.
var _flow_holders := {}
var _held_flow := {}

static func create(source_edits: TerrainEdits, source_natural: TerrainNaturalField) -> TerrainEditAuthority:
	if source_edits==null or source_natural==null: return null
	var authority := TerrainEditAuthority.new()
	authority.edits = source_edits
	authority.natural = source_natural
	return authority

func revision() -> int:
	return edits.revision

## True when plot protection keeps `actor` off `column` for an edit that
## leaves the ground over it intact (`guarded`, else `locked`).
func guards(actor: String, column: Vector2i) -> bool:
	return bool(guarded.call(actor,column)) if guarded.is_valid() else bool(locked.call(actor,column))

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
	if not _flow_holders.is_empty():
		for column: Vector2i in columns: _held_flow[column] = true
		return none
	return liquids.update(columns) if liquids!=null else none

## Holds the water back for the parts of one gesture of `owner` (a held
## right click breaking cell after cell, A4.8 part 8 package 8; Codex
## 2026-10-18, 15 and 2026-10-27): each part's columns are kept, none moves
## the water, so no part decides on water another part let in. Holds of
## several owners stack; only the owner ends its own (`release_flow`).
func hold_flow(owner: String) -> void:
	_flow_holders[owner] = true

## Ends `owner`'s hold; once no hold is left the water is solved once over
## every column the held parts touched. The columns whose water changed
## (none while another owner holds it).
func release_flow(owner: String) -> Array[Vector2i]:
	var none: Array[Vector2i] = []
	if not _flow_holders.erase(owner) or not _flow_holders.is_empty(): return none
	var columns: Array = _held_flow.keys()
	_held_flow.clear()
	return flow(columns)

## True while some gesture holds the water back.
func flow_held() -> bool:
	return not _flow_holders.is_empty()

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

## What `intent` would do, read only (the rift tool's preview, A4.8 part 8
## package 8): the refusals of `submit` up to its cost hook, without the
## intent gate (its rate and replay state belong to the submissions): {reason}
## and, for a hollow or break intent, its plan (TerrainHollowOps.plan).
func check(intent: Variant) -> Dictionary:
	var reason := _schema(intent)
	if not reason.is_empty(): return {"reason":reason}
	if str(intent.actor)==WORLD_ACTOR: return {"reason":"unknown_actor"}
	var feet: Variant = _feet(intent)
	if feet is String: return {"reason":feet}
	if intent.op in [TerrainHollowOps.OP,TerrainHollowOps.BREAK]: return TerrainHollowOps.plan(self,intent,feet as Vector3)
	if intent.op==TerrainScoop.OP: return TerrainScoop.plan(self,intent,feet as Vector3)
	return {"reason":""}

## The feet an intent is judged from (the world's at its centre), or the
## refusal: an unknown actor, a centre out of reach.
func _feet(intent: Dictionary) -> Variant:
	var center := Vector2i(int(intent.center[0]),int(intent.center[1]))
	var middle := (Vector2(center)+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES
	var feet: Variant = Vector3(middle.x,0.0,middle.y) if intent.actor==WORLD_ACTOR else actor_position.call(intent.actor)
	if not feet is Vector3: return "unknown_actor"
	if Vector2((feet as Vector3).x,(feet as Vector3).z).distance_to(middle)>REACH_METRES: return "range"
	return feet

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
	var feet: Variant = _feet(intent)
	if feet is String: return _reject(feet)
	var center := Vector2i(int(intent.center[0]),int(intent.center[1]))
	if intent.op=="set": return _submit_targets(intent,feet as Vector3)
	if intent.op in [TerrainHollowOps.OP,TerrainHollowOps.BREAK]: return TerrainHollowOps.submit(self,intent,feet as Vector3)
	if intent.op==TerrainScoop.OP: return TerrainScoop.submit(self,intent,feet as Vector3)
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
		var now := height(column)
		var target := clampi(int(entry[2]),TerrainEdits.MIN_HEIGHT,mini(TerrainEdits.MAX_HEIGHT,int(ceiling.call(column,now))))
		if _locks(intent,column,now,target):
			skipped_protected = true
			continue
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

## True when a "set" target column stays as it is for `intent`'s actor: a cut
## from `now` to `target` asks the locks by interval (plot protection, and no
## floor a solid piece stands on may go: the top it lowers, a hollow's floor
## its break-through takes; A4.8 part 8), raising and levelling the whole
## column's lock (`locked`). Unwired `bears` (no structures) falls back to
## `locked`.
func _locks(intent: Dictionary, column: Vector2i, now: int, target: int) -> bool:
	if str(intent.get("fit",""))!="cut" or not bears.is_valid(): return bool(locked.call(intent.actor,column))
	if guards(intent.actor,column): return true
	if target>=now: return false
	var before := hollows.spans(column)
	var after: Array = TerrainHollows.settled(before,target)
	return TerrainHollowOps.takes_floor(self,str(intent.actor),column,before,now,after[1],int(after[0]))

func _blocked(column: Vector2i, freeing: Dictionary) -> bool:
	if not blocked.call(column): return false
	if freeing.is_empty(): return true
	var keys: Array = prop_keys.call(column)
	if keys.is_empty(): return true
	for key: Variant in keys:
		if not freeing.has(key): return true
	return false

## Matter summary of an intent over `planned` (see cost_check; TerrainMatter).
func matter_of(intent: Dictionary, planned: Dictionary, props: Array = [], water_scooped: int = 0) -> Dictionary:
	return TerrainMatter.matter_of(self,intent,planned,props,water_scooped)

## Material of the level ending at step `step` of a column, or "" above the
## ground (TerrainMatter).
func material_at(column: Vector2i, step: int) -> String:
	return TerrainMatter.material_at(self,column,step)

## One column's dissolved materials cut to `yield_cap` steps (TerrainMatter).
func capped(gone: Array[String]) -> Array[String]:
	return TerrainMatter.capped(self,gone)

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
		var runs := TerrainMatter.next_layers(self,column,height(column),top,material)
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
	return {"ok":true,"reason":"","revision":next,"changed":changed,"hollowed":hollowed,"opened":hollowed,"flowed":flow(changed),"matter":matter,"removed_props":removed_props,"actor":intent.actor}

## Something of the world marked for good without an edit (a cave's warden
## slain under the old rule, user 2026-10-16; since the boss rooms the mark
## that such a warden was read, CaveResidents.READ_KEY): `key` joins
## `chunk`'s removed set, saved with the edits. It keeps the chunk's revision
## (no edit in flight turns stale) and stays out of any open undo step.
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
		if typeof(intent.props)!=TYPE_ARRAY or (intent.props as Array).size()>MAX_PROPS or intent.op not in ["set",TerrainHollowOps.OP,TerrainHollowOps.BREAK]: return "invalid"
		for key: Variant in intent.props:
			if typeof(key)!=TYPE_STRING or (key as String).is_empty() or (key as String).length()>TerrainEdits.MAX_KEY: return "invalid"
	if intent.has("steps") and (typeof(intent.steps)!=TYPE_INT or int(intent.steps)<1 or int(intent.steps)>MAX_STEPS): return "invalid"
	if typeof(intent.intent_id)!=TYPE_STRING or (intent.intent_id as String).is_empty() or (intent.intent_id as String).length()>96: return "invalid"
	if typeof(intent.actor)!=TYPE_STRING or (intent.actor as String).is_empty() or (intent.actor as String).length()>64: return "invalid"
	if intent.op not in ["raise","lower","set",TerrainHollowOps.OP,TerrainHollowOps.BREAK,TerrainScoop.OP] or not STYLES.has(intent.style): return "invalid"
	if intent.op in [TerrainHollowOps.OP,TerrainHollowOps.BREAK,TerrainScoop.OP]:
		for key: String in OPTIONAL:
			if key not in ["targets","props"] and intent.has(key): return "invalid"
	# A scoop names one column and the step the aim met: [[x, z, level]].
	if intent.op==TerrainScoop.OP and (typeof(intent.get("targets"))!=TYPE_ARRAY or (intent.targets as Array).size()!=1): return "invalid"
	if intent.op in ["set",TerrainHollowOps.OP,TerrainHollowOps.BREAK,TerrainScoop.OP]:
		if (intent.op=="set" and intent.get("fit","") not in FITS) or typeof(intent.get("targets"))!=TYPE_ARRAY: return "invalid"
		var targets: Array = intent.targets
		if targets.is_empty() or targets.size()>MAX_AREA: return "invalid"
		for entry: Variant in targets:
			if typeof(entry)!=TYPE_ARRAY: return "invalid"
			# A hollow may name its ceiling (A4.8 part 8, a niche): [x, z, floor,
			# ceiling]; a break always names its band [x, z, low, high].
			var size := (entry as Array).size()
			if intent.op==TerrainHollowOps.BREAK and size!=4: return "invalid"
			if size!=3 and not (size==4 and intent.op in [TerrainHollowOps.OP,TerrainHollowOps.BREAK]): return "invalid"
			for value: Variant in entry:
				if typeof(value)!=TYPE_INT or absi(int(value))>1000000000: return "invalid"
			if size==4 and (int(entry[3])<=int(entry[2]) or int(entry[3])-int(entry[2])>TerrainHollows.HEIGHT): return "invalid"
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
