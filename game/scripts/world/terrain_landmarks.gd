class_name TerrainLandmarks
extends RefCounted
## Terrain landmarks (A4.7, alpha-plan §3.2 "Ledges and landmarks", user
## 2026-09-29): about one per 128 m region, placed on dry ground away from
## the spawn: rock needles (user 2026-09-29: 3-5 m radius, in forms: a lone
## spire, a cluster of two to four, a broad flat-topped tower) and
## mesas (a flat-topped block with sheer walls and a scree tongue on one side
## that climbs to the top in quarter steps, so there is always a way up).
## Ruins (Blender props, protected, user 2026-10-01) stand on the rest of the
## sites: ruin_centre names them, RuinSites composes them; they are kind NONE
## here (no terrain of their own).
## A landmark raises the terrain in whole 0.25 m steps above its base (the
## natural level at its centre); walls from 0.5 m get the natural rock
## (TerrainCliffRelief), streams may spring on top. Pure functions of the
## seed and the world position (sites memoised for the world): every chunk
## sees the same landmarks.

const REGION_CELLS := 64
## Share of regions with a site, and of those: needles, then mesas; the rest
## are ruin sites (ruin_centre).
const SITE_CHANCE := 0.85
const NEEDLE_SHARE := 0.45
const MESA_SHARE := 0.35
## Sites keep this many cells from their region's edge (so a landmark never
## reaches past its neighbour regions); their whole outline stays this far
## (m) from the spawn, so the world start meshes no landmark walls (tall
## rock walls are the costliest geometry, and the start has a deadline).
const MARGIN_CELLS := 20
const SPAWN_CLEAR := 80.0
## A ruin site's farthest piece from its region's rolled centre (m): the
## site shifts to open ground nearby and its pieces reach out from there
## (RuinSites.SHIFT, RuinSites.REACH); inside MARGIN_CELLS at the game's
## 2 m cells, so it stays in its region.
const RUIN_REACH := 32.0
## A landmark's top stays this many steps below the edit limit
## (TerrainEdits.MAX_HEIGHT), or the site stays empty.
const HEADROOM := 4
## Needle forms: how many, radius (m), height (m) (the others reach
## SIDE_HEIGHT of their own), how far the others stand from the first (m,
## SPREAD_JITTER of it varies), the outer share of the radius that tapers (so
## the upper rings step in; the untapered core stays wider than one cell, so
## the top survives the one-cell spike removal) and the height left at the very
## edge (share).
## Forms in order: spire, cluster, tower (FORM_NAMES).
const FORM_NAMES := ["spire","cluster","tower"]
const NEEDLE_FORMS := [
	{"count":Vector2i(1,1),"radius":Vector2(3.0,4.0),"height":Vector2(12.0,18.0),"spread":0.0,"taper":0.35,"tip":0.4},
	{"count":Vector2i(2,4),"radius":Vector2(3.0,4.5),"height":Vector2(8.0,13.0),"spread":7.5,"taper":0.35,"tip":0.6},
	{"count":Vector2i(1,1),"radius":Vector2(4.5,5.0),"height":Vector2(8.0,12.0),"spread":0.0,"taper":0.15,"tip":0.85},
]
const SIDE_HEIGHT := Vector2(0.55,0.85)
const SPREAD_JITTER := 0.4
## Mesas: radius (m), height (m), the tongue's width (m); the tongue climbs
## one step per TONGUE_RUN metres (walkable, no jump needed) and runs on
## TONGUE_OVERRUN steps below the base, so its foot meets falling ground too.
const MESA_RADIUS := Vector2(8.0,14.0)
const MESA_HEIGHT := Vector2(4.0,7.0)
const TONGUE_WIDTH := 5.0
const TONGUE_RUN := 1.0
const TONGUE_OVERRUN := 12
## Outline wobble of needles and mesas (share of the radius, lobes).
const WOBBLE := 0.12
const LOBES := 5.0
## Dry-ground check: points around the site (share of its reach) must stay
## this far (m) above the lakes.
const DRY_METRES := 0.5
const DRY_PROBES := 8
enum {NONE, NEEDLE, MESA, RUIN}
const SALT := 0x6c3b
## Hash salts per value of a site are SALT + index * INDEX_SALT.
const INDEX_SALT := 31
const STEP := TerracedWorldGenerator.STEP_METRES

var _sites := {}
var _near := {}
var _lock := Mutex.new()

## The site of a region: {kind, centre (m), base (steps), reach (m, its
## outline's farthest point with the wobble), then for needles form
## (NEEDLE_FORMS index) and parts [[x, z, radius, height, phase, taper, tip],
## ...], for a mesa radius, height, dir and phase}; kind NONE without one.
## Memoised for the world, read-only.
func site(generator: TerracedWorldGenerator, region: Vector2i) -> Dictionary:
	_lock.lock()
	var cached: Variant = _sites.get(region)
	_lock.unlock()
	if cached!=null: return cached
	var result := {"kind":NONE}
	var rolls := _rolls(generator,region)
	var salt: int = rolls.salt
	var at: Vector2i = rolls.at
	var centre: Vector2 = rolls.centre
	var roll: float = rolls.roll
	if rolls.site:
		var kind := NEEDLE if roll<NEEDLE_SHARE else (MESA if roll<NEEDLE_SHARE+MESA_SHARE else RUIN)
		# Own field: a site reads the natural ground only.
		if kind!=RUIN: result = _shape(TerracedWorldGenerator.Field.new(generator),region,kind,centre,at,salt)
		if int(result.kind)!=NONE and TerracedWorldGenerator.from_spawn(centre)-float(result.reach)<SPAWN_CLEAR: result = {"kind":NONE}
	result.make_read_only()
	_lock.lock()
	_sites[region] = result
	_lock.unlock()
	return result

## The sites that reach into a region (of its own and its eight
## neighbours'), memoised for the world (under the lock) and in `cache` (a
## Field's own, so the hot path skips the lock).
func near(generator: TerracedWorldGenerator, region: Vector2i, cache: Dictionary) -> Array:
	var own: Variant = cache.get(region)
	if own!=null: return own
	_lock.lock()
	var cached: Variant = _near.get(region)
	_lock.unlock()
	if cached!=null:
		cache[region] = cached
		return cached
	var span := REGION_CELLS*generator.cell_metres()
	var area := Rect2(Vector2(region)*span,Vector2(span,span))
	var result := []
	for dy in range(-1,2):
		for dx in range(-1,2):
			var landmark := site(generator,region+Vector2i(dx,dy))
			if int(landmark.kind)!=NONE and area.grow(float(landmark.reach)).has_point(landmark.centre): result.append(landmark)
	result.make_read_only()
	_lock.lock()
	_near[region] = result
	_lock.unlock()
	cache[region] = result
	return result

static func _shape(field: TerracedWorldGenerator.Field, region: Vector2i, kind: int, centre: Vector2, at: Vector2i, salt: int) -> Dictionary:
	var result := {"kind":kind,"centre":centre,"base":field.natural_steps(at.x,at.y)}
	var reach := 0.0
	if kind==NEEDLE:
		var index := mini(int(_unit(region,15,salt)*NEEDLE_FORMS.size()),NEEDLE_FORMS.size()-1)
		var form: Dictionary = NEEDLE_FORMS[index]
		result["form"] = index
		var count: Vector2i = form.count
		var parts := []
		for i in range(mini(count.x+int(_unit(region,10,salt)*(count.y-count.x+1)),count.y)):
			var offset := Vector2.ZERO if i==0 else Vector2.from_angle(_unit(region,20+i,salt)*TAU)*float(form.spread)*(1.0-SPREAD_JITTER*_unit(region,30+i,salt))
			var radius := lerpf((form.radius as Vector2).x,(form.radius as Vector2).y,_unit(region,40+i,salt))
			var height := lerpf((form.height as Vector2).x,(form.height as Vector2).y,_unit(region,50+i,salt))
			if i>0: height *= lerpf(SIDE_HEIGHT.x,SIDE_HEIGHT.y,_unit(region,70+i,salt))
			parts.append([centre.x+offset.x,centre.y+offset.y,radius,height,_unit(region,60+i,salt)*TAU,float(form.taper),float(form.tip)])
			reach = maxf(reach,offset.length()+radius*(1.0+WOBBLE))
		result["parts"] = parts
	else:
		result["radius"] = lerpf(MESA_RADIUS.x,MESA_RADIUS.y,_unit(region,11,salt))
		result["height"] = lerpf(MESA_HEIGHT.x,MESA_HEIGHT.y,_unit(region,12,salt))
		result["dir"] = Vector2.from_angle(_unit(region,13,salt)*TAU)
		result["phase"] = _unit(region,14,salt)*TAU
		reach = Vector2(float(result.radius)*(1.0+WOBBLE)+(float(result.height)/STEP+TONGUE_OVERRUN)*TONGUE_RUN,TONGUE_WIDTH*0.5).length()
	result["reach"] = reach
	result["reach_squared"] = reach*reach
	# The top stays editable.
	var tallest := float(result.get("height",0.0))
	for part: Array in result.get("parts",[]): tallest = maxf(tallest,float(part[3]))
	if int(result.base)+ceili(tallest/STEP)>TerrainEdits.MAX_HEIGHT-HEADROOM: return {"kind":NONE}
	# Only on dry ground: lakes nearby would flood a raised landmark's foot.
	var metres := field.owner.cell_metres()
	for i in range(DRY_PROBES+1):
		var probe := centre+(Vector2.ZERO if i==0 else Vector2.from_angle(TAU*i/DRY_PROBES)*reach)
		var cell := Vector2i(floori(probe.x/metres),floori(probe.y/metres))
		if field.height(cell.x,cell.y)<TerracedWorldGenerator.WATER_METRES+DRY_METRES: return {"kind":NONE}
	return result

## The landmark's height at a cell (steps, absolute), or -1 outside every
## landmark; `cache` is the calling Field's (see near).
func steps_at(generator: TerracedWorldGenerator, x: int, y: int, cache: Dictionary) -> int:
	var sites := near(generator,Vector2i(floori(float(x)/REGION_CELLS),floori(float(y)/REGION_CELLS)),cache)
	if sites.is_empty(): return -1
	var point := (Vector2(x,y)+Vector2(0.5,0.5))*generator.cell_metres()
	var best := -1
	for landmark: Dictionary in sites:
		var centre: Vector2 = landmark.centre
		if point.distance_squared_to(centre)>float(landmark.reach_squared): continue
		best = maxi(best,_needle(landmark,point) if int(landmark.kind)==NEEDLE else _mesa(landmark,point))
	return best

## A region's rolls, the single source for site() and ruin_centre: {site
## (the SITE_CHANCE roll), roll (the kind), at (cell), centre (m), salt}.
static func _rolls(generator: TerracedWorldGenerator, region: Vector2i) -> Dictionary:
	var cells := REGION_CELLS-2*MARGIN_CELLS
	var salt := generator.world_salt(SALT)
	var at := region*REGION_CELLS+Vector2i(MARGIN_CELLS,MARGIN_CELLS)+Vector2i(int(_unit(region,1,salt)*cells),int(_unit(region,2,salt)*cells))
	return {"site":_unit(region,0,salt)<SITE_CHANCE,"roll":_unit(region,3,salt),"at":at,
		"centre":(Vector2(at)+Vector2(0.5,0.5))*generator.cell_metres(),"salt":salt}

## The rolled centre (m) of a region whose site is a ruin (the share of the
## sites left by needles and mesas), clear of the spawn like every landmark;
## null for every other region. The ruin itself is props (RuinSites) within
## RUIN_REACH of it: nothing raises or flattens the ground.
static func ruin_centre(generator: TerracedWorldGenerator, region: Vector2i) -> Variant:
	var rolls := _rolls(generator,region)
	if not rolls.site or float(rolls.roll)<NEEDLE_SHARE+MESA_SHARE: return null
	if TerracedWorldGenerator.from_spawn(rolls.centre)-RUIN_REACH<SPAWN_CLEAR: return null
	return rolls.centre

static func _needle(landmark: Dictionary, point: Vector2) -> int:
	var best := -1
	for part: Array in landmark.parts:
		var offset := point-Vector2(float(part[0]),float(part[1]))
		var radius := float(part[2])*(1.0+WOBBLE*sin(offset.angle()*LOBES+float(part[4])))
		var height := float(part[3])
		var taper := float(part[5])
		# The outer share tapers: the upper rings of cells step in.
		var inside := offset.length()/radius
		if inside>1.0: continue
		var top := height if inside<1.0-taper else height*lerpf(1.0,float(part[6]),(inside-(1.0-taper))/taper)
		best = maxi(best,int(landmark.base)+floori(top/STEP))
	return best

static func _mesa(landmark: Dictionary, point: Vector2) -> int:
	var offset := point-(landmark.centre as Vector2)
	var radius := float(landmark.radius)*(1.0+WOBBLE*sin(offset.angle()*LOBES+float(landmark.phase)))
	var top := int(landmark.base)+floori(float(landmark.height)/STEP)
	if offset.length()<=radius: return top
	# The tongue: out along `dir`, a step lower every TONGUE_RUN metres.
	var dir: Vector2 = landmark.dir
	var along := offset.dot(dir)-radius
	var across := absf(offset.dot(Vector2(-dir.y,dir.x)))
	if along<0.0 or across>TONGUE_WIDTH*0.5: return -1
	var steps := top-floori(along/TONGUE_RUN)
	return steps if steps>int(landmark.base)-TONGUE_OVERRUN else -1

static func _unit(region: Vector2i, index: int, salt: int) -> float:
	return TerrainStreams.hash01(region,salt+index*INDEX_SALT)
