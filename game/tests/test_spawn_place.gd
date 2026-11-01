extends SceneTree
## A creature stands at its spawn point before its mind starts (regression of
## 2026-10-14). Spawned by the real fragment spawner away from the world
## origin, under a moved parent, every kind it knows has its home there
## before it comes into the world and stands there when its first state is
## entered, and its first goals are taken from there (the Glutkaefer's first
## patrol leg, the Kiesel-Molch's first wander point), not from the world
## origin; its body came into the physics server at its spawn point (a
## kinematic body placed later is swept from the world origin in the next
## step), and none of them is noted as placed after it entered
## (ActorContact.placed_late); inside FragmentMob._ready, which every kind
## shares, a creature placed by any other caller is placed before its first
## state is entered, and its late placement is noted. Headless:
## Godot --headless --path game --script res://tests/test_spawn_place.gd

## The spawn point: far from the world origin and the start clearing, on
## ground above the origin's height.
const SPOT := Vector3(437.3,3.25,-212.6)
## The spawner stands moved: a spawn point is a world position.
const PARENT_OFFSET := Vector3(-12.0,1.5,7.0)
const TOLERANCE := 0.001
## The element of the rift of the cave the cave's kinds spawn in.
const CAVE_ELEMENT := "moon"

var failures: Array[String] = []
## Checks made (the full suite reads the summary line, tools/check.py).
var checks := 0
## The creature last spawned: its home and its body's transform in the physics
## server as it came into the world (before its _ready, so before anything
## could put a body placed too late right), and where it stood once its
## _ready, which ends in its first state, was done.
var entered: Dictionary = {}
var first_state: Dictionary = {}

## A world without terrain for the spawner: open ground everywhere at one
## height, in the biome the kind under test asks for.
class OpenWorld extends GeneratedWorld:
	var biome := ""
	var floor_y := 0.0

	func terrain_ray(x: float, z: float, _actor: RID = RID(), _from: float = RAY_TOP) -> Dictionary:
		return {"position":Vector3(x,floor_y,z),"normal":Vector3.UP}

	func cell_at(_x: float, _z: float) -> Dictionary:
		return {"biome":biome}

	func open_spot_near(x: float, z: float, _rings: int = 3) -> Dictionary:
		return {"x":x,"z":z}

## A Kiesel-Molch that notes where it stood when its first state was entered.
class WatchedNewt extends Kieselmolch:
	var watched := false
	var first_at := Vector3.INF
	var first_home := Vector3.INF

	func set_state(next: String) -> void:
		if not watched:
			watched = true
			first_at = global_position
			first_home = home
		super(next)

func _initialize() -> void:
	call_deferred("run")

func _ground(x: float, z: float, _from_y: float = 0.0) -> Dictionary:
	return {"position":Vector3(x,SPOT.y,z),"normal":Vector3.UP}

func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok: failures.append(what)
	print(("ok   " if ok else "FAIL ")+what)

func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x-b.x,a.z-b.z).length()

func _on_child_entered(node: Node) -> void:
	var mob := node as FragmentMob
	if mob==null: return
	var server: Transform3D = PhysicsServer3D.body_get_state(mob.get_rid(),PhysicsServer3D.BODY_STATE_TRANSFORM)
	entered = {"home":mob.home,"server":server.origin}
	var note := func() -> void: first_state = {"at":mob.global_position,"home":mob.home,"state":mob.state}
	mob.ready.connect(note,CONNECT_ONE_SHOT)

func run() -> void:
	var world := OpenWorld.new()
	world.floor_y = SPOT.y
	var director := MobDirector.new()
	director.world = world
	director.ground = _ground
	var spawner := FragmentSpawner.new()
	spawner.configure(director)
	root.add_child(spawner)
	spawner.position = PARENT_OFFSET
	spawner.child_entered_tree.connect(_on_child_entered)
	for kind: String in FragmentSpawner.KINDS:
		var rule: Dictionary = FragmentSpawner.KINDS[kind]
		if not Creature.library_exists(str(rule.root)):
			_check(false,"%s: its runtime export exists" % kind)
			continue
		world.biome = str(rule.biome)
		# The cave's kinds (no biome) spawn only in a cave, in its rift's element.
		world.cave = null
		if str(rule.biome).is_empty():
			world.cave = CaveLayout.new()
			world.cave.element = CAVE_ELEMENT
		var spawn := {"spawn_id":"%s@9,-5:0" % kind,"x":SPOT.x,"z":SPOT.z,"rng":7}
		var swarm: GlimmfalterSwarm = null
		if kind==Glimmfalter.KIND:
			var library: Dictionary = Creature.library_of(Glimmfalter.DATA_ROOT).data
			swarm = GlimmfalterSwarm.new([SPOT] as Array[Vector3],7,float(library.runtime.pace_mps[Glimmfalter.FLUTTER]))
			spawn["swarm"] = swarm
			spawn["index"] = 0
		entered = {}
		first_state = {}
		var mob := spawner._spawn("test",kind,spawn)
		_check(mob!=null,"%s: the spawner spawns it" % kind)
		if mob==null: continue
		if swarm!=null: swarm.join(mob as Glimmfalter)
		var known: Vector3 = entered.get("home",Vector3.INF)
		var at: Vector3 = first_state.get("at",Vector3.INF)
		var home: Vector3 = first_state.get("home",Vector3.INF)
		_check(known.distance_to(SPOT)<TOLERANCE,"%s: its home was its spawn point before it came into the world (%s)" % [kind,known])
		_check(not str(first_state.get("state","")).is_empty(),"%s: its first state was entered as it came into the world (%s)" % [kind,first_state.get("state","")])
		_check(at.distance_to(SPOT)<TOLERANCE,"%s: it stood at its spawn point when its first state was entered (%s)" % [kind,at])
		_check(home.distance_to(SPOT)<TOLERANCE,"%s: its home was its spawn point when its first state was entered (%s)" % [kind,home])
		_check(mob.global_position.distance_to(SPOT)<TOLERANCE and mob.home.distance_to(SPOT)<TOLERANCE,"%s: it stands at its home after the spawn" % kind)
		var server: Vector3 = entered.get("server",Vector3.INF)
		_check(server.distance_to(SPOT)<TOLERANCE,"%s: its body came into the physics server at its spawn point (%s)" % [kind,server])
		match kind:
			"glutkaefer":
				var leg := (mob as Glutkaefer).patrol_to
				_check(_flat(leg,SPOT)<=Glutkaefer.ZIGZAG_LEG+TOLERANCE,"Glutkaefer: its first patrol leg leads from its spawn point (its end %.2f m from it, %.2f m from the world origin)" % [_flat(leg,SPOT),_flat(leg,Vector3.ZERO)])
			"kieselmolch":
				var goal := (mob as Kieselmolch).wander_to
				_check(_flat(goal,SPOT)<=Kieselmolch.WANDER_RADIUS+TOLERANCE,"Kiesel-Molch: its first wander point lies round its spawn point (%.2f m from it, %.2f m from the world origin)" % [_flat(goal,SPOT),_flat(goal,Vector3.ZERO)])
	_check(ActorContact.placed_late.is_empty(),"no kind the spawner spawned was placed after it entered (placed after: %s)" % ", ".join(ActorContact.placed_late))
	# The order inside FragmentMob._ready, which every kind shares, for a
	# caller that adds it before placing it.
	var newt := WatchedNewt.new()
	newt.configure(Entity.create("test@watched","kieselmolch",1,"earth","wild",Kieselmolch.MAX_HEALTH),null,_ground,7,SPOT)
	var noted := ActorContact.placed_late.size()
	spawner.add_child(newt)
	_check(newt.watched and newt.first_at.distance_to(SPOT)<TOLERANCE and newt.first_home.distance_to(SPOT)<TOLERANCE,"a fragment creature is placed before its first state is entered (%s)" % newt.first_at)
	_check(ActorContact.placed_late.size()==noted+1,"its late placement is noted (placed after: %s)" % ", ".join(ActorContact.placed_late))
	spawner.free()
	director.fragments.free()
	director.fishes.free()
	director.frame_loader.free()
	director.free()
	world.free()
	print("SPAWN PLACE: %d checks, %d failures" % [checks,failures.size()])
	print("SPAWN_PLACE %s" % ("PASS" if failures.is_empty() else "FAIL: "+"; ".join(failures)))
	quit(0 if failures.is_empty() else 1)
