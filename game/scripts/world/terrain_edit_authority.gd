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
## bounds (-8 m .. +32 m), props (edits under a prop are blocked) and
## occupancy (never raise ground into a player or creature). A duplicate or
## stale intent changes nothing. Accepted edits bump the world revision; dug
## columns next to lake water flood their connected dry region once.
## Energy/material costs join in A2/A3 through `cost_check`.

const KEYS := ["intent_id","actor","op","center","size","style","base_revision"]
const OPTIONAL := ["shape","to","steps","targets","fit"]
const FITS := ["fill","cut","level"]
const SHAPES := ["disc","rect","ellipse"]
const MAX_STEPS := 16
## Largest area one intent may touch (columns).
const MAX_AREA := 1024
const STYLES := {"soft":TerrainEdits.SOFT,"hard":TerrainEdits.HARD}
const MAX_SIZE := 8
const REACH_METRES := 10.0
const RATE_WINDOW_MSEC := 1000
const RATE_LIMIT := 20
const SEEN_LIMIT := 4096
const FLOOD_CAP := 1024
## Raised ground may reach at most this far above an occupant's feet.
const OCCUPANT_CLEARANCE := 0.05
const NEIGHBOURS := [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]

var edits: TerrainEdits
var natural: TerrainNaturalField
## (column: Vector2i) -> bool: a prop stands on this column.
var blocked := func(_column: Vector2i) -> bool: return false
## () -> Array of {position: Vector3 (feet), radius: float}.
var occupants := func() -> Array: return []
## (actor: String) -> Vector3 feet position, or null for an unknown actor.
var actor_position := func(_actor: String) -> Variant: return null
## (intent, planned: {column: target height}) -> String: "" when the cost is
## allowed AND charged (atomically), else a rejection reason. Called last,
## right before the edit applies; `height()` still returns the old heights.
var cost_check := func(_intent: Dictionary, _planned: Dictionary) -> String: return ""
var clock := func() -> int: return Time.get_ticks_msec()
var _seen := {}
var _seen_order: Array[String] = []
var _rate := {}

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
## (Array[Vector2i], flooded columns included), flooded (int)}.
func submit(intent: Variant) -> Dictionary:
	var reason := _schema(intent)
	if not reason.is_empty(): return _reject(reason)
	var id: String = intent.intent_id
	if _seen.has(id): return _reject("duplicate")
	_remember(id)
	var actor: String = intent.actor
	if not _within_rate(actor): return _reject("rate")
	var feet: Variant = actor_position.call(actor)
	if not feet is Vector3: return _reject("unknown_actor")
	var center := Vector2i(int(intent.center[0]),int(intent.center[1]))
	var middle := (Vector2(center)+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES
	if Vector2((feet as Vector3).x,(feet as Vector3).z).distance_to(middle)>REACH_METRES: return _reject("range")
	if intent.op=="set": return _submit_targets(intent,feet as Vector3)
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
		var target := clampi(height(column)+delta,TerrainEdits.MIN_HEIGHT,TerrainEdits.MAX_HEIGHT)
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
	for entry: Array in intent.targets:
		var column := Vector2i(int(entry[0]),int(entry[1]))
		var middle := (Vector2(column)+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES
		if Vector2(feet.x,feet.z).distance_to(middle)>REACH_METRES: return _reject("range")
		if edits.chunk_revision(TerrainEdits.chunk_of(column))>int(intent.base_revision): return _reject("stale")
		var now := height(column)
		var target := clampi(int(entry[2]),TerrainEdits.MIN_HEIGHT,TerrainEdits.MAX_HEIGHT)
		if (target>now and fit!="cut") or (target<now and fit!="fill"):
			# Columns under a solid prop are skipped (user decision 2026-09-26).
			if blocked.call(column):
				skipped_prop = true
				continue
			planned[column] = target
			if target>now: raised[column] = target
	if planned.is_empty(): return _reject("blocked_prop" if skipped_prop else "bounds")
	if _buries(raised): return _reject("occupied")
	return _apply(intent,planned,STYLES[intent.style])

func _apply(intent: Dictionary, planned: Dictionary, style: int) -> Dictionary:
	var reason: String = cost_check.call(intent,planned)
	if not reason.is_empty(): return _reject(reason)
	var next := edits.revision+1
	var changed: Array[Vector2i] = []
	for column: Vector2i in planned:
		var top: int = planned[column]
		var surface := water(column)
		# Ground raised to or above the water line is dry.
		if surface!=TerrainEdits.NO_WATER and top>=surface: surface = TerrainEdits.NO_WATER
		edits.set_column(column,Vector3i(top,style,surface),next)
		changed.append(column)
	var flooded := _flood(changed,next)
	changed.append_array(flooded)
	return {"ok":true,"reason":"","revision":next,"changed":changed,"flooded":flooded.size()}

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
	if intent.has("steps") and (typeof(intent.steps)!=TYPE_INT or int(intent.steps)<1 or int(intent.steps)>MAX_STEPS): return "invalid"
	if typeof(intent.intent_id)!=TYPE_STRING or (intent.intent_id as String).is_empty() or (intent.intent_id as String).length()>96: return "invalid"
	if typeof(intent.actor)!=TYPE_STRING or (intent.actor as String).is_empty() or (intent.actor as String).length()>64: return "invalid"
	if intent.op not in ["raise","lower","set"] or not STYLES.has(intent.style): return "invalid"
	if intent.op=="set":
		if intent.get("fit","") not in FITS or typeof(intent.get("targets"))!=TYPE_ARRAY: return "invalid"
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

func _remember(id: String) -> void:
	_seen[id] = true
	_seen_order.append(id)
	if _seen_order.size()>SEEN_LIMIT: _seen.erase(_seen_order.pop_front())

func _within_rate(actor: String) -> bool:
	var now: int = clock.call()
	var recent: Array = _rate.get(actor,[])
	while not recent.is_empty() and now-int(recent[0])>=RATE_WINDOW_MSEC: recent.pop_front()
	if recent.size()>=RATE_LIMIT:
		_rate[actor] = recent
		return false
	recent.append(now)
	_rate[actor] = recent
	return true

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
## (breadth first, at most FLOOD_CAP columns). No ongoing flow.
func _flood(changed: Array[Vector2i], at_revision: int) -> Array[Vector2i]:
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
			if water(column)!=TerrainEdits.NO_WATER or height(column)>=surface: continue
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
