class_name WorldWaterPlants
extends RefCounted
## Water plants (user 2026-10-04: under and above water, every water but
## puddles; user 2026-10-08): the scatter's layer "water". One candidate per
## cell of a 1 m grid, decided only by world seed + chunk + cell and by the
## natural terrain, never by edits or by which chunks are loaded:
## - "bank" plants stand on the wet bank and in the shallows of lakes and
##   rivers, in a brook's bed and round a pond;
## - "afloat" plants lie on still water (a lake away from a river's
##   current, a pond);
## - "bed" plants stand on the bed under the surface, however deep (user
##   2026-10-08: also in deep water, where the water hides them); the
##   catalogue's `special_water` plants (coral forms) join them in special
##   waters only: crater and mountain lakes, flooded craters and sinkholes,
##   the magic biome.
## Frozen water carries the snow biome's frosted bank plants only. Plants
## grow in stretches (a smooth field per habitat): reed belts, patches of
## floating leaves and meadows on the bed, with bare water between them.
## What an edit does to them is WorldPropField's (they follow the natural
## water: gone where their spot is edited or dry, user 2026-10-08).

const LAYER := WorldPropCatalog.WATER_LAYER
const DOMAIN := "props-water"
const PATCH_DOMAIN := "props-water-patch"
const BANK := WorldPropCatalog.BANK
const AFLOAT := WorldPropCatalog.AFLOAT
const BED := WorldPropCatalog.BED
const HABITATS := WorldPropCatalog.HABITATS
## Candidates per chunk side (1 m cells).
const CELLS_PER_AXIS := 16
## A habitat's stretches: their size (m), the share of the field's range
## that stays bare, how fast the chance of a plant rises inside a stretch
## (per field unit above BARE) and the share of the biome's water density it
## reaches there (reed belts and patches of floating leaves stand close,
## meadows on the bed looser).
const STRETCH_METRES := {BANK:8.0,AFLOAT:7.0,BED:10.0}
const BARE := {BANK:0.5,AFLOAT:0.66,BED:0.56}
const STRETCH_GAIN := 6.0
const FULL := {BANK:1.3,AFLOAT:1.5,BED:0.9}
## A brook's narrow bed carries this share of a bank's plants.
const BROOK_SHARE := 0.4
## Water (m) a bank plant may stand in, floating leaves need under them and
## a submerged plant needs at least (each prop adds its own range,
## WorldPropCatalog.pick_water).
const BANK_DEPTH := 0.5
const AFLOAT_DEPTH := 0.25
const BED_DEPTH := 0.5
## Dry ground is the wet bank within this many 0.5 m columns of a lake's
## water and at most BANK_RISE steps above it; in the water the bank plants
## keep within BANK_SHORE columns of dry ground (a fringe along the shore,
## not a field over a wide shelf).
const BANK_REACH := 1
const BANK_RISE := TerracedWorldGenerator.BANK_STEPS
const BANK_SHORE := 6
## A brook's water over its bed (m).
const BROOK_DEPTH := TerrainContourStream.LIFT
## A pond is a film on level ground: the water floating leaves find on it
## (m), and the band of its outline (TerrainPools.distance, in radii) its
## bank plants stand in.
const POND_DEPTH := 0.3
const POND_BANK := Vector2(-0.2,0.1)
## Where two habitats fit a spot, the share of floating plants: in the
## shallows beside bank plants, over deeper water beside submerged ones.
const AFLOAT_SHALLOW := 0.4
const AFLOAT_DEEP := 0.35
## A floating plant lies this far (m) over its water's surface.
const AFLOAT_LIFT := 0.03
## Frozen water carries this biome's plants (its frosted stalks).
const FROZEN_BIOME := "snow"
const MAGIC_BIOME := "magic"

var _seed: WorldSeed
var _catalog: WorldPropCatalog
var field: TerracedWorldGenerator.Field
var natural: TerrainNaturalField
var _stretches: WorldValueNoise

## null without a seed, the natural terrain or water plants in the catalogue.
static func create(seed: WorldSeed, catalog: WorldPropCatalog, field: TerracedWorldGenerator.Field, natural: TerrainNaturalField) -> WorldWaterPlants:
	if seed==null or catalog==null or field==null or natural==null or not catalog.has_water_plants(): return null
	var plants := WorldWaterPlants.new()
	plants._seed = seed
	plants._catalog = catalog
	plants.field = field
	plants.natural = natural
	plants._stretches = WorldValueNoise.create(seed,PATCH_DOMAIN)
	return plants

## The water plants of a chunk: [{prop, x, z, flip, biome, key, habitat,
## water (spot)}].
func candidates(coord: ChunkCoord) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if coord==null: return result
	var ponds := ponds_of(coord)
	var wet := _wet_cells(coord)
	if wet.is_empty() and ponds.is_empty(): return result
	var cell := WorldPropScatter.CHUNK_METRES/CELLS_PER_AXIS
	var afloat: Array[Vector3] = []
	# Grid cells that each lie in one generator cell can be told dry before their roll.
	var early := ponds.is_empty() and is_zero_approx(fmod(field.metres,cell))
	for gy in range(CELLS_PER_AXIS):
		for gx in range(CELLS_PER_AXIS):
			if early and not wet.has(_cell_of(coord.x*WorldPropScatter.CHUNK_METRES+(gx+0.5)*cell,coord.y*WorldPropScatter.CHUNK_METRES+(gy+0.5)*cell)): continue
			var cell_key := coord.key()+"/"+str(gx)+","+str(gy)
			var digest := _seed.domain_hash(DOMAIN,cell_key)
			var x := coord.x*WorldPropScatter.CHUNK_METRES+(gx+WorldPropScatter.roll_unit(digest,"x"))*cell
			var z := coord.y*WorldPropScatter.CHUNK_METRES+(gy+WorldPropScatter.roll_unit(digest,"z"))*cell
			if not wet.has(_cell_of(x,z)) and not _near_pond(ponds,x,z): continue
			var water := spot(x,z,ponds)
			if water.is_empty(): continue
			var habitat := habitat_of(water,WorldPropScatter.roll_unit(digest,"mix"))
			if habitat.is_empty(): continue
			var biome: String = water.biome
			var share := BROOK_SHARE if str(water.kind)=="brook" else 1.0
			if WorldPropScatter.roll_unit(digest,"chance")>=_catalog.layer_density(LAYER,biome)*grown(x,z,habitat)*share: continue
			if habitat==BANK and str(water.kind)=="lake" and not near_shore(TerrainEdits.column_at(x,z)): continue
			var prop := _catalog.pick_water(WorldPropScatter.roll(digest,"pick"),biome,habitat,float(water.depth),bool(water.special))
			if prop.is_empty(): continue
			if habitat==AFLOAT and int(water.pond)>=0:
				# A pond's floating leaves lie inside its outline, clear of each other (user 2026-10-09).
				var reach := WorldPropScatter.ground_rect(prop).size.x*0.5
				if not fits_pond(ponds[int(water.pond)],prop,x,z) or _crowded(afloat,x,z,reach): continue
				afloat.append(Vector3(x,z,reach))
			result.append({"prop":prop,"x":x,"z":z,"flip":false,"biome":biome,"key":LAYER+":"+cell_key,"habitat":habitat,"water":water})
	return result

## The ponds a chunk owns (TerrainPools: they lie inside it), puddles left out.
func ponds_of(coord: ChunkCoord) -> Array[Dictionary]:
	return TerrainPools.of(field.owner,coord).filter(func(pool: Dictionary) -> bool: return str(pool.kind)=="pond")

## The natural water at a ground point as plants find it; {} on dry ground
## away from water, on lava and in a puddle. {kind ("lake", "pond", "brook",
## "bank"), depth (m of water over the ground; 0 on a bank), level (the
## surface in 0.25 m steps), still, frozen, special, biome (the climate
## whose plants grow there), pond (index in `ponds`, -1 elsewhere), and in
## a brook bed (the generator cell whose bed it is)}.
func spot(x: float, z: float, ponds: Array[Dictionary]) -> Dictionary:
	var cell := _cell_of(x,z)
	var climate := field.climate(cell.x,cell.y)
	var column := TerrainEdits.column_at(x,z)
	var ground := natural.column(column)
	if ground.y!=TerrainEdits.NO_WATER:
		var still := TerrainRivers.current(field,cell.x,cell.y)==Vector2.ZERO and field.stream(cell.x,cell.y)==0
		return _spot("lake",float(ground.y-ground.x)*TerrainEdits.STEP_METRES,ground.y,still,field.frozen(cell.x,cell.y),climate,cell)
	for index in range(ponds.size()):
		var pond: Dictionary = ponds[index]
		var distance := TerrainPools.distance(pond,x,z)
		if distance>=POND_BANK.y: continue
		var inside := distance<POND_BANK.x
		var water := _spot("pond" if inside else "bank",POND_DEPTH if inside else 0.0,int(pond.level),true,str(pond.look)=="frozen",climate,cell)
		water.pond = index
		return water
	var bed := natural.bed_cell(Vector2(x,z))
	if bed!=TerrainNaturalField.NO_BED:
		var info := field.stream_info(bed.x,bed.y)
		# A bed at a lake's level is the lake's water (read above); lava grows nothing.
		if info.is_empty() or info.has("lava") or field.holds_lake(bed.x,bed.y): return {}
		var brook := _spot("brook",BROOK_DEPTH,ground.x,false,climate==FROZEN_BIOME,climate,cell)
		brook.bed = bed
		return brook
	var level := _lake_beside(column,ground.x)
	if level==TerrainEdits.NO_WATER: return {}
	return _spot("bank",0.0,level,true,field.frozen(cell.x,cell.y),climate,cell)

func _spot(kind: String, depth: float, level: int, still: bool, frozen: bool, climate: String, cell: Vector2i) -> Dictionary:
	return {"kind":kind,"depth":depth,"level":level,"still":still,"frozen":frozen,"special":_special(cell,climate),
		"biome":FROZEN_BIOME if frozen else climate,"pond":-1}

## Special waters (the coral forms' places): a crater or mountain lake with
## its own water level, a flooded crater or sinkhole, the magic biome.
func _special(cell: Vector2i, climate: String) -> bool:
	return climate==MAGIC_BIOME or field.form_at(cell.x,cell.y).z!=TerrainDepths.NO_TABLE \
		or TerrainStreamRoute.round_share(field,cell.x,cell.y)>=1.0

## The level of a lake's water within BANK_REACH columns of a dry column
## that lies at most BANK_RISE above it; NO_WATER away from a lake.
func _lake_beside(column: Vector2i, level: int) -> int:
	for dy in range(-BANK_REACH,BANK_REACH+1):
		for dx in range(-BANK_REACH,BANK_REACH+1):
			var other := natural.column(column+Vector2i(dx,dy))
			if other.y!=TerrainEdits.NO_WATER and level<=other.y+BANK_RISE: return other.y
	return TerrainEdits.NO_WATER

## The habitat a spot's plant takes ("" for none), `roll` (0 to 1) choosing
## where two fit. Frozen water holds bank plants only; nothing floats in a
## current or stands under the film of a pond or a brook.
static func habitat_of(water: Dictionary, roll: float) -> String:
	var depth: float = water.depth
	var bank := depth<=BANK_DEPTH and str(water.kind)!="pond"
	if water.frozen: return BANK if bank else ""
	var afloat: bool = water.still and depth>=AFLOAT_DEPTH
	var bed := str(water.kind)=="lake" and depth>=BED_DEPTH
	if bank and afloat: return AFLOAT if roll<AFLOAT_SHALLOW else BANK
	if afloat and bed: return AFLOAT if roll<AFLOAT_DEEP else BED
	if bank: return BANK
	if afloat: return AFLOAT
	return BED if bed else ""

## How grown a habitat is at (x, z): 0 on a bare stretch, rising to the
## habitat's FULL share inside a grown one.
func grown(x: float, z: float, habitat: String) -> float:
	var size: float = STRETCH_METRES[habitat]
	var value := _stretches.at(x/size,z/size,HABITATS.find(habitat))
	return clampf((value-float(BARE[habitat]))*STRETCH_GAIN,0.0,1.0)*float(FULL[habitat])

## Whether dry ground lies within BANK_SHORE columns of a column (along the
## eight compass lines).
func near_shore(column: Vector2i) -> bool:
	for reach in range(1,BANK_SHORE+1):
		for dy in range(-1,2):
			for dx in range(-1,2):
				if (dx!=0 or dy!=0) and natural.column(column+Vector2i(dx,dy)*reach).y==TerrainEdits.NO_WATER: return true
	return false

func _cell_of(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x/field.metres),floori(z/field.metres))

## The generator cells of a chunk and the ring round it that hold water or a
## stream, each with its eight neighbours (a bank lies beside its water).
func _wet_cells(coord: ChunkCoord) -> Dictionary:
	var wet := {}
	var cells := roundi(WorldPropScatter.CHUNK_METRES/field.metres)
	for cy in range(coord.y*cells-1,(coord.y+1)*cells+1):
		for cx in range(coord.x*cells-1,(coord.x+1)*cells+1):
			if not field.is_water(cx,cy) and field.stream(cx,cy)==0: continue
			for dy in range(-1,2):
				for dx in range(-1,2): wet[Vector2i(cx+dx,cy+dy)] = true
	return wet

## Whether the whole ground of a floating plant at (x, z) lies on a pond's
## water (its sprite's corners inside the outline).
static func fits_pond(pond: Dictionary, prop: Dictionary, x: float, z: float) -> bool:
	for corner: Vector2 in WorldPropScatter.ground_corners(prop):
		if TerrainPools.distance(pond,x+corner.x,z+corner.y)>=0.0: return false
	return true

## Whether floating leaves of `reach` m at (x, z) would lie over others
## ((x, z, reach) each).
static func _crowded(others: Array[Vector3], x: float, z: float, reach: float) -> bool:
	for other: Vector3 in others:
		if Vector2(x-other.x,z-other.y).length()<reach+other.z: return true
	return false

static func _near_pond(ponds: Array[Dictionary], x: float, z: float) -> bool:
	for pond: Dictionary in ponds:
		if TerrainPools.distance(pond,x,z)<POND_BANK.y: return true
	return false

## How the water moves a candidate's sprite (world_prop_wind.gdshader): ""
## in the air (the wind's), "swell" under water, "flow" standing in running
## water (a brook, a river's current), "waves" standing in still open water
## (W0, user 2026-10-24: it bobs as the surface waves reach it); "" for a
## prop that is no water plant. Every water motion answers the waves.
const SWELL := "swell"
const FLOW := "flow"
const WAVES := "waves"

static func motion_of(candidate: Dictionary) -> String:
	var water: Dictionary = candidate.get("water",{})
	if water.is_empty(): return ""
	if str(candidate.get("habitat",""))==BED: return SWELL
	if float(water.depth)<=0.0 or water.frozen: return ""
	return WAVES if water.still else FLOW

## The height (m) a floating plant lies at: AFLOAT_LIFT over the surface of
## its lake or pond.
static func surface_y(water: Dictionary) -> float:
	var level := float(int(water.level))*TerrainEdits.STEP_METRES
	return level+(TerrainPresenter.POOL_SURFACE_METRES if int(water.pond)>=0 else TerrainContourMesher.WATER_SURFACE)+AFLOAT_LIFT
