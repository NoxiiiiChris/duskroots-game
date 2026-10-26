extends SceneTree
## A flame boss hall's lava channel (A4.8 boss rooms BR6, user 2026-10-25),
## headless:
##   * every flame cave of a sample (layout version 2, medium and hard) has
##     its channel: stretches of cardinal steps on the hall's floor along its
##     far two thirds, off the seal's sector, each a lava trace of the cave's
##     waters that ends in no basin, its cells in the lava zone with the ash
##     ring round them;
##   * on the generator its cells are lava and no other lava lies in the hall
##     (no basin), and the cave's dry floor still walks from the arrival;
##   * the room's pieces keep off it and its three vents stand (its light);
##   * earth and frost rooms and version 1 caves hold no channel.

const SEEDS := ["1","7"]
const RIFTS := 6
## How many of the flame caves are walked on the generator.
const WALKED := 4
## A channel cell's middle may lie this far off the far arc (its way follows
## the band in cells).
const CELL_ARC_DEG := 10.0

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
	var walked := 0
	var channels := 0
	for seed_name: String in SEEDS:
		var seed := WorldSeed.create(seed_name)
		for tier in range(CaveChamber.FROM_TIER,CaveLayout.TIER_COUNT):
			for index in range(RIFTS):
				var id := "r.%d.%d" % [index*7-11,index*2-5]
				var label := "seed %s rift %s tier %d" % [seed_name,id,tier]
				var cave := CaveLayout.create(seed,id,tier,CaveWaters.FLAME)
				if cave==null or cave.boss<0:
					check(false,label+": a flame cave with its boss hall")
					continue
				channels += 1
				_channel(seed,cave,label,walked<WALKED)
				walked += 1
				for element: String in ["earth","frost"]:
					var other := CaveLayout.create(seed,id,tier,element)
					check(other!=null and other.waters.channel.is_empty() and _channel_records(other).is_empty(),"%s %s: no channel" % [label,element])
				var first := CaveLayout.create(seed,id,tier,CaveWaters.FLAME,CaveLayout.FIRST_VERSION)
				check(first!=null and first.waters.channel.is_empty() and _channel_records(first).is_empty(),label+" version 1: no channel")
	check(channels>0,"flame caves with a boss hall were planned (%d)" % channels)
	print("BOSS CHANNEL TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _channel(seed: WorldSeed, cave: CaveLayout, label: String, walk: bool) -> void:
	var hall: Dictionary = cave.rooms[cave.boss]
	var centre: Vector2 = hall.centre
	var spec: Dictionary = BossRoomKit.ROOMS[BossRoomKit.template_of(cave.element)]
	var seal := (-cave.seal_inward).angle()
	var records := _channel_records(cave)
	check(not records.is_empty() and not cave.waters.channel.is_empty(),label+": its channel (%d stretches)" % records.size())
	var cells := 0
	for record: Dictionary in records:
		var way: Array = record.cells
		cells += way.size()
		check(bool(record.lava) and not bool(record.get("basin",true)),label+": a lava trace that ends in no basin")
		check(way.size()>=CaveBossChannel.MIN_CELLS,label+": a stretch of %d cells" % way.size())
		var steps := true
		var placed := true
		for index in range(way.size()):
			var cell: Vector2i = way[index]
			if index>0: steps = steps and absi(cell.x-way[index-1].x)+absi(cell.y-way[index-1].y)==1
			var middle := (Vector2(cell)+Vector2(0.5,0.5))*CaveLayout.CELL
			var offset := middle-centre
			placed = placed and cave.carved(cell.x,cell.y) and cave.level(cell.x,cell.y)==int(hall.level) and cave.in_boss(middle)
			placed = placed and absf(angle_difference(offset.angle(),BossRoom.FAR.angle()))<=deg_to_rad(float(spec.lava)+CELL_ARC_DEG)
			placed = placed and absf(angle_difference(offset.angle(),seal))>deg_to_rad(BossRoom.SEAL_SECTOR+BossRoom.LAVA_SEAL_MARGIN-CELL_ARC_DEG)
			placed = placed and cave.waters.lava_zone.has(cell)
		check(steps,label+": its way steps cardinally")
		check(placed,label+": on the hall's floor in the far arc, in the lava zone")
	check(cells==cave.waters.channel.size(),label+": the waters name its cells")
	# The seal's side stays dry, and the ash ring lies round it.
	check(not cave.waters.lava_zone.has(CaveLayout.cell_at(cave.seal_centre)),label+": the seal's side stays dry")
	var ringed := true
	for cell: Vector2i in cave.waters.channel:
		for dy in range(-1,2):
			for dx in range(-1,2): ringed = ringed and cave.waters.ash_ring.has(cell+Vector2i(dx,dy))
	check(ringed,label+": the ash ring round it")
	# The room's pieces keep off it, its vents stand.
	var room := BossRoom.plan(seed,cave)
	var vents := 0
	for prop: Dictionary in room.get("props",[]):
		if str(prop.prop)=="lava_vent": vents += 1
		check(not cave.waters.liquid(CaveLayout.cell_at(Vector2(prop.x,prop.z))),label+": %s stands off the channel" % prop.prop)
	check(vents==(spec.places as Array).filter(func(place: Dictionary) -> bool: return "lava_vent" in place.props).size(),label+": its %d vents stand" % vents)
	check(Array(room.get("lava",[]))==Array(cave.waters.channel),label+": the room plan's lava is the channel")
	if walk: _generated(seed,cave,label)

## On the generator: the channel's cells are lava, no other lava lies in the
## hall (no basin), and the dry floor walks from the arrival.
func _generated(seed: WorldSeed, cave: CaveLayout, label: String) -> void:
	var generator := TerracedWorldGenerator.create(seed,WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)
	generator.cave = cave
	generator.cave_id = cave.id
	var field := TerracedWorldGenerator.Field.new(generator)
	var channel := {}
	for cell: Vector2i in cave.waters.channel: channel[cell] = true
	var missing := 0
	var stray := 0
	var floors := {}
	var closed := cave.waters.behind.duplicate()
	for cell: Vector2i in cave.cells():
		floors[cell] = field.level(cell.x,cell.y)
		var lava := field.stream_info(cell.x,cell.y).has("lava")
		if field.is_water(cell.x,cell.y) or lava: closed[cell] = true
		if channel.has(cell) and not lava: missing += 1
		if lava and not channel.has(cell) and cave.in_boss((Vector2(cell)+Vector2(0.5,0.5))*CaveLayout.CELL): stray += 1
	check(missing==0,label+": every channel cell is lava (%d not)" % missing)
	check(stray==0,label+": no other lava in the hall, no basin (%d cells)" % stray)
	var seen := CaveWaterRoute.reached(cave,closed,floors,{})
	check(CaveWaterRoute.all_dry(cave.cells().size(),closed,floors,seen),label+": the dry floor still walks from the arrival")

static func _channel_records(cave: CaveLayout) -> Array:
	return cave.waters.traces.filter(func(record: Dictionary) -> bool: return str(record.key).contains(":%s:" % CaveBossChannel.KIND))
