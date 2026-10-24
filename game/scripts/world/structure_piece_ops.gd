class_name StructurePieceOps
extends RefCounted
## Piece placement of the StructureAuthority (split out in A4.8 part 8, no
## behaviour change): pieces, furniture and fences with their footprint,
## level and occupancy, stairs and ladders with their rise, and the lintel
## over a door or window. Static functions over the authority, so no back
## reference has to be broken when a world or a test ends.

## The rise (steps) of stairs or a ladder placed at `anchor` on `level`
## facing DIRS[rot] (A4.5, user 2026-09-28 "automatic"): stairs climb to the
## first surface ahead they reach at 0.5 m per column (a floor edge, a
## terrace); a ladder to the top of the wall or floor edge it hangs on.
## `fallback` (the tool's height) where nothing is reached; 0 = none.
static func rise_for(auth: StructureAuthority, kind: String, anchor: Vector2i, level: int, rot: int, fallback: int = 0) -> int:
	var dir: Vector2i = StructureLayer.DIRS[rot%4]
	if kind=="stairs":
		for n in range(1,(StructureLayer.MAX_STAIRS_RISE>>1)+1):
			var ahead: Vector2i = anchor+dir*n
			for run: Vector2i in auth.runs(ahead):
				if run.y>level+2*(n-1) and run.y<=level+2*n: return run.y-level
			# Something in the way of the next step: no landing on this line.
			if int(auth.surface(anchor+dir*(n-1),level+1).top)>level: break
		return clampi(fallback,0,StructureLayer.MAX_STAIRS_RISE)
	var side: Vector2i = anchor+dir
	for run: Vector2i in auth.runs(side):
		if run.y>level+1:
			var rise := run.y-level
			if rise>=2 and rise<=StructureLayer.MAX_LADDER_RISE: return rise
			break
	return clampi(fallback,0,StructureLayer.MAX_LADDER_RISE)

## The op "place" (see StructureAuthority's notes).
static func place(auth: StructureAuthority, intent: Dictionary, feet: Vector3) -> Dictionary:
	var kind: String = intent.kind
	if kind in ["stairs","ladder"]: return _place_rising(auth,intent,feet)
	var actor: String = intent.actor
	var anchors: Array[Vector2i] = []
	if intent.has("cells"):
		if kind!="fence": return StructureAuthority.reject("invalid")
		for entry: Array in intent.cells: anchors.append(Vector2i(int(entry[0]),int(entry[1])))
	else:
		anchors.append(Vector2i(int(intent.column[0]),int(intent.column[1])))
	var spec: Dictionary = StructureLayer.KINDS[kind]
	var placed := []
	var skipped := ""
	var seen := {}
	for anchor: Vector2i in anchors:
		if seen.has(anchor): continue
		seen[anchor] = true
		var columns := StructureLayer.footprint(kind,anchor,int(intent.rot))
		var why := _check_columns(auth,intent,feet,columns)
		if why.is_empty() and kind in StructureLayer.FURNITURE: why = _furnish_rule(auth,actor,kind,columns)
		if not why.is_empty():
			if anchors.size()==1: return StructureAuthority.reject(why)
			skipped = why
			continue
		# The piece stands on the highest ground of its footprint; the core
		# needs even ground (one step of play at most). With an aimed level
		# (A4.5) that ground is the surface there: terrain or a plate top.
		var level := -2147483648
		var low := 2147483647
		for column: Vector2i in columns:
			var ground := int(auth.surface(column,int(intent.level)).top) if intent.has("level") else auth.terrain.height(column)
			level = maxi(level,ground)
			low = mini(low,ground)
		if level-low>1: return StructureAuthority.reject("uneven")
		# A picture hangs on the wall it faces (A4.5).
		if kind=="picture":
			var wall := auth.surface(anchor+StructureLayer.DIRS[int(intent.rot)%4],level+1)
			if bool(wall.gap) or int(wall.top)<level+6:
				if anchors.size()==1: return StructureAuthority.reject("no_wall")
				continue
		var height := int(spec.height)
		if level+height>TerrainEdits.MAX_HEIGHT or _in_rock(auth,columns,level,level+height):
			if anchors.size()==1: return StructureAuthority.reject("bounds")
			skipped = "bounds"
			continue
		var blocked := false
		for column: Vector2i in columns:
			if auth.layer.occupied(column,level,level+height): blocked = true
		if blocked:
			if anchors.size()==1: return StructureAuthority.reject("occupied_structure")
			skipped = "occupied_structure"
			continue
		if auth.buries(columns,level,level+height):
			if anchors.size()==1: return StructureAuthority.reject("occupied")
			skipped = "occupied"
			continue
		placed.append({"anchor":anchor,"level":level})
	if placed.is_empty(): return StructureAuthority.reject(skipped if not skipped.is_empty() else "bounds")
	if kind=="core":
		if auth.underground: return StructureAuthority.reject("underground")
		if not auth.layer.core_of(actor).is_empty(): return StructureAuthority.reject("one_core")
		if not auth.plot_free(placed[0].anchor,StructureAuthority.STAGE_HALF[0]): return StructureAuthority.reject("plot_overlap")
	var costs := StructureAuthority.scaled(StructureAuthority.piece_cost(kind),placed.size())
	if not auth.supply.pay(actor,costs): return StructureAuthority.reject("material")
	var next := auth.revision()+1
	var ids := []
	var plates := []
	for entry: Dictionary in placed:
		var anchor: Vector2i = entry.anchor
		var value := {"id":"%s:%d:%d:%d" % [kind,anchor.x,int(entry.level),anchor.y],"kind":kind,"column":anchor,
			"level":int(entry.level),"rot":int(intent.rot),"owner":actor,"data":_fresh_data(kind,costs,str(auth.element_of.call(actor)))}
		auth.layer.put_piece(value,next)
		ids.append(value.id)
		if kind in ["door","window"]: plates.append_array(_lintel(auth,actor,value,next))
	auth.terrain.edits.revision = maxi(auth.terrain.edits.revision,next)
	return auth.accept(next,{"placed":ids,"plates":plates,"costs":costs,"piece":auth.layer.piece(ids[0])})

## Stairs and ladder: the rise decides the footprint.
static func _place_rising(auth: StructureAuthority, intent: Dictionary, feet: Vector3) -> Dictionary:
	var kind: String = intent.kind
	var actor: String = intent.actor
	var anchor := Vector2i(int(intent.column[0]),int(intent.column[1]))
	var rot := int(intent.rot)
	var level := int(auth.surface(anchor,int(intent.level)).top) if intent.has("level") else auth.terrain.height(anchor)
	var rise := rise_for(auth,kind,anchor,level,rot,int(intent.get("rise",0)))
	if rise<1: return StructureAuthority.reject("no_landing")
	var value := {"id":"%s:%d:%d:%d" % [kind,anchor.x,level,anchor.y],"kind":kind,"column":anchor,"level":level,"rot":rot,
		"owner":actor,"data":{"rise":rise}}
	var columns := StructureLayer.piece_footprint(value)
	var why := _check_columns(auth,intent,feet,columns)
	if not why.is_empty(): return StructureAuthority.reject(why)
	if level+rise>TerrainEdits.MAX_HEIGHT: return StructureAuthority.reject("bounds")
	for column: Vector2i in columns:
		# Every step stands on floor no higher than the foot of the stairs.
		if int(auth.surface(column,level+1).top)>level: return StructureAuthority.reject("uneven")
		var span := StructureLayer.piece_span(value,column)
		# Never up through the rock over a tunnel (A4.8 part 8).
		if _in_rock(auth,[column],span.x,span.y): return StructureAuthority.reject("no_landing")
		if auth.layer.occupied(column,span.x,span.y): return StructureAuthority.reject("occupied_structure")
	if kind=="stairs":
		for column: Vector2i in columns:
			var span := StructureLayer.piece_span(value,column)
			if auth.buries([column],span.x,span.y): return StructureAuthority.reject("occupied")
	if not auth.layer.piece(value.id).is_empty(): return StructureAuthority.reject("occupied_structure")
	var costs := StructureAuthority.piece_cost(kind,value.data)
	if not auth.supply.pay(actor,costs): return StructureAuthority.reject("material")
	var next := auth.revision()+1
	auth.layer.put_piece(value,next)
	auth.terrain.edits.revision = maxi(auth.terrain.edits.revision,next)
	return auth.accept(next,{"placed":[value.id],"costs":costs,"piece":auth.layer.piece(value.id)})

static func _fresh_data(kind: String, costs: Dictionary, element: String = "nature") -> Dictionary:
	match kind:
		"core": return {"stage":1,"paid":costs.duplicate(),"distrust":[]}
		"door": return {"open":false}
		"chest": return {"matter":{}}
		"bed": return {"respawn":[]}
		"crystal_lamp": return {"element":element}
	return {}

## Furniture stands only on a plot the actor owns (A4.5, the ring shows only
## there); special pieces must be learned first.
static func _furnish_rule(auth: StructureAuthority, actor: String, kind: String, columns: Array[Vector2i]) -> String:
	for column: Vector2i in columns:
		var core := auth.plot_at(column)
		if core.is_empty() or core.owner!=actor: return "own_plot"
	if kind in MaterialRegistry.SPECIAL_PIECES and not auth.knows_piece.call(actor,kind): return "unknown_piece"
	return ""

## Door and window lintel: when both neighbours along the wall rise above
## the piece, the gap over every column of it is closed with a plate of the
## wall's top material (charged; skipped when the actor lacks it). The wall
## is the solid run standing on the piece's level (terrain or plates, A4.5).
static func _lintel(auth: StructureAuthority, actor: String, value: Dictionary, at_revision: int) -> Array:
	var along := StructureLayer.along(int(value.rot))
	var columns := StructureLayer.piece_footprint(value)
	var top := int(value.level)+int(StructureLayer.KINDS[value.kind].height)
	var tops: Array[int] = []
	for side: Vector2i in [columns[-1]+along,columns[0]-along]:
		var there := auth.surface(side,int(value.level)+1)
		tops.append(int(there.top) if not there.gap else int(value.level))
	var wall := mini(tops[0],tops[1])
	var thickness := mini(wall-top,StructureLayer.MAX_THICKNESS)
	# In a tunnel the lintel ends at the rock of its ceiling (A4.8 part 8).
	for column: Vector2i in columns: thickness = mini(thickness,auth.space.ground_ceiling(column,top)-top)
	if thickness<1: return []
	for column: Vector2i in columns:
		if auth.layer.occupied(column,top,top+thickness): return []
	var material := auth.top_material(columns[-1]+along,tops[0])
	if not MaterialRegistry.buildable(material) or not auth.supply.pay(actor,{material:thickness*columns.size()}): return []
	var keys := []
	for column: Vector2i in columns:
		auth.layer.put_plate(column,top,StructureLayer.make_plate(MaterialRegistry.index_of(material),thickness,at_revision),at_revision)
		keys.append(Vector3i(column.x,top,column.y))
	return keys

## True when a piece's steps [low, high) reach into the ground on any of its
## columns (a tunnel's floor, walls or ceiling; A4.8 part 8, Codex
## 2026-10-18). A piece without height still needs the air of its own step.
static func _in_rock(auth: StructureAuthority, columns: Array, low: int, high: int) -> bool:
	for column: Vector2i in columns:
		if auth.space.in_ground(column,low,maxi(high,low+1)): return true
	return false

## Range, staleness, protection and props for the columns of one piece.
static func _check_columns(auth: StructureAuthority, intent: Dictionary, feet: Vector3, columns: Array[Vector2i]) -> String:
	for column: Vector2i in columns:
		if not auth.in_reach(feet,column): return "range"
		if auth.stale(intent,column): return "stale"
		if not auth.may_build(intent.actor,column): return "protected"
		if auth.prop_blocked.call(column): return "blocked_prop"
	return ""
