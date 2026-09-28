extends SceneTree
## Mobs and player-built structures in the real start scene (user decision
## 2026-09-28): every mob collides with solid pieces (a closed door, fences),
## passes an open door, stands on floor plates, walks under raised plates, is
## stopped by a plate edge too tall to climb, and the tamed Moosling rejoins
## a player on another level.

const COLUMN := TerrainEdits.COLUMN_METRES
const STEP := TerrainEdits.STEP_METRES
## Lane: the mob walks +x from column 0 to LANE_END; the fence wall stands
## at column WALL (door in its middle), plates start at column PLATE.
const LANE_END := 11
const WALL := 6
const PLATE := 4
const WALL_HALF := 6
const PROBES := 2000
## A probe is two rays: it may cost at most this many terrain rays.
const PROBE_BUDGET_RAYS := 3.0
## Most world props cleared from one test lane.
const LANE_PROPS := 64

var checks := 0
var failures := 0
var app: Node
var world: GeneratedWorld
var layer: StructureLayer
var origin := Vector2i.ZERO
var level := 0
var ground_y := 0.0
var placed: Array[String] = []
var slabs: Array[Vector2i] = []
var revision := 1_000_000

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func wait_until(condition: Callable, seconds: float) -> bool:
	var deadline := Time.get_ticks_msec()+int(seconds*1000.0)
	while not condition.call() and Time.get_ticks_msec()<deadline: await physics_frame
	return condition.call()

func run() -> void:
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	app.begin()
	app.session.save_enabled = false
	check(await wait_until(func(): return app.world_ready,12.0),"World is ready")
	world = app.mobs.world
	layer = world.structures
	_clear_wild()
	check(_find_lane(),"A flat, empty lane exists near the spawn")
	if failures>0: return finish()
	# The player waits far away (wild mobs ignore it there).
	_put_player(_at(0,-60))
	await _settle()
	probe_cost()
	await door_checks()
	await plate_checks()
	await companion_checks()
	finish()

# --- Scenarios ------------------------------------------------------------------

## Performance (CLAUDE.md §4.5): one MobFooting probe is two rays; a mob uses
## one probe per frame plus one to three while it moves.
func probe_cost() -> void:
	var start := Time.get_ticks_usec()
	for i in PROBES:
		app.mobs.ground.call(_x(i%LANE_END),_z(1),ground_y)
	var each := float(Time.get_ticks_usec()-start)/float(PROBES)
	start = Time.get_ticks_usec()
	for i in PROBES: world.terrain_ray(_x(i%LANE_END),_z(1))
	var ray := float(Time.get_ticks_usec()-start)/float(PROBES)
	print("METRIC mob footing probe %.1f us (terrain_ray %.1f us)" % [each,ray])
	check(each<ray*PROBE_BUDGET_RAYS,"A footing probe costs at most %.0f terrain rays (%.1f vs %.1f us)" % [PROBE_BUDGET_RAYS,each,ray])

func door_checks() -> void:
	var door := _fence_wall(false)
	await _rebuild()
	var bodies := _structure_bodies()
	check(not bodies.is_empty() and bodies.all(func(b: StaticBody3D) -> bool:
			return b.collision_layer==(PhysicsLayers.STRUCTURES|PhysicsLayers.PIECES if b.name=="Pieces" else PhysicsLayers.STRUCTURES)),
		"Pieces sit on their own body on STRUCTURES and PIECES; plates stay on STRUCTURES")
	# The closed leaf stands in the middle of the wall column.
	var leaf := _x(WALL)+COLUMN*0.5
	var moosling := _moosling()
	var end: Vector3 = await _walk(moosling,_at(LANE_END,1),5.0)
	check(end.x<leaf-0.2,"A closed door in a fence wall stops a wild Moosling (x %.2f, leaf %.2f)" % [end.x,leaf])
	var fox := _fox()
	end = await _walk(fox,_at(LANE_END,1),5.0)
	check(end.x<leaf-0.2,"A closed door stops a Fadenfuchs (x %.2f)" % end.x)
	fox.queue_free()
	var slime := _slime()
	end = await _walk_slime(slime,_at(LANE_END,1),4.0)
	check(end.x<leaf-0.2,"A closed door stops a Slime (x %.2f)" % end.x)
	slime.get_parent().queue_free()
	layer.piece(door).data.open = true
	await _rebuild()
	moosling.global_position = _at(0,1)
	end = await _walk(moosling,_at(LANE_END,1),8.0)
	check(end.x>_x(WALL+2),"An open door lets the Moosling through (x %.2f)" % end.x)
	var through := Transform3D(Basis.IDENTITY,_at(WALL-3,1)+Vector3(0,0.05,0))
	check(not app.player.test_move(through,Vector3(COLUMN*6.0,0,0)),"The player fits through an open door (1 m wide)")
	moosling.queue_free()
	_clear_built()
	await _rebuild()

func plate_checks() -> void:
	# Floor plate (one step) on the ground: mobs stand on it.
	_plates(PLATE,LANE_END,level,1)
	await _rebuild()
	var moosling := _moosling()
	var trace := {"top":-INF}
	var end: Vector3 = await _walk(moosling,_at(LANE_END-1,1),8.0,trace)
	check(end.x>_x(PLATE+2) and absf(end.y-(ground_y+STEP))<0.01,"A Moosling stands on a floor plate (y %.2f, plate top %.2f)" % [end.y,ground_y+STEP])
	var slime := _slime()
	end = await _walk_slime(slime,_at(LANE_END-1,1),5.0)
	check(absf(end.y-(ground_y+STEP))<0.01,"A Slime stands on a floor plate (y %.2f)" % end.y)
	slime.get_parent().queue_free()
	_clear_built()
	# A raised plate (1.25 m clear) is walked under, not climbed.
	_plates(PLATE,PLATE+3,level+5,1)
	await _rebuild()
	moosling.global_position = _at(0,1)
	trace = {"top":-INF}
	end = await _walk(moosling,_at(LANE_END-1,1),10.0,trace)
	check(end.x>_x(PLATE+4) and trace.top<ground_y+0.01,"A Moosling walks under a raised plate (highest y %.2f)" % trace.top)
	_clear_built()
	# A 2 m thick plate: too tall to climb, too low to pass under.
	_plates(PLATE,PLATE+3,level,8)
	await _rebuild()
	moosling.global_position = _at(0,1)
	trace = {"top":-INF}
	end = await _walk(moosling,_at(LANE_END-1,1),5.0,trace)
	check(end.x<=_x(PLATE)-Moosling.BODY_RADIUS+0.05 and trace.top<ground_y+0.01,"A 2 m plate edge stops the Moosling before its body enters (x %.2f, edge %.2f)" % [end.x,_x(PLATE)])
	var fox := _fox()
	end = await _walk(fox,_at(LANE_END-1,1),5.0)
	check(end.x<=_x(PLATE)-fox.body_radius+0.05,"A 2 m plate edge stops a Fadenfuchs (x %.2f)" % end.x)
	fox.queue_free()
	moosling.queue_free()
	_clear_built()
	await _rebuild()

func companion_checks() -> void:
	# An upper floor 2.5 m up: the tamed companion rejoins the player there.
	_plates(PLATE,PLATE+7,level+10,1,4)
	await _rebuild()
	var moosling := _moosling()
	moosling.follow()
	var upper := ground_y+11*STEP
	_put_player(Vector3(_x(PLATE+4),upper+0.05,_z(1)))
	check(await wait_until(func(): return absf(moosling.global_position.y-upper)<0.01,4.0),
		"The companion rejoins the player on an upper floor (y %.2f, floor %.2f)" % [moosling.global_position.y,upper])
	moosling.queue_free()
	_put_player(_at(0,-60))
	_clear_built()
	await _rebuild()

# --- Lane and building ------------------------------------------------------------

func _find_lane() -> bool:
	var spawn: Vector3 = app.player.global_position
	var centre := TerrainEdits.column_at(spawn.x,spawn.z)
	for ring in range(12,80,4):
		for offset: Vector2i in [Vector2i(ring,0),Vector2i(-ring,0),Vector2i(0,ring),Vector2i(0,-ring),Vector2i(ring,ring),Vector2i(-ring,-ring),Vector2i(ring,-ring),Vector2i(-ring,ring)]:
			if _lane_ok(centre+offset): return true
	return false

func _lane_ok(start: Vector2i) -> bool:
	var first := world.terrain_ray(start.x*COLUMN+0.25,start.y*COLUMN+0.25)
	if first.is_empty(): return false
	var height := float(first.position.y)
	for x in range(-2,LANE_END+2):
		for z in range(-WALL_HALF-1,WALL_HALF+2):
			var hit := world.terrain_ray((start.x+x)*COLUMN+0.25,(start.y+z)*COLUMN+0.25)
			if hit.is_empty() or absf(float(hit.position.y)-height)>0.001: return false
			if not world.builds.plot_at(start+Vector2i(x,z)).is_empty(): return false
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3((LANE_END+4)*COLUMN,2.5,(WALL_HALF*2+3)*COLUMN)
	query.shape = box
	query.transform = Transform3D(Basis.IDENTITY,Vector3((start.x+LANE_END*0.5)*COLUMN,height+1.35,(start.y+0.5)*COLUMN))
	query.collision_mask = PhysicsLayers.CLIFFS|PhysicsLayers.STRUCTURES|PhysicsLayers.MOBS
	if not world.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty(): return false
	# World props on the lane (rocks, trees, bushes) are cleared for the test
	# (save disabled); flat open ground near the spawn is rarely prop-free.
	query.collision_mask = PhysicsLayers.SOLID_PROPS
	for hit: Dictionary in world.get_world_3d().direct_space_state.intersect_shape(query,LANE_PROPS):
		var prop := hit.collider as CollisionObject3D
		if prop==null or not prop.has_meta("prop_id"): return false
		prop.collision_layer = 0
		prop.hide()
		prop.queue_free()
	origin = start
	ground_y = height
	level = roundi(height/STEP)
	return absf(level*STEP-height)<0.001

## A fence wall along z at column WALL with a door (rot 1) on rows 0 and 1;
## returns the door id.
func _fence_wall(open: bool) -> String:
	var door := ""
	for z in range(-WALL_HALF,WALL_HALF+2):
		if z==1: continue
		var column := origin+Vector2i(WALL,z)
		var kind := "door" if z==0 else "fence"
		var id := "%s:test:%d:%d" % [kind,column.x,column.y]
		var data := {"open":open} if kind=="door" else {}
		layer.put_piece({"id":id,"kind":kind,"column":column,"level":level,"rot":1,"owner":"test","data":data},_next())
		placed.append(id)
		if kind=="door": door = id
	return door

func _plates(from_x: int, to_x: int, bottom: int, thickness: int, half: int = 2) -> void:
	for x in range(from_x,to_x+1):
		for z in range(-half,half+1):
			var column := origin+Vector2i(x,z)
			layer.put_plate(column,bottom,StructureLayer.make_plate(MaterialRegistry.index_of("planks"),thickness,1),_next())
			slabs.append(column)

func _clear_built() -> void:
	for id in placed: layer.remove_piece(id,_next())
	for column in slabs:
		for bottom: int in layer.plate_levels(column).duplicate(): layer.remove_plate(column,bottom,_next())
	placed.clear()
	slabs.clear()

func _rebuild() -> void:
	var chunks := {}
	for x in range(-2,LANE_END+2):
		for z in range(-WALL_HALF-1,WALL_HALF+2): chunks[StructureLayer.chunk_of(origin+Vector2i(x,z))] = true
	world.structures_changed.emit({"chunks":chunks.keys()})
	await _settle()

func _structure_bodies() -> Array:
	var result := []
	for chunk_root in world.structure_view.get_children():
		for child in chunk_root.get_children():
			if child is StaticBody3D and child.has_meta("structure_chunk"): result.append(child)
	return result

func _next() -> int:
	revision += 1
	return revision

# --- Mobs -------------------------------------------------------------------------

func _clear_wild() -> void:
	for mob in app.mobs.mooslings.values(): mob.queue_free()
	app.mobs.mooslings.clear()
	for mob in app.mobs.foxes.values(): mob.queue_free()
	app.mobs.foxes.clear()
	for brain in app.mobs.brains.values(): brain.motion.queue_free()
	app.mobs.brains.clear()

func _moosling() -> Moosling:
	var mob := Moosling.new()
	app.mobs.add_child(mob)
	mob.global_position = _at(0,1)
	mob.configure(Entity.create("moosling@test","moosling",1,"nature","wild",40.0),app.player,app.mobs.ground,5)
	return mob

func _fox() -> Fadenfuchs:
	var mob := Fadenfuchs.new()
	mob.configure(Entity.create("fadenfuchs@test","fadenfuchs",1,"frost","wild",40.0),app.player,app.mobs.ground,7)
	app.mobs.add_child(mob)
	mob.global_position = _at(0,1)
	mob.home = mob.global_position
	check(mob.collision_mask==PhysicsLayers.MOB_MASK,"The Fadenfuchs collides with the mob mask")
	return mob

func _slime() -> SlimeBrain:
	var slime := SlimeMotion.new()
	slime.collision_layer = PhysicsLayers.MOBS
	slime.collision_mask = PhysicsLayers.MOB_MASK
	app.mobs.add_child(slime)
	slime.global_position = _at(0,1)
	var brain := SlimeBrain.new()
	slime.add_child(brain)
	brain.configure(slime,Entity.create("slime@test","slime",1,"earth","hostile",100.0),"normal",app.player,app.mobs.ground,11)
	return brain

## Walks a Moosling or Fadenfuchs toward `target`; returns where it ends.
func _walk(mob: CharacterBody3D, target: Vector3, seconds: float, trace: Dictionary = {}) -> Vector3:
	var deadline := Time.get_ticks_msec()+int(seconds*1000.0)
	while Time.get_ticks_msec()<deadline:
		if mob is Moosling and mob.state!=Moosling.State.FOLLOW: mob.state = Moosling.State.WANDER
		if mob is Fadenfuchs: mob.state = Fadenfuchs.State.WANDER
		mob.wander_to = target
		mob.timer = 30.0
		await physics_frame
		if trace.has("top"): trace.top = maxf(trace.top,mob.global_position.y)
		if Vector2(mob.global_position.x-target.x,mob.global_position.z-target.z).length()<0.35: break
	return mob.global_position

func _walk_slime(brain: SlimeBrain, target: Vector3, seconds: float) -> Vector3:
	var deadline := Time.get_ticks_msec()+int(seconds*1000.0)
	while Time.get_ticks_msec()<deadline:
		brain.state = SlimeBrain.State.WANDER
		brain.wander_to = target
		brain.timer = 30.0
		await physics_frame
		if Vector2(brain.motion.global_position.x-target.x,brain.motion.global_position.z-target.z).length()<0.45: break
	return brain.motion.global_position

# --- Helpers ----------------------------------------------------------------------

func _x(column: int) -> float:
	return (origin.x+column)*COLUMN

## Row edge: row 1 is the middle of the two-column door.
func _z(row: int) -> float:
	return (origin.y+row)*COLUMN

func _at(column: int, row: int) -> Vector3:
	return Vector3(_x(column)+COLUMN*0.5,ground_y,_z(row))

func _put_player(at: Vector3) -> void:
	var hit := world.terrain_ray(at.x,at.z,app.player.get_rid())
	app.player.global_position = at if at.y>ground_y+0.5 or hit.is_empty() else hit.position+Vector3(0,0.05,0)
	app.player.velocity = Vector3.ZERO
	app.last_safe_position = app.player.global_position

func _settle() -> void:
	for i in 3: await physics_frame

func finish() -> void:
	app.queue_free()
	await process_frame
	print("MOB STRUCTURES: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)
