extends SceneTree
## The scripted moves the base drives (BaseController), headless in the real
## app on an unsaved test world. The trajectory test's stage has no base;
## these are the focused checks of the player simulation plan beside it:
##   * a rope ladder holds the body (its physics rests), the held movement
##     climbs it, and a jump pressed on it lets go (P2).
## The ladder is put into the structure layer directly: what is checked is
## the climb, not the rules of placing one.

const WAIT_FRAMES := 4000
const WAIT_MSEC := 180000
const QUIET_FRAMES := 30
const QUIET_MSEC := 600
## The ladder: its rise (steps) and how many frames the climb is held.
const LADDER_ID := "ladder:scripted-moves-test"
const LADDER_RISE := 12
const CLIMB_FRAMES := 20
## The least height (m) those frames must climb.
const CLIMB_MIN := 0.05

var checks := 0
var failures := 0
var app: Node

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	await _start()
	if failures==0: await _ladder()
	await _end()

func _start() -> void:
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	check(str(app.catalogue_root).begins_with("user://duskroot_test_runs"),"a test run never uses the player's worlds")
	app.begin()
	var waited := Time.get_ticks_msec()
	for frame in range(WAIT_FRAMES):
		if app.world_root!=null: app.world_root.started_usec = Time.get_ticks_usec()
		await process_frame
		if app.started or Time.get_ticks_msec()-waited>WAIT_MSEC: break
	check(app.world_ready and app.started and app.base!=null,"the test world is open with its base controller")
	if failures==0: app.session.time_frozen = true

func _end() -> void:
	for action: String in ["move_up","jump"]:
		if InputMap.has_action(action): Input.action_release(action)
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
	print("SCRIPTED MOVE TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _ladder() -> void:
	var world: Node = app.world_root
	var player: CharacterBody3D = app.player
	var feet := player.global_position
	var column := TerrainEdits.column_at(feet.x,feet.z)
	var level := int(world.authority.height(column))
	world.structures.put_piece({"id":LADDER_ID,"kind":"ladder","column":column,"level":level,"rot":0,"owner":"local",
		"data":{"rise":LADDER_RISE}},int(world.builds.revision())+1)
	check(not world.structures.piece(LADDER_ID).is_empty(),"the ladder stands in the structure layer")
	app.base._grab_ladder(LADDER_ID,false)
	check(player.scripted and player.action_locked and not player.is_physics_processing(),"the ladder holds the body, its physics rests")
	var bottom := player.position.y
	Input.action_press("move_up")
	for frame in range(CLIMB_FRAMES): await process_frame
	Input.action_release("move_up")
	check(player.position.y>bottom+CLIMB_MIN and player.scripted,"the held movement climbs the ladder (%.2f m)" % (player.position.y-bottom))
	await process_frame
	var held := player.position.y
	await process_frame
	check(is_equal_approx(player.position.y,held),"without input the body hangs still")
	# The jump key goes down in this frame; the base reads it in the same one.
	Input.action_press("jump")
	await process_frame
	await process_frame
	Input.action_release("jump")
	check(app.base._ladder.is_empty() and not player.scripted and not player.action_locked and player.is_physics_processing(),
		"a jump pressed on the ladder lets go, the body's physics runs again")
	world.structures.remove_piece(LADDER_ID,int(world.builds.revision())+1)
