extends SceneTree
## ENTITY-001 (shared Entity record) and ENTITY-002 (world-scoped PlayerEntity):
## schema and bounds, deterministic identity, component activation,
## sleep/restore, persistence, authority negatives, and the
## colour -> element -> save -> HUD roundtrip.

const World = preload("res://scripts/gameplay/duskroot_world.gd")
const Schema = preload("res://scripts/gameplay/save_schema.gd")
const Saves = preload("res://scripts/persistence/save_system.gd")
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
	record_checks()
	matrix_checks()
	await player_checks()
	print("ENTITY FOUNDATION: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func record_checks() -> void:
	var slime := Entity.create("slime@1,2#0","slime",7,"flame","hostile",30.0)
	check(slime!=null and slime.level==7 and slime.has_component("combat") and not slime.has_component("progression"),"Mob factory builds a valid record with its components")
	check(Entity.create("","slime",1,"flame","hostile",10.0)==null and Entity.create("a","slime",1,"plasma","hostile",10.0)==null and Entity.create("a","slime",1,"flame","pirates",10.0)==null,"Invalid id, element or faction is refused")
	check(Entity.create("a","b",500,"flame","wild",1.0).level==Entity.MAX_LEVEL and Entity.create("a","b",-3,"flame","wild",1.0).level==Entity.MIN_LEVEL,"Levels clamp to 1..100")
	check(Entity.valid_data(slime.as_data()) and Entity.from_data(slime.as_data()).as_data()==slime.as_data(),"Record roundtrips through its data form unchanged")
	check(slime.add_xp(500)==0 and slime.xp==0,"XP only changes when progression is enabled")
	var data := slime.as_data()
	for broken: Array in [["level",0],["level",101],["xp",-1],["primary_element","plasma"],["faction_id","pirates"],
			["lifecycle_state","ghost"],["origin","nowhere"],["enabled_components",["vitals","telepathy"]],
			["secondary_affinities",["flame"]],["entity_id","bad id!"],["growth_profile_version",2]]:
		var invalid: Dictionary = data.duplicate(true)
		invalid[broken[0]] = broken[1]
		check(not Entity.valid_data(invalid),"Out-of-contract field is rejected: "+str(broken[0]))
	var extra: Dictionary = data.duplicate(true)
	extra.position = [1,2,3]
	check(not Entity.valid_data(extra),"Unknown fields (e.g. transforms) are rejected")
	var saved := slime.sleep()
	check(slime.lifecycle_state=="sleeping" and saved.lifecycle_state=="sleeping","Unloaded entity sleeps and keeps its state")
	var restored := Entity.from_data(saved)
	check(restored!=null and restored.wake() and restored.lifecycle_state=="active" and restored.entity_id==slime.entity_id,"Sleeping entity restores with the same identity")
	check(slime.damage(100.0) and slime.lifecycle_state=="defeated" and not slime.alive() and not slime.damage(1.0),"Defeat is final for this instance")
	# Progression curve.
	var hero := PlayerEntity.create("local","frost")
	var start_revision := hero.entity_revision
	check(hero.add_xp(Entity.xp_to_next(1))==1 and hero.level==2 and hero.xp==0 and hero.entity_revision>start_revision,"Exact XP levels up once and bumps the revision")
	check(hero.add_xp(10000000)>0 and hero.level<=Entity.MAX_LEVEL,"Huge XP grants stay within level 100")
	var capped := PlayerEntity.create("local","frost")
	capped.add_xp(2000000000)
	check(capped.level==Entity.MAX_LEVEL and capped.xp==0 and Entity.valid_data(capped.as_data()),"Level 100 is the cap and stays valid")

func matrix_checks() -> void:
	check(ElementMatrix.multiplier("flame","nature")==ElementMatrix.STRONG and ElementMatrix.multiplier("nature","flame")==ElementMatrix.WEAK and ElementMatrix.multiplier("flame","flame")==1.0,"Element matrix: strong, weak and neutral")
	check(Entity.BASE_ELEMENTS==["nature","earth","water","flame","frost"] and Entity.SPECIAL_ELEMENTS==["sun","moon","star"],"The eight forces: five terrestrial base elements, three celestial ones")
	for element: String in Entity.BASE_ELEMENTS:
		var beats: Array = ElementMatrix.STRONG_AGAINST[element]
		var beaten_by := Entity.BASE_ELEMENTS.filter(func(other: String) -> bool: return element in ElementMatrix.STRONG_AGAINST[other])
		check(beats.size()==2 and beaten_by.size()==2 and not element in beats,"Each terrestrial element beats two and yields to two: "+element)
	check(ElementMatrix.multiplier("sun","moon")==ElementMatrix.STRONG and ElementMatrix.multiplier("moon","star")==ElementMatrix.STRONG and ElementMatrix.multiplier("star","sun")==ElementMatrix.STRONG,"Sun, moon and star form their own cycle")
	for retired: String in ["shadow","light","storm"]:
		check(not retired in Entity.all_elements() and ElementMatrix.palette(retired).is_empty() and not RiftFx.STYLES.has(retired),"Retired element is gone: "+retired)
	check(Entity.current_element("storm")=="water" and Entity.current_element("light")=="nature" and Entity.current_element("frost")=="frost","Retired ids map to their replacement")
	for element: String in Entity.all_elements():
		check(AncientRegistry.for_element(element)!="" and RiftFx.STYLES.has(element) and Entity.ELEMENT_TINTS.has(element),"Every element has its Ancient, rift style and tint: "+element)
	check(AncientRegistry.ids().size()==8 and AncientRegistry.fragment_of("moosling")=="sylvaroth" and AncientRegistry.fragment_element("moosling")=="nature" and AncientRegistry.fragment_of("slime")=="","The Moosling is a fragment of Sylvaroth")
	var legacy := {"players":{"local":{"entity":{"primary_element":"storm","secondary_affinities":["shadow","water","light"]}}},"mobs":{"companion":{"spawn_id":"moosling@0_0","element":"storm"},"defeated":{}}}
	check(Schema.migrate_elements(legacy) and legacy.players.local.entity.primary_element=="water" and legacy.players.local.entity.secondary_affinities==["nature"] and legacy.mobs.companion.element=="water" and not Schema.migrate_elements(legacy),"Older saves: storm becomes water, light/shadow fall back, once")
	for element: String in Entity.all_elements():
		check(ElementMatrix.palette(element).has("glow") and ElementMatrix.palette(element).has("hud"),"Every element has an accent palette: "+element)
	check(ElementMatrix.palette("plasma").is_empty(),"Unknown elements get no palette (never guessed)")
	check(FactionMatrix.hostile("duskroot","hostile") and FactionMatrix.relation("duskroot","player_companion")=="ally" and FactionMatrix.relation("wild","duskroot")=="neutral","Faction matrix is symmetric")

func player_checks() -> void:
	var a := PlayerEntity.create("local","water")
	var b := PlayerEntity.create("local","water")
	check(a.as_data()==b.as_data() and a.entity_id=="player:local","Player identity is deterministic, never a node id")
	check(PlayerEntity.create("local","sun")==null,"Special elements are not selectable at creation")
	check(PlayerEntity.choose_element(a,"earth") and a.primary_element=="earth","A fresh player may choose a base element")
	check(not PlayerEntity.choose_element(a,"moon") and not PlayerEntity.choose_element(a,"plasma"),"Invalid or special element choice is refused")
	a.add_xp(Entity.xp_to_next(1))
	check(not PlayerEntity.choose_element(a,"flame") and a.primary_element=="earth","The element is fixed once the character has progressed")
	check(not PlayerEntity.evolve(a,"moon") and a.primary_element=="earth","Evolution without an unlocked recipe is refused")
	check(not PlayerEntity.valid_data(Entity.create("x","slime",1,"flame","hostile",1.0).as_data(),"local"),"A mob record is not accepted as the player")
	# Authority + save boundary.
	var world := World.new(9001)
	check(world.player_entity("local")!=null and Schema.validate(world.state),"New world carries a valid player entity (schema 6)")
	check(world.choose_player_element("local","flame") and world.state.players.local.entity.primary_element=="flame","Authority stores the chosen element in the save state")
	check(world.grant_xp("local",Entity.xp_to_next(1)+5)==1 and world.state.players.local.entity.level==2 and world.state.players.local.entity.xp==5,"Authority grants XP and mirrors it into the save state")
	check(world.grant_xp("local",-5)==0 and world.grant_xp("local",1000000)==0 and world.grant_xp("nobody",10)==0,"Invalid XP grants are refused")
	check(not world.choose_player_element("local","nature"),"Element cannot be re-chosen after progress")
	var tampered: Dictionary = world.state.duplicate(true)
	tampered.players.local.entity.primary_element = "sun"
	check(Schema.validate(tampered),"A stored special element is a valid record (reachable by future evolution)")
	tampered.players.local.entity.archetype_id = "slime"
	check(not Schema.validate(tampered),"A foreign archetype in the player slot fails validation")
	var folder := "user://entity-foundation-test"
	DirAccess.make_dir_recursive_absolute(folder)
	var saver := Saves.new(folder+"/save.json")
	check(saver.save_game(world.state).ok,"Schema-6 save with the player entity writes")
	var loaded := saver.load_game()
	check(loaded.ok and loaded.state.players.local.entity==world.state.players.local.entity,"Player entity survives a save roundtrip")
	var reloaded := World.new(1)
	reloaded.state = loaded.state
	reloaded.reset_runtime()
	check(reloaded.player_entity("local").primary_element=="flame" and reloaded.player_entity("local").level==2,"Runtime entity restores from the save")
	# Element -> presentation -> HUD in the real app.
	var app: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.begin()
	check(app.session.world.choose_player_element("local","frost"),"New game: element chosen through the authority")
	var deadline := Time.get_ticks_msec()+20000
	while not app.started and Time.get_ticks_msec()<deadline: await physics_frame
	for i in range(6): await process_frame
	var palette := ElementMatrix.palette("frost")
	check(app.player.element=="frost" and app.player.glow_tuning.colour==palette.glow and app.player.has_node("ElementParticles"),"Player accents follow the entity's element (cracks, glow, particles)")
	check(app.hud.level_label.text=="LV 1" and app.hud.xp_fill.color==palette.hud,"HUD shows level and the element accent")
	app.session.world.grant_xp("local",Entity.xp_to_next(1))
	for i in range(3): await process_frame
	check(app.hud.level_label.text=="LV 2","HUD follows authority level changes")
	app.queue_free()
	await process_frame
