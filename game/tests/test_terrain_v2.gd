extends SceneTree
## Terrain v2 in the real play path: safe spawn, a ramp climbs exactly one
## terrace, cliffs block both ways, shallow shore slows without sinking.

const INPUTS := {"e":["move_right","move_down"],"w":["move_left","move_up"],
	"s":["move_left","move_down"],"n":["move_right","move_up"]}
const STEP := {"n":Vector2i(0,-1),"e":Vector2i(1,0),"s":Vector2i(0,1),"w":Vector2i(-1,0)}

var checks := 0
var failures := 0
var app
var world: GeneratedWorld

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func frames(count: int) -> void:
	for i in range(count): await physics_frame

func centre(at: Vector2i, level: int) -> Vector3:
	return Vector3(at.x*2.0+1.0,level*1.5,at.y*2.0+1.0)

## Parks the player, lets streaming settle around the target, then drops in.
func teleport(position: Vector3) -> void:
	app.player.set_physics_process(false)
	app.player.position = position+Vector3.UP*0.1
	app.last_safe_position = app.player.position
	var deadline := Time.get_ticks_msec()+8000
	while Time.get_ticks_msec()<deadline:
		await physics_frame
		if world.runtime.settled() and world.has_ground(position) and not world.cell_at(position.x,position.z).is_empty(): break
	await frames(3)
	app.player.position = position+Vector3.UP*0.1
	app.player.velocity = Vector3.ZERO
	app.player.set_physics_process(true)
	await frames(10)

func walk(dir: String, seconds: float) -> Array:
	var start: Vector3 = app.player.position
	var slowest := 1.0
	for action: String in INPUTS[dir]: Input.action_press(action)
	var until := Time.get_ticks_msec()+int(seconds*1000.0)
	while Time.get_ticks_msec()<until:
		await physics_frame
		slowest = minf(slowest,app.player.terrain_speed_scale)
	for action: String in INPUTS[dir]: Input.action_release(action)
	await frames(10)
	return [start,app.player.position,slowest]

func find(field: TerracedWorldGenerator.Field, origin: Vector2i, accept: Callable) -> Vector2i:
	for ring in range(90):
		for dy in range(-ring,ring+1):
			for dx in range(-ring,ring+1):
				if maxi(absi(dx),absi(dy))==ring and accept.call(field,origin+Vector2i(dx,dy)): return origin+Vector2i(dx,dy)
	return Vector2i(999999,999999)

func run() -> void:
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	app.begin()
	var deadline := Time.get_ticks_msec()+15000
	while not app.world_ready and Time.get_ticks_msec()<deadline: await physics_frame
	world = app.world_root
	check(world.status=="READY","Terrain v2 world becomes READY: "+world.failure)
	if world.status!="READY":
		finish()
		return
	await frames(15)
	var spawn_cell := world.cell_at(app.player.position.x,app.player.position.z)
	check(app.player.is_on_floor() and spawn_cell.get("kind","")=="ground" and world.is_open_ground(app.player.position.x,app.player.position.z),
		"Player spawns standing on open dry terrace ground")
	check(absf(app.player.position.y-float(spawn_cell.get("level",99))*1.5)<0.2,"Spawn height matches its terrace level")
	var generator: TerracedWorldGenerator = world.runtime.generator
	var field := TerracedWorldGenerator.Field.new(generator)
	var origin := Vector2i(floori(app.player.position.x/2.0),floori(app.player.position.z/2.0))
	# Ramp: approach from its back cell and walk up.
	var ramp := find(field,origin,func(f: TerracedWorldGenerator.Field, at: Vector2i) -> bool:
		var c := f.cell(at.x,at.y)
		if c.kind!="ramp": return false
		var up: Vector2i = at+STEP[c.dir]
		return f.cell(up.x,up.y).kind=="ground" and f.cell(up.x+STEP[c.dir].x,up.y+STEP[c.dir].y).level==c.level+1)
	check(ramp.x!=999999,"A deterministic ramp exists near spawn")
	if ramp.x!=999999:
		var info := field.cell(ramp.x,ramp.y)
		var back: Vector2i = ramp-STEP[info.dir]
		await teleport(centre(back,info.level))
		var result := await walk(info.dir,1.1)
		check(result[1].y>result[0].y+1.3 and app.player.is_on_floor(),"Ramp climbs one 1.5 m terrace: %s -> %s" % [result[0],result[1]])
		check(Vector2(result[1].x-result[0].x,result[1].z-result[0].z).length()>3.0,"Ramp walk does not get stuck")
	# Cliff top: walking toward a lower non-ramp neighbour must not drop.
	var top := find(field,origin,func(f: TerracedWorldGenerator.Field, at: Vector2i) -> bool:
		var c := f.cell(at.x,at.y)
		if c.kind!="ground": return false
		var low := f.cell(at.x+1,at.y)
		return low.kind=="ground" and low.level==c.level-1 and f.cell(at.x-1,at.y).level==c.level)
	check(top.x!=999999,"A cliff edge exists near spawn")
	if top.x!=999999:
		var level: int = field.cell(top.x,top.y).level
		await teleport(centre(top-Vector2i(1,0),level))
		var result := await walk("e",1.5)
		check(absf(result[1].y-level*1.5)<0.2 and app.player.is_on_floor(),"Cliff rail blocks walking off a terrace: y=%.2f" % result[1].y)
		# And from below: the face blocks walking up.
		await teleport(centre(top+Vector2i(1,0),level-1))
		result = await walk("w",1.0)
		check(absf(result[1].y-(level-1)*1.5)<0.2 and result[1].x>(top.x+1)*2.0-0.05,"Cliff face blocks walking up: %s" % result[1])
	# Shore: from a dry bank cell into shallow water on the same level.
	var bank := find(field,origin,func(f: TerracedWorldGenerator.Field, at: Vector2i) -> bool:
		var c := f.cell(at.x,at.y)
		return c.kind=="ground" and f.cell(at.x-1,at.y).kind=="ground" and f.cell(at.x+1,at.y).kind=="water_shallow" \
			and f.cell(at.x+2,at.y).kind.begins_with("water") and f.cell(at.x+1,at.y).level==c.level)
	check(bank.x!=999999,"A wadeable shore exists within reach of spawn")
	if bank.x!=999999:
		var level: int = field.cell(bank.x,bank.y).level
		await teleport(centre(bank-Vector2i(1,0),level))
		var result := await walk("e",1.2)
		check(result[2]<=GeneratedWorld.SHALLOW_SPEED+0.01,"Shallow shore slows the player")
		check(result[1].x>bank.x*2.0+2.2 and result[1].y>level*1.5-0.5 and app.player.is_on_floor(),"Player wades in without falling through: %s" % result[1])
	finish()

func finish() -> void:
	for action: String in ["move_right","move_down","move_left","move_up"]: Input.action_release(action)
	if is_instance_valid(app): app.queue_free()
	await frames(3)
	print("TERRAIN V2 TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
