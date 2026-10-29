class_name WorldUndo
extends RefCounted
## A4.5 undo / redo (alpha-plan §15, user decisions 2026-09-28): the last
## DEPTH steps of every actor, for this session only (never saved). A step is
## one tool action: a stroke with its terrain, plate and cut parts, a
## placement or a removal. begin() starts the undo journals of TerrainEdits
## and StructureLayer; end() keeps what the action changed (columns, plates,
## pieces before and after, dissolved props) together with the actor's
## matter and rift energy change. "undo" and "redo" intents move the newest
## step back or forward in one go, never partly: refused ("changed") when
## anything in it no longer looks the way the step left it or something built
## since would clash with it, "protected" on a foreign plot, "occupied" when
## it would bury someone, "material" / "energy" when what is to be given back
## or spent again is missing. Material and energy come back exactly; learned
## materials, shapes, pieces and XP stay. A step that took a world find (rift
## remnant, shape splinter) is final ("find").
## Pure data (headless). In co-op (A5) the intents of one client stroke carry
## a step id instead of the local begin/end around them.

const DEPTH := 20
const KEYS := ["intent_id","actor","op"]
const OPS := ["undo","redo"]
## Keys of dissolvable world finds (WorldRemnants).
const FINDS := ["rift:","splinter:"]

var builds: StructureAuthority
var gate := IntentGate.new()
## (actor) -> {material: amount} the actor holds.
var matter_of := func(_actor: String) -> Dictionary: return {}
## (actor) -> float rift energy.
var energy_of := func(_actor: String) -> float: return 0.0
## (actor, matter {id: +gain / -cost}, energy: +refund / -spend) -> String:
## settles both all or nothing; "" or "material" / "energy".
var settle := func(_actor: String, _matter: Dictionary, _energy: float) -> String: return ""
## actor -> Array of steps, oldest first.
var _undo := {}
var _redo := {}
## The step being recorded: {actor, matter, energy}.
var _open := {}

static func create(source: StructureAuthority) -> WorldUndo:
	if source==null: return null
	var undo := WorldUndo.new()
	undo.builds = source
	return undo

func can_undo(actor: String) -> bool:
	return not (_undo.get(actor,[]) as Array).is_empty()

func can_redo(actor: String) -> bool:
	return not (_redo.get(actor,[]) as Array).is_empty()

## Forgets every step ("load last save", a new session).
func clear() -> void:
	_undo.clear()
	_redo.clear()

# --- Recording ----------------------------------------------------------------

## Starts recording one action of `actor` (synchronous: end() follows before
## anything else changes the world). `gesture` names a gesture of several
## actions over many frames (a held right click breaking cell after cell,
## A4.8 part 8 package 8; Codex 2026-10-27): each action is recorded alone,
## with its own matter and energy change, and joins the actor's newest step
## when that step is of the same gesture, so the gesture undoes as one.
func begin(actor: String, gesture: String = "") -> void:
	builds.terrain.edits.journal = {"columns":{},"props":[]}
	builds.terrain.hollows.journal = {"columns":{}}
	builds.layer.journal = {"plates":{},"pieces":{}}
	_open = {"actor":actor,"gesture":gesture,"matter":(matter_of.call(actor) as Dictionary).duplicate(),"energy":float(energy_of.call(actor))}

## Stops recording; keeps the step when the world changed (a new step
## clears the actor's redo steps). True when a step was kept.
func end() -> bool:
	var edits := builds.terrain.edits
	var layer := builds.layer
	var columns: Dictionary = edits.journal.columns if edits.journal is Dictionary else {}
	var props: Array = edits.journal.props if edits.journal is Dictionary else []
	var plates: Dictionary = layer.journal.plates if layer.journal is Dictionary else {}
	var pieces: Dictionary = layer.journal.pieces if layer.journal is Dictionary else {}
	var hollows := builds.terrain.hollows
	var hollowed: Dictionary = hollows.journal.columns if hollows.journal is Dictionary else {}
	hollows.journal = null
	edits.journal = null
	layer.journal = null
	if _open.is_empty(): return false
	var actor: String = _open.actor
	var step := {"columns":{},"hollows":{},"plates":{},"pieces":{},"props":props.duplicate(),"final":false}
	for column: Vector2i in hollowed:
		var after := hollows.snapshot(column)
		if after!=hollowed[column]: step.hollows[column] = [hollowed[column],after]
	for column: Vector2i in columns:
		var after := edits.snapshot(column)
		if after!=columns[column]: step.columns[column] = [columns[column],after]
	for key: Vector3i in plates:
		var after: Variant = layer.plates_in(StructureLayer.chunk_of(Vector2i(key.x,key.z))).get(key)
		if not _same(plates[key],after): step.plates[key] = [plates[key],after]
	for id: String in pieces:
		var after := layer.piece(id).duplicate(true)
		if pieces[id]!=after: step.pieces[id] = [pieces[id],after]
	for entry: Array in props:
		for prefix: String in FINDS:
			if str(entry[1]).begins_with(prefix): step.final = true
	step["matter"] = _change(_open.matter,matter_of.call(actor))
	step["energy"] = maxf(0.0,float(_open.energy)-float(energy_of.call(actor)))
	step["gesture"] = str(_open.gesture)
	_open = {}
	if (step.columns as Dictionary).is_empty() and (step.hollows as Dictionary).is_empty() and (step.plates as Dictionary).is_empty() \
			and (step.pieces as Dictionary).is_empty() and props.is_empty(): return false
	var stack: Array = _undo.get(actor,[])
	if not str(step.gesture).is_empty() and not stack.is_empty() and str((stack[-1] as Dictionary).get("gesture",""))==step.gesture and _joins(stack[-1],step):
		_merge(stack[-1],step)
		return true
	stack.append(step)
	if stack.size()>DEPTH: stack.pop_front()
	_undo[actor] = stack
	_redo[actor] = []
	return true

## True when `step` follows on from `into` seamlessly: everything both touch
## stands now as `into` left it. Where another actor changed it between them
## (Codex 2026-10-27) the step stays its own, so undoing the gesture never
## takes that change back with it.
static func _joins(into: Dictionary, step: Dictionary) -> bool:
	for part: String in ["columns","hollows","plates","pieces"]:
		var older: Dictionary = into[part]
		var newer: Dictionary = step[part]
		for key: Variant in newer:
			if not older.has(key): continue
			var left: Variant = (older[key] as Array)[1]
			var found: Variant = (newer[key] as Array)[0]
			if not (_same(left,found) if part=="plates" else left==found): return false
	return true

## Joins `step` into `into`, the older step of the same gesture: each
## column, span, plate and piece keeps its first state before and takes the
## last after, the props and the changes of matter and energy add up.
static func _merge(into: Dictionary, step: Dictionary) -> void:
	for part: String in ["columns","hollows","plates","pieces"]:
		var older: Dictionary = into[part]
		var newer: Dictionary = step[part]
		for key: Variant in newer:
			older[key] = [(older[key] as Array)[0],(newer[key] as Array)[1]] if older.has(key) else newer[key]
	(into.props as Array).append_array(step.props)
	into.final = bool(into.final) or bool(step.final)
	var matter: Dictionary = into.matter
	for id: String in step.matter:
		var total := int(matter.get(id,0))+int(step.matter[id])
		if total==0: matter.erase(id)
		else: matter[id] = total
	into.energy = float(into.energy)+float(step.energy)

static func _change(before: Dictionary, after: Dictionary) -> Dictionary:
	var result := {}
	for id: String in before.keys()+after.keys():
		var delta := int(after.get(id,0))-int(before.get(id,0))
		if delta!=0: result[id] = delta
	return result

# --- Intents ----------------------------------------------------------------------

## Validates and applies an {intent_id, actor, op: "undo" / "redo"} intent.
## {ok, reason, revision, op, changed: Array[Vector2i] terrain columns,
##  hollowed: Array[Vector2i] columns whose hollows changed,
##  flowed: Array[Vector2i] columns whose water changed,
##  chunks: Array[Vector2i] structure chunks, regrow: [[chunk, key]] props
##  back in the world, removed_props: [key] props gone again}
func submit(intent: Variant) -> Dictionary:
	var reason := _schema(intent)
	if not reason.is_empty(): return reject(reason)
	var actor: String = intent.actor
	reason = gate.check(str(intent.intent_id),actor)
	if not reason.is_empty(): return reject(reason)
	var back: bool = intent.op=="undo"
	var stack: Array = (_undo if back else _redo).get(actor,[])
	if stack.is_empty(): return reject("nothing")
	var step: Dictionary = stack[-1]
	if back and bool(step.final): return reject("find")
	reason = _check(actor,step,back)
	if not reason.is_empty(): return reject(reason)
	var sign := -1 if back else 1
	var matter := {}
	for id: String in step.matter: matter[id] = int(step.matter[id])*sign
	reason = settle.call(actor,matter,float(step.energy)*-sign)
	if not reason.is_empty(): return reject(reason)
	var result := _apply(step,back)
	stack.pop_back()
	var other: Dictionary = _redo if back else _undo
	var moved: Array = other.get(actor,[])
	moved.append(step)
	other[actor] = moved
	result["op"] = intent.op
	return result

## "" when the world still shows the step's other side and taking it back
## (or forward) clashes with nothing built since.
func _check(actor: String, step: Dictionary, back: bool) -> String:
	var from := 1 if back else 0
	var to := 1-from
	var edits := builds.terrain.edits
	var layer := builds.layer
	for column: Vector2i in step.columns:
		if edits.snapshot(column)!=step.columns[column][from]: return "changed"
	for column: Vector2i in step.hollows:
		if builds.terrain.hollows.snapshot(column)!=step.hollows[column][from]: return "changed"
	for key: Vector3i in step.plates:
		if not _same(layer.plates_in(StructureLayer.chunk_of(Vector2i(key.x,key.z))).get(key),step.plates[key][from]): return "changed"
	for id: String in step.pieces:
		if not _same_piece(layer.piece(id),step.pieces[id][from]): return "changed"
	# The ground as the step leaves it (A4.8 part 8, build-rework.md §2.6): its
	# runs with the hollows cut out, against the ground as it is now.
	var view := _prospect(step,to)
	var grounds := {}
	for column: Vector2i in step.columns: grounds[column] = true
	for column: Vector2i in step.hollows: grounds[column] = true
	for column: Vector2i in grounds:
		if not builds.may_build(actor,column): return "protected"
		# Every hollow of that state keeps its roof (A4.8 tunnels).
		if not TerrainHollows.valid(view.spans(column),view.height(column)): return "changed"
		var now := builds.space.ground_runs(column)
		var then := view.ground_runs(column)
		# Ground that comes (back) may enclose nothing built since and nobody;
		# ground that goes may leave nothing built since without its floor.
		for part: Vector2i in BuildSpace.minus(then,now):
			if _clashes(step,column,part.x,part.y): return "changed"
			if builds.buries([column],part.x,part.y): return "occupied"
		for part: Vector2i in BuildSpace.minus(now,then):
			if _rests_on(step,column,part.y): return "changed"
	for key: Vector3i in step.plates:
		var column := Vector2i(key.x,key.z)
		if not builds.may_build(actor,column): return "protected"
		var was: Variant = step.plates[key][from]
		var goal: Variant = step.plates[key][to]
		var had := was is Vector4i
		var gets := goal is Vector4i
		if had and (not gets or (goal as Vector4i).y<(was as Vector4i).y) and _rests_on(step,column,key.y+(was as Vector4i).y): return "changed"
		if not gets: continue
		var top := key.y+(goal as Vector4i).y
		if view.in_ground(column,key.y,top) or _clashes(step,column,key.y,top): return "changed"
		if builds.buries([column],key.y,top): return "occupied"
	for id: String in step.pieces:
		var goal: Dictionary = step.pieces[id][to]
		if goal.is_empty(): continue
		for column: Vector2i in StructureLayer.piece_footprint(goal):
			if not builds.may_build(actor,column): return "protected"
			var span := StructureLayer.piece_span(goal,column)
			# The whole piece, not only its foot, lies in air (Codex 2026-10-18).
			if view.in_ground(column,span.x,maxi(span.y,span.x+1)): return "changed"
			if StructureLayer.KINDS[goal.kind].solid and _clashes(step,column,span.x,span.y): return "changed"
	return ""

## Terrain height of a column in a recorded state (natural when unedited).
func _height(column: Vector2i, record: Array) -> int:
	return (record[1] as Vector3i).x if bool(record[0]) else builds.terrain.natural.column(column).x

## The world as the step leaves it on side `to` (A4.8 part 8): the step's
## heights, hollows, plates and pieces over the world as it is.
func _prospect(step: Dictionary, to: int) -> BuildSpace:
	var view := builds.space.prospect()
	for column: Vector2i in step.columns: view.override_height(column,_height(column,step.columns[column][to]))
	for column: Vector2i in step.hollows: view.override_spans(column,step.hollows[column][to])
	for key: Vector3i in step.plates: view.override_plate(Vector2i(key.x,key.z),key.y,step.plates[key][to])
	for id: String in step.pieces: view.override_piece(id,step.pieces[id][to])
	return view

## True when a plate or solid piece outside the step fills steps [low, high).
func _clashes(step: Dictionary, column: Vector2i, low: int, high: int) -> bool:
	var layer := builds.layer
	for bottom: int in layer.plate_levels(column):
		if step.plates.has(Vector3i(column.x,bottom,column.y)): continue
		if low<bottom+layer.plate(column,bottom).y and high>bottom: return true
	for other: Dictionary in layer.pieces_at(column):
		if step.pieces.has(other.id) or not StructureLayer.KINDS[other.kind].solid: continue
		var span := StructureLayer.piece_span(other,column)
		if low<span.y and high>span.x: return true
	return false

## True when a plate or piece outside the step stands on step `top` of a column.
func _rests_on(step: Dictionary, column: Vector2i, top: int) -> bool:
	var layer := builds.layer
	if layer.has_plate(column,top) and not step.plates.has(Vector3i(column.x,top,column.y)): return true
	for other: Dictionary in layer.pieces_at(column):
		if not step.pieces.has(other.id) and int(other.level)==top: return true
	return false

func _apply(step: Dictionary, back: bool) -> Dictionary:
	var to := 0 if back else 1
	var edits := builds.terrain.edits
	var layer := builds.layer
	var next := builds.revision()+1
	var changed: Array[Vector2i] = []
	for column: Vector2i in step.columns:
		edits.restore(column,step.columns[column][to],next)
		changed.append(column)
	var hollowed: Array[Vector2i] = []
	for column: Vector2i in step.hollows:
		builds.terrain.hollows.set_spans(column,step.hollows[column][to],next)
		hollowed.append(column)
	var chunks := {}
	# Columns whose ground, hollows or solid pieces changed: the water
	# follows (it walks the hollows too, A4.8 underground water).
	var ground: Array = changed+hollowed
	for key: Vector3i in step.plates:
		var column := Vector2i(key.x,key.z)
		var goal: Variant = step.plates[key][to]
		if goal is Vector4i: layer.put_plate(column,key.y,goal,next)
		else: layer.remove_plate(column,key.y,next)
		chunks[StructureLayer.chunk_of(column)] = true
		ground.append(column)
	for id: String in step.pieces:
		var goal: Dictionary = step.pieces[id][to]
		var now := layer.remove_piece(id,next)
		if not now.is_empty():
			chunks[StructureLayer.chunk_of(now.column)] = true
			ground.append_array(StructureLayer.piece_footprint(now))
		if goal.is_empty(): continue
		layer.put_piece(goal.duplicate(true),next)
		chunks[StructureLayer.chunk_of(goal.column)] = true
		ground.append_array(StructureLayer.piece_footprint(goal))
	var regrow := []
	var gone: Array[String] = []
	for entry: Array in step.props:
		if back:
			edits.unremove(entry[0],entry[1],next)
			regrow.append(entry)
		else:
			edits.remove(entry[0],entry[1],next)
			gone.append(entry[1])
	edits.revision = maxi(edits.revision,next)
	return {"ok":true,"reason":"","revision":next,"changed":changed,"hollowed":hollowed,"flowed":builds.terrain.flow(ground),"chunks":chunks.keys(),"regrow":regrow,"removed_props":gone}

## Same value of the same type (plates: Vector4i or null).
static func _same(a: Variant, b: Variant) -> bool:
	return typeof(a)==typeof(b) and a==b

## Pieces compare fully, except whether a door stands open.
static func _same_piece(a: Dictionary, b: Dictionary) -> bool:
	if a.is_empty() or b.is_empty() or a.kind!="door" or b.kind!="door": return a==b
	var left := a.duplicate(true)
	var right := b.duplicate(true)
	(left.data as Dictionary).erase("open")
	(right.data as Dictionary).erase("open")
	return left==right

func _schema(intent: Variant) -> String:
	if typeof(intent)!=TYPE_DICTIONARY or (intent as Dictionary).size()!=KEYS.size(): return "invalid"
	for key: String in KEYS:
		if not intent.has(key) or typeof(intent[key])!=TYPE_STRING: return "invalid"
	if (intent.intent_id as String).is_empty() or (intent.intent_id as String).length()>96: return "invalid"
	if (intent.actor as String).is_empty() or (intent.actor as String).length()>64: return "invalid"
	return "" if intent.op in OPS else "invalid"

static func reject(reason: String) -> Dictionary:
	return {"ok":false,"reason":reason,"revision":-1,"changed":[],"hollowed":[],"flowed":[],"chunks":[],"regrow":[],"removed_props":[]}
