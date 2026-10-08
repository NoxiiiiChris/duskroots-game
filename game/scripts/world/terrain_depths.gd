class_name TerrainDepths
extends TerrainSites
## Depth forms (A4.8 part 2, alpha-plan §3.2 "Depth variation A4.8", user
## 2026-09-30): about one form per 150-250 m (one site per REGION_CELLS
## region, its chance by the climate at the site), landscape only for now:
## gorges, desert canyons, sunken lanes and swamp channels
## (TerrainDepthGorge), craters, sinkholes and mountain lakes
## (TerrainDepthRound). Every form is one of many (user 2026-10-01: varied,
## random, organic variants, not one shape per kind): the two files hold what
## varies. This is their index: which region holds which form, what the
## forms do to a cell, and the springs of their streams.
## A form carves the terrain and raises crater and lake rims in whole 0.25 m
## steps after the one-cell despeckle (Field.terrain_level), so narrow floors
## survive; no form cuts deeper than MAX_DEPTH_METRES below the ground.
## Volcano craters are reserved for the ash biome's package.
## Pure functions of the seed and the world position (sites memoised for the
## world, TerrainSites): every chunk sees the same forms.

const REGION_CELLS := 96
## A site's centre keeps this many cells from its region's edge.
const MARGIN_CELLS := 16
enum {GORGE = 1, CRATER, SINKHOLE, LAKE}
const KIND_NAMES := ["none","gorge","crater","sinkhole","lake"]
## Per climate at the site: the chance of a form and the shares of its kinds.
const BIOME_FORMS := {
	"stone":[1.0,[[GORGE,0.35],[CRATER,0.2],[SINKHOLE,0.2],[LAKE,0.25]]],
	"snow":[1.0,[[GORGE,0.4],[CRATER,0.15],[SINKHOLE,0.15],[LAKE,0.3]]],
	"desert":[0.9,[[GORGE,0.45],[CRATER,0.3],[SINKHOLE,0.25]]],
	"forest":[0.85,[[GORGE,0.4],[CRATER,0.3],[SINKHOLE,0.3]]],
	"grove":[0.85,[[GORGE,0.4],[CRATER,0.3],[SINKHOLE,0.3]]],
	"grass":[0.7,[[GORGE,1.0]]],
	"swamp":[0.8,[[GORGE,1.0]]],
}
## Deepest form (user 2026-09-30: up to 16 m).
const MAX_DEPTH_METRES := 16.0
const MAX_DEPTH_STEPS := 64
## A region tries SITE_TRIES places for its form (the first that fits
## wins). Forms keep SPAWN_CLEAR from the spawn; they start on dry ground,
## round forms stay on it (TerrainSites.dry_round).
const SITE_TRIES := 6
## Hash indices of a site's values (TerrainSites.unit): the chance, the
## kind, and a try's position (TRY + try * 2 and + 1). The forms' own start
## at 16 (TerrainDepthGorge, TerrainDepthRound).
enum {V_ROLL, V_KIND, V_TRY}
## Shortest span (m, and m squared) a path segment is divided by.
const EPSILON := 0.0001
## shape_at: no carve, no raise, no own water level.
const NO_CARVE := 2147483647
const NO_RAISE := -2147483648
const NO_TABLE := -2147483648
const SALT := 0x3d9e

func region_cells() -> int:
	return REGION_CELLS

## The cell a region tries as its form's centre on its `attempt`-th try.
static func try_cell(region: Vector2i, attempt: int, salt: int) -> Vector2i:
	var cells := REGION_CELLS-2*MARGIN_CELLS
	return region*REGION_CELLS+Vector2i(MARGIN_CELLS,MARGIN_CELLS)+Vector2i(int(unit(region,V_TRY+attempt*2,salt)*cells),int(unit(region,V_TRY+attempt*2+1,salt)*cells))

## The site of a region: {kind, centre (m), base (steps), reach (m), climate,
## source (the cell of a stream's spring or TerrainStreams.NONE), and the
## kind's own (TerrainDepthGorge.build, TerrainDepthRound.crater, sinkhole,
## lake)}; kind NONE without one.
func _build(generator: TerracedWorldGenerator, region: Vector2i) -> Dictionary:
	var result := {"kind":NONE}
	var salt := generator.world_salt(SALT)
	# Own field: a site reads the ground before the forms only.
	var field := TerracedWorldGenerator.Field.new(generator)
	var roll := unit(region,V_ROLL,salt)
	for attempt in range(SITE_TRIES):
		var at := try_cell(region,attempt,salt)
		var centre := (Vector2(at)+Vector2(0.5,0.5))*generator.cell_metres()
		var climate := field.climate(at.x,at.y)
		var forms: Array = BIOME_FORMS.get(climate,[0.0,[]])
		if roll>=float(forms[0]) or field.lake_ground(at.x,at.y) or TerracedWorldGenerator.from_spawn(centre)<=SPAWN_CLEAR: continue
		result = _shape(field,region,_pick(forms[1],unit(region,V_KIND,salt)),centre,at,climate,salt)
		if int(result.kind)!=NONE and (TerracedWorldGenerator.from_spawn(centre)-float(result.reach)<SPAWN_CLEAR or _crowded(generator,result)): result = {"kind":NONE}
		if int(result.kind)!=NONE: break
	return result

## The kind whose share band holds `roll`.
static func _pick(shares: Array, roll: float) -> int:
	var sum := 0.0
	for entry: Array in shares:
		sum += float(entry[1])
		if roll<sum: return int(entry[0])
	return int(shares[-1][0]) if not shares.is_empty() else NONE

## Whether a landmark (TerrainLandmarks) reaches into the form.
static func _crowded(generator: TerracedWorldGenerator, form: Dictionary) -> bool:
	var centre: Vector2 = form.centre
	var landmarks := generator.landmark_sites()
	var region := landmarks.region_of(floori(centre.x/generator.cell_metres()),floori(centre.y/generator.cell_metres()))
	for dy in range(-1,2):
		for dx in range(-1,2):
			var landmark := landmarks.site(generator,region+Vector2i(dx,dy))
			if int(landmark.kind)==TerrainLandmarks.NONE: continue
			if (landmark.centre as Vector2).distance_to(centre)<float(landmark.reach)+float(form.reach): return true
	return false

static func _shape(field: TerracedWorldGenerator.Field, region: Vector2i, kind: int, centre: Vector2, at: Vector2i, climate: String, salt: int) -> Dictionary:
	var result := {"kind":kind,"centre":centre,"base":field.base_level(at.x,at.y),"climate":climate,"source":TerrainStreams.NONE}
	match kind:
		GORGE: return TerrainDepthGorge.build(field,region,result,salt)
		CRATER: return TerrainDepthRound.crater(field,region,result,salt)
		SINKHOLE: return TerrainDepthRound.sinkhole(field,region,result,salt)
		LAKE: return TerrainDepthRound.lake(field,region,result,salt)
	return {"kind":NONE}

## A value of a span (x to y) by its share.
static func ranged(span: Vector2, share: float) -> float:
	return lerpf(span.x,span.y,share)

## Gives a form its reach (m, its outline's farthest point from its centre).
static func reaching(form: Dictionary, reach: float) -> Dictionary:
	form.reach = reach
	form.reach_squared = reach*reach
	return form

## A form's name for review tools and tests: a gorge's style, a round form's
## kind and variant.
static func name_of(form: Dictionary) -> String:
	var kind := int(form.kind)
	return str(form.style) if kind==GORGE else str(KIND_NAMES[kind]) if kind==NONE else "%s_%s" % [KIND_NAMES[kind],form.variant]

## Vector3i(carve, raise, own water level) of the forms at a cell: the
## lowest level they allow (NO_CARVE: none), the level rims raise the
## ground to (NO_RAISE: none) and the water level of a crater or mountain
## lake (NO_TABLE: the lakes' level). `cache` is the calling Field's (near).
func shape_at(generator: TerracedWorldGenerator, x: int, y: int, cache: Dictionary) -> Vector3i:
	var result := Vector3i(NO_CARVE,NO_RAISE,NO_TABLE)
	var forms := near(generator,region_of(x,y),cache)
	if forms.is_empty(): return result
	var point := (Vector2(x,y)+Vector2(0.5,0.5))*generator.cell_metres()
	for form: Dictionary in forms:
		if point.distance_squared_to(form.centre)>float(form.reach_squared): continue
		var part := Vector3i(NO_CARVE,NO_RAISE,NO_TABLE)
		match int(form.kind):
			GORGE: part = TerrainDepthGorge.at(form,point)
			CRATER: part = TerrainDepthRound.crater_at(form,point)
			SINKHOLE: part = TerrainDepthRound.sinkhole_at(form,point)
			LAKE: part = TerrainDepthRound.lake_at(form,point)
		result = Vector3i(mini(result.x,part.x),maxi(result.y,part.y),maxi(result.z,part.z))
	return result

## How far a cell lies inside a crater or a sinkhole (the streams keep out
## of them, user 2026-10-06; TerrainStreamRoute): 1 within a form's reach,
## falling to 0 at `margin` (m) beyond it.
func round_share(generator: TerracedWorldGenerator, x: int, y: int, cache: Dictionary, margin: float) -> float:
	var result := 0.0
	var point := (Vector2(x,y)+Vector2(0.5,0.5))*generator.cell_metres()
	# near() only holds the forms reaching into a region, so the regions the
	# margin reaches into are read too: the fade never stops at a border.
	var reach := ceili(margin/generator.cell_metres())
	var low := region_of(x-reach,y-reach)
	var high := region_of(x+reach,y+reach)
	for ry in range(low.y,high.y+1):
		for rx in range(low.x,high.x+1):
			for form: Dictionary in near(generator,Vector2i(rx,ry),cache):
				if int(form.kind)!=CRATER and int(form.kind)!=SINKHOLE: continue
				result = maxf(result,clampf(1.0-(point.distance_to(form.centre)-float(form.reach))/margin,0.0,1.0))
	return result

## The stream springs of forms (gorge high ends, lake outflows) in a stream
## region: [[cell, form centre, form radius (m; 0: none to avoid)], ...]
## (TerrainStreams traces them like region springs; an outflow's trace keeps
## out of its own lake).
func springs(generator: TerracedWorldGenerator, stream_region: Vector2i) -> Array:
	var result := []
	var low := stream_region*TerrainStreams.REGION_CELLS
	var area := Rect2i(low,Vector2i(TerrainStreams.REGION_CELLS,TerrainStreams.REGION_CELLS))
	var region := region_of(low.x,low.y)
	for dy in range(-1,2):
		for dx in range(-1,2):
			var form := site(generator,region+Vector2i(dx,dy))
			if int(form.kind)==NONE or form.source==TerrainStreams.NONE or not area.has_point(form.source): continue
			result.append([form.source,form.centre,float(form.extent) if int(form.kind)==LAKE else 0.0])
	return result
