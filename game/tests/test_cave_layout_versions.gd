extends SceneTree
## The caves' layout versions (A4.8 boss rooms, user 2026-10-18/24), headless
## on the data:
##   * version 1 is unchanged: the whole plan of a fixed set of rifts (layout,
##     waters, finds, the warden's chamber, the spawns) hashes as it did before
##     version 2 existed (GOLDEN, recorded on main 14f2f5f43 with `-- --record`);
##   * every medium and hard cave of version 2 ends in its boss hall (22 to
##     26 m across, the deepest floor, entered only through the anteroom's neck
##     past the seal, dry but for a flame hall's lava channel and its ash
##     ring (CaveBossChannel), without finds and spawn sites, its chamber), with no
##     fallback in the sample; an easy cave is built as version 1 built it;
##   * versions the game does not know make no cave;
##   * the version file of a cave's folder (CaveVersion): the newest without a
##     saved folder, 1 for a folder saved before versions, written once, never
##     written over, a short write never moved in, unknown and damaged ones
##     refused, known to world deletion.
##
## Run: Godot --path game --headless --script res://tests/test_cave_layout_versions.gd
## (`-- --record` prints the version 1 hashes of the current code instead).

const CavePlanTest := preload("res://tests/test_cave_plan.gd")

const SEEDS := ["1","7","42"]
const ELEMENTS := ["","flame","water","frost","earth","nature","sun","moon","star"]
## Version 2 caves per seed and tier, the outline samples of a hall's rim,
## the hall's span (m, user 2026-10-18) and how far past the seal the probes
## lie (m).
const BOSS_RIFTS := 20
const RIM_SAMPLES := 72
const ACROSS := Vector2(22.0,26.0)
const SPAN_SLACK := 0.001
const SEAL_PROBE := 0.5
## Case label -> SHA-256 of the plan's summary (CavePlanTest._summary) as
## var_to_bytes.
const GOLDEN := {
	"1|r.-5.0|0|":"afbae9191afb3bcfc6fd355e300d6e238f8dd2b954727c920ec45d31a5739776",
	"1|r.-3.1|0|flame":"9b81c99697854059d5897e75093360680e523e4dc4ef1a1b3611b79022a2639f",
	"1|r.-1.2|0|water":"b626464ed0a85be83d05bc7c09dc81597eed4cc4f1f839d4283415d6a30bf882",
	"1|r.1.3|0|frost":"092745db2e8401aa9d47d77583228181ae533d70c4485893705724733f9c8c95",
	"1|r.3.4|0|earth":"27674065faaa3ccf46424eda965b02b6964de6b05629eab5d7d3433e97e2d5a4",
	"1|r.5.5|0|nature":"75b44c7d8a880e74daadae3fa9973474f0562fa1b2a0b5db2a8c8c25ecaf281a",
	"1|r.7.6|0|sun":"493c1dbc817baef80913a686d4d098ae53c62f8b6b578b0cfca820465f59a8de",
	"1|r.9.7|0|moon":"2eb5eae8246ee177d4b6f347b2a3476ccad0afa625fa57de3f3cc6d1a60b513e",
	"1|r.11.8|0|star":"4a1061cc755b2879309d2da10ed1bf38d7702c7578ebfa0831b33cdbeaf8f02c",
	"1|r.-5.0|1|":"7a784e3a9587103acc84a4a5cd2e5f4d1d5a4b027f60502243aa5388ace51788",
	"1|r.-3.1|1|flame":"4dae4ba4680aa5af5e4142b8c03d1801810589295c865190dca2e6bc730fd2c6",
	"1|r.-1.2|1|water":"cd311387a342ee7c9d8b1914070046a18b681e8a8cca60a3254635ca5707c1f8",
	"1|r.1.3|1|frost":"428211530b38e03c2711995ac0fd2a7b28bb4ec451feb75c55097a213729f779",
	"1|r.3.4|1|earth":"9cdeafc0ea98f11d78064481e57d2af63e38b12d9c03f1ddba9b2db9c45b087a",
	"1|r.5.5|1|nature":"4b7e09321b3b14bac3f2e5d24c4aba3266b5adffd8bd206e635dcbdd3913a169",
	"1|r.7.6|1|sun":"1f121d9a4ad1d8dac7d1d9a933b4ee675f16d7080f6d5dd2a80143c46a267d24",
	"1|r.9.7|1|moon":"f71daeabf31aa1aca8e0c7973c45aea0e5b2c0d4cbce6d0589c3c5236b744860",
	"1|r.11.8|1|star":"2882cb3fdf6ccd4b87798b3459d1d059ce0163d9a181c753171f6eb64a8b4230",
	"1|r.-5.0|2|":"0fd7b4a07f66bc8af6854d7bdf307f7ab1bd331b0c6b4cad8aa30326c3c6e7c6",
	"1|r.-3.1|2|flame":"a57f15912440c83bede4f636fdc95910119fed16c92fbf2c638472129f055023",
	"1|r.-1.2|2|water":"bae3fc334d17fae4385c434b5b20a7cca4b2582bde5af79a35522bb13e78ca4c",
	"1|r.1.3|2|frost":"e740694bc3c05a0a3b1982ca9ac845f03f1ab391059f7c1329c7792755775fb8",
	"1|r.3.4|2|earth":"1668c8f2e9f6d63de6a3ef832cde8a891b913b983e90aca301611cf0b972494d",
	"1|r.5.5|2|nature":"4bf2d3117475fef732713679681be8abead13c10d0bc5e427e134884e18c0868",
	"1|r.7.6|2|sun":"1e154f09e2876717fe1f546e888e9de619976617bf70174768011d4dbf505276",
	"1|r.9.7|2|moon":"db87e0c967736468b6a70c29abcde076d75bdeb70510ecd0f67a8c25063b52c4",
	"1|r.11.8|2|star":"f1f5ecfc86d3c27554ade117f2b360181316b21b173210381a0c8f2f28241bcc",
	"7|r.-4.-3|0|":"4b270d10236a62db887ce0ff1db50d8988c1d9beea1c5e20e444c8ff96baa762",
	"7|r.-2.-2|0|flame":"f03d7fce15373f149d453b7f3d8820e5b1ac697cb640f7556768c594335c4336",
	"7|r.0.-1|0|water":"7c839b036b65241be3bdb886596853c405f02f12be483ae6a0d6a94b595bac70",
	"7|r.2.0|0|frost":"884430218c1c7c35919656d857886c67b2c42c99b4d6149401d28a0909f64b34",
	"7|r.4.1|0|earth":"05ba097e2ba279d42b34551b370bdae3bb452414fa374f67d78d8900c6887039",
	"7|r.6.2|0|nature":"ae2022b8a8e747f9db5554dfda464200f2b6ef2dfe0f9a412e55563f3a33c75c",
	"7|r.8.3|0|sun":"095a81212fac087ed1f8836393d697a341c104a695156e909cc3a3da54226692",
	"7|r.10.4|0|moon":"73ea9374501a0fce8a40b7ddaf8bf9786b16b3e87551eb0d067972ea28445fbe",
	"7|r.12.5|0|star":"23f900a6745082f89cd546cd9d36005e07b491cc00b6faa2f8dc4c7fffe33d9b",
	"7|r.-4.-3|1|":"35eda8fa7e7671af13445bf26b1558ffd91ce8ff2f7d13e60ef345a6404d3fbb",
	"7|r.-2.-2|1|flame":"f375ed990a4558d5691e26a35e8f0c8fd36a4d8067a0c228ce4534729e01d9a8",
	"7|r.0.-1|1|water":"4578bf1233e860850d694713c23d5a51b46df65986d0a1418f62f426d5e48edd",
	"7|r.2.0|1|frost":"a8854af9cf42a8e5ab2fe5c41f7e6f309c6b7051be8f61cfe2146d0bcdaf3d13",
	"7|r.4.1|1|earth":"773a0dab2b1b729156e80dd301e44b85757e4630c98ef26065d443f7e634bd49",
	"7|r.6.2|1|nature":"04968a557d771ade18b30912a0f061ea18ce8062b7aab3cd9c0c33387aaff633",
	"7|r.8.3|1|sun":"c2d75cd15f95a95f616c4b7506333eb4353c442a7480509e76e4905d98dd55c8",
	"7|r.10.4|1|moon":"7b6f39d330d4a15e8b67e528c7c695e02ca7b1c97dc02484c73ac37e0ab0ad12",
	"7|r.12.5|1|star":"07e518d8689a0906016de79090d8e376e64ce7b83e64f9af57ced34536f01f05",
	"7|r.-4.-3|2|":"ce0ace39a64218e9e30ea385b5288b1e0f5e1d8e7fa732fb3d6fc184de42d297",
	"7|r.-2.-2|2|flame":"6dd3dd682a2dca2a40c0fcab39510e6df1ef11479ceefab45d410fc3dfd50ff3",
	"7|r.0.-1|2|water":"fbb335226d833e4e9d7c9d8238afcd8879743d0daae07c1b279ba58f42ad3304",
	"7|r.2.0|2|frost":"73a94f780648b01d15185016f0af8d4c2a79d41f3c4cff3cf4cf60e741cd876a",
	"7|r.4.1|2|earth":"ef59b2e64b3661d8dd6b9de0dced3836dd9753744f74214d6cd18370a1ae61de",
	"7|r.6.2|2|nature":"ee09ebf7a7a95586859c5c0ff5e74a9368440dbba3d34882eb3843f12c6c722b",
	"7|r.8.3|2|sun":"e487bdcb2b8647b0188a569b8f48f3528a5b025e05359055a9bf643e00a8c551",
	"7|r.10.4|2|moon":"dbcb501f0dfce4904ae9b50ef9ee43439724444912eaa553defd3c8d424afa70",
	"7|r.12.5|2|star":"e43fc7b03d7a7a5fc0ac107f38643e69bd6c499ef805869fdecdeec150fda73c",
	"42|r.-3.-6|0|":"c16e7914895a497a31b0e6406eb6349905ab183f5a21ffc1f37e2525ab632213",
	"42|r.-1.-5|0|flame":"dd7b49bbb0a3a0ed82652fe8ca69bbcfeb8da0945633931652d48f1c8e9b18a1",
	"42|r.1.-4|0|water":"d33f85d9944e313a16065644e3135979a25987c518376dd08f66bc5be9431767",
	"42|r.3.-3|0|frost":"d32a3c9896e0f1f1cf38159467ae34956b9d5949b19ed0a8e78efa8c0b7c4320",
	"42|r.5.-2|0|earth":"951f889e335eb5bb417679b8f3f697256b1e18d026c7fc7eb7cee59a113b0bef",
	"42|r.7.-1|0|nature":"9801014fbfd1937d9edc365ce566ad30ba6b063b4975d830fab67ca20a33dff5",
	"42|r.9.0|0|sun":"2f4d05522b34ca0a2881ac4a7e03a0ff87174fb43659781aebdf57ca25707c85",
	"42|r.11.1|0|moon":"701f0ef867cf74c850e689367480a98189ce3aebc49cab1cf1e5d6ad67dd0877",
	"42|r.13.2|0|star":"45c34b2cb20c896179a7e3798b387bc7e74103f9a2a881f09abcc5768a49a9a2",
	"42|r.-3.-6|1|":"9b46e135df0a80e238508d905a341d71d88ccbb3322aea99fe45e5f969033f0c",
	"42|r.-1.-5|1|flame":"1d14462ab50b99f553e34791e9722f7f536376e87abd50380d3858c1c89bb0d0",
	"42|r.1.-4|1|water":"2ed70f55062bd37d77bd3ff674b4bf789224f3d16be30c9b137559030772ac90",
	"42|r.3.-3|1|frost":"4fb032dba16c5fc9f7114eeebd1a8c92c557c6d0f263626653a6a5e570f4ab95",
	"42|r.5.-2|1|earth":"87d459861672112519afdf59246da49c36ec7fd5d24e608d68889d401603e783",
	"42|r.7.-1|1|nature":"72ae23e97203f9c3946b0b69f9e93f82d61da402cb221fb97b7be319a32a0cd7",
	"42|r.9.0|1|sun":"70c521fd6d42865b4245abcc2a33ce6e560bffeeea0807a3e3bf0a14483db21d",
	"42|r.11.1|1|moon":"d4b35d48af17e7713937cb6c876680fe1130999a502d1bb7e1bd19e73165dae6",
	"42|r.13.2|1|star":"4bea03a10addfec1af0f8c9164f0c1b741a2446f2e9ecd1f2bda9c7696445503",
	"42|r.-3.-6|2|":"1ed9607d07851b13152e2038bfdfb292948c28323415fdb521b40710e1d1cf26",
	"42|r.-1.-5|2|flame":"24561c801fa28eb3d2edded8a7e7b5e6c3a9819ccbdc63afdb420f2476cef675",
	"42|r.1.-4|2|water":"5959927f1948bf20457e1fa68daa08ecf4b88289d93e5521927e58ac4e2cfe84",
	"42|r.3.-3|2|frost":"883129e1213f31a57d80e8caa1752b8c039060d5bea539f920721e26567f90c1",
	"42|r.5.-2|2|earth":"7665673783ae9caf881856fd4564bc81791946e3a1874062c58aa0d9a3415e15",
	"42|r.7.-1|2|nature":"45978eac4e22800325be2746490feef60d35c97380d6516fbd45119c3a2a14aa",
	"42|r.9.0|2|sun":"f574e57b5fbb580a7cfaaeccdcd39feb813f2bc2dd398a14c855864317c7f95e",
	"42|r.11.1|2|moon":"51c7f28761f5701c01b86d8fd8302967150a6bdf6e5a8ce159b5037163ac346a",
	"42|r.13.2|2|star":"251ae871da3c090d4fd62e63738fdf09742fb808ec7129d6f845be890065aec4",
}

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
	var record := OS.get_cmdline_user_args().has("--record")
	var lines: PackedStringArray = []
	for entry: Dictionary in cases():
		var plan := CavePlan.make(WorldSeed.create(entry.seed),entry.id,entry.tier,entry.element,CavePlanTest._origin(entry),CaveLayout.FIRST_VERSION)
		var label := "%s|%s|%d|%s" % [entry.seed,entry.id,entry.tier,entry.element]
		var digest := "" if plan==null else digest_of(CavePlanTest._summary(plan))
		if record: lines.append("\t\"%s\":\"%s\"," % [label,digest])
		else: check(GOLDEN.has(label) and str(GOLDEN[label])==digest,label+": the version 1 plan is the one recorded before version 2")
	if record:
		print("\n".join(lines))
		quit(0)
		return
	_boss_halls()
	_easy_caves()
	_refused()
	_version_file()
	print("CAVE LAYOUT VERSION TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

## Every medium and hard cave of version 2 ends in its boss hall: 22 to 26 m
## across, the cave's deepest floor, walked into only through the anteroom's
## neck and the seal on its rim, with no find, spawn site or water of the
## cave's own rolls in the hall or the anteroom; its chamber is the boss hall.
func _boss_halls() -> void:
	var fallbacks := 0
	for seed_index in range(SEEDS.size()):
		var seed := WorldSeed.create(SEEDS[seed_index])
		for tier in range(CaveChamber.FROM_TIER,CaveLayout.TIER_COUNT):
			for index in range(BOSS_RIFTS):
				var element: String = ELEMENTS[index%ELEMENTS.size()]
				var id := "r.%d.%d" % [index*3-17+seed_index,(index*7)%23-11]
				var label := "seed %s rift %s tier %d '%s'" % [SEEDS[seed_index],id,tier,element]
				var plan := CavePlan.make(seed,id,tier,element,Vector2.ZERO)
				if plan==null:
					check(false,label+": a version 2 plan")
					continue
				var layout := plan.layout
				if layout.attempt>=CaveLayout.ATTEMPTS: fallbacks += 1
				check(layout.version==CaveLayout.VERSION and layout.boss>=0 and layout.ante>=0,label+": a boss hall and its anteroom")
				if layout.boss<0 or layout.ante<0: continue
				var hall: Dictionary = layout.rooms[layout.boss]
				var ante: Dictionary = layout.rooms[layout.ante]
				check(int(hall.kind)==CaveLayout.BOSS and int(ante.kind)==CaveLayout.ANTE and int(hall.from)==layout.ante,label+": the hall is entered from its anteroom")
				var narrowest := INF
				var widest := 0.0
				for step in range(RIM_SAMPLES):
					var rim := CaveLayout.rim_of(hall,Vector2.from_angle(TAU*step/RIM_SAMPLES))
					narrowest = minf(narrowest,rim)
					widest = maxf(widest,rim)
				check(narrowest*2.0>=ACROSS.x-SPAN_SLACK and widest*2.0<=ACROSS.y+SPAN_SLACK,label+": 22 to 26 m across (%.1f to %.1f)" % [narrowest*2.0,widest*2.0])
				check(layout.connected() and layout.sealed(),label+": every cell walks and the hall is entered only through the neck")
				check(layout.rooms.all(func(room: Dictionary) -> bool: return int(room.level)>=int(hall.level)),label+": the hall's floor is the cave's deepest")
				var inside := layout.seal_centre+layout.seal_inward*SEAL_PROBE
				var outside := layout.seal_centre-layout.seal_inward*SEAL_PROBE
				check(layout.in_boss(inside) and not layout.in_boss(outside),label+": the seal lies on the hall's rim")
				check(_carved(layout,inside) and _carved(layout,outside) and _carved(layout,ante.centre),label+": the neck and the anteroom are floor")
				check(is_equal_approx(absf(layout.seal_along.dot(layout.seal_inward)),0.0),label+": the seal lies across the neck")
				var in_room := func(point: Vector2) -> bool: return layout.in_boss(point) or point.distance_to(ante.centre)<=float(ante.radius)*(1.0+CaveLayout.WOBBLE)
				check(not plan.finds.finds.any(func(find: Dictionary) -> bool: return int(find.room) in [layout.boss,layout.ante] or in_room.call(Vector2(find.x,find.z))),label+": no find in the hall or the anteroom")
				check(not plan.spawns.any(func(spawn: Dictionary) -> bool: return in_room.call(Vector2(spawn.x,spawn.z))),label+": no spawn site in the hall or the anteroom")
				var channel := {}
				for cell: Vector2i in layout.waters.channel:
					for dy in range(-CaveWaterPlan.ASH_RING,CaveWaterPlan.ASH_RING+1):
						for dx in range(-CaveWaterPlan.ASH_RING,CaveWaterPlan.ASH_RING+1): channel[cell+Vector2i(dx,dy)] = true
				var wet := 0
				for cell: Vector2i in layout.cells():
					var middle := (Vector2(cell)+Vector2(0.5,0.5))*CaveLayout.CELL
					if in_room.call(middle) and layout.waters.wet(cell) and not channel.has(cell) and not (layout.waters.behind.has(cell) and layout.in_boss(middle)): wet += 1
				check(wet==0,label+": the hall and the anteroom stay dry but for the channel (%d wet cells)" % wet)
				var chamber := plan.chamber
				check(int(chamber.get("room",-1))==layout.boss and chamber.get("seal")==layout.seal_centre and int(chamber.get("ante",-1))==layout.ante,label+": the chamber is the boss hall, with its seal")
				var pillars: Array = chamber.get("pillars",[])
				check(pillars.size()>=CaveChamber.PILLARS.x and pillars.all(func(spot: Vector2) -> bool: return layout.in_boss(spot)),label+": its pillars stand in the hall")
				check(digest_of(CavePlanTest._summary(plan))==digest_of(CavePlanTest._summary(CavePlan.make(seed,id,tier,element,Vector2.ZERO))),label+": the same plan again")
	check(fallbacks==0,"no version 2 cave of the sample fell back to the plain layout (%d)" % fallbacks)

## An easy cave holds no chamber: version 2 builds it as version 1 did.
func _easy_caves() -> void:
	for entry: Dictionary in cases():
		if int(entry.tier)!=0: continue
		var seed := WorldSeed.create(entry.seed)
		var newest := CavePlan.make(seed,entry.id,0,entry.element,CavePlanTest._origin(entry))
		var label := "%s|%s|0|%s" % [entry.seed,entry.id,entry.element]
		check(newest!=null and newest.layout.boss<0 and newest.chamber.is_empty(),label+": an easy cave has no boss hall")
		if newest==null: continue
		check(digest_of(CavePlanTest._summary(newest))==str(GOLDEN.get("%s|%s|0|%s" % [entry.seed,entry.id,entry.element],"")),label+": built as version 1 built it")

## Versions the game does not know make no cave.
func _refused() -> void:
	var seed := WorldSeed.create("1")
	for version: int in [CaveLayout.FIRST_VERSION-1,CaveLayout.VERSION+1,CaveVersion.UNKNOWN]:
		check(not CaveLayout.can_create(seed,"r.1.1",1,version) and CaveLayout.create(seed,"r.1.1",1,"",version)==null and CavePlan.make(seed,"r.1.1",1,"",Vector2.ZERO,version)==null,"no cave at layout version %d" % version)
	check(CaveLayout.can_create(seed,"r.1.1",1,CaveLayout.FIRST_VERSION) and CaveLayout.can_create(seed,"r.1.1",1),"versions 1 and the newest make caves")

## The version a cave's folder holds: the newest without a folder or without
## anything saved in it, 1 for a folder saved before versions existed, the
## written one once written (never written over), unknown and damaged files
## refused; world deletion takes the file.
func _version_file() -> void:
	var root := "user://test_cave_version_%d" % Time.get_ticks_usec()
	var folder := root+"/"+WorldCatalogue.CAVES_FOLDER+"/r.2.3"
	check(CaveVersion.of("")==CaveLayout.VERSION and CaveVersion.of(folder)==CaveLayout.VERSION,"version: an unsaved world and a cave never saved are the newest")
	DirAccess.make_dir_recursive_absolute(folder)
	check(CaveVersion.of(folder)==CaveLayout.VERSION,"version: an empty folder is the newest")
	_write(folder+"/"+CaveVersion.ASIDE,"{\"layout\":")
	check(CaveVersion.of(folder)==CaveLayout.VERSION,"version: a first write cut short is the newest")
	_write(folder+"/"+CaveMemory.FILE,"old")
	check(CaveVersion.of(folder)==CaveLayout.FIRST_VERSION,"version: a folder saved before versions existed is version 1")
	check(bool(CaveVersion.write(folder,CaveLayout.VERSION).ok) and CaveVersion.of(folder)==CaveLayout.VERSION and not FileAccess.file_exists(folder+"/"+CaveVersion.ASIDE),"version: written and read back, the aside file gone")
	check(bool(CaveVersion.write(folder,CaveLayout.FIRST_VERSION).ok) and CaveVersion.of(folder)==CaveLayout.VERSION,"version: never written over")
	check(WorldCatalogue._only_caves(root+"/"+WorldCatalogue.CAVES_FOLDER),"version: world deletion knows the file")
	_write(folder+"/"+CaveVersion.ASIDE,"")
	check(WorldCatalogue._only_caves(root+"/"+WorldCatalogue.CAVES_FOLDER),"version: and an unfinished write of it")
	for text: String in ["{\"layout\":99}","{\"layout\":0}","{\"layout\":1.5}","{\"layout\":\"2\"}","[2]","not json"]:
		_write(folder+"/"+CaveVersion.FILE,text)
		check(CaveVersion.of(folder)==CaveVersion.UNKNOWN,"version: %s is refused" % text)
	var other := root+"/"+WorldCatalogue.CAVES_FOLDER+"/r.4.5"
	check(not bool(CaveVersion.write(other,CaveLayout.VERSION+1).ok) and not DirAccess.dir_exists_absolute(other),"version: an unknown version is never written")
	# A short write (a full disk) is never moved in: the old cave stays version 1.
	var old := root+"/"+WorldCatalogue.CAVES_FOLDER+"/r.6.7"
	DirAccess.make_dir_recursive_absolute(old)
	_write(old+"/"+CaveMemory.FILE,"old")
	var cut := func(file: FileAccess, text: String) -> void: file.store_string(text.left(text.length()/2))
	check(not bool(CaveVersion.write(old,CaveLayout.FIRST_VERSION,cut).ok),"version: a short write fails")
	check(not FileAccess.file_exists(old+"/"+CaveVersion.FILE) and not FileAccess.file_exists(old+"/"+CaveVersion.ASIDE) and CaveVersion.of(old)==CaveLayout.FIRST_VERSION,"version: nothing of it is left and the old cave stays version 1")
	for cave: String in [folder,old]:
		for file: String in DirAccess.get_files_at(cave): DirAccess.remove_absolute(cave+"/"+file)
	for path: String in [folder,old,root+"/"+WorldCatalogue.CAVES_FOLDER,root]: DirAccess.remove_absolute(path)

static func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string(text)
	file.close()

static func _carved(layout: CaveLayout, point: Vector2) -> bool:
	var cell := CaveLayout.cell_at(point)
	return layout.carved(cell.x,cell.y)

## The rifts every check walks: three seeds, every tier, the plain cave and
## every element (their waters and slimes differ).
static func cases() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for seed_index in range(SEEDS.size()):
		for tier in range(CaveLayout.TIER_COUNT):
			for index in range(ELEMENTS.size()):
				result.append({"seed":SEEDS[seed_index],"id":"r.%d.%d" % [index*2-5+seed_index,index-seed_index*3],"tier":tier,"element":ELEMENTS[index]})
	return result

static func digest_of(value: Variant) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(var_to_bytes(value))
	return context.finish().hex_encode()
