extends SceneTree
## What a cave holds (A4.8 caves, user 2026-10-10), headless on the data:
##   * finds: the same seed, rift and tier give the same finds; every find
##     stands on its room's floor, one per cell, away from the arrival; the
##     veins per cave keep to their tier's range and yield 4 to 16 units;
##     ores follow the depth (an easy cave only copper, iron never on the
##     first storey, silver only in the lower half, Dämmererz only on a hard
##     cave's last storey, and every hard cave has it); crystals carry the
##     rift's element;
##   * light islands: the gate, every glowing find and nothing mined;
##   * wall spots face rock, thread spots lie over open floor;
##   * spawns: the same plan again; counts within the tier's table; ids carry
##     the cave; nothing in the arrival hall; an Erzknacker at a vein of its
##     ore, a Hohlspinne in the dark on a wall or a thread, a swarm at a find;
##   * the four ores are materials (appended, never buildable, named in both
##     languages) and the light query of the structure authority answers for
##     the world's own islands as for built lights.

const SEEDS := ["1","2","3"]
const CAVES := 10
const ELEMENT := "moon"

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	_finds()
	_materials()
	_lights()
	print("CAVE FIND TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _finds() -> void:
	var dusk_caves := 0
	var hard_caves := 0
	var islands := 0
	var molchs := [0,0,0]
	for text: String in SEEDS:
		var seed := WorldSeed.create(text)
		for tier in range(CaveLayout.TIER_COUNT):
			for index in range(CAVES):
				var id := "r.%d.%d" % [index,-index]
				var label := "seed %s cave %s tier %d" % [text,id,tier]
				var layout := CaveLayout.create(seed,id,tier,ELEMENT)
				var plain := CaveLayout.create(seed,id,tier)
				check(layout.element==ELEMENT and layout.id==id and layout.rooms.hash()==plain.rooms.hash(),label+": the element shapes no rock")
				var finds := CaveFinds.create(seed,layout)
				var again := CaveFinds.create(seed,CaveLayout.create(seed,id,tier,ELEMENT))
				check(finds!=null and finds.finds.hash()==again.finds.hash() and finds.walls.hash()==again.walls.hash() and finds.threads.hash()==again.threads.hash(),label+": the same finds again")
				var storeys := int(CaveLayout.TIERS[tier].storeys)
				var cells := {}
				var veins := 0
				var dusk := 0
				for find: Dictionary in finds.finds:
					var cell: Vector2i = find.cell
					var room: Dictionary = layout.rooms[int(find.room)]
					check(not cells.has(cell) and finds.by_key(str(find.key))==find,label+": one find per cell, found by its key")
					cells[cell] = true
					var at := Vector2(find.x,find.z)
					check(layout.carved(cell.x,cell.y) and layout.level(cell.x,cell.y)==int(room.level) and int(room.kind)!=CaveLayout.LANDING,label+": a find stands on its room's floor")
					check(Vector2i(floori(at.x/CaveLayout.CELL),floori(at.y/CaveLayout.CELL))==cell,label+": inside its cell")
					check(at.distance_to(layout.arrival)>=CaveFinds.ARRIVAL_CLEAR-CaveLayout.CELL and at.distance_to(layout.exit_centre)>=CaveFinds.ARRIVAL_CLEAR-CaveLayout.CELL,label+": away from the arrival")
					check(finds.in_chunk(CaveFinds.chunk_of(find)).has(find),label+": listed in its chunk")
					match str(find.kind):
						CaveFinds.ORE:
							veins += 1
							var storey := int(find.storey)
							check(int(find.units)>=CaveFinds.UNITS.x and int(find.units)<=CaveFinds.UNITS.y,label+": a vein yields 4 to 16")
							check(MaterialRegistry.valid(str(find.ore)),label+": its ore is a material")
							check((find.normal as Vector2).dot(Vector2(TerrainRifts.VIEW_SIDE))>0.0,label+": a vein stands at a wall that faces the view")
							match str(find.ore):
								CaveFinds.IRON: check(storey>=1,label+": iron from the second storey on")
								CaveFinds.SILVER: check(storey>=1 and storey*2>=storeys,label+": silver in the lower half")
								CaveFinds.DUSK_ORE:
									dusk += 1
									check(tier==CaveLayout.TIER_COUNT-1 and storey==storeys-1 and float(find.light)==CaveFinds.DUSK_LIGHT,label+": Dämmererz glows at the bottom of a hard cave")
							if str(find.ore)!=CaveFinds.DUSK_ORE: check(float(find.light)==0.0,label+": other ore is dark")
						CaveFinds.CRYSTAL:
							islands += 1
							check(str(find.element)==ELEMENT and float(find.light)>0.0,label+": a crystal glows in the rift's element")
						_:
							islands += 1
							check(float(find.light)>0.0 and (find.normal as Vector2).is_zero_approx(),label+": a fungus or plant glows on open floor")
				check(veins<=CaveFinds.VEINS[tier].y and (veins>=CaveFinds.VEINS[tier].x or layout.attempt==CaveLayout.ATTEMPTS),label+": %d veins" % veins)
				if tier==CaveLayout.TIER_COUNT-1:
					hard_caves += 1
					if dusk>0: dusk_caves += 1
					check(dusk<=CaveFinds.DUSK_VEINS.y,label+": at most two veins of Dämmererz")
				# Light islands: the gate, the lava pools and what glows; a mined
				# vein's is gone.
				var edits := TerrainEdits.new()
				var lights := finds.lights(edits)
				var glowing := finds.finds.filter(func(find: Dictionary) -> bool: return float(find.light)>0.0)
				check(lights.size()==glowing.size()+1+layout.waters.pools.size() and str(lights[0].source)==CaveFinds.GATE and (lights[0].centre as Vector2)==layout.exit_centre,label+": the gate, the lava pools and every glowing find are light islands")
				if not finds.finds.is_empty():
					var gone: Dictionary = finds.finds[0]
					edits.remove(CaveFinds.chunk_of(gone),str(gone.key),1)
					check(finds.left(edits).size()==finds.finds.size()-1 and not finds.left(edits).has(gone),label+": a removed find is no longer left")
				for spot: Dictionary in finds.walls:
					var cell: Vector2i = spot.cell
					var behind := cell-Vector2i(spot.normal as Vector2)
					check(layout.carved(cell.x,cell.y) and layout.level(behind.x,behind.y)-layout.level(cell.x,cell.y)>=CaveLayout.WALL_STEPS,label+": a wall spot faces rock")
				for spot: Dictionary in finds.threads:
					var cell: Vector2i = spot.cell
					check(layout.wall_sides(cell.x,cell.y).is_empty() and not cells.has(cell),label+": a thread hangs over open floor")
				_spawns(seed,finds,label,molchs)
	check(dusk_caves==hard_caves,"every hard cave holds Dämmererz (%d of %d)" % [dusk_caves,hard_caves])
	check(islands>0,"caves hold light islands")
	check(molchs[0]<molchs[1] and molchs[1]<molchs[2],"harder caves hold more Kiesel-Molche (%s)" % str(molchs))

func _spawns(seed: WorldSeed, finds: CaveFinds, label: String, molchs: Array) -> void:
	var layout := finds.layout
	var plan := CaveSpawns.plan(seed,finds)
	check(plan.hash()==CaveSpawns.plan(seed,finds).hash(),label+": the same spawns again")
	var counts := {}
	var ids := {}
	var lights := finds.lights(null)
	for spawn: Dictionary in plan:
		var kind := str(spawn.kind)
		counts[kind] = int(counts.get(kind,0))+1
		check(not ids.has(spawn.spawn_id) and str(spawn.spawn_id).begins_with(kind+"@"+layout.id+":"),label+": a spawn's id carries its cave (%s)" % str(spawn.spawn_id))
		ids[spawn.spawn_id] = true
		check(int(spawn.room)!=CaveSpawns.ARRIVAL_ROOM,label+": no creature in the arrival hall")
		var at := Vector2(spawn.x,spawn.z)
		check(layout.carved(floori(at.x/CaveLayout.CELL),floori(at.y/CaveLayout.CELL)),label+": a %s stands on floor" % kind)
		match kind:
			CaveSpawns.ERZKNACKER:
				var vein := finds.by_key(str(spawn.find))
				check(str(vein.get("kind",""))==CaveFinds.ORE and str(vein.ore)==str(spawn.ore),label+": an Erzknacker lives at a vein of its ore")
			CaveSpawns.HOHLSPINNE:
				check((spawn.wall as Dictionary).is_empty()!=(spawn.thread as Dictionary).is_empty(),label+": a Hohlspinne lurks on a wall or a thread")
				check(not lights.any(func(island: Dictionary) -> bool: return (island.centre as Vector2).distance_to(at)<=float(island.radius)-CaveLayout.CELL),label+": in the dark")
			CaveSpawns.GLIMMFALTER:
				check(not finds.by_key(str(spawn.find)).is_empty() and int(spawn.count)>=CaveSpawns.SWARM.x and int(spawn.count)<=CaveSpawns.SWARM.y,label+": a swarm of 5 to 8 at a find")
	for kind: String in CaveSpawns.COUNTS:
		check(int(counts.get(kind,0))<=int(CaveSpawns.COUNTS[kind][layout.tier].y),label+": at most the tier's %s" % kind)
	if layout.attempt<CaveLayout.ATTEMPTS:
		check(int(counts.get(CaveSpawns.KIESELMOLCH,0))>=int(CaveSpawns.COUNTS[CaveSpawns.KIESELMOLCH][layout.tier].x),label+": the tier's Kiesel-Molche")
	molchs[layout.tier] += int(counts.get(CaveSpawns.KIESELMOLCH,0))

func _materials() -> void:
	DuskrootLocale.install()
	var before := MaterialRegistry.index_of("sediment_core")
	for index in range(CaveFinds.ORES.size()):
		var ore: String = CaveFinds.ORES[index]
		check(MaterialRegistry.index_of(ore)==before+1+index,ore+" is appended after the older materials")
		check(not MaterialRegistry.buildable(ore) and MaterialRegistry.COLOURS.has(ore),ore+" is an ingredient with a colour")
		check(CaveFindLook.ORE_LOOKS.has(ore),ore+" has a look")
		var names: Dictionary = DuskrootLocale.table.get("MAT_"+ore.to_upper(),{})
		check(not str(names.get("en","")).is_empty() and not str(names.get("de","")).is_empty(),ore+" is named in both languages")
	for kind: String in [CaveFinds.CRYSTAL,CaveFinds.FUNGUS,CaveFinds.PLANT]:
		check(DuskrootLocale.table.has(CaveFindLook.name_key({"kind":kind,"ore":""})),kind+" has a name for its sign")
	var memory := MatterMemory.new()
	check(memory.credit({CaveFinds.COPPER:7})==[CaveFinds.COPPER] and memory.amount(CaveFinds.COPPER)==7,"mined ore is learned and kept")

## Built lights and the world's own answer one query.
func _lights() -> void:
	var builds := StructureAuthority.new()
	builds.layer = StructureLayer.new()
	check(builds.light_islands().is_empty() and not builds.near_light(Vector3.ZERO),"no light, no island")
	builds.natural_lights = func() -> Array[Dictionary]:
		var own: Array[Dictionary] = [{"centre":Vector2(10.0,0.0),"radius":3.0,"source":"a"},{"centre":Vector2(11.0,0.0),"radius":4.0,"source":"b"}]
		return own
	check(builds.near_light(Vector3(8.0,5.0,0.0)) and not builds.near_light(Vector3(6.5,0.0,0.0)),"a point stands in an island or outside")
	check(str(builds.light_at(Vector3(10.2,0.0,0.0)).source)=="a" and str(builds.light_at(Vector3(13.5,0.0,0.0)).source)=="b","the island a point lies deepest in")
