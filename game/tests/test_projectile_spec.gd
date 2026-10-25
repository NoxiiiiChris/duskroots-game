extends SceneTree
## Things flung as data and the thin creature base (creature-architecture.md
## 7, user 2026-10-17):
##  - every projectile spec in game/data/projectiles is read and its export
##    exists; broken data is refused whole;
##  - the kinds' traits (game/data/creatures/kinds.json) are the user's, and a
##    kind's throws name specs that exist;
##  - the one throw path: per target its ground query (from the spec's start),
##    the projectile made, added and launched, in that order; a spec without
##    its export throws nothing before any query; forms by the target's index;
##    the thrower's element and tint only where the spec takes them;
##  - a creature throws only what its kind names;
##  - the spell's bolt (element_bolt): one export per known element (bolt
##    v2), a flight under gravity that asks no ground, hits creatures, pooled, with
##    light and its element's trail;
##  - the bolt stands on its export's pivot (look anchor "pivot", bolt v2
##    step 3), after its first launch and a pooled relaunch in another
##    element; a mob's thing flung keeps the fixed anchor.
## Headless: Godot --headless --path game --script res://tests/test_projectile_spec.gd

class StubWorld extends GeneratedWorld:
	var asked: Array[String] = []
	func terrain_ray(x: float, z: float, _actor: RID = RID(), from: float = RAY_TOP) -> Dictionary:
		asked.append("%s,%s from %s" % [str(x),str(z),str(from)])
		return {"position":Vector3(x,-0.5,z),"normal":Vector3.UP}

const SPECS: Array[String] = ["ice_shard","rock_splinter","web_lump","gel_lump"]
const TRAITS := {"glutkaefer":"hostile","eisschnepfe":"hostile","hohlspinne":"hostile","kieselmolch":"neutral","erzknacker":"neutral","glimmfalter":"passive"}

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)
		print("FAIL: "+message)

func _specs() -> void:
	for spec_id: String in SPECS:
		var spec := ProjectileSpec.of(spec_id)
		check(spec!=null and spec.id==spec_id and spec.available(),"%s: read, and its export exists" % spec_id)
	var lump := ProjectileSpec.of("gel_lump")
	check(lump!=null and is_equal_approx(lump.pixel_size,SlimeMotion.PIXEL_SIZE) and lump.element=="thrower" and lump.colouring=="thrower_element","gel lump: the Slime's pixel size, its element and colour")
	var web := ProjectileSpec.of("web_lump")
	check(web!=null and web.status.size()==1 and str(web.status[0].id)=="webbed" and is_equal_approx(float(web.status[0].magnitude),0.6) and is_equal_approx(float(web.status[0].duration),3.0),
		"web lump: caught, much slower for 3 s (user 2026-10-11)")
	var splinter := ProjectileSpec.of("rock_splinter")
	check(splinter!=null and splinter.forms.size()==3 and splinter.form(4)=="fly_b" and is_equal_approx(splinter.depth_radius,splinter.hit_reach) and splinter.colouring=="ground_at_start",
		"rock splinter: three forms by index, its depth its reach, the ground's colour")
	for broken: Dictionary in [{},{"schema_version":2,"id":"x"},{"schema_version":1,"id":"other"}]:
		var spec := ProjectileSpec.new()
		check(not spec._read(broken,"x").is_empty(),"broken spec data is refused: %s" % str(broken))
	var good: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ProjectileSpec.FOLDER+"ice_shard.json"))
	for key: String in ["look","flight","break"]:
		var broken := good.duplicate(true)
		broken.erase(key)
		check(not ProjectileSpec.new()._read(broken,"ice_shard").is_empty(),"a spec without its %s is refused" % key)
	# A trail is optional since package 6 (the Elemental's splinter sheds nothing in flight).
	var bare := good.duplicate(true)
	bare.erase("trail")
	var trailless := ProjectileSpec.new()
	check(trailless._read(bare,"ice_shard").is_empty() and trailless.trail_particle.is_empty(),"a spec without a trail reads clean and sheds nothing")
	check(ProjectileSpec.of("no_such_projectile")==null,"a spec that does not exist is null")

func _bolt() -> void:
	var bolt := ProjectileSpec.of("element_bolt")
	check(bolt!=null and bolt.per_element() and bolt.flight=="ballistic" and bolt.ground_query=="none" and bolt.hits=="creatures" and bolt.pooled,
		"element bolt: one export per element, a flight under gravity with no ground query, hits creatures, pooled")
	if bolt==null: return
	for element_id: String in Entity.all_elements():
		check(bolt.root_for(element_id)=="res://assets/runtime/spells/bolt_%s/v2/" % element_id and bolt.available_for(element_id),"element bolt: the export of %s" % element_id)
	check(bolt.anchor_pivot and not ProjectileSpec.of("ice_shard").anchor_pivot,"element bolt: its look stands on its export's pivot, a mob's does not")
	check(not bolt.available() and not bolt.available_for("") and not bolt.available_for("no_such_element"),"element bolt: no export without a known element")
	check(bolt.trail_for("flame")=="embers" and bolt.trail_for("frost")=="rime" and bolt.trail_for("no_such_element")=="sparkle","element bolt: its trail per element, sparkle for the rest")
	var flame := RiftFx.style("flame")
	check(bolt.colours_for("flame")==([flame.core,flame.mid,flame.edge] as Array[Color]),"element bolt: its trail in the element's style")
	check(bolt.light_range>0.0 and bolt.light_energy>0.0,"element bolt: what glows gives real light")
	var sustain := bolt.sustain
	check(sustain!=null and sustain.wisp_particle=="wisp" and sustain.wisp_for("flame").size()==3 and sustain.wisp_for("frost").size()==3 and sustain.wisp_for("water").size()==3
		and sustain.wisp_for("earth").size()==3 and sustain.wisp_for("nature").is_empty() and sustain.wisp_for("star").is_empty() and sustain.mote_count==3 and sustain.shadow_size.x>0.0,
		"element bolt: smoke, steam or dust behind it in flame, frost, water and earth only, three motes and its contact shadow (user 2026-10-25)")
	var good: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ProjectileSpec.FOLDER+"element_bolt.json"))
	var asks := good.duplicate(true)
	asks.ground_query = "top"
	check(not ProjectileSpec.new()._read(asks,"element_bolt").is_empty(),"a flight under gravity with a ground query is refused")
	var arc_without := good.duplicate(true)
	arc_without.flight = {"model":"arc_to_target","speed":1.0,"hit_reach":0.3,"hit_height":0.3}
	check(not ProjectileSpec.new()._read(arc_without,"element_bolt").is_empty(),"an arc with no ground query is refused")
	for broken: Array in [["hits","everyone"],["hits","player"],["pooled","false"],["light",{"range":-1.0,"energy":0.9}],["light",{"range":2.4}],
			["trail",{"particle":{"flame":"embers"},"every":0.04,"colours":"element_style"}],["trail",{"particle":{"flame":"no_such_particle","fallback":"sparkle"},"every":0.04,"colours":"element_style"}],
			["trail",{"particle":{"fallback":"sparkle"},"every":0.04,"colours":"element_stlye"}],["look",{"shading":"unlit","depth_radius":0.0,"anchor":"middle"}],
			["look",{"shading":ProjectileSpec.EXPORT_GLOW,"channel":"fx","anchor":ProjectileSpec.ANCHOR_PIVOT}],["sustain","none"],
			["sustain",{"wisp":{"particle":"no_such_particle","every":0.03,"colours":{"flame":[[1,2,3],[1,2,3],[1,2,3]]}}}],
			["sustain",{"wisp":{"particle":"wisp","every":0.03,"colours":{"void":[[1,2,3]]}}}],["sustain",{"wisp":{"particle":"wisp","every":0.03,"colours":{"flame":[[1,2]]}}}],
			["sustain",{"motes":{"count":0,"radius_m":0.15,"turn_s":0.5,"texels":[1,2]}}],["sustain",{"motes":{"count":3,"radius_m":0.15,"turn_s":0.5,"texels":[2,1]}}],
			["sustain",{"shadow":{"size_m":[0.28],"reach_m":3.0}}],["sustain",{"shadow":{"size_m":[0.28,0.14],"reach_m":0.0}}]]:
		var wrong := good.duplicate(true)
		wrong[broken[0]] = broken[1]
		check(not ProjectileSpec.new()._read(wrong,"element_bolt").is_empty(),"a bolt with %s %s is refused" % [str(broken[0]),str(broken[1])])
	check(ProjectileSpec.new()._read(good,"element_bolt").is_empty(),"the bolt's own data reads clean")
	var shard: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ProjectileSpec.FOLDER+"ice_shard.json"))
	shard.sustain = good.sustain
	check(not ProjectileSpec.new()._read(shard,"ice_shard").is_empty(),"a sustain on a flight that does not show it is refused")

## An Elemental's splinter (package 6, user 2026-10-20): a ground flight of
## one export per element in its thrower's own look, a mob's projectile.
func _ground_flight() -> void:
	var splinter := ProjectileSpec.of("elemental_splinter")
	check(splinter!=null and splinter.per_element() and splinter.flight=="level_ground" and splinter.ground_query=="none" and splinter.hits=="player" and not splinter.pooled
		and splinter.export_look and splinter.channel==LookContract.FX,"elemental splinter: one export per element, a ground flight at the player, no ground query, its export's look on its effects")
	if splinter==null: return
	check(splinter.available_for("earth") and splinter.available_for("flame") and not splinter.available_for("frost") and not splinter.available(),"elemental splinter: the export of each element there is")
	check(is_equal_approx(splinter.speed,9.0) and is_equal_approx(splinter.range_m,12.0) and is_equal_approx(splinter.hit_reach,0.18) and is_equal_approx(splinter.settle_m,2.0)
		and splinter.settle_to=="splinter_height_m" and is_equal_approx(splinter.damage,16.0) and is_equal_approx(splinter.push,3.0) and splinter.hit_voice=="splinter_hit"
		and is_equal_approx(splinter.light_from_export,0.45) and splinter.trail_particle.is_empty(),"elemental splinter: the user's values (9 m/s, 12 m, 16, a push of 3), its light and voice, no trail")
	var good: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ProjectileSpec.FOLDER+"elemental_splinter.json"))
	check(ProjectileSpec.new()._read(good,"elemental_splinter").is_empty(),"the splinter's own data reads clean")
	for broken: Array in [["hits","creatures"],["ground_query","top"],["pooled",true],["flight",{"model":"level_ground","speed":9.0,"hit_reach":0.18,"hit_height":1.5}],
			["look",{"shading":"crack"}],["look",{"shading":"glow","channel":""}],["hit",{"damage":16.0,"push":-1.0}]]:
		var wrong := good.duplicate(true)
		wrong[broken[0]] = broken[1]
		check(not ProjectileSpec.new()._read(wrong,"elemental_splinter").is_empty(),"a ground flight with %s %s is refused" % [str(broken[0]),str(broken[1])])

## Thrown the one way: no ground asked, each along its heading from the
## hand's ground point at the hand's height, in its export's effects, lit,
## settling as it flies, gone at its range.
func _ground_throw() -> void:
	var world := StubWorld.new()
	var parent := Node3D.new()
	root.add_child(parent)
	var by := Node3D.new()
	parent.add_child(by)
	var from := Vector3(0.0,0.0,0.0)
	var targets: Array[Vector3] = [Vector3(12.0,0.0,0.0),Vector3(0.0,0.0,12.0)]
	var launch := ProjectileLaunch.make("elemental_splinter",by,from,targets,16.0,[],"elemental_earth",1.0)
	launch.element = "earth"
	launch.height = 1.6
	launch.form_by_index = false
	var made := Flinging.throw(parent,world,launch)
	var data: Dictionary = Creature.library_of(ElementalActor.data_root("earth")).data
	check(made.size()==2 and world.asked.is_empty() and made.all(func(thing: MobProjectile) -> bool: return thing.is_physics_processing() and thing.data_root==ElementalActor.data_root("earth")),
		"two splinters fly, of the earth's export, and no ground was asked (%s)" % str(world.asked))
	if made.size()!=2: return
	var first := made[0]
	check(first.heading.is_equal_approx(Vector3.RIGHT) and made[1].heading.is_equal_approx(Vector3.BACK) and is_equal_approx(first.height,1.6) and is_equal_approx(first.picture,float(data.runtime.splinter_height_m)),
		"each along its own heading, let go at the hand's height, settling to its picture's")
	var channel_frames: Dictionary = Creature.library_of(ElementalActor.data_root("earth")).channel_frames
	check(first.visual.sprite_frames==channel_frames.fx and first.visual.offset==Vector2(-384.0,-284.0) and str(first.visual.animation).begins_with("splinter_"),"drawn from its thrower's effects, on their pivot")
	check(first.light!=null and is_equal_approx(first.light.light_energy,float(data.runtime.light_energy)*0.45) and is_equal_approx(first.light.omni_range,float(data.runtime.light_range_m)),
		"its light is its thrower's, at the spec's share")
	check(is_equal_approx(first.visual.position.y,CreatureLook.picture_rise(data,first.height-first.picture)),"its picture lifted as far as its height stands over its picture's")
	var height := first.height
	for tick in range(30): await physics_frame
	check(is_instance_valid(first) and first.global_position.x>3.0 and first.height<height,"it flies along the ground and settles (%s, %s)" % [str(first.global_position) if is_instance_valid(first) else "gone",str(first.height) if is_instance_valid(first) else "-"])
	for tick in range(90): await physics_frame
	await process_frame
	check(not is_instance_valid(first) or first.is_queued_for_deletion(),"at its range it breaks and is gone")
	parent.queue_free()
	world.free()
	await process_frame

func _kinds() -> void:
	var elemental := CreatureSpec.of(ElementalActor.KIND)
	check(elemental!=null and elemental.aggression=="hostile" and elemental.role=="boss" and elemental.control=="own" and elemental.allegiance=="wild"
		and elemental.throws==(["elemental_splinter"] as Array[String]),"the Elementals: one kind, hostile, a boss, own control, wild, throwing their splinter (user 2026-10-20)")
	for kind: String in TRAITS:
		var spec := CreatureSpec.of(kind)
		check(spec!=null and spec.aggression==TRAITS[kind] and spec.role=="" and spec.control=="own" and spec.allegiance=="wild","%s: the user's traits" % kind)
	check(CreatureSpec.of("eisschnepfe").throws==(["ice_shard"] as Array[String]) and CreatureSpec.of("erzknacker").throws==(["rock_splinter"] as Array[String])
		and CreatureSpec.of("hohlspinne").throws==(["web_lump"] as Array[String]) and CreatureSpec.of("glutkaefer").throws.is_empty(),"each kind names the things it flings")
	var bad := CreatureSpec.new()
	check(not bad._read({"aggression":"grumpy","role":"","control":"own","allegiance":"wild"},"x").is_empty() and not CreatureSpec.new()._read({"aggression":"hostile","role":"",
		"control":"own","allegiance":"wild","throws":["nothing"]},"x").is_empty(),"unknown traits or a throw of no spec are refused")

func _throwing() -> void:
	var world := StubWorld.new()
	var parent := Node3D.new()
	root.add_child(parent)
	var by := Node3D.new()
	parent.add_child(by)
	var targets: Array[Vector3] = [Vector3(1,2,3),Vector3(4,5,6),Vector3(7,8,9),Vector3(-1,0,-2)]
	var splinters := ProjectileLaunch.make("rock_splinter",by,Vector3.UP,targets,7.0,[],"erzknacker",1.1)
	var made := Flinging.throw(parent,world,splinters)
	var expected: Array[String] = []
	for target: Vector3 in targets: expected.append("%s,%s from %s" % [str(target.x),str(target.z),str(GeneratedWorld.RAY_TOP)])
	check(made.size()==4 and world.asked==expected,
		"a throw asks the ground for each target in order, from the top for a splinter (%s)" % str(world.asked))
	check(made.map(func(thing: MobProjectile) -> String: return thing.clip)==["fly_a","fly_b","fly_c","fly_a"] and made.all(func(thing: MobProjectile) -> bool: return thing.get_parent()==parent and thing.spec.id=="rock_splinter"),
		"forms by the target's index, every one under its thrower's spawner")
	check(is_equal_approx(made[1].target.y,-0.5) and is_equal_approx(made[0].damage,7.0) and made[0].source==by and made[0].element=="","aimed at the ground found, the throw's blow, no element of its own")
	world.asked.clear()
	var shard_targets: Array[Vector3] = [Vector3(2,1,2)]
	Flinging.throw(parent,world,ProjectileLaunch.make("ice_shard",by,Vector3.UP,shard_targets,1.0,[],"eisschnepfe",1.0))
	check(world.asked==(["%s,%s from %s" % [str(2.0),str(2.0),str(1.0+MobFooting.HEADROOM)]] as Array[String]),"a shard asks from its target's height plus headroom (%s)" % str(world.asked))
	var lump_launch := ProjectileLaunch.make("gel_lump",by,Vector3.UP,shard_targets,2.0,[],"slime",1.0)
	lump_launch.element = "frost"
	lump_launch.tint = Color.CYAN
	var lumps := Flinging.throw(parent,world,lump_launch)
	check(lumps.size()==1 and lumps[0].element=="frost" and lumps[0].tint==Color.CYAN,"a gel lump takes its thrower's element and tint")
	var shard_launch := ProjectileLaunch.make("ice_shard",by,Vector3.UP,shard_targets,1.0,[],"eisschnepfe",1.0)
	shard_launch.element = "frost"
	check(Flinging.throw(parent,world,shard_launch)[0].element=="","an ice shard deals none of its thrower's element")
	world.asked.clear()
	check(Flinging.throw(parent,world,ProjectileLaunch.make("no_such_projectile",by,Vector3.UP,shard_targets,1.0,[],"x",1.0)).is_empty() and world.asked.is_empty(),
		"a throw of a spec that cannot be made makes nothing and asks no ground")
	world.asked.clear()
	check(Flinging.throw(parent,world,ProjectileLaunch.make("element_bolt",by,Vector3.UP,shard_targets,1.0,[],"x",1.0)).is_empty() and world.asked.is_empty(),
		"the bolt is not thrown at targets: a throw of it makes nothing and asks no ground")
	# A creature throws only what its kind names.
	var beetle := Creature.new()
	beetle.take_spec("glutkaefer")
	var thrown := []
	beetle.flung.connect(func(launch: ProjectileLaunch) -> void: thrown.append(launch))
	beetle.fling(ProjectileLaunch.make("ice_shard",beetle,Vector3.ZERO,shard_targets,1.0,[],"x",1.0))
	var bird := Creature.new()
	bird.take_spec("eisschnepfe")
	bird.flung.connect(func(launch: ProjectileLaunch) -> void: thrown.append(launch))
	bird.fling(ProjectileLaunch.make("ice_shard",bird,Vector3.ZERO,shard_targets,1.0,[],"x",1.0))
	var stranger := Creature.new()
	stranger.flung.connect(func(launch: ProjectileLaunch) -> void: thrown.append(launch))
	stranger.fling(ProjectileLaunch.make("ice_shard",stranger,Vector3.ZERO,shard_targets,1.0,[],"x",1.0))
	check(thrown.size()==1 and (thrown[0] as ProjectileLaunch).thrower==bird,"a creature's throw its kind does not name is refused, and one of no known kind too")
	stranger.free()
	beetle.free()
	bird.free()
	parent.queue_free()
	world.free()
	await process_frame
	await process_frame

## A look's anchor: the bolt's at its export's pivot, a mob's thing at the
## fixed one.
func _anchors() -> void:
	var parent := Node3D.new()
	root.add_child(parent)
	var by := Node3D.new()
	parent.add_child(by)
	var bolt := MobProjectile.made(BoltSpell.bolt_spec())
	parent.add_child(bolt)
	for element_id: String in ["flame","frost"]:
		bolt.fly(BoltSpell.launch_for(SpellBook.spec("element_bolt"),by,Vector3.UP,Vector3.RIGHT,Vector3.UP+Vector3.RIGHT*3.0,element_id))
		bolt.set_physics_process(false)
		var data: Dictionary = Creature.library_of(BoltSpell.root_of(element_id)).data
		var pivot := Vector2(float(data.pivot[0]),float(data.pivot[1]))
		check(bolt.visual!=null and bolt.visual.visible and bolt.visual.offset==Vector2(-pivot.x,-(float(data.frame_size[1])-pivot.y)),
			"the %s bolt stands on its export's pivot (%s)" % [element_id,str(bolt.visual.offset if bolt.visual!=null else Vector2.INF)])
	var targets: Array[Vector3] = [Vector3(2,0,2)]
	var world := StubWorld.new()
	var shards := Flinging.throw(parent,world,ProjectileLaunch.make("ice_shard",by,Vector3.UP,targets,1.0,[],"eisschnepfe",1.0))
	var canvas: Array = Creature.library_of(ProjectileSpec.of("ice_shard").root).data.frame_size if not shards.is_empty() else [0,0]
	check(shards.size()==1 and shards[0].visual.offset==Vector2(-MobProjectile.ANCHOR.x,-(float(canvas[1])-MobProjectile.ANCHOR.y)),
		"a mob's thing flung keeps the fixed anchor")
	parent.queue_free()
	world.free()
	await process_frame

func run() -> void:
	_specs()
	_bolt()
	await _anchors()
	_ground_flight()
	_kinds()
	await _throwing()
	await _ground_throw()
	print("PROJECTILE SPEC: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
