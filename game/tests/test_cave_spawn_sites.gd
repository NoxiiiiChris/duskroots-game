extends SceneTree
## Where creatures spawn in a cave (A4.8, user 2026-10-16), headless on the
## data:
##   * the warden's chamber: none in an easy cave; in a medium and a hard one
##     the deepest hall beyond the arrival (from layout version 2 the boss
##     hall), the same again, with up to six pillars on its own floor and
##     clear of every find;
##   * the plan: nothing in the arrival hall or the chamber; slime groups by
##     the tier's table in halls and side chambers, each in the rift's element
##     (one slime of a celestial element), its level the one at the rift
##     outside plus the tier, its ids carrying the cave;
##   * an Erzknacker whose vein was mined moves to the nearest standing vein
##     of its storey no other one lives at, with that vein's ore, never into
##     the arrival hall or the chamber, and stays away with none left;
##   * the arrival hall is the shelter (its floor, not the storeys below it);
##   * every kind a cave plans has its library asked for ahead: the fragment
##     kinds, the plain slime's, then every slime form and its lump (a form is
##     named by the plain one's data), the warden of a built element;
##     an element without a built warden asks for none (its chamber stands
##     empty);
##   * the warden's drops are matter: its Wirbelkern (eight ingredients, never
##     buildable) and the ore of its tier;
##   * a slain warden's key is retired into its chunk's removed set at the
##     chunk's own revision and outside an open undo step.

const SEEDS := ["1","2","3"]
const CAVES := 8
const ELEMENTS := ["earth","flame","frost","sun"]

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
	var chambers := 0
	var slimes := 0
	for text: String in SEEDS:
		var seed := WorldSeed.create(text)
		for tier in range(CaveLayout.TIER_COUNT):
			for index in range(CAVES):
				var element: String = ELEMENTS[index%ELEMENTS.size()]
				var id := "r.%d.%d" % [index,1-index]
				var label := "seed %s cave %s tier %d %s" % [text,id,tier,element]
				var layout := CaveLayout.create(seed,id,tier,element)
				layout.origin = Vector2(150.0*index,-90.0*index)
				var finds := CaveFinds.create(seed,layout)
				var chamber := CaveChamber.of(seed,finds)
				if not chamber.is_empty(): chambers += 1
				_chamber(seed,finds,chamber,label)
				slimes += _plan(seed,finds,chamber,label)
				_roots(seed,finds,chamber,label)
	check(chambers>0 and slimes>0,"the caves hold chambers (%d) and slime groups (%d)" % [chambers,slimes])
	_settle()
	_drops()
	_retire()
	print("CAVE SPAWN SITE TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _chamber(seed: WorldSeed, finds: CaveFinds, chamber: Dictionary, label: String) -> void:
	var layout := finds.layout
	if layout.tier<CaveChamber.FROM_TIER:
		check(chamber.is_empty(),label+": an easy cave has no chamber")
		return
	var halls := range(1,layout.rooms.size()).filter(func(room: int) -> bool: return int(layout.rooms[room].kind)==CaveLayout.HALL)
	if halls.is_empty():
		check(chamber.is_empty(),label+": no hall beyond the arrival, no chamber")
		return
	check(not chamber.is_empty() and chamber.hash()==CaveChamber.of(seed,finds).hash(),label+": the same chamber again")
	var room := int(chamber.room)
	# Version 2 caves end in their boss hall (CaveLayout.BOSS_VERSION).
	var kind := CaveLayout.BOSS if layout.version>=CaveLayout.BOSS_VERSION else CaveLayout.HALL
	check(room!=CaveSpawns.ARRIVAL_ROOM and int(layout.rooms[room].kind)==kind,label+": the chamber is a hall beyond the arrival (the boss hall from version 2)")
	check(halls.all(func(other: int) -> bool: return int(layout.rooms[other].level)>=int(chamber.level)),label+": in the deepest hall")
	check(str(chamber.key)==CaveChamber.SLAIN_KEY % layout.id and chamber.chunk==CaveChamber.chunk_of(chamber.centre),label+": its key and chunk")
	var pillars: Array = chamber.pillars
	check(pillars.size()>=CaveChamber.PILLARS.x and pillars.size()<=CaveChamber.PILLARS.y,label+": four to six pillars (%d)" % pillars.size())
	for index in range(pillars.size()):
		for other in range(index+1,pillars.size()):
			check((pillars[index] as Vector2).distance_to(pillars[other])>=CaveChamber.PILLAR_APART,label+": two pillars stand apart")
	for spot: Vector2 in pillars:
		var cell := Vector2i(floori(spot.x/CaveLayout.CELL),floori(spot.y/CaveLayout.CELL))
		check(layout.carved(cell.x,cell.y) and layout.level(cell.x,cell.y)==int(chamber.level),label+": a pillar on the chamber's floor")
		check(spot.distance_to(chamber.centre)<=float(chamber.radius),label+": a pillar inside the hall")
		check(not finds.finds.any(func(find: Dictionary) -> bool: return Vector2(find.x,find.z).distance_to(spot)<CaveChamber.FIND_CLEAR),label+": a pillar clear of the finds")

## The plan's sites; returns its slime groups.
func _plan(seed: WorldSeed, finds: CaveFinds, chamber: Dictionary, label: String) -> int:
	var layout := finds.layout
	var plan := CaveSpawns.plan(seed,finds)
	check(plan.hash()==CaveSpawns.plan(seed,finds).hash(),label+": the same plan again")
	var groups := 0
	for spawn: Dictionary in plan:
		check(int(spawn.room)!=CaveSpawns.ARRIVAL_ROOM and int(spawn.room)!=int(chamber.get("room",-1)),label+": nothing in the arrival hall or the chamber (%s)" % spawn.spawn_id)
		check(str(spawn.spawn_id).begins_with(str(spawn.kind)+"@"+layout.id+":"),label+": the id carries the cave")
		if str(spawn.kind)!=CaveSpawns.SLIME: continue
		groups += 1
		var room: Dictionary = layout.rooms[int(spawn.room)]
		check(int(room.kind)!=CaveLayout.LANDING and Vector2(spawn.x,spawn.z).distance_to(room.centre)<=float(room.radius)*CaveSpawns.ROOM_SHARE+0.01,label+": a slime group near a room's middle")
		var group := CaveResidents.slime_group(spawn,layout)
		var outside := SlimeHabitat.group({"key":str(spawn.spawn_id).get_slice("@",1),"digest":str(spawn.digest),"x":layout.origin.x,"z":layout.origin.y},CaveLayout.BIOME)
		check(not group.is_empty() and group.size()<=3,label+": one to three slimes")
		if SlimeHabitat.TIMES.has(layout.element): check(group.size()==1,label+": a celestial slime alone")
		for member: Dictionary in group:
			check(str(member.element)==layout.element,label+": a slime of the rift's element")
			check(int(member.level)==int(outside[0].level)+layout.tier,label+": the level at the rift plus the tier")
			check(str(member.spawn_id).begins_with("slime@"+layout.id+":"),label+": a slime's id carries the cave")
			check(Vector2(member.x,member.z).distance_to(Vector2(spawn.x,spawn.z))<=SlimeHabitat.GROUP_SPREAD+0.01,label+": a slime stands round its site")
	var counts := {}
	for spawn: Dictionary in plan: counts[spawn.kind] = int(counts.get(spawn.kind,0))+1
	check(int(counts.get(CaveSpawns.SLIME,0))<=int(CaveSpawns.COUNTS[CaveSpawns.SLIME][layout.tier].y),label+": at most the tier's slime groups")
	# The shelter: the arrival hall's floor, not beyond it or the storeys below.
	var hall: Dictionary = layout.rooms[CaveSpawns.ARRIVAL_ROOM]
	var floor := float(hall.level)*CaveLayout.STEP
	var centre: Vector2 = hall.centre
	check(CaveSpawns.in_arrival(layout,Vector3(centre.x,floor,centre.y)),label+": the arrival hall is the shelter")
	check(not CaveSpawns.in_arrival(layout,Vector3(centre.x,floor-CaveSpawns.SHELTER_RISE-1.0,centre.y)),label+": not the ground below it")
	check(not CaveSpawns.in_arrival(layout,Vector3(centre.x+float(hall.radius)*2.0,floor,centre.y)),label+": not beyond it")
	check(not CaveSpawns.in_arrival(null,Vector3(centre.x,floor,centre.y)),label+": never without a cave")
	var far := float(hall.radius)*3.0
	check(CaveSpawns.through_arrival(layout,centre+Vector2(-far,0.0),centre+Vector2(far,0.0)),label+": a leg across the arrival hall leads through it")
	check(not CaveSpawns.through_arrival(layout,centre+Vector2(-far,far),centre+Vector2(far,far)),label+": a leg beside it does not")
	return groups

func _roots(seed: WorldSeed, finds: CaveFinds, chamber: Dictionary, label: String) -> void:
	var layout := finds.layout
	var plan := CaveSpawns.plan(seed,finds)
	var roots := CaveResidents.roots(plan,layout,chamber)
	for root: String in FragmentSpawner.plan_roots(plan): check(roots.has(root),label+": a fragment kind's library ahead")
	var forms := CaveResidents.form_roots(plan,layout)
	for spawn: Dictionary in plan:
		if str(spawn.kind)!=CaveSpawns.SLIME: continue
		check(roots.has(SlimeMotion.DATA_ROOT),label+": the plain slime's library in the first round")
		var element: Array[String] = [str(CaveResidents.slime_group(spawn,layout)[0].element)]
		for root: String in MobDirector.slime_roots(element): check(forms.has(root),label+": a slime form's library in the second round")
	if CaveResidents.slime_elements(plan,layout).is_empty(): check(forms.is_empty() and not roots.has(SlimeMotion.DATA_ROOT),label+": no slime group, no slime library")
	var warden := CaveResidents.warden_root(layout,chamber)
	if chamber.is_empty(): check(warden.is_empty(),label+": no chamber, no warden")
	elif ElementalActor.VERSIONS.has(layout.element): check(not warden.is_empty() and roots.has(warden),label+": the warden's library ahead")
	else: check(warden.is_empty(),label+": an element without a built warden: an empty chamber")

func _settle() -> void:
	var vein := func(key: String, x: float, room: int, storey: int, ore: String) -> Dictionary:
		return {"key":key,"kind":CaveFinds.ORE,"x":x,"z":0.0,"room":room,"storey":storey,"ore":ore,"normal":Vector2.DOWN}
	var beetle := func(index: int, find: String, x: float, storey: int) -> Dictionary:
		return {"spawn_id":"erzknacker@t:%d" % index,"kind":CaveSpawns.ERZKNACKER,"find":find,"ore":"copper","x":x,"z":0.0,"room":1,"storey":storey}
	var a: Dictionary = vein.call("a",0.0,1,0,"copper")
	var b: Dictionary = vein.call("b",10.0,2,0,"iron")
	var c: Dictionary = vein.call("c",4.0,3,1,"silver")
	var d: Dictionary = vein.call("d",2.0,CaveSpawns.ARRIVAL_ROOM,0,"copper")
	var e: Dictionary = vein.call("e",3.0,5,0,"copper")
	var plan: Array[Dictionary] = [beetle.call(0,"a",0.0,0),beetle.call(1,"x",1.0,0),beetle.call(2,"y",1.0,0),
		{"spawn_id":"kieselmolch@t:0","kind":CaveSpawns.KIESELMOLCH,"x":0.0,"z":0.0,"room":1,"storey":0}]
	var settled := CaveSpawns.settle(plan,[a,b,c,d,e],5)
	var by_id := {}
	for spawn: Dictionary in settled: by_id[spawn.spawn_id] = spawn
	check(str(by_id.get("erzknacker@t:0",{}).get("find",""))=="a","settle: a beetle at its standing vein stays")
	check(str(by_id.get("erzknacker@t:1",{}).get("find",""))=="b" and str(by_id["erzknacker@t:1"].ore)=="iron","settle: a beetle without a vein moves to the nearest free one of its storey, with its ore")
	check(not by_id.has("erzknacker@t:2"),"settle: with none left on its storey it stays away (not the other storey's, the arrival hall's or the chamber's)")
	check(by_id.has("kieselmolch@t:0") and settled.size()==3,"settle: other kinds pass")
	var moved: Dictionary = by_id.get("erzknacker@t:1",{})
	check(Vector2(moved.get("x",0.0),moved.get("z",0.0)).is_equal_approx(Vector2(10.0,0.0)+Vector2.DOWN*CaveSpawns.VEIN_OUT),"settle: it stands before its new vein")
	check(str(plan[1].find)=="x","settle: the plan itself is left as planned")

func _drops() -> void:
	for element: String in Entity.BASE_ELEMENTS+Entity.SPECIAL_ELEMENTS:
		var core := ElementalDrops.CORE % element
		check(MaterialRegistry.valid(core) and not core in MaterialRegistry.BUILDABLE,"the Wirbelkern of %s is an ingredient" % element)
	for tier: int in CaveChamber.TIER_NAMES:
		check(MaterialRegistry.valid(str(ElementalDrops.ORE.get(CaveChamber.TIER_NAMES[tier],""))),"the warden's ore of tier %d is matter" % tier)
	check(ElementalDrops.ORE=={"medium":"silver","hard":"dusk_ore"},"medium silver, hard Dämmererz (user 2026-10-16)")
	for element: String in ElementalActor.VERSIONS:
		for tier: int in CaveChamber.TIER_NAMES:
			var gains := ElementalDrops.of(element,str(CaveChamber.TIER_NAMES[tier]),7)
			check(gains.keys().all(func(id: String) -> bool: return MaterialRegistry.valid(id)),"a %s warden of tier %d leaves matter only %s" % [element,tier,str(gains)])
			check(int(gains.get(str(ElementalDrops.ORE[CaveChamber.TIER_NAMES[tier]]),0))>=4,"and the ore of its tier %s" % str(gains))

func _retire() -> void:
	var edits := TerrainEdits.new()
	var authority := TerrainEditAuthority.new()
	authority.edits = edits
	var chunk := Vector2i(2,-1)
	edits.set_column(Vector2i(70,-20),Vector3i(160,TerrainEdits.HARD,TerrainEdits.NO_WATER),5)
	var before := edits.chunk_revision(chunk)
	edits.journal = {"columns":{},"props":[]}
	check(authority.retire(chunk,CaveChamber.SLAIN_KEY % "r.1.2"),"retire: a warden's key is retired")
	check(edits.is_removed(chunk,CaveChamber.SLAIN_KEY % "r.1.2") and edits.chunk_revision(chunk)==before,"retire: in the removed set at the chunk's own revision")
	check((edits.journal.props as Array).is_empty(),"retire: outside the open undo step")
	edits.journal = null
	check(authority.retire(chunk,CaveChamber.SLAIN_KEY % "r.1.2"),"retire: twice is once")
	check(not authority.retire(chunk,"") and not authority.retire(chunk,"x".repeat(TerrainEdits.MAX_KEY+1)) and not authority.retire(chunk,"wärden"),"retire: an empty, overlong or non-ASCII key is refused")
