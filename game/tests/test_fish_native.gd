extends SceneTree
## The fish's native swim prototype against FishSwim (Documentation/plan/
## performance.md §10, user 2026-10-29): headless in the real app on
## SwimStage, a pair of fish of one kind at one spot with the same wishes
## every tick, one swimming in GDScript (FishSwim) and one with its maths in
## C++ (FishNative's swim, FishSwimCore). The two never meet (a fish is no
## actor and has no collision layer), so the native one must swim the same
## way tick by tick: its place, its velocity, its facing, its clip and pose,
## whether it is blocked or aground and the surface over it. The scenes:
##   * across the lake to its bank (swim), turning through the eight ways
##     with a change of mode every few beats;
##   * a Frosthecht sprinting at the bank;
##   * up the basin's ramp into wading water and along its shallowest step;
##   * each band settling, a hunt's height, resting on the bed;
##   * under a swimming player; head-on at a body on the shelf;
##   * a native fish freed frees its swim, its leap and its core.
## Needs the library (tools/native/build_fish_native.py): without it the run
## fails. Not in the suite (the library is built per machine).
##
## Run with `--fixed-fps 30` (one physics tick per frame).

const STAGE_APP := "res://tests/fixtures/swim_stage_app.gd"
const STAGE := "res://tests/fixtures/swim_stage.gd"
const WAIT_FRAMES := 4000
const WAIT_MSEC := 90000
const FPS := 30
const SURFACE_KIND := "fish_rudd"
const MIDDLE_KIND := "fish_trout"
const BOTTOM_KIND := "fish_wels"
const WADER_KIND := "fish_carp"
const SPRINTER_KIND := "fish_pike"
## Ticks of each scene (15 s, 10 s, 3 s) and of a way in the turning scene.
const SWIM_TICKS := 15*FPS
const SETTLE_TICKS := 10*FPS
const EVADE_TICKS := 3*FPS
const WAY_TICKS := FPS
## How far the two may differ (m, m/s): float32 vectors on both sides.
const PLACE_TOLERANCE := 0.0001
## The spots (as test_fish_swim's): the sprinter's start east of the lake's
## west edge, the wader's along the ramp's shallowest step, the head-on
## fish north of the shelf and the body on it, a hunt's height.
const SPRINT_FROM := 0.8
const WADE_FROM := 0.6
const HEAD_ON_FROM := 2.0
const SHELF_IN := 0.25
const MOB_RADIUS := 0.3
const MOB_HEIGHT := 1.2
const HUNT_Y := -0.4
const SURFACE := 0.0

var checks := 0
var failures := 0
var app: Node
## The worst difference seen (m) and the ticks compared.
var worst := 0.0
var compared := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	check(FishNative.native_swim()!=null,"the native library is built and loads (tools/native/build_fish_native.py)")
	if failures==0: await _start()
	if failures==0:
		await _scene_turning()
		await _scene_sprint()
		await _scene_wading()
		await _scene_bands()
		await _scene_evade()
		await _scene_head_on()
		await _check_freed()
	print("FISH NATIVE TESTS: %d checks, %d failures; %d ticks compared, worst difference %.6f" % [checks,failures,compared,worst])
	if app!=null: app.queue_free()
	await process_frame
	quit(1 if failures else 0)

func _start() -> void:
	app = Node3D.new()
	app.set_script(load(STAGE_APP))
	root.add_child(app)
	await process_frame
	app.begin()
	var waited := Time.get_ticks_msec()
	for frame in range(WAIT_FRAMES):
		await process_frame
		if app.started or Time.get_ticks_msec()-waited>WAIT_MSEC: break
	check(app.world_ready and app.started and app.world_root.get_script()==load(STAGE),"the stage is open and play has started")
	_park_player()

# --- the scenes -------------------------------------------------------------------

## Across the lake: a way and a mode every WAY_TICKS through the eight ways,
## then east to the bank.
func _scene_turning() -> void:
	var lake := SwimStage.lake_rect()
	var pair := _pair(MIDDLE_KIND,Vector3(lake.position.x+0.6,-1.0,lake.get_center().y))
	var ways := [Vector3.RIGHT,Vector3(1,0,1).normalized(),Vector3.BACK,Vector3(-1,0,1).normalized(),Vector3.LEFT,Vector3(-1,0,-1).normalized(),Vector3.FORWARD,Vector3(1,0,-1).normalized()]
	var modes := [FishSwim.SWIM,FishSwim.HOVER,FishSwim.SPRINT,FishSwim.SWIM]
	for index in range(ways.size()):
		await _run(pair,WAY_TICKS,"turning %d" % index,func(fish: Fish) -> void:
			fish.wanted_way = ways[index]
			fish.wanted_mode = modes[index%modes.size()])
	await _run(pair,SWIM_TICKS,"to the bank",func(fish: Fish) -> void:
		fish.wanted_way = Vector3.RIGHT
		fish.wanted_mode = FishSwim.SWIM)
	check(pair[0].swim.blocked and pair[1].swim.blocked,"both stop at the bank")
	_free(pair)

## A Frosthecht sprinting east at the lake's bank.
func _scene_sprint() -> void:
	var lake := SwimStage.lake_rect()
	var pair := _pair(SPRINTER_KIND,Vector3(lake.position.x+SPRINT_FROM,-1.0,lake.get_center().y))
	await _run(pair,FPS*2,"sprinter turning",func(fish: Fish) -> void: fish.wanted_way = Vector3.RIGHT)
	await _run(pair,SWIM_TICKS,"sprint",func(fish: Fish) -> void: fish.wanted_mode = FishSwim.SPRINT)
	_free(pair)

## Up the basin's ramp into wading water; along its shallowest step.
func _scene_wading() -> void:
	var basin := SwimStage.basin_rect()
	var pair := _pair(WADER_KIND,Vector3(basin.position.x+float(SwimStage.RAMP+2)*TerrainEdits.COLUMN_METRES,-1.0,basin.get_center().y))
	await _run(pair,SWIM_TICKS,"up the ramp",func(fish: Fish) -> void:
		fish.wanted_mode = FishSwim.SWIM
		fish.wanted_way = Vector3.LEFT)
	_free(pair)
	pair = _pair(WADER_KIND,Vector3(basin.position.x+TerrainEdits.COLUMN_METRES*0.5,0.0,basin.position.y+WADE_FROM))
	await _run(pair,SWIM_TICKS/2,"wading",func(fish: Fish) -> void:
		fish.wanted_mode = FishSwim.SWIM
		fish.wanted_way = Vector3.BACK)
	_free(pair)

## Each band settles; a hunt's height; the bottom fish rests.
func _scene_bands() -> void:
	var c := SwimStage.lake_rect().get_center()
	var pairs := [_pair(SURFACE_KIND,Vector3(c.x-1.0,-1.0,c.y-1.0)),_pair(MIDDLE_KIND,Vector3(c.x+1.0,-1.0,c.y-1.0)),_pair(BOTTOM_KIND,Vector3(c.x,-1.0,c.y+1.0))]
	for depth: float in [0.0,FishSwim.BAND_MIDDLE,1.0]:
		await _run_all(pairs,SETTLE_TICKS/3,"band %.1f" % depth,func(fish: Fish) -> void: fish.wanted_depth = depth)
	await _run_all(pairs,SETTLE_TICKS/3,"hunt height",func(fish: Fish) -> void: fish.wanted_height = HUNT_Y)
	await _run_all(pairs,SETTLE_TICKS/2,"rest",func(fish: Fish) -> void:
		fish.wanted_height = NAN
		fish.wanted_mode = FishSwim.REST)
	for pair: Array in pairs: _free(pair)

## Beside a swimming player: both dive under it.
func _scene_evade() -> void:
	var c := SwimStage.lake_rect().get_center()
	app.player.global_position = Vector3(c.x,SURFACE,c.y)
	for tick in range(EVADE_TICKS): await physics_frame
	var pair := _pair(MIDDLE_KIND,Vector3(c.x+0.4,app.player.global_position.y,c.y))
	await _run(pair,EVADE_TICKS,"under the player",func(fish: Fish) -> void:
		fish.wanted_mode = FishSwim.SWIM
		fish.wanted_way = Vector3.LEFT)
	_free(pair)
	_park_player()

## Head-on at a bare mob on the shelf.
func _scene_head_on() -> void:
	var shelf := SwimStage.shelf_rect()
	var pair := _pair(MIDDLE_KIND,Vector3(shelf.get_center().x,-1.0,shelf.position.y-HEAD_ON_FROM))
	await _run(pair,FPS*2,"facing the shelf",func(fish: Fish) -> void: fish.wanted_way = Vector3.BACK)
	var spot := Vector3(pair[0].global_position.x,SURFACE,shelf.position.y+SHELF_IN)
	var mob := _bare_mob(Vector3(spot.x,pair[0].swim.column(spot).y,spot.z))
	await _run(pair,SWIM_TICKS,"head-on",func(fish: Fish) -> void: fish.wanted_mode = FishSwim.SWIM)
	mob.queue_free()
	_free(pair)

## A native fish freed frees its swim, its leap and its core.
func _check_freed() -> void:
	FishNative.wanted = true
	var fish := _fish(MIDDLE_KIND,Vector3(SwimStage.lake_rect().get_center().x,-1.0,SwimStage.lake_rect().get_center().y))
	FishNative.wanted = false
	await physics_frame
	await physics_frame
	var swim: WeakRef = weakref(fish.swim)
	var leap: WeakRef = weakref(fish.swim.leaping)
	var core: WeakRef = weakref(fish.swim.get("core"))
	fish.queue_free()
	fish = null
	await physics_frame
	await physics_frame
	check(swim.get_ref()==null and leap.get_ref()==null and core.get_ref()==null,"a native fish freed frees its swim, its leap and its core")

# --- the pair -------------------------------------------------------------------

## Two fish of `kind` at `at`: [GDScript, native].
func _pair(kind: String, at: Vector3) -> Array:
	FishNative.wanted = false
	var plain := _fish(kind,at)
	FishNative.wanted = true
	var native := _fish(kind,at)
	FishNative.wanted = false
	check(plain.swim.get_script()==FishSwim and native.swim.get_script()==FishNative.native_swim(),"%s: one swims in GDScript, one with the native parts" % kind)
	return [plain,native]

## `ticks` physics ticks of `pairs`, `wish` set on each fish before each tick,
## every tick compared.
func _run_all(pairs: Array, ticks: int, scene: String, wish: Callable) -> void:
	var differed := false
	for tick in range(ticks):
		for pair: Array in pairs:
			wish.call(pair[0])
			wish.call(pair[1])
		await physics_frame
		for pair: Array in pairs:
			var difference := _difference(pair[0],pair[1])
			compared += 1
			if not difference.is_empty() and not differed:
				differed = true
				check(false,"%s, tick %d, %s: %s" % [scene,tick,(pair[0] as Fish).kind,difference])
	if not differed: check(true,scene)

func _run(pair: Array, ticks: int, scene: String, wish: Callable) -> void:
	await _run_all([pair],ticks,scene,wish)

## What differs between the two ("" for nothing past the tolerance).
func _difference(plain: Fish, native: Fish) -> String:
	var place := plain.global_position.distance_to(native.global_position)
	var speed := plain.velocity.distance_to(native.velocity)
	worst = maxf(worst,maxf(place,speed))
	if place>PLACE_TOLERANCE: return "place %s vs %s" % [plain.global_position,native.global_position]
	if speed>PLACE_TOLERANCE: return "velocity %s vs %s" % [plain.velocity,native.velocity]
	if plain.facing!=native.facing: return "facing %s vs %s" % [plain.facing,native.facing]
	if plain.shown_clip()!=native.shown_clip() or plain.swim.loops.pose!=native.swim.loops.pose: return "clip %s %d vs %s %d" % [plain.shown_clip(),plain.swim.loops.pose,native.shown_clip(),native.swim.loops.pose]
	if plain.swim.blocked!=native.swim.blocked: return "blocked %s vs %s" % [plain.swim.blocked,native.swim.blocked]
	if plain.swim.aground!=native.swim.aground: return "aground %s vs %s" % [plain.swim.aground,native.swim.aground]
	if not (is_nan(plain.swim.surface) and is_nan(native.swim.surface)) and not is_equal_approx(plain.swim.surface,native.swim.surface): return "surface %.4f vs %.4f" % [plain.swim.surface,native.swim.surface]
	return ""

func _free(pair: Array) -> void:
	for fish: Fish in pair: fish.queue_free()

func _fish(kind: String, at: Vector3) -> Fish:
	var fish := Fish.new()
	fish.name = "NativeTestFish"
	fish.configure(kind,"",app.player)
	fish.position = at
	app.world_root.add_child(fish)
	return fish

func _bare_mob(at: Vector3) -> Node3D:
	var mob := Node3D.new()
	mob.name = "BareMob"
	mob.add_to_group(ActorContact.GROUP)
	mob.set_meta(ActorContact.RADIUS_META,MOB_RADIUS)
	var capsule := CapsuleShape3D.new()
	capsule.radius = MOB_RADIUS
	capsule.height = MOB_HEIGHT
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	shape.position.y = MOB_HEIGHT*0.5
	mob.add_child(shape)
	mob.position = at
	app.world_root.add_child(mob)
	return mob

func _park_player() -> void:
	app.player.global_position = Vector3(56.0,0.0,56.0)
