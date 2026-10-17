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
##  - a creature throws only what its kind names.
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
	for key: String in ["look","flight","trail","break"]:
		var broken := good.duplicate(true)
		broken.erase(key)
		check(not ProjectileSpec.new()._read(broken,"ice_shard").is_empty(),"a spec without its %s is refused" % key)
	check(ProjectileSpec.of("no_such_projectile")==null,"a spec that does not exist is null")

func _kinds() -> void:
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

func run() -> void:
	_specs()
	_kinds()
	await _throwing()
	print("PROJECTILE SPEC: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
