class_name RuinSites
extends RefCounted
## Ruins as world props (user 2026-10-01, art: tools/blender_pixel/props/
## ruin_props.py): composed sites on the ruin share of the landmark regions
## (TerrainLandmarks.ruin_centre, about one per 300 m) and small groups
## scattered rarely per 16 m chunk (a lone pillar, rubble, an arch, a wall
## stump). Pure functions of the seed and the natural terrain: every chunk
## sees the same ruins, whatever is loaded, visited or saved. Ruins are
## protected (catalogue category "ruin": no matter, the ground under their
## foot is not editable) and decoration only; the gate site is the place of
## the later rift sites (Documentation/plan/world.md), it does nothing yet.
##
## A site stands within SHIFT of its region's rolled centre: on the nearest
## spot where all its pieces find open ground, else on the nearest where
## most do. Paved layouts (the gate's plaza) need a flat disc and give way
## to the other layouts where none is near. It is laid out along the screen
## axes (x right, z towards the camera) round its centre and turned as a
## whole in 45 degree steps; a piece
## shows one of its rendered turns (catalogue ids ruin_<name>_r<turn>_<cap>,
## 45 degrees apart, never mirrored: their baked light stays true). Wide
## pieces (gate, arch, walls) never show their narrow end to the camera,
## where they read as a post. The cap and the stone colour follow the biome
## at the site's centre. Each piece stands on its own open ground
## (WorldPropField places them), so a site may step with the terrain and
## miss a piece.

## The ruins' catalogue category (protected: MaterialRegistry.prop_yield
## gives nothing for it, WorldPropField blocks edits under every piece).
## Ruins stand in every biome the catalogue gives a ruin cap
## (WorldPropCatalog.ruin_cap; the sprite pipeline refuses a biome without).
const CATEGORY := "ruin"
## Group of the standing pieces with glowing parts (rune glyphs, crystals:
## a crystal mask); RuinSounds hums at the nearest one.
const GLOW_GROUP := &"ruin_glow"
## Rendered turns per piece at most (ruin_props.YAWS: 45 degrees apart over
## half a turn, the other half shows the same sprites); a site or group
## stands in one of SITE_TURNS turns of 45 degrees.
const TURNS := 4
const SITE_TURNS := 8
const RANDOM := -1
## Wide pieces and the turns a rolled one takes: never turn 2, which shows
## their narrow end.
const WIDE: Array[String] = ["gate","arch","wall_long","wall_window","wall_low","wall_pier"]
const WIDE_TURNS: Array[int] = [0,1,3]
## Sites, each as likely as its weight: [name, x, z, turn] per piece (m from
## the centre). Names ending in a rolled part ("pillar", "rubble") are
## resolved per piece. `paved`: the site needs the plaza's flat disc.
## `turns`: the site's turns that keep its fixed wide pieces off turn 2. The
## wall ruin is the far corner of a house, its walls along the terrain grid.
const SITES := [
	{"name":"gate","weight":25,"paved":true,"turns":[0,1,3,4,5,7],"pieces":[["plaza",0.0,0.0,0],["gate",0.0,-1.6,0],["pedestal",-4.3,-1.8,RANDOM],["pedestal",4.3,-1.8,RANDOM],
		["pedestal",-4.0,3.4,RANDOM],["pedestal",4.0,3.4,RANDOM],["rubble_small",2.4,4.4,RANDOM],["rubble",-5.8,1.2,RANDOM]]},
	{"name":"pillars","weight":30,"turns":[0,1,2,3,4,5,6,7],"pieces":[["pillar",3.12,1.8,RANDOM],["pillar",0.0,3.6,RANDOM],["pillar",-3.12,1.8,RANDOM],["pillar",-3.12,-1.8,RANDOM],
		["pillar",0.0,-3.6,RANDOM],["pillar",3.12,-1.8,RANDOM],["rubble",-0.8,-0.6,RANDOM],["rubble",1.4,0.9,RANDOM],["rubble_small",-1.9,2.9,RANDOM]]},
	{"name":"walls","weight":30,"turns":[0,2,4,6],"pieces":[["wall_window",-1.27,-2.13,1],["wall_low",-3.46,0.06,1],["wall_long",1.34,-2.06,3],["wall_pier",3.04,-0.36,3],
		["rubble",0.0,-0.4,RANDOM],["rubble_small",-1.0,1.6,RANDOM],["pillar_low",1.6,2.2,RANDOM]]},
	{"name":"arch","weight":15,"turns":[0,3,4,7],"pieces":[["arch",0.0,0.0,0],["pillar_low",-3.2,-1.6,RANDOM],["wall_low",3.6,-1.0,1],["rubble",2.0,2.4,RANDOM],
		["rubble_small",-2.6,2.2,RANDOM]]},
]
## Scattered groups (user 2026-10-01, "dezent": one every ~100 m): one
## rolled per this many chunks (about 0.7 of them find open ground:
## capture_ruin_sites.gd --stats), each of GROUPS as likely as its weight.
const CHUNKS_PER_GROUP := 24
const GROUPS := [
	{"weight":3,"pieces":[["pillar",0.0,0.0,RANDOM],["rubble_small",1.4,0.8,RANDOM]]},
	{"weight":2,"pieces":[["pillar",0.0,0.0,RANDOM]]},
	{"weight":3,"pieces":[["rubble",0.0,0.0,RANDOM],["rubble_small",-1.3,0.7,RANDOM]]},
	{"weight":2,"pieces":[["pillar_low",0.0,0.0,RANDOM],["rubble",1.5,-0.6,RANDOM]]},
	{"weight":1,"pieces":[["arch",0.0,0.0,RANDOM]]},
	{"weight":2,"pieces":[["wall_low",0.0,0.0,RANDOM],["rubble_small",0.4,1.4,RANDOM]]},
	{"weight":1,"pieces":[["wall_long",0.0,0.0,RANDOM],["rubble",1.9,1.2,RANDOM]]},
]
## Rolled names: their variants and the variants' weights.
const ROLLED := {
	"pillar":{"names":["pillar_tall_intact","pillar_tall_chipped","pillar_tall_broken","pillar_tall_split","pillar_mid_intact",
		"pillar_mid_chipped","pillar_mid_broken","pillar_mid_split","pillar_short_intact","pillar_short_chipped"],"weights":[2,2,2,1,2,2,2,1,1,1]},
	"pillar_low":{"names":["pillar_short_broken","pillar_short_split","pillar_mid_broken","pillar_short_chipped"],"weights":[2,2,1,1]},
	"rubble":{"names":["rubble_a","rubble_c","rubble_d","rubble_e"],"weights":[1,1,1,1]},
	"rubble_small":{"names":["rubble_b","rubble_c"],"weights":[2,1]},
}
const FLAT := "plaza"
## The plaza's disc (m, ruin_models.PLAZA_RIM) must be flat natural ground.
const PLAZA_RADIUS := 3.7
## A site's reach from its centre (m: its layout's farthest piece stands 6 m
## out, the rest covers the piece's own width), and how far the site shifts
## from its region's rolled centre to find its ground.
const REACH := 8.0
const SHIFT := TerrainLandmarks.RUIN_REACH-REACH
## Share of a site's pieces that must find open ground (the first always).
const STANDING_SHARE := 0.75
const NEIGHBOURS := TerrainEditAuthority.NEIGHBOURS
## Groups keep this far inside their chunk; scattered props and finds keep
## SITE_CLEAR from a site's centre and PIECE_CLEAR from any ruin piece, trees
## TREE_CROWN more.
const MARGIN := 2.5
const SITE_CLEAR := 7.0
const PIECE_CLEAR := 2.2
const TREE_CROWN := 2.5
const CHUNK := WorldPropScatter.CHUNK_METRES
## A digest is read in slots of SLOT hex digits, each a roll below UNIT.
const SLOT := 7
const UNIT := float(0x10000000)
## The spots of sites and groups by generator and digest (a pure cache of
## the search for their ground: {at} or {}), dropped beyond MEMO_SIZE; the
## game's one catalogue is not part of the key. The search's cell offsets,
## nearest first, by cell size.
const MEMO_SIZE := 256
static var _memo := {}
static var _offsets := {}
## Both caches are read from the chunks' generation tasks too
## (WorldPropPlan): one reader or writer at a time.
static var _lock := Mutex.new()

## The ruin pieces standing in a chunk, and within `reach` round it, as
## scatter candidates ({prop, x, z, flip false, biome, key, own: inside the
## chunk itself}); `field` reads the natural terrain.
static func pieces(seed: WorldSeed, field: TerracedWorldGenerator.Field, catalog: WorldPropCatalog, coord: ChunkCoord, reach := 0.0) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if seed==null or field==null or catalog==null or coord==null: return result
	var chunk := _chunk(coord)
	var area := chunk.grow(reach)
	for centre: Vector2 in _centres(field.owner,area.grow(TerrainLandmarks.RUIN_REACH)):
		var site := site_at(seed,field,catalog,centre)
		if not site.is_empty(): compose(result,seed,field,catalog,SITES[site.layout].pieces,site.at,site.turn,site.biome,site.key,area)
	var ring := ceili(reach/CHUNK)
	for dy in range(-ring,ring+1):
		for dx in range(-ring,ring+1):
			var other := ChunkCoord.create(coord.x+dx,coord.y+dy)
			if other!=null: _group(result,seed,field,catalog,other,area)
	for piece: Dictionary in result: piece["own"] = chunk.has_point(Vector2(piece.x,piece.z))
	return result

## Centres of the sites standing within `reach` of a chunk.
static func sites_near(seed: WorldSeed, field: TerracedWorldGenerator.Field, catalog: WorldPropCatalog, coord: ChunkCoord, reach := SITE_CLEAR+TREE_CROWN) -> Array[Vector2]:
	var result: Array[Vector2] = []
	if seed==null or field==null or catalog==null or coord==null: return result
	var area := _chunk(coord).grow(reach)
	for centre: Vector2 in _centres(field.owner,area.grow(SHIFT)):
		var site := site_at(seed,field,catalog,centre)
		if not site.is_empty() and area.has_point(site.at): result.append(site.at)
	return result

## True where a scattered prop or find keeps clear of the ruins: inside one
## of `sites` (sites_near) or beside one of `standing` (pieces); a tree, by
## TREE_CROWN more (its crown would hang over the site).
static func keeps_clear(sites: Array[Vector2], standing: Array[Dictionary], x: float, z: float, tree := false) -> bool:
	var at := Vector2(x,z)
	var crown := TREE_CROWN if tree else 0.0
	for centre: Vector2 in sites:
		if at.distance_to(centre)<SITE_CLEAR+crown: return true
	for piece: Dictionary in standing:
		if at.distance_to(Vector2(piece.x,piece.z))<PIECE_CLEAR+crown: return true
	return false

static func _chunk(coord: ChunkCoord) -> Rect2:
	return Rect2(Vector2(coord.x,coord.y)*CHUNK,Vector2(CHUNK,CHUNK))

## Rolled ruin centres inside `area`.
static func _centres(generator: TerracedWorldGenerator, area: Rect2) -> Array[Vector2]:
	var result: Array[Vector2] = []
	var span := TerrainLandmarks.REGION_CELLS*generator.cell_metres()
	var low := Vector2i((area.position/span).floor())
	var high := Vector2i((area.end/span).floor())
	for ry in range(low.y,high.y+1):
		for rx in range(low.x,high.x+1):
			var centre: Variant = TerrainLandmarks.ruin_centre(generator,Vector2i(rx,ry))
			if centre!=null and area.has_point(centre): result.append(centre)
	return result

## The site of a region's rolled ruin centre: {at (its centre), biome,
## layout (SITES index), turn (of SITE_TURNS), key}; {} where none stands (no
## open dry ground of a biome with ruins nearby).
static func site_at(seed: WorldSeed, field: TerracedWorldGenerator.Field, catalog: WorldPropCatalog, centre: Vector2) -> Dictionary:
	var key := "ruin-site:%d,%d" % [roundi(centre.x),roundi(centre.y)]
	var digest := seed.domain_hash("ruin-site",key)
	var layout := _layout(_slot(digest,0),true)
	var within := Rect2(centre,Vector2.ZERO).grow(SHIFT)
	var at: Variant = _spot(field,catalog,digest,centre,SITES[layout],_turn(layout,digest),STANDING_SHARE,within)
	if at==null and SITES[layout].get("paved",false):
		layout = _layout(_slot(digest,0),false)
		at = _spot(field,catalog,digest+"/unpaved",centre,SITES[layout],_turn(layout,digest),STANDING_SHARE,within)
	return {} if at==null else {"at":at,"biome":_biome(field,at),"layout":layout,"turn":_turn(layout,digest),"key":key}

## One of the layout's turns, by the digest.
static func _turn(layout: int, digest: String) -> int:
	var turns: Array = SITES[layout].turns
	return turns[_slot(digest,1)%turns.size()]

## The layout a roll picks by weight, among all or the unpaved ones.
static func _layout(roll: int, paved: bool) -> int:
	return _weighted(SITES.map(func(site: Dictionary) -> int: return int(site.weight) if paved or not site.get("paved",false) else 0),roll)

## The index a roll picks among `weights` (weight 0: never; their sum is
## above 0).
static func _weighted(weights: Array, roll: int) -> int:
	var total := 0
	for weight: int in weights: total += weight
	var pick := roll%total
	for index in range(weights.size()):
		pick -= int(weights[index])
		if pick<0: return index
	return weights.size()-1

## A digest's slot as a roll (an integer below UNIT).
static func _slot(digest: String, index: int) -> int:
	return digest.substr(index*SLOT,SLOT).hex_to_int()

## The spot (a cell's middle) inside `within`, at most SHIFT from `centre`
## and in a biome with ruins, where the site or group stands: the nearest
## with every piece on open ground, else the nearest with its first piece
## and `share` of all on open ground; a paved site's plaza needs a flat
## disc. Null without one. Cached by generator and `digest`.
static func _spot(field: TerracedWorldGenerator.Field, catalog: WorldPropCatalog, digest: String, centre: Vector2, site: Dictionary, turn: int, share: float, within: Rect2) -> Variant:
	var memo := field.owner.identity()+"/"+digest
	_lock.lock()
	var known: Variant = _memo.get(memo)
	_lock.unlock()
	if known==null:
		# Searched outside the lock: two tasks may search one spot at once,
		# and find the same.
		var found: Variant = _search(field,catalog,centre,site,turn,share,within)
		known = {} if found==null else {"at":found}
		_lock.lock()
		if _memo.size()>=MEMO_SIZE: _memo.clear()
		_memo[memo] = known
		_lock.unlock()
	return (known as Dictionary).get("at")

static func _search(field: TerracedWorldGenerator.Field, catalog: WorldPropCatalog, centre: Vector2, site: Dictionary, turn: int, share: float, within: Rect2) -> Variant:
	var layout: Array = site.pieces
	var spare := layout.size()-ceili(layout.size()*share)
	var home := _cell(field,centre)
	var partial: Variant = null
	for offset: Vector2i in _nearest_first(field.metres):
		var at := (Vector2(home+offset)+Vector2(0.5,0.5))*field.metres
		if not within.has_point(at) or catalog.ruin_cap(_biome(field,at)).is_empty() or (site.get("paved",false) and not level(field,at,PLAZA_RADIUS)): continue
		# Once a partial spot is known, only a whole one beats it.
		var allowed := spare if partial==null else 0
		var missing := 0
		for index in range(layout.size()):
			if _open(field,at+_offset(layout[index],turn)): continue
			missing += 1 if index>0 else layout.size()
			if missing>allowed: break
		if missing==0: return at
		if missing<=allowed: partial = at
	return partial

## The cell offsets within SHIFT, nearest first (ties by row, then column).
static func _nearest_first(metres: float) -> Array:
	_lock.lock()
	var known: Variant = _offsets.get(metres)
	_lock.unlock()
	if known!=null: return known
	var offsets: Array[Vector2i] = []
	var cells := ceili(SHIFT/metres)
	for y in range(-cells,cells+1):
		for x in range(-cells,cells+1):
			if Vector2(x,y).length()*metres<=SHIFT: offsets.append(Vector2i(x,y))
	offsets.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.length_squared()<b.length_squared() or (a.length_squared()==b.length_squared() and (a.y<b.y or (a.y==b.y and a.x<b.x))))
	_lock.lock()
	_offsets[metres] = offsets
	_lock.unlock()
	return offsets

## A piece's offset from its site's centre (world, m), the layout turned by
## `turn` steps of 45 degrees.
static func _offset(piece: Array, turn: int) -> Vector2:
	# Counter-clockwise from above, like the pieces' rendered turns: a
	# quarter turn takes (x, z) to (z, -x).
	var world_offset := CardinalFacing.screen_to_world(Vector2(float(piece[1]),float(piece[2])).rotated(-turn*TAU/SITE_TURNS))
	return Vector2(world_offset.x,world_offset.z)

## Open natural ground for a piece (GeneratedWorld.is_open_ground without
## the world's edits and ponds): plain dry ground level with its neighbours.
static func _open(field: TerracedWorldGenerator.Field, at: Vector2) -> bool:
	var own := _cell(field,at)
	var cell := field.cell(own.x,own.y)
	if not _plain(cell): return false
	for step: Vector2i in NEIGHBOURS:
		var other := field.cell(own.x+step.x,own.y+step.y)
		if other.kind!="ground" or int(other.level)!=int(cell.level): return false
	return true

## Plain dry ground: no water, ice, beach or stream bed.
static func _plain(cell: Dictionary) -> bool:
	return cell.kind=="ground" and cell.biome!="beach" and not cell.has("stream")

static func _group(result: Array[Dictionary], seed: WorldSeed, field: TerracedWorldGenerator.Field, catalog: WorldPropCatalog, coord: ChunkCoord, area: Rect2) -> void:
	var key := "ruin-group:"+coord.key()
	var digest := seed.domain_hash("ruin-group",key)
	if _slot(digest,0)/UNIT>=1.0/CHUNKS_PER_GROUP: return
	# Sites stand alone.
	if not sites_near(seed,field,catalog,coord,REACH+SITE_CLEAR).is_empty(): return
	# A group stays whole inside its chunk (MARGIN covers its reach), on the
	# nearest spot to its rolled point where all of it stands.
	var within := _chunk(coord).grow(-MARGIN)
	var rolled := within.position+Vector2(_slot(digest,1),_slot(digest,2))/UNIT*within.size
	var group: Dictionary = GROUPS[_weighted(GROUPS.map(func(entry: Dictionary) -> int: return int(entry.weight)),_slot(digest,3))]
	var turn := _slot(digest,4)%SITE_TURNS
	var centre: Variant = _spot(field,catalog,digest,rolled,group,turn,1.0,within)
	if centre!=null: compose(result,seed,field,catalog,group.pieces,centre,turn,_biome(field,centre),key,area)

## Adds the layout's pieces that stand inside `area`, the layout turned by
## `turn` steps of 45 degrees, in the biome's cap.
static func compose(result: Array[Dictionary], seed: WorldSeed, field: TerracedWorldGenerator.Field, catalog: WorldPropCatalog, layout: Array, centre: Vector2, turn: int, biome: String, key: String, area: Rect2) -> void:
	var cap := catalog.ruin_cap(biome)
	for index in range(layout.size()):
		var piece: Array = layout[index]
		var at := centre+_offset(piece,turn)
		if not area.has_point(at): continue
		var digest := seed.domain_hash("ruin-piece",key+"/"+str(index))
		var name := str(piece[0])
		if ROLLED.has(name): name = ROLLED[name].names[_weighted(ROLLED[name].weights,_slot(digest,0))]
		if name==FLAT and not level(field,at,PLAZA_RADIUS): continue
		var shown := int(piece[3])+turn
		if int(piece[3])==RANDOM: shown = WIDE_TURNS[_slot(digest,1)%WIDE_TURNS.size()] if name in WIDE else _slot(digest,1)
		var prop := _prop(catalog,name,shown,cap)
		if prop.is_empty(): continue
		result.append({"prop":prop,"x":at.x,"z":at.y,"flip":false,"biome":biome,"key":key+"/"+str(index)})

## The catalogue prop of a piece at one of its rendered turns (a piece that
## looks the same every quarter turn has fewer); {} without its art.
static func _prop(catalog: WorldPropCatalog, name: String, turn: int, cap: String) -> Dictionary:
	var single := catalog.by_id("ruin_%s_%s" % [name,cap])
	if not single.is_empty(): return single
	var count := 0
	while count<TURNS and not catalog.by_id("ruin_%s_r%d_%s" % [name,count,cap]).is_empty(): count += 1
	return catalog.by_id("ruin_%s_r%d_%s" % [name,posmod(turn,count),cap]) if count>0 else {}

## The climate's biome of dry ground, "" on water and banks.
static func _biome(field: TerracedWorldGenerator.Field, at: Vector2) -> String:
	var cell := _cell(field,at)
	return "" if field.is_water(cell.x,cell.y) or field.bank(cell.x,cell.y) else field.climate(cell.x,cell.y)

static func _cell(field: TerracedWorldGenerator.Field, at: Vector2) -> Vector2i:
	return Vector2i((at/field.metres).floor())

## True where every cell touching the disc of `radius` round `centre` is
## plain dry ground on one level (no step, cliff, stream, beach or water).
static func level(field: TerracedWorldGenerator.Field, centre: Vector2, radius: float) -> bool:
	var own := _cell(field,centre)
	var steps := field.level(own.x,own.y)
	var low := _cell(field,centre-Vector2(radius,radius))
	var high := _cell(field,centre+Vector2(radius,radius))
	for y in range(low.y,high.y+1):
		for x in range(low.x,high.x+1):
			var corner := Vector2(x,y)*field.metres
			var nearest := centre.clamp(corner,corner+Vector2(field.metres,field.metres))
			if nearest.distance_to(centre)>=radius: continue
			var cell := field.cell(x,y)
			if not _plain(cell) or int(cell.level)!=steps: return false
	return true
