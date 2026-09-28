extends SceneTree
## Terraced terrain in the real play path (v5: levels in 0.25 m steps): safe
## spawn, 0.25/0.5 m steps are walked up, 1.0 m ledges jumped up, cliffs (>= 1.5 m) block
## both ways, shallow shore slows without sinking.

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
	return Vector3(at.x*2.0+1.0,level*TerracedWorldGenerator.STEP_METRES,at.y*2.0+1.0)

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

func walk(dir: String, seconds: float, jump_after := -1.0) -> Array:
	var start: Vector3 = app.player.position
	var slowest := 1.0
	for action: String in INPUTS[dir]: Input.action_press(action)
	# Budgets were authored for the former 4.5 m/s walk; keep the distances.
	var slow: float = 4.5/float(app.player.walk_speed())
	seconds *= slow
	if jump_after>=0.0: jump_after *= slow
	# Physics ticks, not wall-clock time: under load the clock outruns the
	# simulation and the jump would come late.
	var ticks := Engine.physics_ticks_per_second
	var jump_tick := int(jump_after*ticks) if jump_after>=0.0 else -1
	var jumped := false
	for tick in range(int(seconds*ticks)):
		await physics_frame
		if jump_tick>=0 and not jumped and tick>=jump_tick and app.player.is_on_floor():
			jumped = app.player.start_jump()
		slowest = minf(slowest,app.player.terrain_speed_scale)
	for action: String in INPUTS[dir]: Input.action_release(action)
	await frames(10)
	return [start,app.player.position,slowest]

var _serial := 0
## Raises a hard 4 m disc by `units` steps through the world's authority.
func raise(center: Vector2i, units: int) -> bool:
	for i in range(units):
		_serial += 1
		world.authority.clock = func() -> int: return _serial*100
		var result := world.submit_edit({"intent_id":"v2:%d" % _serial,"actor":"local","op":"raise","center":[center.x,center.y],
			"size":8,"style":"hard","base_revision":world.authority.revision()})
		if not result.ok:
			push_warning("raise refused: "+str(result.reason))
			return false
	return true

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
	check(absf(app.player.position.y-float(spawn_cell.get("level",99))*TerracedWorldGenerator.STEP_METRES)<0.2,"Spawn height matches its terrace level: y %.2f, level %d" % [app.player.position.y,int(spawn_cell.get("level",99))])
	var generator: TerracedWorldGenerator = world.runtime.generator
	var field := TerracedWorldGenerator.Field.new(generator)
	var origin := Vector2i(floori(app.player.position.x/2.0),floori(app.player.position.z/2.0))
	# v5 (user decision 2026-09-25): natural terrain is almost everywhere
	# fine walkable steps; natural cliffs are rare and ramps are no longer
	# generated. Cliffs and 1.0 m ledges are therefore checked on edited
	# terrain (hard columns, same climb rules as nature), next to the spawn.
	var home := TerrainEdits.column_at(app.player.position.x,app.player.position.z)
	var ground := world.authority.height(home)
	# Platforms go where no prop or creature stands (edits there are refused).
	var spots := []
	for option: Array in [["e",Vector2i(8,0)],["w",Vector2i(-8,0)],["n",Vector2i(0,-8)],["s",Vector2i(0,8)]]:
		var centre := (Vector2(home+option[1])+Vector2(0.5,0.5))*0.5
		var free := true
		for column: Vector2i in TerrainEditAuthority.brush(home+option[1],8):
			if world._prop_blocks(column): free = false
		for occupant: Dictionary in world.authority.occupants.call():
			if Vector2(occupant.position.x,occupant.position.z).distance_to(centre)<3.0: free = false
		if free: spots.append(option)
	check(spots.size()>=2,"Fixture: two free spots beside the spawn")
	if spots.size()<2:
		finish()
		return
	var cliff_dir: String = spots[0][0]
	var cliff: Vector2i = home+spots[0][1]
	var ledge_dir: String = spots[1][0]
	var ledge: Vector2i = home+spots[1][1]
	check(raise(cliff,6) and raise(ledge,4),"Fixture: a 1.5 m and a 1.0 m hard platform are built beside the spawn")
	for i in range(240):
		await process_frame
		if world.edits_settled(): break
	var spawn_point: Vector3 = app.player.position
	# From below: the 1.5 m face cannot be walked or jumped up.
	await teleport(Vector3(spawn_point.x,ground*TerracedWorldGenerator.STEP_METRES,spawn_point.z))
	var result := await walk(cliff_dir,1.4,0.5)
	var cliff_centre := (Vector2(cliff)+Vector2(0.5,0.5))*0.5
	check(absf(result[1].y-ground*TerracedWorldGenerator.STEP_METRES)<0.2 and Vector2(result[1].x,result[1].z).distance_to(cliff_centre)>1.9,"A 1.5 m cliff cannot be walked or jumped up: %s" % [result[1]])
	# From the top: the rail keeps the player from walking off.
	var top := (Vector2(cliff)+Vector2(0.5,0.5))*0.5
	await teleport(Vector3(top.x,(ground+6)*TerracedWorldGenerator.STEP_METRES,top.y))
	result = await walk(cliff_dir,1.5)
	check(absf(result[1].y-(ground+6)*TerracedWorldGenerator.STEP_METRES)<0.2 and app.player.is_on_floor(),"Cliff rail blocks walking off a 1.5 m cliff: y=%.2f" % result[1].y)
	# 1.0 m ledge: jumped up without a ramp.
	var away := (Vector2(ledge-home)).normalized()*-0.5
	await teleport(Vector3(spawn_point.x+away.x,ground*TerracedWorldGenerator.STEP_METRES,spawn_point.z+away.y))
	result = await walk(ledge_dir,1.3,0.35)
	# Brushes raise every column from its own height, so the top follows the ground's 0.25 m steps.
	check(result[1].y>(ground+4)*TerracedWorldGenerator.STEP_METRES-0.2 and app.player.is_on_floor(),"Jumps up a 1.00 m ledge without a ramp: %s -> %s" % [result[0],result[1]])
	# Natural small steps: 0.25 and 0.5 m are walked up.
	for rise in [1,2]:
		var base := find(field,origin,func(f: TerracedWorldGenerator.Field, at: Vector2i) -> bool:
			var c := f.cell(at.x,at.y)
			var up := f.cell(at.x+1,at.y)
			return c.kind=="ground" and up.kind=="ground" and up.level-c.level==rise and f.cell(at.x-1,at.y).level==c.level \
				and f.cell(at.x+2,at.y).level==up.level and f.cell(at.x+1,at.y-1).level==up.level and f.cell(at.x+1,at.y+1).level==up.level)
		check(base.x!=999999,"A %.2f m step exists near spawn" % (rise*TerracedWorldGenerator.STEP_METRES))
		if base.x==999999: continue
		var level: int = field.cell(base.x,base.y).level
		await teleport(centre(base-Vector2i(1,0),level))
		result = await walk("e",1.3)
		check(absf(result[1].y-(level+rise)*TerracedWorldGenerator.STEP_METRES)<0.2 and result[1].x>(base.x+1)*2.0+0.3,
			"Walks up a %.2f m step without a ramp: %s -> %s" % [rise*TerracedWorldGenerator.STEP_METRES,result[0],result[1]])
	# Shore: from a dry bank cell into shallow water on the same level.
	var bank := find(field,origin,func(f: TerracedWorldGenerator.Field, at: Vector2i) -> bool:
		var c := f.cell(at.x,at.y)
		return c.kind=="ground" and f.cell(at.x-1,at.y).kind=="ground" and f.cell(at.x+1,at.y).kind=="water_shallow" \
			and f.cell(at.x+2,at.y).kind.begins_with("water") and f.cell(at.x+1,at.y).level==c.level)
	check(bank.x!=999999,"A wadeable shore exists within reach of spawn")
	if bank.x!=999999:
		var level: int = field.cell(bank.x,bank.y).level
		await teleport(centre(bank-Vector2i(1,0),level))
		result = await walk("e",1.2)
		check(result[2]<=GeneratedWorld.SHALLOW_SPEED+0.01,"Shallow shore slows the player")
		check(result[1].x>bank.x*2.0+2.2 and result[1].y>level*TerracedWorldGenerator.STEP_METRES-0.5 and app.player.is_on_floor(),"Player wades in without falling through: %s" % result[1])
	finish()

func finish() -> void:
	for action: String in ["move_right","move_down","move_left","move_up"]: Input.action_release(action)
	if is_instance_valid(app): app.queue_free()
	await frames(3)
	print("TERRAIN V2 TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
