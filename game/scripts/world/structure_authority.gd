class_name StructureAuthority
extends RefCounted
## The one authority over the structure layer (A4, alpha-plan §7.1): pieces,
## plates, rift cores and their plots. Plain data and logic, no scene
## dependencies (local host now, dedicated server later), like
## TerrainEditAuthority. Every change is an intent
##   {intent_id, actor, op, base_revision, ...op fields}
## validated for schema, duplicates, rate, actor range, staleness, plot
## protection, occupancy (pieces, plates, props, players/creatures), support
## and costs. A duplicate or stale intent changes nothing. Ops:
##   place   kind (core/door/window/fence/chest), column [x, z], rot 0..3;
##           fence may send cells [[x, z], ...] (a drawn line) instead;
##           level (A4.5, optional): the surface step the actor aimed at, so
##           pieces stand on plates (floors, roofs, ledges) too; stairs and
##           ladder (A4.5) find their rise themselves (rise_for), `rise` is
##           the fallback height where nothing is reached
##   plates  cells [[x, z, bottom, thickness], ...], material (floors, roofs),
##           style "soft"/"hard" (A4.5, default hard)
##   remove  ids [piece ids], plates [[x, bottom, z], ...] (dissolve; 100 %
##           back; an echo gives its matter to whoever takes it)
##   cut     cells [[x, z, low, high], ...] (A4.5): dissolves the plate steps
##           in [low, high) of each column, 0.25 m step by step: a plate is
##           trimmed from the top or split, every step returns its material
##           exactly; costs rift energy per step like terrain (`energy`)
##   door    id (open/close; everyone)
##   chest   id, material, amount (> 0 stores from the actor, < 0 takes)
##   upgrade id (core owner: next plot stage)
##   trust   id, target, trusted (core owner: switches a player's trust)
##   bed     id (A4.5): the actor respawns at this bed from now on
## Furniture (A4.5): only on a plot the actor owns; special pieces only once
## learned (`knows_piece`); a crystal lamp takes the builder's element.
## Plots: a core claims a square of STAGE_HALF columns around it over all
## heights. On a plot only the owner and trusted players build, dissolve,
## place, remove and use chests (everyone is trusted unless the owner
## switched them off; cores of "village:<id>" owners trust everyone).
## Plots keep PLOT_GAP columns between their boundaries.

const KEYS := ["intent_id","actor","op","base_revision"]
const OP_KEYS := {
	"place":[["kind","rot"],["column","cells","level","rise"]],
	"plates":[["cells","material"],["style"]],
	"cut":[["cells"],[]],
	"remove":[[],["ids","plates"]],
	"door":[["id"],[]],
	"chest":[["id","material","amount"],[]],
	"upgrade":[["id"],[]],
	"trust":[["id","target","trusted"],[]],
	"bed":[["id"],[]],
}
const PLACEABLE := ["core","door","window","fence","chest","stairs","ladder","bed","table","chair","shelf","rug","plant","picture","lamp","lantern","crystal_lamp","rift_shelf"]
## Piece costs (user decision 2026-09-27); fence per column.
const COSTS := {"core":{"stone":30,"glass":10,"essence":5},"door":{"planks":8},"window":{"glass":3,"planks":2},
	"chest":{"planks":10,"essence":2},"fence":{"wood":1}}
## A4.5 (user 2026-09-28): stairs 2 planks per step (column), rope ladder
## 1 wood + 1 fibre per 0.5 m.
const STAIRS_COST := {"planks":2}
const LADDER_COST := {"wood":1,"fibre":1}
## Furniture (user 2026-09-28, start values; 100 % back when dissolved).
const FURNITURE_COSTS := {"bed":{"planks":12,"fibre":4},"table":{"planks":6},"chair":{"planks":3},"shelf":{"planks":6},
	"rug":{"fibre":6},"plant":{"clay":1,"fibre":2},"picture":{"planks":2,"fibre":1},"lamp":{"planks":2,"glass":1},
	"lantern":{"wood":2,"glass":2},"crystal_lamp":{"crystal_stone":2,"essence":1},"rift_shelf":{"dark_planks":6,"essence":2}}
## Hostile mobs keep this far from every light (user 2026-09-28).
const LIGHT_RADIUS := 4.0
## Plot stages: half side in columns (16 / 24 / 32 m squares), the owner
## level and material for the upgrade to it; stage 3 also needs an energy
## tree node (void until A6: `tree_node` answers true).
const STAGE_HALF := [16,24,32]
const STAGE_LEVEL := [1,5,15]
const STAGE_COSTS := [{},{"stone":40,"brick":20,"essence":10},{"cobblestone":80,"glass":30,"essence":25}]
const STAGE_TREE := [false,false,true]
const PLOT_GAP := 8
## Plates may reach this many columns (6 m, A4.5; was 3 m) out from their
## support; a plate touching a wall from the side already hangs one column out.
const MAX_OVERHANG := 12
const MAX_CELLS := TerrainEditAuthority.MAX_AREA
const MAX_IDS := 64
const MAX_MOVE := 1000000
## Echo: share of every material left at the place of death, lifetime.
const ECHO_SHARE := 0.1
const ECHO_MINUTES := 1440
const REACH_METRES := TerrainEditAuthority.REACH_METRES
const RATE_WINDOW_MSEC := 1000
const RATE_LIMIT := 20
const SEEN_LIMIT := 4096
const PLAYER_HEIGHT := 1.6
const NEIGHBOURS := TerrainEditAuthority.NEIGHBOURS

var layer: StructureLayer
var terrain: TerrainEditAuthority
## (column) -> bool: a prop stands on this column.
var prop_blocked := func(_column: Vector2i) -> bool: return false
## (actor, costs {material: amount}) -> bool: charges all or nothing.
var charge := func(_actor: String, _costs: Dictionary) -> bool: return true
## (actor, gains {material: amount}): credits matter.
var credit := func(_actor: String, _gains: Dictionary) -> void: pass
## (actor, steps) -> bool: charges the rift energy of dissolving `steps`
## plate steps (A4.5 cut, like terrain), all or nothing.
var energy := func(_actor: String, _steps: int) -> bool: return true
## (actor, material) -> int: what the actor holds (partial plate builds).
var amount_of := func(_actor: String, _material: String) -> int: return 1000000
## (actor) -> int level; (actor, stage) -> bool energy-tree node (A6).
var level_of := func(_actor: String) -> int: return 1
var tree_node := func(_actor: String, _stage: int) -> bool: return true
## (actor, piece) -> bool: a special furniture piece is learned (A4.5).
var knows_piece := func(_actor: String, _piece: String) -> bool: return true
## (actor) -> String: the actor's element (crystal lamp colour).
var element_of := func(_actor: String) -> String: return "nature"
## () -> game minutes (echo lifetime).
var minutes := func() -> int: return 0
var clock := func() -> int: return Time.get_ticks_msec()
var _seen := {}
var _seen_order: Array[String] = []
var _rate := {}

static func create(source: StructureLayer, terrain_authority: TerrainEditAuthority) -> StructureAuthority:
	if source==null or terrain_authority==null: return null
	var authority := StructureAuthority.new()
	authority.layer = source
	authority.terrain = terrain_authority
	return authority

func revision() -> int:
	return maxi(terrain.edits.revision,layer.revision)

# --- Plots ----------------------------------------------------------------------

static func half_of(core: Dictionary) -> int:
	return int(STAGE_HALF[int(core.data.stage)-1])

static func covers(core: Dictionary, column: Vector2i, half: int = -1) -> bool:
	var reach := half_of(core) if half<0 else half
	var at: Vector2i = core.column
	return column.x>=at.x-reach and column.x<at.x+reach and column.y>=at.y-reach and column.y<at.y+reach

## The core whose plot covers a column, or {}.
func plot_at(column: Vector2i) -> Dictionary:
	for core: Dictionary in layer.cores():
		if covers(core,column): return core
	return {}

func trusted(actor: String, core: Dictionary) -> bool:
	if core.is_empty() or core.owner==actor or str(core.owner).begins_with("village:"): return true
	return not (core.data.distrust as Array).has(actor)

## True when `actor` may change the world on `column` (plot protection).
func may_build(actor: String, column: Vector2i) -> bool:
	return trusted(actor,plot_at(column))

## True when a plot of half size `half` at `column` keeps PLOT_GAP to every
## other plot (`ignore`: the core being upgraded).
func plot_free(column: Vector2i, half: int, ignore: String = "") -> bool:
	for core: Dictionary in layer.cores():
		if core.id==ignore: continue
		var reach := half+half_of(core)+PLOT_GAP
		var at: Vector2i = core.column
		if absi(column.x-at.x)<reach and absi(column.y-at.y)<reach: return false
	return true

## Where an actor respawns: its own core, else the first core it is trusted
## on (stable order), else {} (the world spawn).
func respawn_core(actor: String) -> Dictionary:
	var own := layer.core_of(actor)
	if not own.is_empty(): return own
	var ids: Array[String] = []
	for core: Dictionary in layer.cores():
		if trusted(actor,core) and not str(core.owner).begins_with("village:"): ids.append(core.id)
	ids.sort()
	return layer.piece(ids[0]) if not ids.is_empty() else {}

# --- Levels (A4.5) ------------------------------------------------------------------

## Solid runs of a column from low to high: the terrain from far below up
## to its height, then the plates, touching or overlapping spans joined.
## [Vector2i(bottom, top), ...] in steps (top exclusive).
func runs(column: Vector2i) -> Array[Vector2i]:
	var spans: Array[Vector2i] = [Vector2i(TerrainEdits.MIN_HEIGHT-1,terrain.height(column))]
	for bottom: int in layer.plate_levels(column): spans.append(Vector2i(bottom,bottom+layer.plate(column,bottom).y))
	spans.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x<b.x)
	var result: Array[Vector2i] = []
	for span: Vector2i in spans:
		if not result.is_empty() and span.x<=result[-1].y: result[-1] = Vector2i(result[-1].x,maxi(result[-1].y,span.y))
		else: result.append(span)
	return result

## What a stroke or piece on surface step `level` meets on a column:
## {top: the top of the solid run holding step level - 1, else of the
## highest run below `level`; gap: true in the second case; run: that run;
## ceiling: the bottom of the next run above it (MAX_HEIGHT + 1 if none);
## terrain: true when `top` is the terrain surface (no plate on it)}.
func surface(column: Vector2i, level: int) -> Dictionary:
	var all := runs(column)
	var index := -1
	var gap := true
	for i in range(all.size()):
		if all[i].x<=level-1 and level-1<all[i].y:
			index = i
			gap = false
			break
		if all[i].y<level: index = i
	var run: Vector2i = all[maxi(index,0)]
	var above := all[index+1].x if index+1<all.size() else TerrainEdits.MAX_HEIGHT+1
	return {"top":run.y,"gap":gap,"run":run,"ceiling":above,"terrain":run.y==terrain.height(column)}

## Material id of the step just below `top` on a column: a plate ending
## there, else the terrain's.
func top_material(column: Vector2i, top: int) -> String:
	for bottom: int in layer.plate_levels(column):
		var value := layer.plate(column,bottom)
		if bottom+value.y==top: return MaterialRegistry.id_of(value.x)
	var id := terrain.edits.top_material(column)
	return MaterialRegistry.id_of(id) if id>0 else MaterialRegistry.natural(terrain.natural.biome(column),terrain.natural.column(column).x,top)

# --- Intents ----------------------------------------------------------------------

## Validates and applies one intent. Returns {ok, reason, revision, placed,
## removed (ids), plates (changed plate keys), chunks (changed chunks),
## costs, refund, piece (the placed/changed piece, if any)}.
func submit(intent: Variant) -> Dictionary:
	var reason := _schema(intent)
	if not reason.is_empty(): return _reject(reason)
	var id: String = intent.intent_id
	if _seen.has(id): return _reject("duplicate")
	_remember(id)
	var actor: String = intent.actor
	if not _within_rate(actor): return _reject("rate")
	var feet: Variant = terrain.actor_position.call(actor)
	if not feet is Vector3: return _reject("unknown_actor")
	match str(intent.op):
		"place": return _place(intent,feet)
		"plates": return _plates(intent,feet)
		"remove": return _remove(intent,feet)
		"cut": return _cut(intent,feet)
		"door": return _door(intent,feet)
		"chest": return _chest(intent,feet)
		"upgrade": return _upgrade(intent,feet)
		"trust": return _trust(intent,feet)
		"bed": return _bed(intent,feet)
	return _reject("invalid")

## What a piece costs (and returns when dissolved).
static func piece_cost(kind: String, data: Dictionary = {}) -> Dictionary:
	if FURNITURE_COSTS.has(kind): return FURNITURE_COSTS[kind]
	match kind:
		"stairs": return _scaled(STAIRS_COST,ceili(float(data.get("rise",2))/2.0))
		"ladder": return _scaled(LADDER_COST,ceili(float(data.get("rise",2))/2.0))
	return COSTS.get(kind,{})

## The rise (steps) of stairs or a ladder placed at `anchor` on `level`
## facing DIRS[rot] (A4.5, user 2026-09-28 "automatic"): stairs climb to the
## first surface ahead they reach at 0.5 m per column (a floor edge, a
## terrace); a ladder to the top of the wall or floor edge it hangs on.
## `fallback` (the tool's height) where nothing is reached; 0 = none.
func rise_for(kind: String, anchor: Vector2i, level: int, rot: int, fallback: int = 0) -> int:
	var dir: Vector2i = StructureLayer.DIRS[rot%4]
	if kind=="stairs":
		for n in range(1,(StructureLayer.MAX_STAIRS_RISE>>1)+1):
			var ahead: Vector2i = anchor+dir*n
			for run: Vector2i in runs(ahead):
				if run.y>level+2*(n-1) and run.y<=level+2*n: return run.y-level
			# Something in the way of the next step: no landing on this line.
			if int(surface(anchor+dir*(n-1),level+1).top)>level: break
		return clampi(fallback,0,StructureLayer.MAX_STAIRS_RISE)
	var side: Vector2i = anchor+dir
	for run: Vector2i in runs(side):
		if run.y>level+1:
			var rise := run.y-level
			if rise>=2 and rise<=StructureLayer.MAX_LADDER_RISE: return rise
			break
	return clampi(fallback,0,StructureLayer.MAX_LADDER_RISE)

## Stairs and ladder: the rise decides the footprint.
func _place_rising(intent: Dictionary, feet: Vector3) -> Dictionary:
	var kind: String = intent.kind
	var actor: String = intent.actor
	var anchor := Vector2i(int(intent.column[0]),int(intent.column[1]))
	var rot := int(intent.rot)
	var level := int(surface(anchor,int(intent.level)).top) if intent.has("level") else terrain.height(anchor)
	var rise := rise_for(kind,anchor,level,rot,int(intent.get("rise",0)))
	if rise<1: return _reject("no_landing")
	var value := {"id":"%s:%d:%d:%d" % [kind,anchor.x,level,anchor.y],"kind":kind,"column":anchor,"level":level,"rot":rot,
		"owner":actor,"data":{"rise":rise}}
	var columns := StructureLayer.piece_footprint(value)
	var why := _check_columns(intent,feet,columns)
	if not why.is_empty(): return _reject(why)
	if level+rise>TerrainEdits.MAX_HEIGHT: return _reject("bounds")
	for column: Vector2i in columns:
		# Every step stands on floor no higher than the foot of the stairs.
		if int(surface(column,level+1).top)>level: return _reject("uneven")
		var span := StructureLayer.piece_span(value,column)
		if layer.occupied(column,span.x,span.y): return _reject("occupied_structure")
	if kind=="stairs":
		for column: Vector2i in columns:
			var span := StructureLayer.piece_span(value,column)
			if _buries([column],span.x,span.y): return _reject("occupied")
	if not layer.piece(value.id).is_empty(): return _reject("occupied_structure")
	var costs := piece_cost(kind,value.data)
	if not charge.call(actor,costs): return _reject("material")
	var next := revision()+1
	layer.put_piece(value,next)
	terrain.edits.revision = maxi(terrain.edits.revision,next)
	return _accept(next,{"placed":[value.id],"costs":costs,"piece":layer.piece(value.id)})

func _place(intent: Dictionary, feet: Vector3) -> Dictionary:
	var kind: String = intent.kind
	if kind in ["stairs","ladder"]: return _place_rising(intent,feet)
	var actor: String = intent.actor
	var anchors: Array[Vector2i] = []
	if intent.has("cells"):
		if kind!="fence": return _reject("invalid")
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
		var why := _check_columns(intent,feet,columns)
		if why.is_empty() and kind in StructureLayer.FURNITURE: why = _furnish_rule(actor,kind,columns)
		if not why.is_empty():
			if anchors.size()==1: return _reject(why)
			skipped = why
			continue
		# The piece stands on the highest ground of its footprint; the core
		# needs even ground (one step of play at most). With an aimed level
		# (A4.5) that ground is the surface there: terrain or a plate top.
		var level := -2147483648
		var low := 2147483647
		for column: Vector2i in columns:
			var ground := int(surface(column,int(intent.level)).top) if intent.has("level") else terrain.height(column)
			level = maxi(level,ground)
			low = mini(low,ground)
		if level-low>1: return _reject("uneven")
		# A picture hangs on the wall it faces (A4.5).
		if kind=="picture":
			var wall := surface(anchor+StructureLayer.DIRS[int(intent.rot)%4],level+1)
			if bool(wall.gap) or int(wall.top)<level+6:
				if anchors.size()==1: return _reject("no_wall")
				continue
		var height := int(spec.height)
		if level+height>TerrainEdits.MAX_HEIGHT:
			if anchors.size()==1: return _reject("bounds")
			continue
		var blocked := false
		for column: Vector2i in columns:
			if layer.occupied(column,level,level+height): blocked = true
		if blocked:
			if anchors.size()==1: return _reject("occupied_structure")
			skipped = "occupied_structure"
			continue
		if _buries(columns,level,level+height):
			if anchors.size()==1: return _reject("occupied")
			skipped = "occupied"
			continue
		placed.append({"anchor":anchor,"level":level})
	if placed.is_empty(): return _reject(skipped if not skipped.is_empty() else "bounds")
	if kind=="core":
		if not layer.core_of(actor).is_empty(): return _reject("one_core")
		if not plot_free(placed[0].anchor,STAGE_HALF[0]): return _reject("plot_overlap")
	var costs := _scaled(piece_cost(kind),placed.size())
	if not charge.call(actor,costs): return _reject("material")
	var next := revision()+1
	var ids := []
	var plates := []
	for entry: Dictionary in placed:
		var anchor: Vector2i = entry.anchor
		var value := {"id":"%s:%d:%d:%d" % [kind,anchor.x,int(entry.level),anchor.y],"kind":kind,"column":anchor,
			"level":int(entry.level),"rot":int(intent.rot),"owner":actor,"data":_fresh_data(kind,costs,str(element_of.call(actor)))}
		layer.put_piece(value,next)
		ids.append(value.id)
		if kind in ["door","window"]: plates.append_array(_lintel(actor,value,next))
	terrain.edits.revision = maxi(terrain.edits.revision,next)
	return _accept(next,{"placed":ids,"plates":plates,"costs":costs,"piece":layer.piece(ids[0])})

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
func _furnish_rule(actor: String, kind: String, columns: Array[Vector2i]) -> String:
	for column: Vector2i in columns:
		var core := plot_at(column)
		if core.is_empty() or core.owner!=actor: return "own_plot"
	if kind in MaterialRegistry.SPECIAL_PIECES and not knows_piece.call(actor,kind): return "unknown_piece"
	return ""

## True when a light stands within LIGHT_RADIUS of a point (hostile mobs
## keep out, also beyond the plot's boundary).
func near_light(point: Vector3) -> bool:
	for light: Dictionary in layer.lights():
		var column: Vector2i = light.column
		var middle := (Vector2(column)+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES
		if middle.distance_to(Vector2(point.x,point.z))<=LIGHT_RADIUS: return true
	return false

## E at a bed by day (A4.5): the actor respawns there from now on (only one
## bed per actor; anyone may use any bed on a plot they are trusted on).
func _bed(intent: Dictionary, feet: Vector3) -> Dictionary:
	var actor: String = intent.actor
	var target := layer.piece(str(intent.id))
	if target.is_empty() or target.kind!="bed": return _reject("bounds")
	if not _in_reach(feet,target.column): return _reject("range")
	if not may_build(actor,target.column): return _reject("protected")
	var next := revision()+1
	for other: Dictionary in layer.beds():
		var list: Array = other.data.respawn
		if other.id!=target.id and list.has(actor):
			list.erase(actor)
			layer.touch_piece(other.id,next)
	var own: Array = target.data.respawn
	if not own.has(actor):
		if own.size()>=StructureLayer.MAX_TRUST: return _reject("bounds")
		own.append(actor)
	layer.touch_piece(target.id,next)
	terrain.edits.revision = maxi(terrain.edits.revision,next)
	return _accept(next,{"piece":target})

## Door and window lintel: when both neighbours along the wall rise above
## the piece, the gap over it is closed with a plate of the wall's top
## material (charged; skipped when the actor lacks it). The wall is the
## solid run standing on the piece's level (terrain or plates, A4.5).
func _lintel(actor: String, value: Dictionary, at_revision: int) -> Array:
	var along := Vector2i(1,0) if int(value.rot)%2==0 else Vector2i(0,1)
	var column: Vector2i = value.column
	var top := int(value.level)+int(StructureLayer.KINDS[value.kind].height)
	var tops: Array[int] = []
	for side: Vector2i in [column+along,column-along]:
		var there := surface(side,int(value.level)+1)
		tops.append(int(there.top) if not there.gap else int(value.level))
	var wall := mini(tops[0],tops[1])
	var thickness := mini(wall-top,StructureLayer.MAX_THICKNESS)
	if thickness<1 or layer.occupied(column,top,top+thickness): return []
	var material := top_material(column+along,tops[0])
	if not MaterialRegistry.buildable(material) or not charge.call(actor,{material:thickness}): return []
	layer.put_plate(column,top,StructureLayer.make_plate(MaterialRegistry.index_of(material),thickness,at_revision),at_revision)
	return [Vector3i(column.x,top,column.y)]

## Range, staleness, protection and props for the columns of one piece.
func _check_columns(intent: Dictionary, feet: Vector3, columns: Array[Vector2i]) -> String:
	for column: Vector2i in columns:
		if not _in_reach(feet,column): return "range"
		if _stale(intent,column): return "stale"
		if not may_build(intent.actor,column): return "protected"
		if prop_blocked.call(column): return "blocked_prop"
	return ""

func _plates(intent: Dictionary, feet: Vector3) -> Dictionary:
	var actor: String = intent.actor
	var material: String = intent.material
	var index := MaterialRegistry.index_of(material)
	var soft := str(intent.get("style","hard"))=="soft"
	var wanted := {}
	var order: Array[Vector2i] = []
	var skipped := ""
	for entry: Array in intent.cells:
		var column := Vector2i(int(entry[0]),int(entry[1]))
		var bottom := int(entry[2])
		var thickness := int(entry[3])
		if wanted.has(column): continue
		if not _in_reach(feet,column): return _reject("range")
		if _stale(intent,column): return _reject("stale")
		if not may_build(actor,column):
			skipped = "protected"
			continue
		# A plate lies on or above the ground, never inside it or a piece.
		if bottom<terrain.height(column) or bottom+thickness>TerrainEdits.MAX_HEIGHT or layer.occupied(column,bottom,bottom+thickness) or prop_blocked.call(column):
			skipped = "occupied_structure"
			continue
		wanted[column] = Vector2i(bottom,thickness)
		order.append(column)
	var supported := _supported(wanted)
	var cells: Array[Vector2i] = []
	for column: Vector2i in order:
		if supported.has(column): cells.append(column)
		else: skipped = "unsupported"
	for column: Vector2i in cells:
		var slab: Vector2i = wanted[column]
		if _buries([column],slab.x,slab.x+slab.y): return _reject("occupied")
	# As much as the matter memory holds, in stroke order (like shaping).
	var left: int = amount_of.call(actor,material)
	var built: Array[Vector2i] = []
	var cost := 0
	for column: Vector2i in cells:
		var thickness: int = (wanted[column] as Vector2i).y
		if left<thickness:
			skipped = "material"
			break
		left -= thickness
		cost += thickness
		built.append(column)
	if built.is_empty(): return _reject(skipped if not skipped.is_empty() else "bounds")
	if not charge.call(actor,{material:cost}): return _reject("material")
	var next := revision()+1
	var keys := []
	for column: Vector2i in built:
		var slab: Vector2i = wanted[column]
		layer.put_plate(column,slab.x,StructureLayer.make_plate(index,slab.y,next,soft),next)
		keys.append(Vector3i(column.x,slab.x,column.y))
	terrain.edits.revision = maxi(terrain.edits.revision,next)
	return _accept(next,{"plates":keys,"costs":{material:cost},"partial":built.size()<order.size(),"skipped":skipped})

## Cells of `wanted` {column: Vector2i(bottom, thickness)} that are held,
## with their overhang in columns: 0 resting on the ground, a column or
## piece top or a plate below; 1 touching a wall or plate from the side;
## then up to MAX_OVERHANG through the stroke's own cells.
func _supported(wanted: Dictionary) -> Dictionary:
	var result := {}
	var queue: Array[Vector2i] = []
	for rest: int in [0,1]:
		for column: Vector2i in wanted:
			var slab: Vector2i = wanted[column]
			if not result.has(column) and _held(column,slab.x,slab.y)==rest:
				result[column] = rest
				queue.append(column)
	while not queue.is_empty():
		var column: Vector2i = queue.pop_front()
		var distance: int = result[column]
		if distance>=MAX_OVERHANG: continue
		for step: Vector2i in NEIGHBOURS:
			var next: Vector2i = column+step
			if wanted.has(next) and (not result.has(next) or int(result[next])>distance+1):
				result[next] = distance+1
				queue.append(next)
	return result

## 0: resting on something, 1: held from the side, -1: not held.
func _held(column: Vector2i, bottom: int, thickness: int) -> int:
	if terrain.height(column)>=bottom or _piece_top(column)==bottom: return 0
	for other: int in layer.plate_levels(column):
		var slab := layer.plate(column,other)
		if other+slab.y==bottom or other==bottom+thickness: return 0
	for step: Vector2i in NEIGHBOURS:
		var side: Vector2i = column+step
		if terrain.height(side)>=bottom: return 1
		for other: int in layer.plate_levels(side):
			var slab := layer.plate(side,other)
			if other<=bottom+thickness and other+slab.y>=bottom: return 1
	return -1

func _piece_top(column: Vector2i) -> int:
	var top := -2147483648
	for value: Dictionary in layer.pieces_at(column):
		if StructureLayer.KINDS[value.kind].solid: top = maxi(top,StructureLayer.piece_span(value,column).y)
	return top

func _remove(intent: Dictionary, feet: Vector3) -> Dictionary:
	var actor: String = intent.actor
	var removing: Array[Dictionary] = []
	var gains := {}
	for value: Variant in intent.get("ids",[]):
		var target := layer.piece(str(value))
		if target.is_empty(): continue
		if not _in_reach(feet,target.column): return _reject("range")
		if _stale(intent,target.column): return _reject("stale")
		if target.kind=="core":
			if target.owner!=actor: return _reject("protected")
		elif target.kind!="echo" and not may_build(actor,target.column): return _reject("protected")
		removing.append(target)
		_merge(gains,_piece_refund(target))
	var plates: Array[Vector3i] = []
	for entry: Variant in intent.get("plates",[]):
		var key := Vector3i(int(entry[0]),int(entry[1]),int(entry[2]))
		var column := Vector2i(key.x,key.z)
		if not layer.has_plate(column,key.y) or plates.has(key): continue
		if not _in_reach(feet,column): return _reject("range")
		if _stale(intent,column): return _reject("stale")
		if not may_build(actor,column): return _reject("protected")
		plates.append(key)
		var slab := layer.plate(column,key.y)
		_merge(gains,{MaterialRegistry.id_of(slab.x):slab.y})
	if removing.is_empty() and plates.is_empty(): return _reject("bounds")
	var next := revision()+1
	var ids := []
	for target: Dictionary in removing:
		layer.remove_piece(target.id,next)
		ids.append(target.id)
	for key: Vector3i in plates: layer.remove_plate(Vector2i(key.x,key.z),key.y,next)
	terrain.edits.revision = maxi(terrain.edits.revision,next)
	if not gains.is_empty(): credit.call(actor,gains)
	return _accept(next,{"removed":ids,"removed_pieces":removing,"plates":plates,"refund":gains})

## Partial dissolve (A4.5): the plate steps inside [low, high) of every
## column go, from the top of each plate down; a plate reaching above the
## cut keeps its upper part as a plate of its own (same material, style and
## group). Returns the dissolved materials 1:1.
func _cut(intent: Dictionary, feet: Vector3) -> Dictionary:
	var actor: String = intent.actor
	var spans := {}
	var skipped := ""
	for entry: Array in intent.cells:
		var column := Vector2i(int(entry[0]),int(entry[1]))
		var low := int(entry[2])
		var high := int(entry[3])
		if spans.has(column) or high<=low: continue
		if not _in_reach(feet,column): return _reject("range")
		if _stale(intent,column): return _reject("stale")
		if not may_build(actor,column):
			skipped = "protected"
			continue
		spans[column] = Vector2i(low,high)
	var gains := {}
	var steps := 0
	var cuts := []
	for column: Vector2i in spans:
		var span: Vector2i = spans[column]
		for bottom: int in layer.plate_levels(column).duplicate():
			var value := layer.plate(column,bottom)
			var from := maxi(bottom,span.x)
			var to := mini(bottom+value.y,span.y)
			if to<=from: continue
			cuts.append([column,bottom,from,to])
			steps += to-from
			var id := MaterialRegistry.id_of(value.x)
			gains[id] = int(gains.get(id,0))+to-from
	if cuts.is_empty(): return _reject(skipped if not skipped.is_empty() else "bounds")
	if not energy.call(actor,steps): return _reject("energy")
	var next := revision()+1
	var keys := []
	for cut: Array in cuts:
		var column: Vector2i = cut[0]
		var bottom: int = cut[1]
		var from: int = cut[2]
		var to: int = cut[3]
		var value := layer.remove_plate(column,bottom,next)
		keys.append(Vector3i(column.x,bottom,column.y))
		if from>bottom: layer.put_plate(column,bottom,Vector4i(value.x,from-bottom,value.z,value.w),next)
		if to<bottom+value.y:
			layer.put_plate(column,to,Vector4i(value.x,bottom+value.y-to,value.z,value.w),next)
			keys.append(Vector3i(column.x,to,column.y))
	terrain.edits.revision = maxi(terrain.edits.revision,next)
	credit.call(actor,gains)
	return _accept(next,{"plates":keys,"refund":gains,"steps":steps,"skipped":skipped})

## What dissolving a piece returns: its cost, a core also its stage
## investments, a chest or echo its matter.
static func _piece_refund(target: Dictionary) -> Dictionary:
	var gains := {}
	match str(target.kind):
		"core": _merge(gains,target.data.paid)
		"chest":
			_merge(gains,COSTS.chest)
			_merge(gains,target.data.matter)
		"echo": _merge(gains,target.data.matter)
		_: _merge(gains,piece_cost(target.kind,target.data))
	return gains

func _door(intent: Dictionary, feet: Vector3) -> Dictionary:
	var target := layer.piece(str(intent.id))
	if target.is_empty() or target.kind!="door": return _reject("bounds")
	if not _in_reach(feet,target.column): return _reject("range")
	if _stale(intent,target.column): return _reject("stale")
	var closing: bool = target.data.open
	if closing and _buries([target.column],int(target.level),int(target.level)+8): return _reject("occupied")
	var next := revision()+1
	target.data.open = not closing
	layer.touch_piece(target.id,next)
	terrain.edits.revision = maxi(terrain.edits.revision,next)
	return _accept(next,{"piece":target})

func _chest(intent: Dictionary, feet: Vector3) -> Dictionary:
	var actor: String = intent.actor
	var target := layer.piece(str(intent.id))
	var material: String = intent.material
	var amount: int = intent.amount
	if target.is_empty() or target.kind!="chest": return _reject("bounds")
	if not MaterialRegistry.valid(material) or amount==0 or absi(amount)>MAX_MOVE: return _reject("invalid")
	if not _in_reach(feet,target.column): return _reject("range")
	if _stale(intent,target.column): return _reject("stale")
	if not may_build(actor,target.column): return _reject("protected")
	var stored: Dictionary = target.data.matter
	var moved := amount
	if amount>0:
		if not charge.call(actor,{material:amount}): return _reject("material")
		stored[material] = int(stored.get(material,0))+amount
	else:
		moved = -mini(-amount,int(stored.get(material,0)))
		if moved==0: return _reject("material")
		stored[material] = int(stored[material])+moved
		if int(stored[material])==0: stored.erase(material)
		credit.call(actor,{material:-moved})
	var next := revision()+1
	layer.touch_piece(target.id,next)
	terrain.edits.revision = maxi(terrain.edits.revision,next)
	return _accept(next,{"piece":target,"moved":moved})

func _upgrade(intent: Dictionary, feet: Vector3) -> Dictionary:
	var actor: String = intent.actor
	var target := layer.piece(str(intent.id))
	if target.is_empty() or target.kind!="core": return _reject("bounds")
	if target.owner!=actor: return _reject("protected")
	if not _in_reach(feet,target.column): return _reject("range")
	if _stale(intent,target.column): return _reject("stale")
	var stage := int(target.data.stage)
	if stage>=STAGE_HALF.size(): return _reject("max_stage")
	if int(level_of.call(actor))<int(STAGE_LEVEL[stage]): return _reject("level")
	if STAGE_TREE[stage] and not tree_node.call(actor,stage+1): return _reject("tree")
	if not plot_free(target.column,int(STAGE_HALF[stage]),target.id): return _reject("plot_overlap")
	var costs: Dictionary = STAGE_COSTS[stage]
	if not charge.call(actor,costs): return _reject("material")
	var next := revision()+1
	target.data.stage = stage+1
	_merge(target.data.paid,costs)
	layer.touch_piece(target.id,next)
	terrain.edits.revision = maxi(terrain.edits.revision,next)
	return _accept(next,{"piece":target,"costs":costs})

func _trust(intent: Dictionary, feet: Vector3) -> Dictionary:
	var target := layer.piece(str(intent.id))
	if target.is_empty() or target.kind!="core": return _reject("bounds")
	if target.owner!=intent.actor: return _reject("protected")
	if not _in_reach(feet,target.column): return _reject("range")
	var other: String = intent.target
	if other.is_empty() or other.length()>64 or other==intent.actor: return _reject("invalid")
	var distrust: Array = target.data.distrust
	if intent.trusted: distrust.erase(other)
	elif not distrust.has(other):
		if distrust.size()>=StructureLayer.MAX_TRUST: return _reject("bounds")
		distrust.append(other)
	var next := revision()+1
	layer.touch_piece(target.id,next)
	terrain.edits.revision = maxi(terrain.edits.revision,next)
	return _accept(next,{"piece":target})

# --- Death: the matter echo ----------------------------------------------------------

## Leaves ECHO_SHARE of every material of `matter` as an echo at `position`
## (authority side, after the actor's memory was debited by the caller).
## Returns the echo piece, or {} when nothing is left behind.
func drop_echo(actor: String, position: Vector3, share: Dictionary) -> Dictionary:
	if share.is_empty(): return {}
	var column := TerrainEdits.column_at(position.x,position.z)
	var level := terrain.height(column)
	var now: int = minutes.call()
	var id := "echo:%s:%d:%d:%d" % [actor.left(40),column.x,column.y,now]
	var serial := 0
	while not layer.piece(id if serial==0 else id+"#"+str(serial)).is_empty(): serial += 1
	if serial>0: id += "#"+str(serial)
	var next := revision()+1
	var value := {"id":id,"kind":"echo","column":column,"level":level,"rot":0,"owner":actor,
		"data":{"matter":share.duplicate(),"expires":now+ECHO_MINUTES}}
	layer.put_piece(value,next)
	terrain.edits.revision = maxi(terrain.edits.revision,next)
	return value

## The share of `amounts` an echo keeps: floor(ECHO_SHARE x amount) per
## material (essence included), zero amounts dropped.
static func echo_share(amounts: Dictionary) -> Dictionary:
	var result := {}
	for id: String in amounts:
		var part := floori(float(amounts[id])*ECHO_SHARE)
		if part>0: result[id] = part
	return result

## Removes expired echoes; returns their pieces (for the presentation).
func prune_echoes() -> Array[Dictionary]:
	var now: int = minutes.call()
	var gone: Array[Dictionary] = []
	for owner: Vector2i in layer.chunks.keys():
		for value: Dictionary in layer.pieces_in(owner):
			if value.kind=="echo" and int(value.data.expires)<=now: gone.append(value)
	if gone.is_empty(): return gone
	var next := revision()+1
	for value: Dictionary in gone: layer.remove_piece(value.id,next)
	terrain.edits.revision = maxi(terrain.edits.revision,next)
	return gone

# --- Terrain protection (TerrainEditAuthority hooks) ----------------------------------

## True when a terrain edit by `actor` may not touch `column`: a foreign
## plot, or the ground under a solid piece.
func terrain_locked(actor: String, column: Vector2i) -> bool:
	return not may_build(actor,column) or layer.anchors(column)

## Highest height terrain may be raised to on a column (just below the
## lowest structure above its current ground).
func terrain_ceiling(column: Vector2i, from: int) -> int:
	return layer.lowest_above(column,from)

# --- Helpers ------------------------------------------------------------------------

func _in_reach(feet: Vector3, column: Vector2i) -> bool:
	var middle := (Vector2(column)+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES
	return Vector2(feet.x,feet.z).distance_to(middle)<=REACH_METRES

func _stale(intent: Dictionary, column: Vector2i) -> bool:
	var chunk := TerrainEdits.chunk_of(column)
	return layer.chunk_revision(chunk)>int(intent.base_revision) or terrain.edits.chunk_revision(chunk)>int(intent.base_revision)

## True when a solid volume on `columns` from step `low` to `high` would
## enclose a player or creature.
func _buries(columns: Array, low: int, high: int) -> bool:
	for occupant: Dictionary in terrain.occupants.call():
		var feet: Vector3 = occupant.position
		var radius := float(occupant.get("radius",0.35))
		for column: Vector2i in columns:
			var corner := Vector2(column)*TerrainEdits.COLUMN_METRES
			var nearest := Vector2(clampf(feet.x,corner.x,corner.x+TerrainEdits.COLUMN_METRES),clampf(feet.z,corner.y,corner.y+TerrainEdits.COLUMN_METRES))
			if nearest.distance_to(Vector2(feet.x,feet.z))>=radius: continue
			var bottom := float(low)*TerrainEdits.STEP_METRES
			var top := float(high)*TerrainEdits.STEP_METRES
			if bottom<feet.y+PLAYER_HEIGHT and top>feet.y+TerrainEditAuthority.OCCUPANT_CLEARANCE: return true
	return false

static func _scaled(costs: Dictionary, count: int) -> Dictionary:
	var result := {}
	for id: String in costs: result[id] = int(costs[id])*count
	return result

static func _merge(into: Dictionary, add: Dictionary) -> void:
	for id: String in add: into[id] = int(into.get(id,0))+int(add[id])

func _schema(intent: Variant) -> String:
	if typeof(intent)!=TYPE_DICTIONARY: return "invalid"
	for key: String in KEYS:
		if not intent.has(key): return "invalid"
	if not OP_KEYS.has(intent.op): return "invalid"
	var required: Array = OP_KEYS[intent.op][0]
	var optional: Array = OP_KEYS[intent.op][1]
	for key: String in required:
		if not intent.has(key): return "invalid"
	for key: String in intent:
		if key not in KEYS and key not in required and key not in optional: return "invalid"
	if typeof(intent.intent_id)!=TYPE_STRING or (intent.intent_id as String).is_empty() or (intent.intent_id as String).length()>96: return "invalid"
	if typeof(intent.actor)!=TYPE_STRING or (intent.actor as String).is_empty() or (intent.actor as String).length()>64: return "invalid"
	if typeof(intent.base_revision)!=TYPE_INT or int(intent.base_revision)<0: return "invalid"
	for key: String in ["id","target","material"]:
		if intent.has(key) and (typeof(intent[key])!=TYPE_STRING or (intent[key] as String).length()>StructureLayer.MAX_ID): return "invalid"
	match str(intent.op):
		"place":
			if intent.has("level") and (typeof(intent.level)!=TYPE_INT or int(intent.level)<TerrainEdits.MIN_HEIGHT or int(intent.level)>TerrainEdits.MAX_HEIGHT): return "invalid"
			if intent.has("rise") and (typeof(intent.rise)!=TYPE_INT or int(intent.rise)<0 or int(intent.rise)>StructureLayer.MAX_LADDER_RISE): return "invalid"
			if intent.kind in ["stairs","ladder"] and not intent.has("column"): return "invalid"
			if not intent.kind in PLACEABLE or typeof(intent.rot)!=TYPE_INT or int(intent.rot)<0 or int(intent.rot)>3: return "invalid"
			if intent.has("column")==intent.has("cells"): return "invalid"
			if intent.has("column") and not _ints(intent.column,2): return "invalid"
			if intent.has("cells"):
				if typeof(intent.cells)!=TYPE_ARRAY or (intent.cells as Array).is_empty() or (intent.cells as Array).size()>MAX_CELLS: return "invalid"
				for entry: Variant in intent.cells:
					if not _ints(entry,2): return "invalid"
		"plates":
			if not MaterialRegistry.buildable(intent.material): return "invalid"
			if intent.has("style") and not intent.style in ["soft","hard"]: return "invalid"
			if typeof(intent.cells)!=TYPE_ARRAY or (intent.cells as Array).is_empty() or (intent.cells as Array).size()>MAX_CELLS: return "invalid"
			for entry: Variant in intent.cells:
				if not _ints(entry,4) or int(entry[3])<1 or int(entry[3])>StructureLayer.MAX_THICKNESS: return "invalid"
		"cut":
			if typeof(intent.cells)!=TYPE_ARRAY or (intent.cells as Array).is_empty() or (intent.cells as Array).size()>MAX_CELLS: return "invalid"
			for entry: Variant in intent.cells:
				if not _ints(entry,4) or int(entry[3])-int(entry[2])>TerrainEdits.MAX_HEIGHT-TerrainEdits.MIN_HEIGHT: return "invalid"
		"remove":
			if not intent.has("ids") and not intent.has("plates"): return "invalid"
			if intent.has("ids"):
				if typeof(intent.ids)!=TYPE_ARRAY or (intent.ids as Array).size()>MAX_IDS: return "invalid"
				for value: Variant in intent.ids:
					if typeof(value)!=TYPE_STRING or (value as String).length()>StructureLayer.MAX_ID: return "invalid"
			if intent.has("plates"):
				if typeof(intent.plates)!=TYPE_ARRAY or (intent.plates as Array).size()>MAX_CELLS: return "invalid"
				for entry: Variant in intent.plates:
					if not _ints(entry,3): return "invalid"
		"chest":
			if typeof(intent.amount)!=TYPE_INT: return "invalid"
		"trust":
			if typeof(intent.trusted)!=TYPE_BOOL: return "invalid"
	return ""

static func _ints(value: Variant, count: int) -> bool:
	if typeof(value)!=TYPE_ARRAY or (value as Array).size()!=count: return false
	for entry: Variant in value:
		if typeof(entry)!=TYPE_INT or absi(int(entry))>1000000000: return false
	return true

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

func _accept(at_revision: int, fields: Dictionary) -> Dictionary:
	var result := {"ok":true,"reason":"","revision":at_revision,"placed":[],"removed":[],"plates":[],"costs":{},"refund":{},"piece":{}}
	result.merge(fields,true)
	return result

static func _reject(reason: String) -> Dictionary:
	return {"ok":false,"reason":reason,"revision":-1,"placed":[],"removed":[],"plates":[],"costs":{},"refund":{},"piece":{}}
