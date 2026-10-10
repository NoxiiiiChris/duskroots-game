extends SceneTree
## The scripted moves the base drives (BaseController), headless in the real
## app on an unsaved test world. The trajectory test's stage has no base;
## these are the focused checks of the player simulation plan beside it:
##   * a rope ladder holds the body (its physics rests), the held movement
##     climbs it, and a jump pressed on it lets go (P2);
##   * who holds the body still (PlayerStillness, P4): the loading start,
##     the pause menu, a panel opened while moving and the menu over it, a
##     bed, and a death on a ladder, each with its own reason;
##   * the animation showcase takes the standing body and hands it back
##     (P6).
## The ladder and the bed are put into the structure layer directly: what
## is checked is the move, not the rules of placing a piece.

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
const BED_ID := "bed:scripted-moves-test"
## Where the bed stands from the player's column, and a night's minute.
const BED_OFFSET := Vector2i(3,0)
const NIGHT_MINUTE := 1300
## Physics ticks a walk takes to start or stop, and its least speed (m/s).
const WALK_TICKS := 40
const WALK_MIN := 1.0
const STILL_MAX := 0.01
## Frames a scripted move or a respawn may take to hand the body back.
const HANDBACK_FRAMES := 900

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
	if failures==0: await _menu_and_panel()
	if failures==0: await _bed()
	if failures==0: await _death_on_ladder()
	if failures==0: await _showcase()
	await _end()

func _start() -> void:
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	check(str(app.catalogue_root).begins_with("user://duskroot_test_runs"),"a test run never uses the player's worlds")
	app.begin()
	var stillness: RefCounted = app.player.stillness
	check(stillness.physics_reasons()==[PlayerStillness.LOADING] and stillness.input_reasons()==[PlayerStillness.NOT_STARTED]
		and not app.player.is_physics_processing(),"a loading world holds the new body: %s, %s" % [str(stillness.physics_reasons()),str(stillness.input_reasons())])
	var waited := Time.get_ticks_msec()
	for frame in range(WAIT_FRAMES):
		if app.world_root!=null: app.world_root.started_usec = Time.get_ticks_usec()
		await process_frame
		if app.started or Time.get_ticks_msec()-waited>WAIT_MSEC: break
	check(app.world_ready and app.started and app.base!=null,"the test world is open with its base controller")
	if failures==0:
		app.session.time_frozen = true
		check(_free(),"play starts with a free body")

func _end() -> void:
	for action: String in ["move_up","move_right","jump"]:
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

## Nothing holds the body.
func _free() -> bool:
	var stillness: RefCounted = app.player.stillness
	return not stillness.input_blocked() and not stillness.physics_held() and app.player.controls_enabled and app.player.is_physics_processing()

func _speed() -> float:
	return Vector2(app.player.velocity.x,app.player.velocity.z).length()

func _ticks(count: int) -> void:
	for tick in range(count): await physics_frame

func _menu_and_panel() -> void:
	var player: CharacterBody3D = app.player
	var stillness: RefCounted = player.stillness
	Input.action_press("move_right")
	await _ticks(WALK_TICKS)
	check(_speed()>WALK_MIN,"the body walks (%.2f m/s)" % _speed())
	# A panel opened while moving: the input is blocked, the physics runs on.
	app.fusion.open_at(player.global_position)
	check(stillness.input_reasons()==[PlayerStillness.PANEL] and not stillness.physics_held(),"an open panel blocks the input only")
	await _ticks(WALK_TICKS)
	check(_speed()<STILL_MAX and player.is_physics_processing(),"the body comes to a stand under the panel (%.2f m/s)" % _speed())
	# The pause menu over the panel: each holds its own reason. The pause
	# stops the panel's layer too, so the panel is still open afterwards and
	# still holds; only its own closing frees the body.
	app.show_menu()
	check(stillness.input_reasons()==[PlayerStillness.PANEL,PlayerStillness.MENU],"the menu adds its own reason: "+str(stillness.input_reasons()))
	for frame in range(4): await process_frame
	app.resume()
	check(app.fusion.is_open() and stillness.input_reasons()==[PlayerStillness.PANEL],"the menu takes only its own reason back: "+str(stillness.input_reasons()))
	await _ticks(WALK_TICKS)
	check(_speed()<STILL_MAX,"the open panel still holds the body after the menu (%.2f m/s)" % _speed())
	app.fusion.close()
	check(_free(),"the closing panel hands the body back")
	await _ticks(WALK_TICKS)
	check(_speed()>WALK_MIN,"the held key walks again (%.2f m/s)" % _speed())
	Input.action_release("move_right")
	await _ticks(WALK_TICKS)
	# A panel alone hands the body back when it closes.
	app.fusion.open_at(player.global_position)
	app.fusion.close()
	check(_free(),"a closed panel frees the input")
	for frame in range(30): await process_frame

func _bed() -> void:
	var world: Node = app.world_root
	var player: CharacterBody3D = app.player
	var feet := player.global_position
	var column := TerrainEdits.column_at(feet.x,feet.z)+BED_OFFSET
	app.session.world.state.minute = NIGHT_MINUTE
	world.structures.put_piece({"id":BED_ID,"kind":"bed","column":column,"level":int(world.authority.height(column)),"rot":0,
		"owner":player.actor_id,"data":{"respawn":[]}},int(world.builds.revision())+1)
	app.base._use_bed(BED_ID)
	check(player.scripted and player.stillness.physics_reasons()==[PlayerStillness.SCRIPTED] and not player.is_physics_processing(),
		"lying down holds the body as a scripted move")
	for frame in range(10): await process_frame
	# Movement wakes: the body gets up and is handed back.
	Input.action_press("move_right")
	for frame in range(HANDBACK_FRAMES):
		await process_frame
		if not player.scripted: break
	Input.action_release("move_right")
	check(not player.scripted and _free(),"getting up hands the body back: "+str(player.stillness.physics_reasons()))
	await _ticks(WALK_TICKS)

func _death_on_ladder() -> void:
	var world: Node = app.world_root
	var player: CharacterBody3D = app.player
	var feet := player.global_position
	var column := TerrainEdits.column_at(feet.x,feet.z)
	world.structures.put_piece({"id":LADDER_ID,"kind":"ladder","column":column,"level":int(world.authority.height(column)),"rot":0,
		"owner":player.actor_id,"data":{"rise":LADDER_RISE}},int(world.builds.revision())+1)
	app.base._grab_ladder(LADDER_ID,false)
	check(player.stillness.physics_reasons()==[PlayerStillness.SCRIPTED],"the ladder holds the body as a scripted move")
	# The fallen player respawns: the scripted hold ends with the reset, the
	# respawn holds the body with its own reason until its ground collides.
	app.base.defeated()
	check(not player.scripted and not PlayerStillness.SCRIPTED in player.stillness.physics_reasons(),
		"a death ends the scripted move: "+str(player.stillness.physics_reasons()))
	for frame in range(HANDBACK_FRAMES):
		await process_frame
		if not player.stillness.physics_held(): break
	check(_free(),"the respawn hands the body back: "+str(player.stillness.physics_reasons()))
	world.structures.remove_piece(LADDER_ID,int(world.builds.revision())+1)
	world.structures.remove_piece(BED_ID,int(world.builds.revision())+1)

func _showcase() -> void:
	var player: CharacterBody3D = app.player
	await _ticks(WALK_TICKS)
	app.animation_showcase.open()
	for frame in range(4): await process_frame
	check(app.animation_showcase.is_open() and player.showcase_active and str(player.visual.animation)==str(player.showcase_clip),
		"the showcase shows its clip on the body (%s)" % str(player.visual.animation))
	Input.action_press("move_right")
	await _ticks(WALK_TICKS)
	Input.action_release("move_right")
	check(_speed()<STILL_MAX and player.is_physics_processing(),"the body stands in the showcase, its physics runs")
	app.animation_showcase.close()
	await _ticks(WALK_TICKS)
	check(not player.showcase_active and _free() and str(player.visual.animation).begins_with("idle"),
		"closing it hands the body back to its idle (%s)" % str(player.visual.animation))
