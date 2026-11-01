extends SceneTree
## A cave warden's fight on the host and what it leaves (A4.8 boss rooms,
## user 2026-10-24/25), headless and without a scene:
##   * a player's findings block (PlayerFindings) holds the elements whose
##     warden it calmed, known ones only, each once;
##   * a schema 9 save is read as schema 10 with an empty block per player,
##     the loaded value left as it was; a player record without its block or
##     with a broken one is refused;
##   * the first victory per element and player grants XP by the cave's tier
##     and is noted once (DuskrootWorld.calm_warden);
##   * a later victory leaves the Wirbelkern whole and half the matter and ore,
##     rounded up (ElementalDrops.later);
##   * the encounter (WardenEncounter): a companion's hit counts for its
##     owner; the health grows by 60 % for every further player in the hall
##     when it assembles; who took part (a hit within 30 s, standing within
##     30 m) is credited, the first victory in full, a later one by half;
##     resting again forgets the fight.

const WORLD := "res://scripts/gameplay/duskroot_world.gd"
const SCHEMA := "res://scripts/gameplay/save_schema.gd"
const SEED := 4711
const HOST := "local"
const GUEST := "guest"
const PET := "moosling@test"
const ELEMENT := "earth"
const BASE_HEALTH := 640.0
## The user's values (2026-10-24): +60 % per further player, a later
## victory's share, the window of taking part (s, m).
const SCALE_PER_PLAYER := 0.6
const LATER_SHARE := 0.5
const PART_SECONDS := 30.0
const PART_METRES := 30.0
## A body that takes part: a player's or a companion's (owner_id).
const BODY_SOURCE := "extends Node3D\nvar actor_id := \"\"\nvar owner_id := \"\"\n"

var checks := 0
var failures := 0
var _bodies: Array[Node3D] = []

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	_findings()
	_schema()
	_first_victory()
	_later_drop()
	_encounter()
	for body: Node3D in _bodies: body.free()
	print("WARDEN ENCOUNTER TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _findings() -> void:
	var findings := PlayerFindings.empty()
	check(PlayerFindings.valid_data(findings) and not PlayerFindings.calmed(findings,ELEMENT),"an empty block is valid and holds no victory")
	check(PlayerFindings.note_calmed(findings,ELEMENT) and PlayerFindings.calmed(findings,ELEMENT),"a first victory is noted")
	check(not PlayerFindings.note_calmed(findings,ELEMENT) and (findings[PlayerFindings.WARDENS] as Array).size()==1,"once per element")
	check(not PlayerFindings.note_calmed(findings,"lava"),"an element the world does not know is not noted")
	check(PlayerFindings.valid_data(findings),"the block stays valid")
	var wardens := PlayerFindings.WARDENS
	for broken: Variant in [null,[],{},{wardens:ELEMENT},{wardens:[ELEMENT,ELEMENT]},{wardens:["lava"]},{wardens:[3]},{wardens:[],"extra":1}]:
		check(not PlayerFindings.valid_data(broken),"a broken block is refused (%s)" % str(broken))

func _schema() -> void:
	var world: DuskrootWorld = load(WORLD).new(SEED)
	world.add_player(HOST)
	var schema: Script = load(SCHEMA)
	check(int(world.state.schema)==10 and schema.validate(world.state),"a new world's state is valid (schema %d)" % int(world.state.schema))
	var saved: Dictionary = world.state.duplicate(true)
	saved.schema = 9
	(saved.players[HOST] as Dictionary).erase("findings")
	var before := saved.duplicate(true)
	var response: Dictionary = schema.migrate(saved)
	check(bool(response.ok) and bool(response.migrated) and int(response.state.schema)==10 and schema.validate(response.state),"a schema 9 save is read as schema 10")
	check(bool(response.ok) and response.state.players[HOST].findings==PlayerFindings.empty(),"each player gains an empty findings block")
	check(saved==before,"the loaded value itself is left as it was")
	var missing: Dictionary = world.state.duplicate(true)
	(missing.players[HOST] as Dictionary).erase("findings")
	check(not schema.validate(missing),"a schema 10 player without its block is refused")
	var broken: Dictionary = world.state.duplicate(true)
	broken.players[HOST].findings = {PlayerFindings.WARDENS:[ELEMENT,ELEMENT]}
	check(not schema.validate(broken),"a schema 10 player with a broken block is refused")

func _first_victory() -> void:
	var world: DuskrootWorld = load(WORLD).new(SEED)
	world.add_player(HOST)
	var start := _total_xp(world,HOST)
	check(not world.calmed_warden(HOST,ELEMENT),"no victory before the first")
	check(world.calm_warden(HOST,ELEMENT,"medium"),"the first victory over the earth warden counts")
	check(_total_xp(world,HOST)==start+400,"and grants a medium cave's 400 XP (%d)" % (_total_xp(world,HOST)-start))
	check(world.calmed_warden(HOST,ELEMENT),"it is noted in the findings")
	var after := _total_xp(world,HOST)
	check(not world.calm_warden(HOST,ELEMENT,"hard") and _total_xp(world,HOST)==after,"a second victory over it grants nothing more")
	check(world.calm_warden(HOST,"flame","hard") and _total_xp(world,HOST)==after+800,"another element's first victory in a hard cave grants 800 XP")
	check(not world.calm_warden("nobody",ELEMENT,"medium"),"a player the world does not know gains nothing")
	var schema: Script = load(SCHEMA)
	check(schema.validate(world.state),"the state with its findings stays valid")

## A player's XP over all its levels.
func _total_xp(world: DuskrootWorld, id: String) -> int:
	var record := world.player_entity(id)
	var total := record.xp
	for level in range(Entity.MIN_LEVEL,record.level): total += Entity.xp_to_next(level)
	return total

func _later_drop() -> void:
	var gains := ElementalDrops.of("flame","hard",7)
	var later := ElementalDrops.later(gains,"flame")
	var core := ElementalDrops.CORE % "flame"
	check(int(later.get(core,0))==int(gains[core]),"a later victory leaves the Wirbelkern whole")
	var halved := later.size()==gains.size()
	for id: String in gains:
		if id!=core: halved = halved and int(later.get(id,-1))==ceili(float(gains[id])*LATER_SHARE)
	check(halved,"and half its matter and ore, rounded up (%s of %s)" % [str(later),str(gains)])

func _encounter() -> void:
	var world: DuskrootWorld = load(WORLD).new(SEED)
	world.add_player(HOST)
	world.add_player(GUEST)
	var made := GDScript.new()
	made.source_code = BODY_SOURCE
	made.reload()
	var host := _body(made,HOST,"",Vector3.ZERO)
	var guest := _body(made,GUEST,"",Vector3(5.0,0.0,0.0))
	var pet := _body(made,PET,HOST,Vector3(2.0,0.0,0.0))
	var nobody := _body(made,"","",Vector3.ZERO)
	var players: Array = [host,guest]
	var encounter := WardenEncounter.create(ELEMENT,"medium",world,func() -> Array: return players)
	check(WardenEncounter.hitter_of(pet)==HOST and WardenEncounter.hitter_of(guest)==GUEST and WardenEncounter.hitter_of(null)=="" and WardenEncounter.hitter_of(nobody)=="","a companion's hit counts for its owner, a hit of nobody's for none")
	# Its health by the players in its hall when it assembles.
	var record := Entity.create("warden@test","elemental_earth",1,ELEMENT,"wild",BASE_HEALTH)
	encounter.assemble(record,BASE_HEALTH,1)
	check(is_equal_approx(record.health_max,BASE_HEALTH) and is_equal_approx(record.health,BASE_HEALTH),"alone in its hall it has its own health")
	encounter.assemble(record,BASE_HEALTH,3)
	check(is_equal_approx(record.health_max,BASE_HEALTH*(1.0+2.0*SCALE_PER_PLAYER)) and is_equal_approx(record.health,record.health_max),"two more players raise it by 60 %% each, whole (%.0f)" % record.health_max)
	encounter.assemble(record,BASE_HEALTH,0)
	check(is_equal_approx(record.health_max,BASE_HEALTH),"nobody counted counts as one")
	# Who took part: a hit within PART_SECONDS, standing within PART_METRES.
	var now := 2.5+PART_SECONDS
	encounter.hit(host,1.0)
	encounter.hit(guest,2.0)
	encounter.hit(nobody,2.0)
	encounter.hit(pet,now)
	check(_ids(encounter.participants(Vector3.ZERO,now))==HOST,"the companion's late hit keeps its owner in, an old hit is out (%s)" % _ids(encounter.participants(Vector3.ZERO,now)))
	encounter.hit(guest,now-PART_SECONDS)
	check(_ids(encounter.participants(Vector3.ZERO,now))==GUEST+","+HOST,"a hit right at the window's edge is in, in id order")
	guest.position = Vector3(PART_METRES+1.0,0.0,0.0)
	check(_ids(encounter.participants(Vector3.ZERO,now))==HOST,"a player beyond its reach is out")
	guest.position = Vector3(PART_METRES-1.0,0.0,0.0)
	check(_ids(encounter.participants(Vector3.ZERO,now))==GUEST+","+HOST,"within it in")
	check((encounter.as_data().last_hits as Dictionary).size()==2 and not (encounter.as_data().last_hits as Dictionary).has(""),"its state for a late joiner holds every player's last hit")
	encounter.reset()
	check(encounter.last_hits.is_empty() and is_equal_approx(encounter.scale,1.0),"resting again forgets the fight")
	# The first victory in full for each who took part, a later one by half.
	# The drop's matter is known before (one of each), so learning it adds no
	# discovery XP to what the victory grants.
	var gains := ElementalDrops.of(ELEMENT,"medium",3)
	var known := {}
	for id: String in gains: known[id] = 1
	world.credit_matter(HOST,known)
	world.credit_matter(GUEST,known)
	var stone := int(gains.stone)
	var host_xp := _total_xp(world,HOST)
	var guest_xp := _total_xp(world,GUEST)
	encounter.hit(host,10.0)
	encounter.hit(guest,12.0)
	var given := encounter.reward(Vector3.ZERO,20.0,gains)
	check(given.size()==2 and given[HOST]==gains and given[GUEST]==gains,"a first victory credits each who took part in full")
	check(world.matters[HOST].amount("stone")==1+stone and world.matters[GUEST].amount("stone")==1+stone,"their matter memories hold it (%d stone)" % stone)
	check(world.calmed_warden(HOST,ELEMENT) and world.calmed_warden(GUEST,ELEMENT),"each first victory is noted")
	check(_total_xp(world,HOST)==host_xp+400 and _total_xp(world,GUEST)==guest_xp+400,"each with its 400 XP (%d, %d)" % [_total_xp(world,HOST)-host_xp,_total_xp(world,GUEST)-guest_xp])
	encounter.reset()
	encounter.hit(host,30.0)
	var later := encounter.reward(Vector3.ZERO,31.0,gains)
	check(later.size()==1 and later[HOST]==ElementalDrops.later(gains,ELEMENT),"a later victory credits who took part by half")
	check(world.matters[HOST].amount("stone")==1+stone+ceili(float(stone)*LATER_SHARE) and world.matters[GUEST].amount("stone")==1+stone,"who did not take part gains nothing")
	check(_total_xp(world,HOST)==host_xp+400,"and no second first victory's XP")

## A body for the encounter (in the tree: its global position is read).
func _body(made: GDScript, id: String, owner: String, at: Vector3) -> Node3D:
	var body: Node3D = made.new()
	body.set("actor_id",id)
	body.set("owner_id",owner)
	root.add_child(body)
	body.position = at
	_bodies.append(body)
	return body

func _ids(list: Array[String]) -> String:
	return ",".join(list)
