extends SceneTree
## The ledge pull-up and the glide (movement package II, user 2026-10-24),
## headless in the real app on LedgeStage with runtime v7's clips:
##   * locked (no unlocks), a jump at an edge stays a jump and nothing glides;
##   * a jump at a 1.5, 2.0 or 2.5 m edge pulls the body up onto it in its
##     tier, for 5, 10 or 15 rift energy, charged when the pull starts;
##   * an edge above the unlocked tiers is refused as too high, one at 3.0 m
##     is out of reach, a 1.0 m edge is jumped onto as ever;
##   * a structure's wall is climbed like terrain;
##   * no room on top and too little energy are refused, the jump stays one;
##   * the back key and a blow let go in the first half, before any charge;
##     a way blocked in the climb lets go and the body never enters the
##     block, also when it is blocked just short of where it would stand
##     (the climb does not count; Codex 2026-10-24);
##   * the held jump key glides from a tower: it sinks at 1 m/s (user
##     2026-10-27 after the play test; 2 m/s before), flies at
##     most half the walk speed, drains 6 rift energy a second and lands
##     without fall damage; let go high up it falls and is hurt from there;
##     a glide that turned and is let go of goes on along its turn, not along
##     the jump's take-off (Codex 2026-10-24);
##   * the glide hangs its look's rift lightning under the player
##     (GlideLightning); landed, it tears and rests dark;
##   * it does not glide close to the ground nor with an empty pool.
##
## Run with `--fixed-fps 60`. Its waits are seconds counted in physics ticks
## at the rate the run has (30 Hz, or 60 with `-- --physics-60`).

const STAGE_APP := "res://tests/fixtures/ledge_stage_app.gd"
const STAGE := "res://tests/fixtures/ledge_stage.gd"
const WAIT_FRAMES := 4000
const WAIT_MSEC := 90000
const QUIET_FRAMES := 30
const QUIET_MSEC := 600
const SETTLE_S := 0.5
## Where a jumper stands before an edge: this far from its face (m), and
## the time it runs toward it before the jump (s).
const APPROACH := 0.6
const LEAD_S := 0.05
## The time a jump at an edge is given to grab, climb and stand (s).
const CLIMB_S := 2.5
## How close the body ends to where it should stand (m), and the energy (one
## tick of refill at most).
const PLACE_TOLERANCE := 0.12
const ENERGY_TOLERANCE := 0.2
## The glide: the time measured after it settled (s), and how close its
## speeds come.
const GLIDE_SETTLE_S := 0.7
const GLIDE_MEASURE_S := 0.5
const SINK_TOLERANCE := 0.05
const SPEED_SLACK := 0.03
const DRAIN_TOLERANCE := 0.15
## The time a body falls or glides from the tower to the ground at most (s;
## 10 m at the glide's 1 m/s).
const DOWN_S := 20.0
## The time the glide's lightning is given to tear and rest after a landing (s).
const LOOK_REST_S := 0.7
## The glide is let go of this high over the ground (m).
const RELEASE_HEIGHT := 7.0
const HEALTH_TOLERANCE := 0.5
## The late blocker: the body stops this far short of where it would stand,
## and its depth (m).
const LATE_SHORT := 0.05
const BLOCK_DEPTH := 0.5
## A glide turned toward +z for TURN_S (s; 90 degrees a second) flies on
## along it at least this much.
const TURN_S := 1.17
const TURNED_DOT := 0.7
## The blocker laid over a hanging body: this far over its head, this thick (m).
const BODY_HEIGHT := 1.6
const BLOCK_OVER := 0.25
const BLOCK_THICK := 0.4
const HELD_ACTIONS: Array[String] = ["move_left","move_right","move_up","move_down","sprint","jump"]

var checks := 0
var failures := 0
var app: Node
var _stage: GDScript
var _refusals: Array[StringName] = []
## Rift energy the body was granted (counted where it asks for it, so the
## pool's refill does not blur a cost).
var _spent := 0.0
var _spender: Callable
var _reader: Callable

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
		await _check_locked()
		await _check_tiers()
		await _check_reach()
		await _check_structure()
		await _check_refusals()
		await _check_let_go()
		await _check_blocked()
		await _check_late_block()
		await _check_glide()
		await _check_glide_release()
		await _check_glide_turn()
		await _check_no_glide()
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
	check(app.player.controls_enabled and app.player.is_physics_processing(),"the player moves")
	await _ticks(_count(SETTLE_S))
	check(app.player.unlocks!=null and app.player.unlocks.pullup_tier==0 and not app.player.unlocks.glide,"without the test switch nothing is unlocked")
	# The climb's sounds are in the catalogue (user 2026-10-25).
	for id: StringName in PlayerAirPoses.LEDGE_SOUNDS.values():
		check(app.audio!=null and app.audio.catalogue.stream(id)!=null,"the sound %s builds" % id)
	# Runtime v7 brings the clips: the climbs and glides run with them.
	for clip: String in [PlayerLedge.LOW_CLIP,PlayerLedge.HIGH_CLIP]:
		for facing: String in ["north-east","south-east","south-west","north-west"]:
			check(app.player.visual.sprite_frames.has_animation(clip+"_"+facing),"the clip %s_%s exists" % [clip,facing])
	for clip: String in [app.player.glide.clip(),app.player.glide.opening()]:
		for facing: String in OctantFacing.DIRECTIONS:
			check(app.player.visual.sprite_frames.has_animation(clip+"_"+facing),"the clip %s_%s exists" % [clip,facing])
	app.player.ledge.refused.connect(func(reason: StringName) -> void: _refusals.append(reason))
	_spender = app.player.rift_spender
	_reader = app.player.rift_reader
	check(_spender.is_valid() and _reader.is_valid(),"the session hands the body its rift energy")
	app.player.rift_spender = func(cost: float) -> bool:
		var granted: bool = _spender.call(cost)
		if granted: _spent += cost
		return granted

func _end() -> void:
	_release_all()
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
	print("PLAYER PULLUP GLIDE TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

# --- the pull-up ----------------------------------------------------------------

## Locked: a jump at the 1.5 m edge stays a jump, nothing is refused.
func _check_locked() -> void:
	_unlock(0,false)
	var result := await _jump_at(LedgeStage.ONE_HALF)
	check(result.climbs==0 and result.refusals.is_empty(),"locked: a jump at an edge grabs nothing (%s)" % result)
	check(app.player.global_position.y<LedgeStage.height(LedgeStage.ONE_HALF)-0.5,"locked: the body stays below the 1.5 m edge")

## Each tier's edge is climbed onto for its energy.
func _check_tiers() -> void:
	_unlock(MovementUnlocks.MAX_TIER,false)
	var blocks := [LedgeStage.ONE_HALF,LedgeStage.TWO,LedgeStage.TWO_HALF]
	for index in range(blocks.size()):
		var block: int = blocks[index]
		var result := await _jump_at(block)
		var top := LedgeStage.height(block)
		var at: Vector3 = app.player.global_position
		check(result.climbs==1 and result.tier==index+1,"the %.1f m edge is climbed in tier %d (%s)" % [top,index+1,result])
		check(absf(at.y-top)<PLACE_TOLERANCE and at.x>LedgeStage.face(block).x+app.player.BODY_RADIUS,"the body stands on the %.1f m edge (%s)" % [top,at])
		check(absf(result.spent-PlayerLedge.TIER_COSTS[index])<ENERGY_TOLERANCE,"the %.1f m edge costs %.0f rift energy (spent %.2f)" % [top,PlayerLedge.TIER_COSTS[index],result.spent])
		check(not app.player.ledge.active() and app.player.grounded(),"the climb ends standing on the %.1f m edge" % top)
	# Tier 1 alone: the 2.0 m edge is too high.
	_unlock(1,false)
	var refused := await _jump_at(LedgeStage.TWO)
	check(refused.climbs==0 and _only(refused.refusals,PlayerLedge.TOO_HIGH),"with tier 1 the 2.0 m edge is refused as too high (%s)" % refused)

## A 3.0 m edge is out of reach; a 1.0 m edge is jumped onto.
func _check_reach() -> void:
	_unlock(MovementUnlocks.MAX_TIER,false)
	var high := await _jump_at(LedgeStage.THREE)
	check(high.climbs==0 and high.refusals.is_empty(),"the 3.0 m edge is out of reach (%s)" % high)
	var low := await _jump_at(LedgeStage.ONE)
	check(absf(app.player.global_position.y-LedgeStage.height(LedgeStage.ONE))<PLACE_TOLERANCE,"a jump at the 1.0 m edge ends on it (%s)" % low)
	check(low.climbs==0 or low.tier==1,"the 1.0 m edge is jumped onto, or climbed in tier 1 when the jump fell short (%s)" % low)

## A structure's wall (2.0 m) is climbed like terrain.
func _check_structure() -> void:
	_unlock(MovementUnlocks.MAX_TIER,false)
	var face := Vector3(LedgeStage.WALL_FACE_X,0.0,LedgeStage.WALL_MIDDLE_Z)
	var result := await _jump_from(face-Vector3.RIGHT*APPROACH)
	check(result.climbs==1 and result.tier==2,"the structure's 2.0 m wall is climbed in tier 2 (%s)" % result)
	check(absf(app.player.global_position.y-LedgeStage.WALL_SIZE.y)<PLACE_TOLERANCE,"the body stands on the structure")

## No room on top, too little energy.
func _check_refusals() -> void:
	_unlock(MovementUnlocks.MAX_TIER,false)
	var roofed := await _jump_at(LedgeStage.ROOFED)
	check(roofed.climbs==0 and _only(roofed.refusals,PlayerLedge.NO_ROOM),"an edge under a low plate is refused for want of room (%s)" % roofed)
	app.player.rift_reader = func() -> float: return PlayerLedge.TIER_COSTS[0]*0.5
	var poor := await _jump_at(LedgeStage.ONE_HALF)
	app.player.rift_reader = _reader
	check(poor.climbs==0 and _only(poor.refusals,PlayerLedge.NO_ENERGY),"too little energy is refused (%s)" % poor)

## The back key and a blow let go in the first half, before the charge.
func _check_let_go() -> void:
	_unlock(MovementUnlocks.MAX_TIER,false)
	for how: String in ["back","blow"]:
		var before := _spent
		await _place(LedgeStage.face(LedgeStage.TWO_HALF)-Vector3.RIGHT*APPROACH)
		await _run_and_jump(Vector3.RIGHT)
		var grabbed := await _until_grab(_count(CLIMB_S))
		check(grabbed and app.player.ledge.first_half(),"%s: the 2.5 m edge is grabbed" % how)
		_release_all()
		if how=="back": _press(Vector3.LEFT)
		else: app.player.ledge.hit()
		await _ticks(2)
		check(not app.player.ledge.active(),"%s lets go in the first half" % how)
		_release_all()
		await _ticks(_count(CLIMB_S))
		check(app.player.global_position.y<0.5 and app.player.grounded(),"%s: the body falls back to the ground" % how)
		check(absf(_spent-before)<ENERGY_TOLERANCE,"%s: nothing is charged before the pull" % how)

## A block laid into the way during the hang: the climb lets go and the body
## never ends inside it.
func _check_blocked() -> void:
	_unlock(MovementUnlocks.MAX_TIER,false)
	await _place(LedgeStage.face(LedgeStage.TWO_HALF)-Vector3.RIGHT*APPROACH)
	await _run_and_jump(Vector3.RIGHT)
	var grabbed := await _until_grab(_count(CLIMB_S))
	check(grabbed,"blocked: the 2.5 m edge is grabbed")
	var climbs: int = app.player.ledge.climbs
	var feet: Vector3 = app.player.global_position
	# Just over the hanging body's head, in the way of its pull.
	var block := LedgeStage._box("Blocker",feet+Vector3.UP*(BODY_HEIGHT+BLOCK_OVER+BLOCK_THICK*0.5),Vector3(1.0,BLOCK_THICK,1.0))
	app.world_root.add_child(block)
	await _ticks(_count(CLIMB_S))
	check(not app.player.ledge.active() and app.player.ledge.climbs==climbs,"blocked: the climb lets go")
	check(app.player.global_position.y<LedgeStage.height(LedgeStage.TWO_HALF)-0.5,"blocked: the body is not on the edge")
	check(not PlayerStep.overlaps(app.player,app.player.global_position),"blocked: the body is free")
	block.queue_free()
	_release_all()
	await _ticks(_count(SETTLE_S))

## A block laid just short of where the body would stand, once it climbs
## over the edge: it lets go, the climb does not count, the body never enters
## the block.
func _check_late_block() -> void:
	_unlock(MovementUnlocks.MAX_TIER,false)
	await _place(LedgeStage.face(LedgeStage.ONE_HALF)-Vector3.RIGHT*APPROACH)
	await _run_and_jump(Vector3.RIGHT)
	var climbs: int = app.player.ledge.climbs
	var mantling := false
	for tick in range(_count(CLIMB_S)):
		await physics_frame
		if app.player.ledge.phase==PlayerLedge.Phase.MANTLE:
			mantling = true
			break
	check(mantling,"late block: the 1.5 m edge is climbed over")
	var stand: Vector3 = app.player.ledge._stand
	var front: float = stand.x+app.player.BODY_RADIUS-LATE_SHORT
	var size := Vector3(BLOCK_DEPTH,BODY_HEIGHT,1.0)
	var block := LedgeStage._box("LateBlocker",Vector3(front+size.x*0.5,stand.y+size.y*0.5+PlayerLedge.LIP_CLEAR,stand.z),size)
	app.world_root.add_child(block)
	var furthest := -INF
	for tick in range(_count(CLIMB_S)):
		await physics_frame
		furthest = maxf(furthest,app.player.global_position.x)
	check(not app.player.ledge.active() and app.player.ledge.climbs==climbs,"late block: the climb lets go and does not count")
	check(furthest<=front-app.player.BODY_RADIUS+PlayerLedge.ARRIVE_EPS,"late block: the body never enters the block (%.3f, front %.3f)" % [furthest,front])
	check(not PlayerStep.overlaps(app.player,app.player.global_position),"late block: the body is free")
	block.queue_free()
	_release_all()
	await _ticks(_count(SETTLE_S))

# --- the glide -------------------------------------------------------------------

## From the tower, the jump key held: sinks at SINK_SPEED, flies at most
## half the walk speed, drains its energy, lands unhurt.
func _check_glide() -> void:
	_unlock(0,true)
	var health := await _from_tower(true)
	var player = app.player
	check(player.glide.opened==1,"the held jump key glides from the tower (%d)" % player.glide.opened)
	var look := player.get_node_or_null(GlideLightning.NODE_NAME) as GlideLightning
	check(look!=null,"the glide hangs its rift lightning under the player")
	if look!=null:
		await _ticks(_count(LOOK_REST_S))
		check(look.phase==GlideLightning.Phase.IDLE and look.mesh==null,"landed, its lightning tears and rests dark")
	check(absf(health)<HEALTH_TOLERANCE,"a glide to the ground costs no health (lost %.2f)" % health)
	# Unhurt without the glide? The same fall costs health.
	_unlock(0,false)
	var hurt := await _from_tower(false)
	check(hurt>HEALTH_TOLERANCE,"the same fall without the glide hurts (lost %.2f)" % hurt)

## Let go of RELEASE_HEIGHT over the ground: the fall counts from there.
func _check_glide_release() -> void:
	_unlock(0,true)
	_rest()
	var before := _vitals().health
	await _onto_tower_edge()
	await _run_and_jump(Vector3.RIGHT)
	Input.action_press("jump")
	var sink: Array[float] = []
	var flat: Array[float] = []
	var energy_from := NAN
	var ticks := 0
	var settle := _count(GLIDE_SETTLE_S)
	var measure := _count(GLIDE_MEASURE_S)
	for tick in range(_count(DOWN_S)):
		await physics_frame
		var player = app.player
		if not player.glide.active: continue
		ticks += 1
		if ticks==settle: energy_from = _spent
		if ticks>settle and ticks<=settle+measure:
			sink.append(-player.velocity.y)
			flat.append(Vector2(player.velocity.x,player.velocity.z).length())
		if ticks==settle+measure:
			var drained: float = _spent-energy_from
			var seconds := float(measure)/float(Engine.physics_ticks_per_second)
			var want := PlayerGlide.ENERGY_PER_SECOND*seconds
			check(absf(drained-want)<=want*DRAIN_TOLERANCE,"the glide drains %.2f rift energy in %.2f s (%.2f)" % [want,seconds,drained])
		if player.global_position.y<=RELEASE_HEIGHT: break
	check(not sink.is_empty() and absf(sink.max()-PlayerGlide.SINK_SPEED)<SINK_TOLERANCE and absf(sink.min()-PlayerGlide.SINK_SPEED)<SINK_TOLERANCE,"the glide sinks at %.1f m/s (%s..%s)" % [PlayerGlide.SINK_SPEED,sink.min() if not sink.is_empty() else NAN,sink.max() if not sink.is_empty() else NAN])
	var most: float = app.player.walk_speed()*PlayerGlide.SPEED_SHARE
	check(not flat.is_empty() and flat.max()<=most+SPEED_SLACK,"the glide flies at most %.2f m/s (%s)" % [most,flat.max() if not flat.is_empty() else NAN])
	Input.action_release("jump")
	await _ticks(2)
	check(not app.player.glide.active,"letting go of the jump key ends the glide")
	await _until_grounded(_count(DOWN_S))
	check(app.player.global_position.y<0.5,"the let-go body comes down beside the tower")
	var lost: float = before-_vitals().health
	var want: float = FallDamage.share(RELEASE_HEIGHT,FallDamage.Ground.HARD)*_vitals().health_max
	check(absf(lost-want)<=_vitals().health_max*0.06,"let go at %.1f m the fall costs about %.1f (%.1f)" % [RELEASE_HEIGHT,want,lost])
	_release_all()
	_rest()

## A glide that turned toward +z, let go of: the jump goes on along the
## turn at the glide's speed, not along the take-off toward +x.
func _check_glide_turn() -> void:
	_unlock(0,true)
	_rest()
	await _onto_tower_edge()
	await _run_and_jump(Vector3.RIGHT)
	Input.action_press("jump")
	var glided := 0
	var settle := _count(GLIDE_SETTLE_S)
	for tick in range(_count(DOWN_S)):
		await physics_frame
		if app.player.glide.active: glided += 1
		if glided>=settle: break
	check(glided>=settle,"turn: the body glides from the tower")
	_release_all()
	Input.action_press("jump")
	_press(Vector3.BACK)
	await _ticks(_count(TURN_S))
	Input.action_release("jump")
	await _ticks(2)
	var flat := Vector2(app.player.velocity.x,app.player.velocity.z)
	var most: float = app.player.walk_speed()*PlayerGlide.SPEED_SHARE
	check(not app.player.glide.active and app.player.jump_active,"turn: the glide ended, the jump goes on")
	check(flat.length()<=most+SPEED_SLACK and flat.normalized().dot(Vector2(0.0,1.0))>TURNED_DOT,"turn: it flies on along its turn at the glide's speed (%s)" % flat)
	_release_all()
	await _until_grounded(_count(DOWN_S))
	_rest()

## No glide close to the ground (a jump on flat ground) nor with an empty pool.
func _check_no_glide() -> void:
	_unlock(0,true)
	var opened: int = app.player.glide.opened
	await _place(Vector3(4.0,0.0,40.0))
	_jump()
	Input.action_press("jump")
	await _ticks(_count(CLIMB_S))
	check(app.player.glide.opened==opened,"a jump on flat ground does not glide")
	_release_all()
	app.player.rift_reader = func() -> float: return 0.0
	var health := await _from_tower(true)
	app.player.rift_reader = _reader
	check(app.player.glide.opened==opened,"an empty pool does not glide")
	check(health>HEALTH_TOLERANCE,"an empty pool falls with fall damage (lost %.2f)" % health)
	_rest()

# --- helpers --------------------------------------------------------------------

func _unlock(tier: int, glide: bool) -> void:
	var open := MovementUnlocks.new()
	open.pullup_tier = tier
	open.glide = glide
	app.player.unlocks = open

## Whether `refusals` holds `reason` alone.
func _only(refusals: Array[StringName], reason: StringName) -> bool:
	return refusals.size()==1 and refusals[0]==reason

func _vitals() -> PlayerVitalsState:
	return app.session.world.player_vitals(app.session.actor_id)

## Full health and energy again.
func _rest() -> void:
	var vitals := _vitals()
	vitals.health = vitals.health_max
	vitals.rift_energy = vitals.rift_energy_max

## A jump at block `index`'s west face from APPROACH before it, held toward
## it, with full health and energy: {climbs, tier, spent, refusals} after
## CLIMB_S.
func _jump_at(index: int) -> Dictionary:
	return await _jump_from(LedgeStage.face(index)-Vector3.RIGHT*APPROACH)

func _jump_from(at: Vector3) -> Dictionary:
	_rest()
	await _place(at)
	var climbs: int = app.player.ledge.climbs
	var before := _spent
	_refusals.clear()
	await _run_and_jump(Vector3.RIGHT)
	var tier := 0
	for tick in range(_count(CLIMB_S)):
		await physics_frame
		if app.player.ledge.active(): tier = app.player.ledge.tier
		# Stood up: it walks no further.
		elif tier>0: _release_all()
	_release_all()
	await _ticks(_count(SETTLE_S))
	return {"climbs":app.player.ledge.climbs-climbs,"tier":tier,"spent":_spent-before,"refusals":_refusals.duplicate()}

func _until_grab(most: int) -> bool:
	for tick in range(most):
		await physics_frame
		if app.player.ledge.active(): return true
	return false

func _until_below(height: float, most: int) -> void:
	for tick in range(most):
		await physics_frame
		if app.player.global_position.y<height: return

func _until_grounded(most: int) -> void:
	await _ticks(2)
	for tick in range(most):
		await physics_frame
		if app.player.grounded(): break
	await _ticks(_count(SETTLE_S))

## Onto the tower's top beside its east edge.
func _onto_tower_edge() -> void:
	var face := LedgeStage.tower_face()
	await _place(Vector3(face.x-APPROACH,LedgeStage.tower_height(),face.z))

## A jump off the tower's east edge, the jump key held if `hold`: the
## health it cost on the way down.
func _from_tower(hold: bool) -> float:
	_rest()
	var before := _vitals().health
	await _onto_tower_edge()
	await _run_and_jump(Vector3.RIGHT)
	if hold: Input.action_press("jump")
	await _until_below(LedgeStage.tower_height()-1.0,_count(DOWN_S))
	await _until_grounded(_count(DOWN_S))
	_release_all()
	return before-_vitals().health

func _place(at: Vector3) -> void:
	_release_all()
	app.player.reset_local_animation_state()
	app.player.position = at
	app.player.velocity = Vector3.ZERO
	app.last_safe_position = at
	await _ticks(_count(SETTLE_S))

func _ticks(count: int) -> void:
	for tick in range(count): await physics_frame

## `seconds` in physics ticks at the run's rate (one at least).
func _count(seconds: float) -> int:
	return maxi(1,roundi(seconds*float(Engine.physics_ticks_per_second)))

## Presses the move keys whose screen vector points along the world heading.
func _press(heading: Vector3) -> void:
	var screen := CardinalFacing.world_to_screen(heading.normalized()).normalized()
	if screen.x>0.0: Input.action_press("move_right",screen.x)
	if screen.x<0.0: Input.action_press("move_left",-screen.x)
	if screen.y>0.0: Input.action_press("move_down",screen.y)
	if screen.y<0.0: Input.action_press("move_up",-screen.y)

## Runs along `heading` for LEAD_S, then jumps (a jump takes the motion
## the body wanted the tick before).
func _run_and_jump(heading: Vector3) -> void:
	_press(heading)
	await _ticks(_count(LEAD_S))
	_jump()

func _jump() -> void:
	var event := InputEventAction.new()
	event.action = "jump"
	event.pressed = true
	root.push_input(event)

func _release_all() -> void:
	for action: String in HELD_ACTIONS:
		if InputMap.has_action(action): Input.action_release(action)
