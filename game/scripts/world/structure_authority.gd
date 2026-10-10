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
##   swap    cells [[x, z, low, high], ...], material (A4.5 QOL, user
##           2026-09-28): the plate steps in [low, high) become `material`
##           in place (as much as the actor holds, in stroke order); the
##           old steps come back 1:1, no energy
##   door    id (open/close; everyone)
##   chest   id, material, amount (> 0 stores from the actor, < 0 takes)
##   stash   id, keep, nearby (A4.5 QOL quick-store, user 2026-09-28): all
##           but `keep` of every material the actor holds goes into chest
##           `id`; with `nearby` a material goes into a chest within
##           STASH_METRES on the same plot that already holds it (nearest
##           first), the rest into chest `id`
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
## A4.5 QOL (alpha-plan §15, user 2026-09-28): building costs (pieces,
## plates, swaps, lintels, upgrades; terrain strokes through the rift tool)
## are paid by `pay`: the matter memory first, then the chests on the plot
## the actor stands on (its own or trusted, not a village) nearest first.
## Storing into a chest takes from the memory only.

const KEYS := ["intent_id","actor","op","base_revision"]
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
const REACH_METRES := TerrainEditAuthority.REACH_METRES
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
## (actor, material) -> int: what the actor's memory holds (`available`
## adds its feeding chests).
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
var gate := IntentGate.new()
## A cave's structures (A4.8, user 2026-10-09): everything but a home, so no
## rift core stands here.
var underground := false
## () -> [{centre, radius, source}]: the light islands the world itself
## holds (a cave's finds and gate, CaveFinds.lights).
var natural_lights := func() -> Array[Dictionary]:
	var none: Array[Dictionary] = []
	return none
## Plate intents and the matter held by structures (split in A4.5).
var plate_ops := StructurePlateOps.new()
var supply := StructureSupply.new()

static func create(source: StructureLayer, terrain_authority: TerrainEditAuthority) -> StructureAuthority:
	if source==null or terrain_authority==null: return null
	var authority := StructureAuthority.new()
	authority.layer = source
	authority.terrain = terrain_authority
	authority.plate_ops.auth = authority
	authority.supply.auth = authority
	return authority

## Breaks the links back from the helpers when the world closes: they and the
## authority hold each other, so without this neither they nor the terrain
## authority, the edits and the generator behind them would ever be freed.
func release() -> void:
	plate_ops.auth = null
	supply.auth = null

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
## costs, refund, piece (the placed/changed piece, if any), flowed (columns
## whose water changed: solid pieces are high ground for it, A4.8)}.
func submit(intent: Variant) -> Dictionary:
	var reason := StructureIntentSchema.check(intent)
	if not reason.is_empty(): return reject(reason)
	var actor: String = intent.actor
	var passed := gate.check(str(intent.intent_id),actor)
	if not passed.is_empty(): return reject(passed)
	var feet: Variant = terrain.actor_position.call(actor)
	if not feet is Vector3: return reject("unknown_actor")
	match str(intent.op):
		"place": return _place(intent,feet)
		"plates": return plate_ops.plates(intent,feet)
		"remove": return _remove(intent,feet)
		"cut","swap": return plate_ops.carve(intent,feet)
		"door": return _door(intent,feet)
		"chest": return supply.chest(intent,feet)
		"stash": return supply.stash(intent,feet)
		"upgrade": return _upgrade(intent,feet)
		"trust": return _trust(intent,feet)
		"bed": return _bed(intent,feet)
	return reject("invalid")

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
	if rise<1: return reject("no_landing")
	var value := {"id":"%s:%d:%d:%d" % [kind,anchor.x,level,anchor.y],"kind":kind,"column":anchor,"level":level,"rot":rot,
		"owner":actor,"data":{"rise":rise}}
	var columns := StructureLayer.piece_footprint(value)
	var why := _check_columns(intent,feet,columns)
	if not why.is_empty(): return reject(why)
	if level+rise>TerrainEdits.MAX_HEIGHT: return reject("bounds")
	for column: Vector2i in columns:
		# Every step stands on floor no higher than the foot of the stairs.
		if int(surface(column,level+1).top)>level: return reject("uneven")
		var span := StructureLayer.piece_span(value,column)
		if layer.occupied(column,span.x,span.y): return reject("occupied_structure")
	if kind=="stairs":
		for column: Vector2i in columns:
			var span := StructureLayer.piece_span(value,column)
			if buries([column],span.x,span.y): return reject("occupied")
	if not layer.piece(value.id).is_empty(): return reject("occupied_structure")
	var costs := piece_cost(kind,value.data)
	if not supply.pay(actor,costs): return reject("material")
	var next := revision()+1
	layer.put_piece(value,next)
	terrain.edits.revision = maxi(terrain.edits.revision,next)
	return accept(next,{"placed":[value.id],"costs":costs,"piece":layer.piece(value.id)})

func _place(intent: Dictionary, feet: Vector3) -> Dictionary:
	var kind: String = intent.kind
	if kind in ["stairs","ladder"]: return _place_rising(intent,feet)
	var actor: String = intent.actor
	var anchors: Array[Vector2i] = []
	if intent.has("cells"):
		if kind!="fence": return reject("invalid")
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
			if anchors.size()==1: return reject(why)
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
		if level-low>1: return reject("uneven")
		# A picture hangs on the wall it faces (A4.5).
		if kind=="picture":
			var wall := surface(anchor+StructureLayer.DIRS[int(intent.rot)%4],level+1)
			if bool(wall.gap) or int(wall.top)<level+6:
				if anchors.size()==1: return reject("no_wall")
				continue
		var height := int(spec.height)
		if level+height>TerrainEdits.MAX_HEIGHT:
			if anchors.size()==1: return reject("bounds")
			continue
		var blocked := false
		for column: Vector2i in columns:
			if layer.occupied(column,level,level+height): blocked = true
		if blocked:
			if anchors.size()==1: return reject("occupied_structure")
			skipped = "occupied_structure"
			continue
		if buries(columns,level,level+height):
			if anchors.size()==1: return reject("occupied")
			skipped = "occupied"
			continue
		placed.append({"anchor":anchor,"level":level})
	if placed.is_empty(): return reject(skipped if not skipped.is_empty() else "bounds")
	if kind=="core":
		if underground: return reject("underground")
		if not layer.core_of(actor).is_empty(): return reject("one_core")
		if not plot_free(placed[0].anchor,STAGE_HALF[0]): return reject("plot_overlap")
	var costs := _scaled(piece_cost(kind),placed.size())
	if not supply.pay(actor,costs): return reject("material")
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
	return accept(next,{"placed":ids,"plates":plates,"costs":costs,"piece":layer.piece(ids[0])})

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

## The light islands of this world: [{centre (m), radius (m), source}], the
## built lights (source: the piece's id, LIGHT_RADIUS) and the world's own
## (`natural_lights`: a cave's crystals, fungi, glowing ore and its gate).
func light_islands() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for light: Dictionary in layer.lights():
		var column: Vector2i = light.column
		result.append({"centre":(Vector2(column)+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES,"radius":LIGHT_RADIUS,"source":str(light.get("id",""))})
	result.append_array(natural_lights.call())
	return result

## The light island `point` stands in ({}: it stands in none), the one it
## lies deepest inside.
func light_at(point: Vector3) -> Dictionary:
	var found := {}
	var share := 1.0
	for island: Dictionary in light_islands():
		var own := (island.centre as Vector2).distance_to(Vector2(point.x,point.z))/float(island.radius)
		if own>share: continue
		share = own
		found = island
	return found

## True when `point` stands in a light island (hostile mobs keep out, also
## beyond the plot's boundary).
func near_light(point: Vector3) -> bool:
	return not light_at(point).is_empty()

## E at a bed by day (A4.5): the actor respawns there from now on (only one
## bed per actor; anyone may use any bed on a plot they are trusted on).
func _bed(intent: Dictionary, feet: Vector3) -> Dictionary:
	var actor: String = intent.actor
	var target := layer.piece(str(intent.id))
	if target.is_empty() or target.kind!="bed": return reject("bounds")
	if not in_reach(feet,target.column): return reject("range")
	if not may_build(actor,target.column): return reject("protected")
	var next := revision()+1
	for other: Dictionary in layer.beds():
		var list: Array = other.data.respawn
		if other.id!=target.id and list.has(actor):
			list.erase(actor)
			layer.touch_piece(other.id,next)
	var own: Array = target.data.respawn
	if not own.has(actor):
		if own.size()>=StructureLayer.MAX_TRUST: return reject("bounds")
		own.append(actor)
	layer.touch_piece(target.id,next)
	terrain.edits.revision = maxi(terrain.edits.revision,next)
	return accept(next,{"piece":target})

## Door and window lintel: when both neighbours along the wall rise above
## the piece, the gap over every column of it is closed with a plate of the
## wall's top material (charged; skipped when the actor lacks it). The wall
## is the solid run standing on the piece's level (terrain or plates, A4.5).
func _lintel(actor: String, value: Dictionary, at_revision: int) -> Array:
	var along := StructureLayer.along(int(value.rot))
	var columns := StructureLayer.piece_footprint(value)
	var top := int(value.level)+int(StructureLayer.KINDS[value.kind].height)
	var tops: Array[int] = []
	for side: Vector2i in [columns[-1]+along,columns[0]-along]:
		var there := surface(side,int(value.level)+1)
		tops.append(int(there.top) if not there.gap else int(value.level))
	var wall := mini(tops[0],tops[1])
	var thickness := mini(wall-top,StructureLayer.MAX_THICKNESS)
	if thickness<1: return []
	for column: Vector2i in columns:
		if layer.occupied(column,top,top+thickness): return []
	var material := top_material(columns[-1]+along,tops[0])
	if not MaterialRegistry.buildable(material) or not supply.pay(actor,{material:thickness*columns.size()}): return []
	var keys := []
	for column: Vector2i in columns:
		layer.put_plate(column,top,StructureLayer.make_plate(MaterialRegistry.index_of(material),thickness,at_revision),at_revision)
		keys.append(Vector3i(column.x,top,column.y))
	return keys

## Range, staleness, protection and props for the columns of one piece.
func _check_columns(intent: Dictionary, feet: Vector3, columns: Array[Vector2i]) -> String:
	for column: Vector2i in columns:
		if not in_reach(feet,column): return "range"
		if stale(intent,column): return "stale"
		if not may_build(intent.actor,column): return "protected"
		if prop_blocked.call(column): return "blocked_prop"
	return ""

## Top step of the highest solid piece on a column (plates rest on it).
func piece_top(column: Vector2i) -> int:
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
		if not in_reach(feet,target.column): return reject("range")
		if stale(intent,target.column): return reject("stale")
		if target.kind=="core":
			if target.owner!=actor: return reject("protected")
		elif target.kind!="echo" and not may_build(actor,target.column): return reject("protected")
		removing.append(target)
		_merge(gains,_piece_refund(target))
	var plates: Array[Vector3i] = []
	for entry: Variant in intent.get("plates",[]):
		var key := Vector3i(int(entry[0]),int(entry[1]),int(entry[2]))
		var column := Vector2i(key.x,key.z)
		if not layer.has_plate(column,key.y) or plates.has(key): continue
		if not in_reach(feet,column): return reject("range")
		if stale(intent,column): return reject("stale")
		if not may_build(actor,column): return reject("protected")
		plates.append(key)
		var slab := layer.plate(column,key.y)
		_merge(gains,{MaterialRegistry.id_of(slab.x):slab.y})
	if removing.is_empty() and plates.is_empty(): return reject("bounds")
	var next := revision()+1
	var ids := []
	for target: Dictionary in removing:
		layer.remove_piece(target.id,next)
		ids.append(target.id)
	for key: Vector3i in plates: layer.remove_plate(Vector2i(key.x,key.z),key.y,next)
	terrain.edits.revision = maxi(terrain.edits.revision,next)
	if not gains.is_empty(): credit.call(actor,gains)
	return accept(next,{"removed":ids,"removed_pieces":removing,"plates":plates,"refund":gains})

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
	if target.is_empty() or target.kind!="door": return reject("bounds")
	if not in_reach(feet,target.column): return reject("range")
	if stale(intent,target.column): return reject("stale")
	var closing: bool = target.data.open
	if closing and buries([target.column],int(target.level),int(target.level)+8): return reject("occupied")
	var next := revision()+1
	target.data.open = not closing
	layer.touch_piece(target.id,next)
	terrain.edits.revision = maxi(terrain.edits.revision,next)
	return accept(next,{"piece":target})

func _upgrade(intent: Dictionary, feet: Vector3) -> Dictionary:
	var actor: String = intent.actor
	var target := layer.piece(str(intent.id))
	if target.is_empty() or target.kind!="core": return reject("bounds")
	if target.owner!=actor: return reject("protected")
	if not in_reach(feet,target.column): return reject("range")
	if stale(intent,target.column): return reject("stale")
	var stage := int(target.data.stage)
	if stage>=STAGE_HALF.size(): return reject("max_stage")
	if int(level_of.call(actor))<int(STAGE_LEVEL[stage]): return reject("level")
	if STAGE_TREE[stage] and not tree_node.call(actor,stage+1): return reject("tree")
	if not plot_free(target.column,int(STAGE_HALF[stage]),target.id): return reject("plot_overlap")
	var costs: Dictionary = STAGE_COSTS[stage]
	if not supply.pay(actor,costs): return reject("material")
	var next := revision()+1
	target.data.stage = stage+1
	_merge(target.data.paid,costs)
	layer.touch_piece(target.id,next)
	terrain.edits.revision = maxi(terrain.edits.revision,next)
	return accept(next,{"piece":target,"costs":costs})

func _trust(intent: Dictionary, feet: Vector3) -> Dictionary:
	var target := layer.piece(str(intent.id))
	if target.is_empty() or target.kind!="core": return reject("bounds")
	if target.owner!=intent.actor: return reject("protected")
	if not in_reach(feet,target.column): return reject("range")
	var other: String = intent.target
	if other.is_empty() or other.length()>64 or other==intent.actor: return reject("invalid")
	var distrust: Array = target.data.distrust
	if intent.trusted: distrust.erase(other)
	elif not distrust.has(other):
		if distrust.size()>=StructureLayer.MAX_TRUST: return reject("bounds")
		distrust.append(other)
	var next := revision()+1
	layer.touch_piece(target.id,next)
	terrain.edits.revision = maxi(terrain.edits.revision,next)
	return accept(next,{"piece":target})

# --- Death: the matter echo ----------------------------------------------------------

## True when a terrain edit by `actor` may not touch `column`: a foreign
## plot, or the ground under a solid piece. The world itself (a blow's dent,
## TerrainEditAuthority.WORLD_ACTOR) touches no plot at all.
func terrain_locked(actor: String, column: Vector2i) -> bool:
	if actor==TerrainEditAuthority.WORLD_ACTOR and not plot_at(column).is_empty(): return true
	return not may_build(actor,column) or layer.anchors(column)

## Highest height terrain may be raised to on a column (just below the
## lowest structure above its current ground).
func terrain_ceiling(column: Vector2i, from: int) -> int:
	return layer.lowest_above(column,from)

# --- Chest supply (A4.5 QOL) --------------------------------------------------------

func in_reach(feet: Vector3, column: Vector2i) -> bool:
	var middle := (Vector2(column)+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES
	return Vector2(feet.x,feet.z).distance_to(middle)<=REACH_METRES

func stale(intent: Dictionary, column: Vector2i) -> bool:
	var chunk := TerrainEdits.chunk_of(column)
	return layer.chunk_revision(chunk)>int(intent.base_revision) or terrain.edits.chunk_revision(chunk)>int(intent.base_revision)

## True when a solid volume on `columns` from step `low` to `high` would
## enclose a player or creature (also WorldUndo).
func buries(columns: Array, low: int, high: int) -> bool:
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

func accept(at_revision: int, fields: Dictionary) -> Dictionary:
	var result := {"ok":true,"reason":"","revision":at_revision,"placed":[],"removed":[],"plates":[],"costs":{},"refund":{},"piece":{}}
	result.merge(fields,true)
	result["flowed"] = terrain.flow(layer.touched_columns(result,false))
	return result

static func reject(reason: String) -> Dictionary:
	return {"ok":false,"reason":reason,"revision":-1,"placed":[],"removed":[],"plates":[],"costs":{},"refund":{},"piece":{},"flowed":[]}
