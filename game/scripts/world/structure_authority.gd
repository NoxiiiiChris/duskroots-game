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
##           (the material swap of A4.5 left with the build rework, A4.8
##           part 8: breaking and placing again replaces it)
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
## plates, lintels, upgrades; terrain strokes through the rift tool)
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
## rift core stands here. The occupancy query takes it along (under rock).
var underground := false:
	set(value):
		underground = value
		if space!=null: space.underground = value
## () -> [{centre, radius, source}]: the light islands the world itself
## holds (a cave's finds and gate, CaveFinds.lights).
var natural_lights := func() -> Array[Dictionary]:
	var none: Array[Dictionary] = []
	return none
## The light islands of the light-casting blocks per chunk, while its plates
## stay the same: chunk -> {plates (the layer's own Dictionary), revision,
## islands}.
var _block_islands := {}
## Plate intents and the matter held by structures (split in A4.5); piece
## placement is StructurePieceOps (static, split in A4.8 part 8).
var plate_ops := StructurePlateOps.new()
var supply := StructureSupply.new()
## The one occupancy query (A4.8 part 8, build-rework.md §2.6): the ground
## with its hollows cut out, the plates and the solid pieces.
var space: BuildSpace

static func create(source: StructureLayer, terrain_authority: TerrainEditAuthority) -> StructureAuthority:
	if source==null or terrain_authority==null: return null
	var authority := StructureAuthority.new()
	authority.layer = source
	authority.terrain = terrain_authority
	authority.space = BuildSpace.of(source,terrain_authority)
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

## Solid runs of a column from low to high: the ground with its hollows cut
## out (A4.8 part 8), then the plates, touching or overlapping spans joined.
## [Vector2i(bottom, top), ...] in steps (top exclusive). See BuildSpace.
func runs(column: Vector2i) -> Array[Vector2i]:
	return space.runs(column)

## What a stroke or piece on surface step `level` meets on a column:
## {top: the top of the solid run holding step level - 1, else of the
## highest run below `level`; gap: true in the second case; run: that run;
## ceiling: the bottom of the next run above it (MAX_HEIGHT + 1 if none);
## terrain: true when `top` is a surface of the ground (its top or a
## hollow's floor, no plate on it)}. See BuildSpace.
func surface(column: Vector2i, level: int) -> Dictionary:
	return space.surface(column,level)

## Material id of the step just below `top` on a column: a plate ending
## there, else the terrain's.
func top_material(column: Vector2i, top: int) -> String:
	for bottom: int in layer.plate_levels(column):
		var value := layer.plate(column,bottom)
		if bottom+value.y==top: return MaterialRegistry.id_of(value.x)
	# A hollow's floor (A4.8 part 8): the material of the level ending there.
	if top!=terrain.height(column): return terrain.material_at(column,top)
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
		"place": return StructurePieceOps.place(self,intent,feet)
		"plates": return plate_ops.plates(intent,feet)
		"remove": return _remove(intent,feet)
		"cut": return plate_ops.carve(intent,feet)
		"door": return _door(intent,feet)
		"chest": return supply.chest(intent,feet)
		"stash": return supply.stash(intent,feet)
		"upgrade": return _upgrade(intent,feet)
		"trust": return _trust(intent,feet)
		"bed": return _bed(intent,feet)
	return reject("invalid")

## What `intent` would do, read only (the rift tool's preview, A4.8 part 8
## package 8): the refusals of `submit` without the intent gate (its rate
## and replay state belong to the submissions) and without paying: {reason}
## and, for plates and a cut, their plan (StructurePlateOps.plan_plates,
## plan_carve; a cut's rift energy is the submit's `energy` hook).
func check(intent: Variant) -> Dictionary:
	var reason := StructureIntentSchema.check(intent)
	if not reason.is_empty(): return {"reason":reason}
	var feet: Variant = terrain.actor_position.call(intent.actor)
	if not feet is Vector3: return {"reason":"unknown_actor"}
	match str(intent.op):
		"plates": return plate_ops.plan_plates(intent,feet)
		"cut": return plate_ops.plan_carve(intent,feet)
	return {"reason":""}

## What a piece costs (and returns when dissolved).
static func piece_cost(kind: String, data: Dictionary = {}) -> Dictionary:
	if FURNITURE_COSTS.has(kind): return FURNITURE_COSTS[kind]
	match kind:
		"stairs": return scaled(STAIRS_COST,ceili(float(data.get("rise",2))/2.0))
		"ladder": return scaled(LADDER_COST,ceili(float(data.get("rise",2))/2.0))
	return COSTS.get(kind,{})

## The rise (steps) of stairs or a ladder (StructurePieceOps.rise_for).
func rise_for(kind: String, anchor: Vector2i, level: int, rot: int, fallback: int = 0) -> int:
	return StructurePieceOps.rise_for(self,kind,anchor,level,rot,fallback)

## The light islands of this world: [{centre (m), radius (m), source}], the
## built lights (source: the piece's id, LIGHT_RADIUS), the clusters of
## light-casting blocks (source: their material, LIGHT_RADIUS: like a lamp,
## user 2026-10-24) and the world's own (`natural_lights`: a cave's crystals,
## fungi, glowing ore and its gate).
func light_islands() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for light: Dictionary in layer.lights():
		var column: Vector2i = light.column
		result.append({"centre":(Vector2(column)+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES,"radius":LIGHT_RADIUS,"source":str(light.get("id",""))})
	result.append_array(_block_lights())
	result.append_array(natural_lights.call())
	return result

## One light island per cluster of light-casting blocks within a chunk
## (GlowClusters, as the chunk's look lights them), worked out again only
## when the chunk's plates changed.
func _block_lights() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for chunk: Vector2i in layer.chunks:
		var plates := layer.plates_in(chunk)
		var revision := layer.chunk_revision(chunk)
		var known: Dictionary = _block_islands.get(chunk,{})
		if known.is_empty() or not is_same(known.plates,plates) or int(known.revision)!=revision:
			var islands: Array[Dictionary] = []
			for cluster: Dictionary in GlowClusters.all(plates):
				islands.append({"centre":(cluster.middle as Vector2)*TerrainEdits.COLUMN_METRES,"radius":LIGHT_RADIUS,"source":MaterialRegistry.id_of(int(cluster.material))})
			known = {"plates":plates,"revision":revision,"islands":islands}
			_block_islands[chunk] = known
		result.append_array(known.islands)
	# A chunk the layer no longer holds leaves the cache.
	if _block_islands.size()>layer.chunks.size():
		for chunk: Vector2i in _block_islands.keys():
			if not layer.chunks.has(chunk): _block_islands.erase(chunk)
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

## Plot protection alone for a terrain edit (TerrainEditAuthority.guarded): a
## hollow that leaves the ground over it intact may pass under a solid piece
## (A4.8 part 8, build-rework.md §2.5); breaking through asks terrain_locked.
func terrain_guarded(actor: String, column: Vector2i) -> bool:
	if actor==TerrainEditAuthority.WORLD_ACTOR and not plot_at(column).is_empty(): return true
	return not may_build(actor,column)

## True when a solid piece stands on step `top` of a column
## (TerrainEditAuthority.bears): a hollow never takes that floor (A4.8 part 8).
func terrain_bears(column: Vector2i, top: int) -> bool:
	for value: Dictionary in layer.pieces_at(column):
		if StructureLayer.KINDS[value.kind].solid and int(value.level)==top: return true
	return false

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
	return layer.chunk_revision(chunk)>int(intent.base_revision) or terrain.chunk_revision(chunk)>int(intent.base_revision)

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

static func scaled(costs: Dictionary, count: int) -> Dictionary:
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
