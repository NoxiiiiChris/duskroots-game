extends SceneTree
## Mobs walk over gaps narrower than their body (the player's rule since
## 2026-10-23, every mob's since 2026-10-25; MobFooting.bridged), headless in
## the real app on StepStage with bare mob bodies (a capsule through an
## ActorContact): across a row of holes one column (0.5 m) wide, a body
## wider than a hole keeps its level; one narrower than a hole falls in; a
## real drop is still fallen.
##
## Run with `--fixed-fps 30` (one physics tick per frame).

const STAGE_APP := "res://tests/fixtures/step_stage_app.gd"
const STAGE := "res://tests/fixtures/step_stage.gd"
## The physics rate (project.godot physics/common; PhysicsRate).
const FPS := 30
const DELTA := 1.0/FPS
const WAIT_FRAMES := 4000
const WAIT_MSEC := 90000
const QUIET_FRAMES := 30
const QUIET_MSEC := 600
## A body wider than a hole (0.5 m) and one narrower.
const WIDE_RADIUS := 0.3
const NARROW_RADIUS := 0.2
const MOB_HEIGHT := 0.6
const WALK := 1.0
## The walk's ticks (4 s).
const WALK_TICKS := 4*FPS
## How far under its level a body may dip without counting as in a hole (m).
const LEVEL_TOLERANCE := 0.05
## The row of holes walked across and where on it (columns).
const ROW := 0
const START_COLUMN := 13

var checks := 0
var failures := 0
var app: Node
var _stage: GDScript

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	await _start()
	if failures==0:
		await _check_row(WIDE_RADIUS,true)
		await _check_row(NARROW_RADIUS,false)
		await _check_drop()
	await _end()

func _start() -> void:
	_stage = load(STAGE)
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
	check(app.world_ready and app.started and app.world_root.get_script()==_stage,"the stage is open and play has started")
	app.player.position = Vector3(60.0,0.0,60.0)

func _end() -> void:
	if app!=null:
		for player: Node in app.find_children("*","AudioStreamPlayer",true,false)+app.find_children("*","AudioStreamPlayer3D",true,false):
			player.call("stop")
		app.queue_free()
	app = null
	_stage = null
	var quiet_from := Time.get_ticks_msec()
	var frame := 0
	while frame<QUIET_FRAMES or Time.get_ticks_msec()-quiet_from<QUIET_MSEC:
		frame += 1
		await process_frame
	print("MOB FOOTING TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

## Across the row of single holes: a wide body keeps its level, a narrow
## one falls in.
func _check_row(radius: float, wide: bool) -> void:
	var row: Vector4i = StepStage.HOLE_ROWS[ROW]
	var start := StepStage.column_point(Vector2i(START_COLUMN,row.z),0)
	var mob := _mob(start,radius)
	var lowest := INF
	for tick in range(WALK_TICKS):
		await _step(mob,Vector3.RIGHT*WALK)
		lowest = minf(lowest,mob.body.global_position.y)
	var crossed: float = mob.body.global_position.x-start.x
	check(crossed>1.0,"radius %.2f: it walks along the row (%.2f m)" % [radius,crossed])
	if wide: check(lowest>=-LEVEL_TOLERANCE,"a body wider than the holes keeps its level over them (lowest y %.3f)" % lowest)
	else: check(lowest<-MobFooting.CLIMB*0.5,"a body narrower than a hole falls into it (lowest y %.3f)" % lowest)
	_drop(mob)

## Off a real drop (a pit wider than the body) the body still falls.
func _check_drop() -> void:
	var pit: Rect2i = StepStage.PITS[2]
	var start := StepStage.column_point(Vector2i(pit.position.x-2,pit.position.y),0)
	var mob := _mob(start,WIDE_RADIUS)
	var lowest := INF
	for tick in range(WALK_TICKS/2):
		await _step(mob,Vector3.RIGHT*WALK)
		lowest = minf(lowest,mob.body.global_position.y)
	check(lowest<-LEVEL_TOLERANCE*4.0,"into a pit wider than the body it falls (lowest y %.3f)" % lowest)
	_drop(mob)

# --- helpers --------------------------------------------------------------------

func _mob(at: Vector3, radius: float) -> ActorContact:
	var body := CharacterBody3D.new()
	body.name = "FootingMob"
	body.collision_layer = PhysicsLayers.MOBS
	body.collision_mask = PhysicsLayers.MOB_MASK
	var capsule := CapsuleShape3D.new()
	capsule.radius = radius
	capsule.height = MOB_HEIGHT
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	shape.position.y = MOB_HEIGHT*0.5
	body.add_child(shape)
	ActorContact.enter(app.world_root,body,at)
	var probe := func(x: float, z: float, from_y: float) -> Dictionary:
		return MobFooting.probe(body.get_world_3d().direct_space_state,x,z,from_y,[body.get_rid()])
	return ActorContact.new(body,radius,probe)

func _drop(contact: ActorContact) -> void:
	contact.leave()
	contact.body.queue_free()

func _step(contact: ActorContact, wanted: Vector3) -> void:
	await physics_frame
	var body := contact.body
	var target := contact.steer(Vector2(wanted.x,wanted.z))
	body.velocity = Vector3(target.x,0.0,target.y)
	var before := body.global_position
	body.move_and_slide()
	contact.guard(before)
	contact.settle(DELTA,Vector3(target.x,0.0,target.y))
