class_name TerrainRifts
extends TerrainSites
## Rift sites (A4.8 caves, user 2026-10-09): a cave is entered through a
## rift, a tear of rift energy projected onto the terrain. One rift per
## REGION_CELLS region (about one per 250-400 m), standing everywhere: on
## open ground, on a cliff wall, or on the floor of a depth form (gorge,
## crater, sinkhole). A rift is a gate, not a hole: it changes no terrain, so
## it is no part of the generator's version.
## Its difficulty tier (0 easy .. 2 hard, CaveLayout) grows with the distance
## from the spawn and with the mountains round it; its element follows the
## climate it stands in, or any element at times. Tier and element steer its
## size, colour and look (RiftGates) and the cave behind it.
## Pure functions of the seed and the world position (sites memoised for the
## world, TerrainSites): the server and every client see the same rifts.

const REGION_CELLS := 160
## A rift's centre keeps this many cells from its region's edge, and this
## far (m) from the world's spawn.
const MARGIN_CELLS := 12
const SPAWN_KEEP := 24.0
const RIFT := 1
## Props and ground cover keep this far (m) clear of a tear beyond its half
## length; no tear with that margin is longer than CLEAR_REACH (m). A chunk
## is CHUNK_CELLS cells wide; its body carries its clearings in this meta.
const CLEAR_MARGIN := 0.4
const CLEAR_REACH := 4.5
const CHUNK_CELLS := 8
const CLEARINGS_META := "rift_clearings"
const SALT := 0x51f7
## Places a region tries (the first that fits wins).
const SITE_TRIES := 10
## Shares of regions that look for a cliff wall or a depth form's floor
## first; the rest, and regions that find neither, take open ground.
const WALL_SHARE := 0.25
const DEEP_SHARE := 0.2
const GROUND := "ground"
const WALL := "wall"
## A wall carries a rift when it rises this many steps in one piece; the
## rift's centre hangs this high over the wall's foot (m). Cells searched
## round a try for a wall.
const WALL_STEPS := 12
const WALL_HEIGHT := 1.5
const WALL_SEARCH := 6
## The side the world is always looked at from (the fixed view of
## CardinalFacing stands toward +x and +z): a wall's rift faces it.
const VIEW_SIDE := Vector2i(1,1)
## Probe points of a depth form's floor round its centre (shares of its reach).
const DEEP_PROBES := [0.0,0.2,0.4,0.6]
const DEEP_ANGLES := 8
## Open ground: neighbours within this many steps of the centre cell.
const FLAT_STEPS := 1
## Tier score: the distance (m) that counts fully as far, the weights of
## distance and mountains, the jitter, and the scores from which a rift is
## medium and hard; within NEAR (m) of the spawn every rift is easy.
const FAR := 3000.0
const FAR_WEIGHT := 0.55
const MOUNTAIN_WEIGHT := 0.5
const TIER_JITTER := 0.12
const TIER_SCORES := [0.32,0.68]
const NEAR := 260.0
## Half length and half width (m) per tier, and their variation (share).
const SIZES := [Vector2(1.5,0.5),Vector2(2.1,0.68),Vector2(2.8,0.9)]
const SIZE_VARIATION := 0.15
## The broken ground's reach round a hard rift (m; dr_world_rift_gate.gdshader).
const CRACK_REACH := 1.3
## Elements at home in a climate; a rift takes one of them, or with
## ANY_SHARE any element.
const ELEMENTS := ["flame","frost","water","earth","nature","sun","moon","star"]
const CLIMATE_ELEMENTS := {
	"snow":["frost","moon"],"desert":["sun","flame"],"swamp":["water","nature"],"forest":["nature","earth"],
	"grove":["nature","star"],"stone":["earth","moon"],"grass":["nature","sun","water"],
}
const ASH_ELEMENTS := ["flame","earth"]
const ANY_SHARE := 0.3
## Hash indices of a site's values (TerrainSites.unit); a try's position is
## V_TRY + try * 2 and + 1.
enum {V_MOUNT, V_TIER, V_ELEMENT, V_ANY, V_ANGLE, V_SEED, V_LENGTH, V_WIDTH, V_TRY}

func region_cells() -> int:
	return REGION_CELLS

## The id of a region's rift: its cave's name in saves and seeds.
static func id_of(region: Vector2i) -> String:
	return "r.%d.%d" % [region.x,region.y]

## The region of a rift id, or null for anything else.
static func region_from_id(id: String) -> Variant:
	var parts := id.split(".")
	if parts.size()!=3 or parts[0]!="r" or not parts[1].is_valid_int() or not parts[2].is_valid_int(): return null
	var region := Vector2i(int(parts[1]),int(parts[2]))
	return region if id_of(region)==id else null

## The rift of `id` in this world, {kind: NONE} without one.
func by_id(generator: TerracedWorldGenerator, id: String) -> Dictionary:
	var region: Variant = region_from_id(id)
	return site(generator,region) if region!=null else {"kind":NONE}

## The rifts whose centre lies within `reach` (m) of a ground point.
func within(generator: TerracedWorldGenerator, point: Vector2, reach: float) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var span := REGION_CELLS*generator.cell_metres()
	var low := Vector2i(floori((point.x-reach)/span),floori((point.y-reach)/span))
	var high := Vector2i(floori((point.x+reach)/span),floori((point.y+reach)/span))
	for ry in range(low.y,high.y+1):
		for rx in range(low.x,high.x+1):
			var rift := site(generator,Vector2i(rx,ry))
			if int(rift.kind)!=NONE and (rift.centre as Vector2).distance_to(point)<=reach: result.append(rift)
	return result

## The clearings ([x, z, radius], m) of the rifts reaching into chunk `coord`:
## nothing grows or stands on a tear. Pure data, computed in the chunk's
## generation job (a region's site costs too much for the main thread) and
## kept with its body (meta CLEARINGS_META).
func clearings(generator: TerracedWorldGenerator, coord: ChunkCoord) -> Array:
	var result := []
	var half := generator.cell_metres()*CHUNK_CELLS*0.5
	var middle := Vector2(coord.x*2.0+1.0,coord.y*2.0+1.0)*half
	for rift: Dictionary in within(generator,middle,half*sqrt(2.0)+CLEAR_REACH):
		var centre: Vector2 = rift.centre
		result.append([centre.x,centre.y,float((rift.size as Vector2).x)+CLEAR_MARGIN])
	return result

## Whether the ground point (x, z) lies in one of `cleared` (see clearings).
static func clears(cleared: Array, x: float, z: float) -> bool:
	for clearing: Array in cleared:
		if Vector2(x-float(clearing[0]),z-float(clearing[1])).length()<float(clearing[2]): return true
	return false

## The site of a region: {kind, id, centre (m), reach (m), mount (GROUND or
## WALL), origin (the tear's centre), normal (UP on the ground, out of a
## wall), along (the tear's long axis), size (half length, half width, m),
## seed (its zigzag), tier, element, climate}; kind NONE without one.
func _build(generator: TerracedWorldGenerator, region: Vector2i) -> Dictionary:
	var salt := generator.world_salt(SALT)
	var field := TerracedWorldGenerator.Field.new(generator)
	var mount := unit(region,V_MOUNT,salt)
	var wants := WALL if mount<WALL_SHARE else ("deep" if mount<WALL_SHARE+DEEP_SHARE else GROUND)
	var metres := generator.cell_metres()
	var fallback := {}
	for attempt in range(SITE_TRIES):
		var cells := REGION_CELLS-2*MARGIN_CELLS
		var at := region*REGION_CELLS+Vector2i(MARGIN_CELLS,MARGIN_CELLS)+Vector2i(int(unit(region,V_TRY+attempt*2,salt)*cells),int(unit(region,V_TRY+attempt*2+1,salt)*cells))
		var found := {}
		if wants==WALL: found = _wall(field,at,metres)
		elif wants=="deep": found = _deep(generator,field,region,at,metres)
		if found.is_empty() and fallback.is_empty() and _open(field,at):
			fallback = {"mount":GROUND,"cell":at,"origin":Vector3((at.x+0.5)*metres,float(field.level(at.x,at.y))*TerracedWorldGenerator.STEP_METRES,(at.y+0.5)*metres),"normal":Vector3.UP}
			if wants==GROUND: found = fallback
		if not found.is_empty(): return _finish(field,region,found,salt)
	return _finish(field,region,fallback,salt) if not fallback.is_empty() else {"kind":NONE}

## Dry, level ground with no stream, away from the spawn.
static func _open(field: TerracedWorldGenerator.Field, at: Vector2i) -> bool:
	if field.holds_lake(at.x,at.y) or field.stream(at.x,at.y)>0: return false
	var metres := field.owner.cell_metres()
	if TerracedWorldGenerator.from_spawn((Vector2(at)+Vector2(0.5,0.5))*metres)<SPAWN_KEEP: return false
	var own := field.level(at.x,at.y)
	for dy in range(-1,2):
		for dx in range(-1,2):
			if field.holds_lake(at.x+dx,at.y+dy) or field.stream(at.x+dx,at.y+dy)>0 or absi(field.level(at.x+dx,at.y+dy)-own)>FLAT_STEPS: return false
	return true

## The nearest wall round `at` that carries a rift: open ground at its foot
## and WALL_STEPS of rock over it on one side.
static func _wall(field: TerracedWorldGenerator.Field, at: Vector2i, metres: float) -> Dictionary:
	for ring in range(WALL_SEARCH+1):
		for dy in range(-ring,ring+1):
			for dx in range(-ring,ring+1):
				if maxi(absi(dx),absi(dy))!=ring: continue
				var foot := at+Vector2i(dx,dy)
				if not _open(field,foot): continue
				var own := field.level(foot.x,foot.y)
				for dir: String in TerracedWorldGenerator.DIRS:
					var step: Vector2i = TerracedWorldGenerator.DIRS[dir]
					# The wall's own cell stands one past the foot's level neighbour
					# (the foot is open ground: its ring is level).
					# A tear on a wall that faces away from the view is never seen.
					if step.x*VIEW_SIDE.x+step.y*VIEW_SIDE.y>=0: continue
					var rock := foot+step*2
					if field.level(rock.x,rock.y)-own<WALL_STEPS or field.level(rock.x+step.x,rock.y+step.y)-own<WALL_STEPS: continue
					var face := (Vector2(foot)+Vector2(0.5,0.5)+Vector2(step)*1.5)*metres
					return {"mount":WALL,"cell":foot,"origin":Vector3(face.x,float(own)*TerracedWorldGenerator.STEP_METRES+WALL_HEIGHT,face.y),"normal":Vector3(-step.x,0.0,-step.y)}
	return {}

## Open ground of the rift's `region` on the floor of the depth form whose
## region holds `at`.
static func _deep(generator: TerracedWorldGenerator, field: TerracedWorldGenerator.Field, region: Vector2i, at: Vector2i, metres: float) -> Dictionary:
	var depths := generator.depth_sites()
	var form := depths.site(generator,depths.region_of(at.x,at.y))
	if int(form.kind)==TerrainDepths.NONE or int(form.kind)==TerrainDepths.LAKE: return {}
	for share: float in DEEP_PROBES:
		for index in range(1 if share==0.0 else DEEP_ANGLES):
			var point: Vector2 = (form.centre as Vector2)+Vector2.from_angle(TAU*index/DEEP_ANGLES)*float(form.reach)*share
			var cell := Vector2i(floori(point.x/metres),floori(point.y/metres))
			if generator.rift_sites().region_of(cell.x,cell.y)!=region or field.form_at(cell.x,cell.y).x==TerrainDepths.NO_CARVE or not _open(field,cell): continue
			return {"mount":GROUND,"cell":cell,"origin":Vector3((cell.x+0.5)*metres,float(field.level(cell.x,cell.y))*TerracedWorldGenerator.STEP_METRES,(cell.y+0.5)*metres),"normal":Vector3.UP}
	return {}

func _finish(field: TerracedWorldGenerator.Field, region: Vector2i, found: Dictionary, salt: int) -> Dictionary:
	var cell: Vector2i = found.cell
	var origin: Vector3 = found.origin
	var normal: Vector3 = found.normal
	var centre := Vector2(origin.x,origin.z)
	var climate := field.climate(cell.x,cell.y)
	var tier := tier_at(TerracedWorldGenerator.from_spawn(centre),field.shape(cell.x,cell.y).y,unit(region,V_TIER,salt))
	var homes: Array = ASH_ELEMENTS if climate==TerrainAsh.BIOME else CLIMATE_ELEMENTS.get(climate,ELEMENTS)
	if unit(region,V_ANY,salt)<ANY_SHARE: homes = ELEMENTS
	var element: String = homes[mini(int(unit(region,V_ELEMENT,salt)*homes.size()),homes.size()-1)]
	var base: Vector2 = SIZES[tier]
	var size := Vector2(base.x*(1.0+(unit(region,V_LENGTH,salt)*2.0-1.0)*SIZE_VARIATION),base.y*(1.0+(unit(region,V_WIDTH,salt)*2.0-1.0)*SIZE_VARIATION))
	# A wall's tear runs along the wall, leaning; a lying one any way.
	var angle := unit(region,V_ANGLE,salt)*TAU
	var along := Vector3(cos(angle),0.0,sin(angle))
	if normal!=Vector3.UP:
		var flat := normal.cross(Vector3.UP)
		along = (flat*cos(angle*0.5)+Vector3.UP*absf(sin(angle*0.5))*0.6).normalized()
	return {"kind":RIFT,"id":id_of(region),"centre":centre,"reach":size.x+CRACK_REACH,"mount":found.mount,"cell":cell,"origin":origin,
		"normal":normal,"along":along,"size":size,"seed":unit(region,V_SEED,salt),"tier":tier,"element":element,"climate":climate}

## The tier of a rift `distance` m from the spawn in mountains of `mask`
## (the relief's mountain mask, 0 .. 1), with its region's `roll`.
static func tier_at(distance: float, mask: float, roll: float) -> int:
	if distance<NEAR: return 0
	var score := clampf(distance/FAR,0.0,1.0)*FAR_WEIGHT+clampf(mask,0.0,1.0)*MOUNTAIN_WEIGHT+(roll*2.0-1.0)*TIER_JITTER
	return 0 if score<float(TIER_SCORES[0]) else (1 if score<float(TIER_SCORES[1]) else 2)
