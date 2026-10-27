extends SceneTree
## A fish's health, hits and what its fall leaves (fish F6, creatures.md
## §8.1c; user 2026-10-26/27). On data: every kind's size class by its body
## length and its element's scale as a material; the classes' health times
## the size; the fall's fish bones (a large fish one or two) and its scale
## with SCALE_CHANCE; the nine materials appended in order, coloured, not
## buildable, named in English and German, each with its icon (atlas v8). Then headless in the real app on
## SwimStage (a lake 2 m deep), with a FishSpawner whose director credits
## the player: a blow finds a fish (never as a bystander that holds a
## creature's blow), a projectile's flight and the aim find it like another
## animal, it loses the blow's damage and flees; a blow that
## defeats it takes it out of the water, credits its drops to the player's
## matter memory and leaves no fish behind; a defeated fish takes no more
## hits. A hit fish's health shows on the mob bars, its kind named; the
## fish's sounds are in the catalogue. Run with `--fixed-fps 60` (one physics tick per frame).

const STAGE_APP := "res://tests/fixtures/swim_stage_app.gd"
const STAGE := "res://tests/fixtures/swim_stage.gd"
const STRINGS := "res://data/localization/ui.json"
const WAIT_FRAMES := 4000
const WAIT_MSEC := 90000
const QUIET_FRAMES := 30
const QUIET_MSEC := 600
## The size class of each kind (user 2026-10-27: by body length).
const CLASSES := {"fish_bullhead":FishVitals.SMALL,"fish_cave_loach":FishVitals.SMALL,"fish_cave_tetra":FishVitals.SMALL,
	"fish_grayling":FishVitals.SMALL,"fish_lantern":FishVitals.SMALL,"fish_perch":FishVitals.SMALL,"fish_rudd":FishVitals.SMALL,
	"fish_trout":FishVitals.SMALL,"fish_veil":FishVitals.SMALL,"fish_carp":FishVitals.MIDDLE,"fish_pike":FishVitals.LARGE,
	"fish_sturgeon":FishVitals.LARGE,"fish_wels":FishVitals.LARGE}
## The material after which the fish's are appended, and theirs in order.
const BEFORE := "dusk_stone"
## Falls rolled for the shares, and the band the scale's share keeps to.
const ROLLS := 2000
const SCALE_SHARE := Vector2(0.26,0.34)
## The kind hit on the stage, a blow's damage that hurts it and one that
## defeats it, and the ticks given to flee.
const KIND := "fish_perch"
const HURT := 5.0
const DEFEAT := 40.0
const FLEE_TICKS := 30
## A flight through it: half its way past it each side, its reach and the
## height it strikes up to (m).
const FLIGHT_M := 2.0
const FLIGHT_REACH := 0.2
const FLIGHT_HEIGHT := 1.0

var checks := 0
var failures := 0
var app: Node
var spawner: FishSpawner

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	_check_kinds()
	_check_rules()
	_check_materials()
	await _start()
	if failures==0: await _check_hits()
	await _end()

## Every kind's class by its body length, and its element's scale.
func _check_kinds() -> void:
	check(Fish.kinds().size()==CLASSES.size(),"every fish kind has its class (%d kinds)" % Fish.kinds().size())
	for kind: String in Fish.kinds():
		var library: Variant = JSON.parse_string(FileAccess.get_file_as_string(Fish.root_of(kind,"")+"library.json"))
		var data: Dictionary = library if library is Dictionary else {}
		var element := str(data.get("element",""))
		var length := float(data.get("runtime",{}).get("swim",{}).get("length_m",0.0))
		check(FishVitals.class_of(length)==str(CLASSES.get(kind,"")),"%s (%.2f m) is %s" % [kind,length,CLASSES.get(kind,"?")])
		check(element in Entity.all_elements() and FishVitals.SCALE_PREFIX+element in MaterialRegistry.IDS,"%s leaves the %s scale" % [kind,element])

## Health by class and size; the fall's bones and scale.
func _check_rules() -> void:
	check(FishVitals.class_of(FishVitals.SMALL_BELOW-0.01)==FishVitals.SMALL and FishVitals.class_of(FishVitals.SMALL_BELOW)==FishVitals.MIDDLE
		and FishVitals.class_of(FishVitals.LARGE_FROM-0.01)==FishVitals.MIDDLE and FishVitals.class_of(FishVitals.LARGE_FROM)==FishVitals.LARGE,"the classes part at 0.5 m and 1 m")
	var small := FishVitals.create("fish@test:0:0","fish_perch","earth",0.3,1.1)
	var large := FishVitals.create("fish@test:0:1","fish_wels","water",1.5,0.9)
	check(small!=null and is_equal_approx(small.entity.health_max,12.0*1.1),"a small fish has 12 health times its size")
	check(large!=null and is_equal_approx(large.entity.health_max,50.0*0.9),"a large fish has 50 health times its size")
	check(FishVitals.create("fish@test:0:2","fish_perch","storm",0.3,1.0)==null,"a fish of no known element gets no vitals (it stays unhurt)")
	for size_class: String in [FishVitals.SMALL,FishVitals.MIDDLE,FishVitals.LARGE]:
		var bones := {}
		var scales := 0
		var others := 0
		for roll in range(ROLLS):
			var gains := FishVitals.drops("frost",size_class,hash([size_class,roll]))
			bones[int(gains.get(FishVitals.BONE,0))] = true
			if gains.has("scale_frost"): scales += 1
			for id: String in gains:
				if id!=FishVitals.BONE and id!="scale_frost": others += 1
		var share := float(scales)/float(ROLLS)
		var expected := {1:true,2:true} if size_class==FishVitals.LARGE else {1:true}
		check(bones==expected,"a %s fish leaves %s fish bones (%s)" % [size_class,"one or two" if size_class==FishVitals.LARGE else "one",bones.keys()])
		check(share>=SCALE_SHARE.x and share<=SCALE_SHARE.y and others==0,"a %s fish leaves its element's scale in %.1f %% of its falls, nothing else" % [size_class,share*100.0])
	check(FishVitals.drops("frost",FishVitals.SMALL,7)==FishVitals.drops("frost",FishVitals.SMALL,7),"a fall's roll is its seed's")

## The nine materials: appended in order, coloured, ingredients, named.
func _check_materials() -> void:
	var ids: Array[String] = [FishVitals.BONE]
	for element: String in Entity.all_elements(): ids.append(FishVitals.SCALE_PREFIX+element)
	var first := MaterialRegistry.index_of(BEFORE)+1
	var strings: Variant = JSON.parse_string(FileAccess.get_file_as_string(STRINGS))
	for index in range(ids.size()):
		var id := ids[index]
		check(MaterialRegistry.index_of(id)==first+index,"%s is appended at %d (index %d)" % [id,first+index,MaterialRegistry.index_of(id)])
		check(MaterialRegistry.COLOURS.has(id) and not MaterialRegistry.buildable(id),"%s has its colour and is an ingredient" % id)
		check(AbilityIcons.icons().has("mat_"+id),"%s has its icon in the atlas" % id)
		var name: Dictionary = (strings as Dictionary).get("MAT_"+id.to_upper(),{}) if strings is Dictionary else {}
		check(not str(name.get("en","")).is_empty() and not str(name.get("de","")).is_empty(),"%s is named in English and German" % id)
	for kind: String in Fish.kinds():
		var named: Dictionary = (strings as Dictionary).get(MobBars.NAME_PREFIX+kind.to_upper(),{}) if strings is Dictionary else {}
		check(not str(named.get("en","")).is_empty() and not str(named.get("de","")).is_empty(),"%s is named on the mob bars in English and German" % kind)

func _start() -> void:
	app = Node3D.new()
	app.set_script(load(STAGE_APP))
	root.add_child(app)
	await process_frame
	check(str(app.catalogue_root).begins_with("user://duskroot_test_runs"),"a test run never uses the player's worlds")
	app.begin()
	var waited := Time.get_ticks_msec()
	for frame in range(WAIT_FRAMES):
		await process_frame
		if app.started or Time.get_ticks_msec()-waited>WAIT_MSEC: break
	check(app.world_ready and app.started and app.world_root.get_script()==load(STAGE),"the stage is open and play has started")
	# The stage has no edit authority, so the app makes no impacts: made here
	# as the app makes them.
	if WorldImpacts.of(app)==null:
		var impacts := WorldImpacts.new()
		impacts.configure(app.world_root,app.player,app.session.world)
		app.world_root.add_child(impacts)
	spawner = FishSpawner.new()
	spawner.player = app.player
	spawner.clock = func() -> int: return 720
	# A director that only credits the player (MobDirector.credited_actor).
	var director := MobDirector.new()
	director.player = app.player
	director.authority = app.session.world
	spawner.director = director
	app.world_root.add_child(spawner)

func _end() -> void:
	# The director never entered the tree: its parts were never its children.
	if spawner!=null and spawner.director!=null:
		var director := spawner.director
		for part: Node in [director.fragments,director.fishes,director.frame_loader]: part.free()
		director.free()
	if app!=null:
		for player: Node in app.find_children("*","AudioStreamPlayer",true,false)+app.find_children("*","AudioStreamPlayer3D",true,false):
			player.call("stop")
		app.queue_free()
	app = null
	var quiet_from := Time.get_ticks_msec()
	var frame := 0
	while frame<QUIET_FRAMES or Time.get_ticks_msec()-quiet_from<QUIET_MSEC:
		frame += 1
		await process_frame
	print("FISH VITALS TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

## A blow finds the fish and hurts it, it flees; the next defeats it: gone,
## its drops credited; then no more hits.
func _check_hits() -> void:
	var basin := SwimStage.basin_rect()
	var at := Vector3(basin.position.x+float(SwimStage.RAMP+SwimStage.DEEP/2)*TerrainEdits.COLUMN_METRES,-1.0,basin.get_center().y-0.5)
	var came := spawner.spawn_group("test",{"id":"fish@vitals:0","kind":KIND,"form":str((Fish.traits_of(KIND).forms as Array)[0]),
		"members":[{"spawn_id":"fish@vitals:0:0","x":at.x,"z":at.z,"size":1.0}]})
	check(came.size()==1 and came[0].vitals!=null,"%s comes with its vitals" % KIND)
	if came.is_empty(): return
	var fish: Fish = came[0]
	for tick in range(2): await physics_frame
	var impacts := WorldImpacts.of(app)
	check(impacts!=null,"blows are resolved on the stage")
	# The fish's sounds (user 2026-10-27) are in the catalogue.
	for id: StringName in [FishLook.SPLASH_SOUND,FishLook.VANISH_SOUND,FishLook.BURST_SOUND,FishLook.REST_SOUND,FishSpawner.SNAP_SOUND,FishSpawner.SCALE_SOUND]:
		check(app.audio!=null and app.audio.catalogue.stream(id)!=null,"the sound %s is there" % id)
	if impacts==null: return
	var blow := {"at":fish.global_position,"reach":0.5,"damage":HURT,"source":app.player,"player":false}
	check(not impacts.bystanders(blow).has(fish),"a fish never stands in a creature's blow as a bystander (BlowHold)")
	var health := fish.vitals.entity.health
	var report := impacts.strike(blow)
	check((report.hit as Array).has(fish) and is_equal_approx(fish.vitals.entity.health,health-HURT) and is_equal_approx(float(report.dealt),HURT),"a blow finds the fish and takes %.0f of its health (%.1f left)" % [HURT,fish.vitals.entity.health])
	var bars := MobBars.of(app)
	check(bars!=null and bars.engaged().has(fish),"hit, its health shows on the mob bars")
	# An aim and a flight find it like another animal (user 2026-10-27).
	var across := Vector3(FLIGHT_M,0.0,0.0)
	check(MobProjectile.first_creature_in(self,app.player,fish.global_position-across,fish.global_position+across,FLIGHT_REACH,FLIGHT_HEIGHT)==fish,"a projectile's flight meets it")
	var camera: Camera3D = app.camera
	var ray := func(from: Vector3, motion: Vector3, mask: int) -> Dictionary:
		return app.world_root.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,from+motion,mask))
	var picked := CombatAim.pick(camera,camera.unproject_position(fish.global_position),app.player,ray)
	check(picked.get("body")==fish,"the aim picks it")
	var fled := false
	for tick in range(FLEE_TICKS):
		await physics_frame
		fled = fled or fish.mind.state==FishBrain.Mind.FLEE
	check(fled,"hit, it flees")
	var memory: MatterMemory = app.session.world.player_matter(app.player.actor_id)
	var bones := memory.amount(FishVitals.BONE) if memory!=null else -1
	var fell := []
	spawner.fell.connect(func(_where: Vector3, gains: Dictionary) -> void: fell.append(gains))
	report = impacts.strike({"at":fish.global_position,"reach":0.5,"damage":DEFEAT,"source":app.player,"player":false})
	await physics_frame
	check(not is_instance_valid(fish) and spawner.fishes.is_empty() and fell.size()==1,"a blow that defeats it takes it out of the water")
	var gains: Dictionary = fell[0] if not fell.is_empty() else {}
	check(memory!=null and int(gains.get(FishVitals.BONE,0))==1 and memory.amount(FishVitals.BONE)==bones+1,"its fish bones are credited to the player (%d -> %d)" % [bones,memory.amount(FishVitals.BONE) if memory!=null else -1])
	check(spawner._falls.get("fish@vitals:0:0",0)==1,"its fall is counted (its next fall rolls anew)")
	# Its chunk is planned again only after it left (the fish cap keeps it gone until then).
	spawner.on_evicted("test")
	var again := spawner.spawn_group("test",{"id":"fish@vitals:0","kind":KIND,"form":str((Fish.traits_of(KIND).forms as Array)[0]),
		"members":[{"spawn_id":"fish@vitals:0:0","x":at.x,"z":at.z,"size":1.0}]})
	check(again.size()==1,"its chunk planned again brings it back")
	if again.is_empty(): return
	for tick in range(2): await physics_frame
	var twice: Fish = again[0]
	twice.take_hit(DEFEAT,twice.global_position)
	check(twice.take_hit(HURT,twice.global_position)==0.0,"a defeated fish takes no more hits")
	await physics_frame
