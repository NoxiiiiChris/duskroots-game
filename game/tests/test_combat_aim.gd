extends SceneTree
## Spells improvement plan, package 2 (user 2026-10-21): where an attack is
## aimed and what the hit marker keeps, headless with a real orthographic
## camera and physics bodies:
##   * the creature under the pointer is the target (its feet), a few pixels
##     beside it still, farther not; the nearest of two; a creature behind a
##     wall, the caster and one it spares are never picked; a flier is picked
##     at its altitude;
##   * a real creature (the Moosling) is picked anywhere on its drawn figure,
##     not only on its small body, and one picked is kept a little farther
##     beside it (user 2026-10-24);
##   * without a creature: the ground under the pointer, a wall's face where
##     the pointer meets it (its ground the floor at its foot), the ground
##     under a prop;
##   * the caster's aim follows the pick and falls back to the build aim's
##     target without one; with the pad its reticle where the stick lays it,
##     also on a tunnel's floor (no build target) and as it moves just before
##     a release (Codex 2026-10-23); the aim ring's segments follow the
##     cooldown;
##   * hit marks: a fresh hit for a moment, the hover and the lock by how the
##     next attack works (white neutral, red weak, green strong).

const ACTOR := "local"
## The view's size in pixels (the base window, project.godot).
const VIEW_SIZE := Vector2i(1440,900)
## The camera: orthographic, looking down the -z axis at 45 degrees (m).
const CAMERA_AT := Vector3(0.0,10.0,10.0)
const CAMERA_SIZE := 21.0
## The floor, a wall facing the camera (its front at z=0) and a prop (m).
const FLOOR_SIZE := Vector3(40.0,0.2,40.0)
const FLOOR_AT := Vector3(0.0,-0.1,0.0)
const WALL_SIZE := Vector3(4.0,4.0,0.5)
const WALL_AT := Vector3(-6.0,2.0,-0.25)
const PROP_SIZE := Vector3(1.0,1.0,1.0)
const PROP_AT := Vector3(6.0,0.5,3.0)
## Creatures: a radius, a capsule's height and a flier's altitude (m).
const RADIUS_M := 0.4
const CAPSULE_H_M := 1.4
const ALTITUDE_M := 1.6
## Pixels beside a body within the snap and beyond it.
const NEAR_PX := 3.0
const FAR_PX := 40.0
## The cave's cut between a creature on a ledge and one on the floor (m).
const CAVE_CUT_M := 0.5
## Bare ground within the pad reticle's reach of the caster, and how near to
## it the reticle's pick must lie (m).
const PAD_BARE := Vector3(-1.0,0.0,2.0)
const PAD_SLACK_M := 0.01

## A creature as CombatAim and HitMarks read it.
class FakeMob extends Node3D:
	var altitude := 0.0
	var spared := false
	var factor := 1.0
	func spared_by(_source: Node3D) -> bool:
		return spared
	func damage_factor(_element: String) -> float:
		return factor

## The body's answer to a cast: always ready, no clips.
class FakeCast extends RefCounted:
	var active := false
	var heading := Vector3.RIGHT
	func hand_point() -> Vector3:
		return Vector3.UP
	func ready_for(_spec: SpellSpec, _toward: Vector3) -> String:
		return ""
	func begin(_spec: SpellSpec, toward: Vector3, _release: Callable = Callable()) -> bool:
		active = true
		heading = Vector3(toward.x,0.0,toward.z).normalized()
		return true
	func aim(toward: Vector3) -> void:
		heading = Vector3(toward.x,0.0,toward.z).normalized()
	func let_go(_release: Callable) -> void:
		pass
	func finish() -> void:
		active = false

## The caster: a figure with a cast.
class FakeBody extends Node3D:
	var cast := FakeCast.new()

class FakeSession extends RefCounted:
	var world: DuskrootWorld = DuskrootWorld.new()
	var actor_id: String = ACTOR

class FakeApp extends Node:
	var session: FakeSession = FakeSession.new()
	var player: Node3D
	var audio: Node
	var camera: Camera3D

class PlotTool extends RiftTool:
	func on_own_plot() -> bool:
		return true

var checks := 0
var failures := 0
var scene: Node3D
var camera: Camera3D
var caster: Node3D

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	# The snap is in screen pixels: the base window's size (project.godot).
	root.size = VIEW_SIZE
	check(root.get_visible_rect().size.y==VIEW_SIZE.y,"the view has the base window's size")
	scene = Node3D.new()
	root.add_child(scene)
	_solid(FLOOR_SIZE,FLOOR_AT,PhysicsLayers.GROUND)
	_solid(WALL_SIZE,WALL_AT,PhysicsLayers.CLIFFS)
	_solid(PROP_SIZE,PROP_AT,PhysicsLayers.SOLID_PROPS)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = CAMERA_SIZE
	scene.add_child(camera)
	camera.global_position = CAMERA_AT
	camera.look_at(Vector3.ZERO,Vector3.UP)
	camera.current = true
	caster = FakeBody.new()
	scene.add_child(caster)
	await physics_frame
	await physics_frame
	_check_creatures()
	await _check_figures()
	_check_surfaces()
	await _check_caster()
	_check_ring()
	_check_marks()
	scene.free()
	await process_frame
	print("COMBAT AIM TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

func _solid(size: Vector3, at: Vector3, layer: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	scene.add_child(body)
	body.global_position = at
	return body

func _mob(at: Vector3, capsule: bool = true) -> FakeMob:
	var mob := FakeMob.new()
	mob.set_meta(ActorContact.RADIUS_META,RADIUS_M)
	if capsule:
		var collision := CollisionShape3D.new()
		var shape := CapsuleShape3D.new()
		shape.radius = RADIUS_M
		shape.height = CAPSULE_H_M
		collision.shape = shape
		collision.position = Vector3.UP*CAPSULE_H_M*0.5
		mob.add_child(collision)
	scene.add_child(mob)
	mob.global_position = at
	mob.add_to_group(ActorContact.GROUP)
	return mob

## The direct ray (no cutaway in this scene).
func _ray(from: Vector3, motion: Vector3, mask: int) -> Dictionary:
	return scene.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,from+motion,mask))

func _pick(at: Vector3, offset_px: Vector2 = Vector2.ZERO) -> Dictionary:
	return CombatAim.pick(camera,camera.unproject_position(at)+offset_px,caster,_ray)

## The body's middle on screen (its feet plus half its height).
func _middle(mob: FakeMob) -> Vector3:
	return mob.global_position+Vector3.UP*(mob.altitude+CombatAim.height_of(mob)*0.5)

func _check_creatures() -> void:
	var mob := _mob(Vector3(2.0,0.0,2.0))
	check(is_equal_approx(CombatAim.height_of(mob),CAPSULE_H_M) and is_equal_approx(CombatAim.height_of(_mob(Vector3(50,0,50),false)),CombatAim.DEFAULT_HEIGHT_M),
		"a body is as tall as its capsule, the default without one")
	var on := _pick(_middle(mob))
	check(on.ok and on.body==mob and (on.point as Vector3).is_equal_approx(mob.global_position),"the creature under the pointer is the target, at its feet")
	var right: Vector3 = camera.global_transform.basis.x
	var beside := _pick(_middle(mob)+right*RADIUS_M,Vector2(NEAR_PX,0.0))
	check(beside.ok and beside.body==mob,"a few pixels beside its body it is still picked")
	var away := _pick(_middle(mob)+right*RADIUS_M,Vector2(FAR_PX,0.0))
	check(away.ok and away.body==null,"farther beside it the ground is aimed at")
	var near := _mob(Vector3(2.0+RADIUS_M*1.5,0.0,2.0))
	var both := _pick(_middle(mob)+right*RADIUS_M*0.25)
	check(both.ok and both.body==mob,"of two the one nearest the pointer")
	near.queue_free()
	var hidden := _mob(Vector3(-6.0,0.0,-2.0))
	var behind := _pick(_middle(hidden))
	check(behind.ok and behind.body!=hidden,"a creature behind a wall is not picked")
	var spared := _mob(Vector3(-2.0,0.0,4.0))
	spared.spared = true
	check(_pick(_middle(spared)).body!=spared,"a creature the caster spares is never picked")
	caster.global_position = Vector3(0.0,0.0,6.0)
	caster.set_meta(ActorContact.RADIUS_META,RADIUS_M)
	caster.add_to_group(ActorContact.GROUP)
	check(_pick(caster.global_position+Vector3.UP*0.6).body!=caster,"the caster never picks itself")
	caster.remove_from_group(ActorContact.GROUP)
	var flier := _mob(Vector3(-2.0,0.0,1.0))
	flier.altitude = ALTITUDE_M
	check(_pick(_middle(flier)).body==flier and _pick(flier.global_position).body!=flier,"a flier is picked at its altitude, not at its feet")
	# A creature the cutaway hides keeps `visible` (only its render layers go):
	# it is passed over for one in view beside it (Codex 2026-10-23).
	var high := _mob(Vector3(4.0,1.0,-3.0))
	var low := _mob(Vector3(4.0+RADIUS_M*1.2,0.0,-3.0))
	check(_pick(_middle(high)).body==high,"of two in view the one under the pointer")
	_cave_cut(CAVE_CUT_M)
	check(CutawayGlobals.active and _pick(_middle(high)).body==low,"a creature the cutaway hides is passed over for one in view")
	_cave_cut(DepthCutaway.CAVE_OFF)
	for node: Node in [mob,hidden,spared,flier,high,low]: node.queue_free()

## The cave's cut at `height` (m), settled as a frame would.
func _cave_cut(height: float) -> void:
	CutawayGlobals.put(CutawayGlobals.CAVE_CUT,height)
	CutawayGlobals.settle()

## A creature as it is drawn: the Moosling's head is far above its small body.
func _check_figures() -> void:
	var moosling := Moosling.new()
	var at := Vector3(4.0,0.0,-3.0)
	ActorContact.enter(scene,moosling,at)
	moosling.configure(Entity.create("aim_moosling","moosling",1,"nature","wild",40.0),null,
		func(x: float, z: float, _from_y: float = 0.0) -> Dictionary: return {"position":Vector3(x,0.0,z),"normal":Vector3.UP},7)
	moosling.set_physics_process(false)
	await physics_frame
	var figure: Variant = CombatAim.figure_rect(camera,moosling)
	check(figure is Rect2 and (figure as Rect2).size.y>(camera.unproject_position(at)-camera.unproject_position(at+Vector3.UP*CombatAim.height_of(moosling))).y*1.5,
		"the Moosling's drawn figure stands well above its small body on screen")
	if figure is Rect2:
		var rect: Rect2 = figure
		var head := Vector2(rect.get_center().x,rect.position.y+rect.size.y*0.15)
		var picked := CombatAim.pick(camera,head,caster,_ray)
		check(picked.ok and picked.body==moosling and (picked.point as Vector3).is_equal_approx(moosling.global_position),"pointing at its head picks it, at its feet")
		var beside := Vector2(rect.end.x+(CombatAim.SNAP_PX+CombatAim.KEEP_PX)*0.5,rect.get_center().y)
		check(CombatAim.pick(camera,beside,caster,_ray).body!=moosling and CombatAim.pick(camera,beside,caster,_ray,moosling).body==moosling,
			"a little beside its figure a new pick passes it, one already picked keeps it")
		check(CombatAim.pick(camera,rect.end+Vector2.ONE*(CombatAim.KEEP_PX+4.0),caster,_ray,moosling).body!=moosling,"farther beside it lets go")
	moosling.free()
	await physics_frame

func _check_surfaces() -> void:
	var ground := Vector3(1.0,0.0,-1.0)
	var on_ground := _pick(ground)
	check(on_ground.ok and on_ground.body==null and (on_ground.point as Vector3).distance_to(ground)<0.01,"the ground under the pointer")
	var face := Vector3(-6.0,1.0,0.0)
	var on_wall := _pick(face)
	var foot: Vector3 = on_wall.get("ground",Vector3.INF)
	check(on_wall.ok and (on_wall.point as Vector3).distance_to(face)<0.05 and (on_wall.surface as Vector3).distance_to(face)<0.05,
		"a wall's face is aimed at where the pointer meets it (user 2026-10-24: no jump to its foot)")
	check(absf(foot.y)<0.01 and foot.z>0.0 and foot.z<=CombatAim.FOOT_OUT_M+0.01,"its ground is the floor at its foot in front of it")
	var higher := _pick(face+Vector3.UP*1.5)
	check(higher.ok and (higher.point as Vector3).y>(on_wall.point as Vector3).y+1.0,"pointing up the wall the aim climbs it")
	var side := PROP_AT+Vector3(0.0,0.0,PROP_SIZE.z*0.5)
	var on_prop := _pick(side)
	var under: Vector3 = on_prop.get("point",Vector3.INF)
	check(on_prop.ok and absf(under.y)<0.01 and Vector2(under.x-PROP_AT.x,under.z-side.z).length()<0.5,"a prop stands for the ground at it")
	check(not CombatAim.pick(null,Vector2.ZERO,caster,_ray).ok and not CombatAim.pick(camera,Vector2(NAN,0.0),caster,_ray).ok
		and not CombatAim.pick(camera,Vector2.ZERO,caster,Callable()).ok,"no camera, point or ray: no aim")

## The caster's aim follows the pointer's pick (the held pointer stands in
## for the mouse) and falls back to the build aim's target without one.
func _check_caster() -> void:
	var app := FakeApp.new()
	root.add_child(app)
	app.camera = camera
	app.player = caster
	var tool := PlotTool.new()
	tool.app = app
	# A world without structures: the build aim's ray hides nothing.
	var world := GeneratedWorld.new()
	tool.world = world
	tool.set_process(false)
	tool.set_process_input(false)
	scene.add_child(tool)
	var magic := tool.magic
	magic.tool = tool
	tool.aimer.tool = tool
	tool.aimer.pointer = RiftToolAim.Pointer.HELD
	var mob := _mob(Vector3(3.0,0.0,1.0))
	await physics_frame
	tool.target_column = Vector2i.ZERO
	tool.target_point = _ground_behind(_middle(mob))
	_point_at(tool,_middle(mob))
	magic.tick(0.0,ModeWheel.MAGIC)
	check(bool(magic.aim.ok) and magic.aim.body==mob and magic.target().is_equal_approx(mob.global_position) and magic.marks.hover==mob,
		"in Magie the caster aims at the creature under the pointer, its hover marked")
	# The hovered creature goes (Codex 2026-10-24): the next pick neither keeps nor trips over it.
	var gone := _mob(Vector3(3.0,0.0,1.0))
	magic.marks.hover = gone
	gone.free()
	magic.tick(0.0,ModeWheel.MAGIC)
	check(bool(magic.aim.ok) and magic.aim.body==mob and magic.marks.hover==mob,"a hovered creature that went is let go, the one under the pointer picked")
	var bare := Vector3(1.0,0.0,-1.0)
	_point_at(tool,bare)
	magic.tick(0.0,ModeWheel.MAGIC)
	check(bool(magic.aim.ok) and magic.aim.body==null and magic.target().distance_to(bare)<0.01 and magic.marks.hover==null,
		"on bare ground through the build aim's own ray")
	# A tunnel's floor: the build aim drops it (no target), the pointer still
	# picks there (Codex 2026-10-23).
	tool.target_column = null
	_point_at(tool,_middle(mob))
	magic.tick(0.0,ModeWheel.MAGIC)
	check(magic.aiming() and magic.aim.body==mob,"without a build target the pointer still picks (a tunnel's floor)")
	tool.target_column = Vector2i.ZERO
	# The tool's frame runs before its build aim follows the pointer: a press
	# picks again where the pointer is now (Codex 2026-10-23).
	var spells := app.session.world.spells
	tool.dial.tool = tool
	tool.dial.sync()
	tool.wheel.set_mode(ModeWheel.MODES.find(ModeWheel.MAGIC))
	magic.tick(0.0,ModeWheel.MAGIC)
	spells.unlocked = true
	spells.free = true
	tool.dial.sync()
	tool.wheel.choose(ModeWheel.SPELLS,"discharge")
	_point_at(tool,bare)
	magic.press()
	var pending: Dictionary = spells._pending.get(ACTOR,{})
	check(not pending.is_empty() and (pending.target as Vector3).distance_to(bare)<0.01,"a press aims where the pointer is now, not where it was a frame ago")
	magic.drop()
	spells.unlocked = false
	magic.tick(0.0,ModeWheel.BUILD)
	check(not bool(magic.aim.ok) and magic.target()==tool.target_point and magic.marks.hover==null,"outside Magie the build aim's target stands")
	tool.aimer.pointer = RiftToolAim.Pointer.PARKED
	tool.target_column = null
	magic.tick(0.0,ModeWheel.MAGIC)
	check(not magic.aiming(),"a parked pointer and no build target: nothing is aimed at")
	# The pad: its reticle where the stick lays it, whatever the build aim made
	# of it (a tunnel's floor drops it) and before the build aim follows the
	# stick this frame (Codex 2026-10-23).
	tool.pad = true
	tool.aimer.pointer = RiftToolAim.Pointer.LIVE
	tool.target_column = null
	tool.aimer.held_stick = _stick_to(mob.global_position)
	magic.tick(0.0,ModeWheel.MAGIC)
	check(magic.aim.body==mob,"the pad's reticle picks the creature it lies on, also without a build target (a tunnel's floor)")
	tool.target_column = Vector2i.ZERO
	tool.target_point = mob.global_position
	tool.aimer.held_stick = _stick_to(PAD_BARE)
	var picked := magic._pick()
	check(bool(picked.ok) and picked.body==null and (picked.point as Vector3).distance_to(PAD_BARE)<PAD_SLACK_M,
		"the reticle moved just before a release: its pick lies where it is now, not on the build aim's old target")
	tool.aimer.held_stick = null
	tool.pad = false
	mob.queue_free()
	tool.world = null
	world.free()
	tool.queue_free()
	app.queue_free()

## The held pointer over `point` on screen.
func _point_at(tool: RiftTool, point: Vector3) -> void:
	tool.aimer.held_at = camera.unproject_position(point)

## The right stick that lays the pad reticle on `point` from the caster's
## feet (RiftToolAim.pad_spot turned round).
func _stick_to(point: Vector3) -> Vector2:
	var right: Vector3 = camera.global_transform.basis.x
	var down: Vector3 = -camera.global_transform.basis.z
	right = Vector3(right.x,0.0,right.z).normalized()
	down = Vector3(down.x,0.0,down.z).normalized()
	var way := Vector3(point.x-caster.global_position.x,0.0,point.z-caster.global_position.z)
	return Vector2(way.dot(right),-way.dot(down)).normalized()*sqrt(way.length()/RiftTool.PAD_REACH)

## Where the pointer's ray through `point` meets the floor behind it.
func _ground_behind(point: Vector3) -> Vector3:
	var from := camera.project_ray_origin(camera.unproject_position(point))
	var hit := _ray(from,camera.project_ray_normal(camera.unproject_position(point))*CombatAim.RAY_M,PhysicsLayers.GROUND)
	return hit.position if not hit.is_empty() else point

func _check_ring() -> void:
	check(SpellAimPreview.lit_segments(0.0)==0 and SpellAimPreview.lit_segments(0.5)==2 and SpellAimPreview.lit_segments(0.99)==LineSpellFx.RUNES-1
		and SpellAimPreview.lit_segments(1.0)==LineSpellFx.RUNES and SpellAimPreview.lit_segments(7.0)==LineSpellFx.RUNES,
		"the aim ring lights by the cooldown run off, all only when it may be cast")

func _check_marks() -> void:
	var weak := _mob(Vector3(20.0,0.0,20.0),false)
	weak.factor = 0.5
	var strong := _mob(Vector3(22.0,0.0,20.0),false)
	strong.factor = 1.5
	var plain := _mob(Vector3(24.0,0.0,20.0),false)
	check(HitMarks.effect_of(weak,"flame")==HitMarks.Effect.WEAK and HitMarks.effect_of(strong,"flame")==HitMarks.Effect.STRONG
		and HitMarks.effect_of(plain,"flame")==HitMarks.Effect.NEUTRAL and HitMarks.effect_of(strong,"")==HitMarks.Effect.NEUTRAL,
		"an attack works weak, neutral or strong by the creature's damage factor")
	var marks := HitMarks.new()
	var at := 1000
	marks.landed({"element":"flame"},{"hit":[strong]},at)
	var fresh := marks.mark_of(strong,"water",at+10)
	check(fresh.shown and fresh.effect==HitMarks.Effect.STRONG,"a fresh hit is marked by how it worked")
	check(not marks.mark_of(strong,"water",at+roundi(HitMarks.HIT_S*1000.0)+1).shown,"and only a moment")
	marks.hover = weak
	marks.lock = plain
	check(marks.mark_of(weak,"flame",at).effect==HitMarks.Effect.WEAK and marks.mark_of(plain,"flame",at).shown
		and not marks.mark_of(strong,"flame",at+roundi(HitMarks.HIT_S*1000.0)+1).shown,"the hover and the lock by how the next attack works")
	marks.clear()
	check(not marks.mark_of(weak,"flame",at).shown,"cleared, nothing is marked")
	for node: Node in [weak,strong,plain]: node.queue_free()
