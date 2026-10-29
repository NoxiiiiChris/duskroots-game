extends SceneTree
## The rift wings' flight (movement package III, user 2026-10-29,
## plan/flight.md), headless in the real app on LedgeStage with runtime v8's
## wing clips:
##   * locked (no unlock), a second press in the air opens nothing;
##   * unlocked, the second press in the air opens the wings once the jump
##     no longer rises (no beat, no beat's cost; a press while it rises opens
##     nothing; user 2026-10-29 after the play tests), ends the jump's arc and
##     hangs the wings' lightning; a press on the ground is a jump as ever;
##   * beats lift the body for 8 rift energy each, never higher than 12 m
##     over the ground under it; presses closer than the beat interval are
##     no beat;
##   * the held key sinks at 1 m/s; the flight drains 3 rift energy a second;
##     it flies at most 6 m/s;
##   * in flight the camera aims between the figure and the ground, and the
##     ground shadow marks the ground far below;
##   * the jump key let go keeps the wings spread; the dive key held folds
##     them and the body dives (no beats meanwhile), let go they open by
##     themselves at no cost; held down to the ground they open by themselves
##     near it and it lands unhurt (user 2026-10-29 after the play tests);
##   * an empty pool, a staggering blow, water and coming under ground end
##     it; a flight ended in the air is caught near the ground with the
##     flare, at no cost and without fall damage; under ground the wings never open (refused); under ground is a
##     cave's space or a tunnel's roof, never the open land above it;
##   * the held jump key from the tower still glides with the umbrella, and
##     a fresh press opens the wings instead;
##   * the rift tool rests in flight;
##   * its own clips show (user 2026-10-29): a beat, the hold, the dive, the
##     flare near the ground and the touch-down;
##   * the wings' own sounds build;
##   * the unlocks keep the flight in their data.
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
## Open level ground west of the blocks, flown along +z.
const OPEN := Vector3(4.0,0.0,4.0)
## Beats are pressed this far apart (s; over PlayerFlight.BEAT_INTERVAL).
const BEAT_EVERY_S := 0.35
## Beats pressed toward the height limit, and how close the top comes to it.
const CLIMB_BEATS := 16
const LIMIT_SLACK := 0.2
const LIMIT_REACHED := 1.0
## The hold measured after a climb: settle, then measure (s).
const HOLD_SETTLE_S := 1.0
const HOLD_MEASURE_S := 0.6
const SINK_TOLERANCE := 0.05
const DRAIN_TOLERANCE := 0.15
const ENERGY_TOLERANCE := 0.3
## The ground speed: input held this long, then measured (s).
const SPEED_SETTLE_S := 1.0
const SPEED_SLACK := 0.05
## The tunnel of the under-ground check: floor and ceiling (steps) and how
## far over its floor or roof a body is put (steps).
const TUNNEL_FLOOR := 20
const TUNNEL_CEILING := 30
const TUNNEL_LIFT := 4
## The dive's held pose and the time it is looked at after a refused beat (s).
const DIVE_HELD := 1
const DIVE_HOLD_S := 0.3
## How long after the ground the landing's touch-down is looked for (s).
const LAND_SEEN_S := 0.2
## The jump key let go this long (s) before the dive key is pressed.
const RELEASE_S := 0.5
## A dive is folded at about this height (m) and let fall.
const DIVE_HEIGHT := 8.0
const DOWN_S := 20.0
const HEALTH_TOLERANCE := 0.5
## The camera aims at least this far under the flying figure (m) at DIVE_HEIGHT.
const CAMERA_UNDER := 2.0
## Seconds the controls are off in flight (the map or a menu open).
const MENU_S := 0.5
## Drawn frames the lightning is given to see a part change, and to open
## and hold.
const LOOK_FRAMES := 4
const LOOK_HOLD_FRAMES := 60
## Seconds the camera is given to ease toward its aim.
const CAMERA_EASE_S := 1.0
const LOOK_REST_S := 0.7
const HELD_ACTIONS: Array[String] = ["move_left","move_right","move_up","move_down","sprint","jump","fly_dive"]

var checks := 0
var failures := 0
var app: Node
var _stage: GDScript
var _refusals: Array[StringName] = []
## Rift energy the body was granted (counted where it asks for it).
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
		_check_data()
		_check_below_ground()
		await _check_locked()
		await _check_open()
		await _check_climb()
		await _check_hold_and_speed()
		await _check_dive()
		await _check_ends()
		await _check_underground()
		await _check_glide_kept()
		await _check_glide_into_flight()
		await _check_land_then_act()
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
	await _ticks(_count(SETTLE_S))
	check(app.player.unlocks!=null and not app.player.unlocks.flight,"without the test switch the flight is locked")
	for clip: String in [app.player.flight.clip(),app.player.flight.opening()]:
		for facing: String in OctantFacing.DIRECTIONS:
			check(app.player.visual.sprite_frames.has_animation(clip+"_"+facing),"the clip %s_%s exists" % [clip,facing])
	# The wings' own sounds are in the catalogue (user 2026-10-29).
	for id: StringName in [PlayerAirPoses.BEAT_SOUND,PlayerAirPoses.FOLD_SOUND,PlayerAirPoses.LAND_SOUND,GlideLightning.WINGS_OPEN_SOUND,GlideLightning.WINGS_LOOP_SOUND,GlideLightning.WINGS_CLOSE_SOUND]:
		check(app.audio!=null and app.audio.catalogue.stream(id)!=null,"the sound %s builds" % id)
	app.player.flight.refused.connect(func(reason: StringName) -> void: _refusals.append(reason))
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
	print("PLAYER FLIGHT TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

# --- the checks -----------------------------------------------------------------

## The unlocks carry the flight in their data; a record without it is refused.
func _check_data() -> void:
	var open := MovementUnlocks.all()
	check(open.flight,"everything open includes the flight")
	var back := MovementUnlocks.from_data(open.as_data())
	check(back!=null and back.flight and back.glide and back.pullup_tier==MovementUnlocks.MAX_TIER,"the flight survives the unlocks' data")
	check(MovementUnlocks.from_data({"pullup_tier":0,"glide":false,"flight":"yes"})==null,"a flight that is no bool is refused")

## Under ground: a cave's space, or a tunnel's roof over the feet; the
## land above the tunnel and a world without hollows are open air.
func _check_below_ground() -> void:
	var world := GeneratedWorld.new()
	var authority := TerrainEditAuthority.new()
	authority.hollows = TerrainHollows.new()
	var column := Vector2i(10,10)
	authority.hollows.set_spans(column,PackedInt32Array([TUNNEL_FLOOR,TUNNEL_CEILING]),1)
	world.authority = authority
	world.ground = WorldGround.create(world)
	var x := (float(column.x)+0.5)*TerrainEdits.COLUMN_METRES
	var z := (float(column.y)+0.5)*TerrainEdits.COLUMN_METRES
	var inside := Vector3(x,float(TUNNEL_FLOOR+TUNNEL_LIFT)*TerrainEdits.STEP_METRES,z)
	var above := Vector3(x,float(TUNNEL_CEILING+TUNNEL_LIFT)*TerrainEdits.STEP_METRES,z)
	check(PlayerFlight.below_ground(false,world,inside),"in a tunnel under its roof the body is under ground")
	check(not PlayerFlight.below_ground(false,world,above),"on the land above the tunnel it is not")
	check(PlayerFlight.below_ground(true,world,above),"in a cave's space it is")
	check(not PlayerFlight.below_ground(false,app.world_root,OPEN),"a world without hollows is open air")
	world.free()

## Locked: the second press in the air opens nothing.
func _check_locked() -> void:
	_unlock(false,false)
	await _place(OPEN)
	var opened: int = app.player.flight.opened
	await _take_off()
	check(app.player.flight.opened==opened and not app.player.flight.active,"locked: a second press in the air opens no wings")
	await _until_grounded(_count(DOWN_S))

## The second press opens the wings: no beat and its cost, the jump's arc
## ends, the wings' lightning hangs under the player.
func _check_open() -> void:
	_unlock(true,false)
	_rest()
	await _place(OPEN)
	var player = app.player
	var opened: int = player.flight.opened
	var beats: int = player.flight.beats
	var before := _spent
	await _take_off()
	check(player.flight.opened==opened+1 and player.flight.active and player.flight.spread(),"the second press in the air opens the wings")
	check(player.flight.beats==beats,"opening the wings is no beat")
	check(_spent-before<PlayerFlight.BEAT_COST*0.5,"opening the wings costs no beat (spent %.2f)" % (_spent-before))
	check(not player.jump_active,"the flight ends the jump's arc")
	# A spell held from the ground (its body) ends when the wings open: set
	# and opened in one gap between two ticks.
	await physics_frame
	player.flight.stop()
	player.cast.active = true
	player.flight._open()
	check(not player.cast.active and player.flight.active,"opening the wings ends a spell held from the ground")
	# The rift tool rests in flight (the stage builds none: a bare one asks
	# the same gate that drops a stroke let go in the air, Codex 2026-10-29).
	var tool := RiftTool.new()
	tool.app = app
	check(tool._body_refused() and tool.message==DuskrootLocale.t("TOOL_FLYING"),"in flight the rift tool rests (%s)" % tool.message)
	await _ticks(2)
	var look := player.get_node_or_null(GlideLightning.NODE_NAME) as GlideLightning
	check(look!=null and look.shape()==look.wings,"the flight hangs the wings' rift lightning under the player")
	await _until_grounded(_count(DOWN_S))
	check(not player.flight.active,"the ground ends the flight")
	check(not tool._body_refused(),"landed, the rift tool works again")
	tool.free()
	if look!=null:
		await _ticks(_count(LOOK_REST_S))
		check(look.phase==GlideLightning.Phase.IDLE,"landed, the wings tear and rest dark")
	# A press on the ground stays a jump.
	opened = player.flight.opened
	await _press_jump()
	await _ticks(2)
	check(player.flight.opened==opened and player.jump_active,"a press on the ground is a jump")
	await _until_grounded(_count(DOWN_S))
	# A press while the jump still rises opens nothing (user 2026-10-29 after
	# the play tests: a double tap at the take-off stays a jump).
	await _press_jump()
	for tick in range(_count(DOWN_S)):
		await physics_frame
		if not player.grounded() and not player.jump_windup: break
	check(player.velocity.y>0.0,"the jump rises")
	await _press_jump()
	await _ticks(1)
	check(player.flight.opened==opened and not player.flight.active,"a press while the jump rises opens no wings")
	await _until_grounded(_count(DOWN_S))

## Beats lift the body for their energy up to the height limit, and no
## higher; a beat too soon is none.
func _check_climb() -> void:
	_unlock(true,false)
	_rest()
	await _place(OPEN)
	await _take_off()
	Input.action_press("jump")
	var player = app.player
	# One beat: its cost and its lift.
	var beats: int = player.flight.beats
	var before := _spent
	await _press_jump()
	await _ticks(1)
	check(player.flight.beats==beats+1 and player.velocity.y>0.0,"a beat lifts the body (%.2f m/s)" % player.velocity.y)
	check(_shows(PlayerFlight.BEAT_CLIP),"a beat shows the beat clip (%s)" % player.visual.animation)
	var drained := PlayerFlight.ENERGY_PER_SECOND/float(Engine.physics_ticks_per_second)*2.0
	check(absf(_spent-before-PlayerFlight.BEAT_COST)<=drained+ENERGY_TOLERANCE,"a beat costs %.0f rift energy (spent %.2f)" % [PlayerFlight.BEAT_COST,_spent-before])
	# A press right after it is no beat.
	await _press_jump()
	await _ticks(1)
	check(player.flight.beats==beats+1,"a press closer than the beat interval is no beat")
	# Toward the limit with energy to spare.
	_free_energy()
	var top := 0.0
	for beat in range(CLIMB_BEATS):
		await _ticks(_count(BEAT_EVERY_S))
		await _press_jump()
		top = maxf(top,player.global_position.y)
	for tick in range(_count(BEAT_EVERY_S*2.0)):
		await physics_frame
		top = maxf(top,player.global_position.y)
	check(top<=PlayerFlight.MAX_HEIGHT+LIMIT_SLACK,"the wings lift no higher than %.0f m over the ground (top %.2f)" % [PlayerFlight.MAX_HEIGHT,top])
	check(top>=PlayerFlight.MAX_HEIGHT-LIMIT_REACHED,"beats reach the height limit (top %.2f)" % top)
	_real_energy()
	_release_all()
	await _until_grounded(_count(DOWN_S))

## The held key sinks at 1 m/s and drains 3 a second; with input it flies
## at 6 m/s, never faster; the camera aims under the figure and the shadow
## marks the ground.
func _check_hold_and_speed() -> void:
	_unlock(true,false)
	_rest()
	await _place(OPEN)
	await _climb_to(DIVE_HEIGHT)
	var player = app.player
	await _ticks(_count(HOLD_SETTLE_S))
	var from := _spent
	var sink: Array[float] = []
	for tick in range(_count(HOLD_MEASURE_S)):
		await physics_frame
		sink.append(-player.velocity.y)
	var seconds := float(_count(HOLD_MEASURE_S))/float(Engine.physics_ticks_per_second)
	var want := PlayerFlight.ENERGY_PER_SECOND*seconds
	check(absf(_spent-from-want)<=want*DRAIN_TOLERANCE+ENERGY_TOLERANCE*0.5,"the flight drains %.2f rift energy in %.2f s (%.2f)" % [want,seconds,_spent-from])
	check(not sink.is_empty() and absf(sink.min()-PlayerFlight.SINK_SPEED)<SINK_TOLERANCE and absf(sink.max()-PlayerFlight.SINK_SPEED)<SINK_TOLERANCE,"spread wings sink at %.1f m/s (%s..%s)" % [PlayerFlight.SINK_SPEED,sink.min(),sink.max()])
	check(_shows(PlayerFlight.HOLD_CLIP),"the held key shows the hold clip (%s)" % player.visual.animation)
	# The map or a menu open (controls off): the wings hold and it sinks on.
	player.controls_enabled = false
	await _ticks(_count(MENU_S))
	check(player.flight.active and player.flight.spread() and player.velocity.y<0.0,"with the map or a menu open the wings stay spread and it sinks on (user 2026-10-29)")
	player.controls_enabled = true
	# The pad's dive (LT) is the tool's second button: in flight the tool leaves it.
	check(InputMap.event_is_action(_trigger_left(),PlayerIntent.DIVE) and InputMap.event_is_action(_trigger_left(),"tool_second"),"LT is the pad's dive")
	var input := RiftToolInput.new(RiftTool.new())
	input.tool.app = app
	check(not input.handle(_trigger_left()),"in flight the tool leaves LT to the dive")
	input.tool.free()
	await _ticks(_count(CAMERA_EASE_S))
	var y: float = player.global_position.y
	check(app.focus.y<y-CAMERA_UNDER,"in flight the camera aims under the figure (focus %.2f, figure %.2f)" % [app.focus.y,y])
	var shadow: ContactShadow = player.contact_shadow
	check(shadow!=null and shadow.visible and absf(shadow.global_position.y-ContactShadow.GROUND_LIFT)<0.1,"the shadow marks the ground %.1f m under the flying figure" % y)
	check(shadow!=null and shadow.material_override==ContactShadow.material(false,0) and is_equal_approx(shadow.scale.x,shadow.base_size.x),"in flight the shadow is full and strong (user 2026-10-29)")
	_press(Vector3.BACK)
	await _ticks(_count(SPEED_SETTLE_S))
	var flat: Array[float] = []
	for tick in range(_count(HOLD_MEASURE_S)):
		await physics_frame
		flat.append(Vector2(player.velocity.x,player.velocity.z).length())
	check(not flat.is_empty() and absf(flat.min()-PlayerFlight.SPEED)<SPEED_SLACK and flat.max()<=PlayerFlight.SPEED+SPEED_SLACK,"it flies at %.1f m/s (%s..%s)" % [PlayerFlight.SPEED,flat.min(),flat.max()])
	_release_all()
	await _until_grounded(_count(DOWN_S))

## The dive key held folds the wings and the body dives; let go, the wings
## open by themselves at no cost and the landing is soft; held down to the
## ground, the wings open by themselves near it (user 2026-10-29 after the
## play tests).
func _check_dive() -> void:
	_unlock(true,false)
	_rest()
	await _place(OPEN)
	var before := _vitals().health
	await _climb_to(DIVE_HEIGHT)
	var player = app.player
	Input.action_release("jump")
	await _ticks(_count(RELEASE_S))
	check(player.flight.active and player.flight.spread(),"the jump key let go keeps the wings spread")
	Input.action_press(PlayerIntent.DIVE)
	await _ticks(_count(DIVE_HOLD_S))
	check(player.flight.active and player.flight.folded and player.velocity.y<-PlayerFlight.SINK_SPEED,"the dive key held folds the wings and the body dives (%.2f m/s)" % player.velocity.y)
	check(_shows(PlayerFlight.DIVE_CLIP) and player.visual.frame==DIVE_HELD,"diving, the figure shows the held dive (%s, frame %d)" % [player.visual.animation,player.visual.frame])
	var beats: int = player.flight.beats
	await _press_jump()
	await _ticks(1)
	check(player.flight.folded and player.flight.beats==beats,"while the dive key folds the wings a jump press is no beat")
	var spent := _spent
	Input.action_release(PlayerIntent.DIVE)
	await _ticks(1)
	check(player.flight.spread() and _spent-spent<PlayerFlight.BEAT_COST*0.5,"the dive key let go, the wings open by themselves at no cost")
	# The dive key and a jump press in the same tick: no beat (Codex 2026-10-29).
	beats = player.flight.beats
	await physics_frame
	Input.action_press(PlayerIntent.DIVE)
	_push_jump()
	await _ticks(1)
	check(player.flight.beats==beats,"the dive key going down with a jump press makes no beat")
	Input.action_release(PlayerIntent.DIVE)
	await _ticks(1)
	# Sinking on spread wings, it flares near the ground, then touches down.
	var flared := false
	var touched := false
	for tick in range(_count(DOWN_S)):
		await physics_frame
		if player.flight.active and _shows(PlayerFlight.LAND_CLIP) and player.visual.frame==0: flared = true
		if player.grounded(): break
	for tick in range(_count(LAND_SEEN_S)):
		await physics_frame
		if player.flight.landing>=0.0 and _shows(PlayerFlight.LAND_CLIP) and player.visual.frame>0: touched = true
	check(flared,"near the ground the spread wings flare")
	check(touched,"on the ground the landing's touch-down shows")
	await _until_grounded(_count(DOWN_S))
	check(absf(before-_vitals().health)<HEALTH_TOLERANCE,"a dive the wings opened from lands softly (lost %.2f)" % (before-_vitals().health))
	# Held down to the ground: the wings open by themselves near it and brake
	# the dive, no fall damage.
	_rest()
	await _place(OPEN)
	before = _vitals().health
	await _climb_to(DIVE_HEIGHT)
	Input.action_press(PlayerIntent.DIVE)
	var dived := false
	var reopened := false
	var beats_caught := -1
	for tick in range(_count(DOWN_S)):
		await physics_frame
		if player.flight.folded: dived = true
		elif dived and player.flight.active and not reopened:
			reopened = true
			# Caught by the wings, the dive key still held: a jump press is no beat.
			beats_caught = player.flight.beats
			_push_jump()
		if player.grounded(): break
	await _ticks(_count(SETTLE_S))
	check(dived and reopened,"a dive held down opens the wings by itself near the ground")
	check(beats_caught>=0 and player.flight.beats==beats_caught,"caught, the dive key still held, a jump press is no beat (Codex 2026-10-29)")
	check(absf(before-_vitals().health)<HEALTH_TOLERANCE,"a dive held down lands without fall damage (lost %.2f)" % (before-_vitals().health))
	_release_all()
	_rest()

## An empty pool, a staggering blow, water and coming under ground end it.
func _check_ends() -> void:
	_unlock(true,false)
	var player = app.player
	var step := 1.0/float(Engine.physics_ticks_per_second)
	# An empty pool: the wings tear, the body falls.
	_rest()
	await _place(OPEN)
	await _climb_to(DIVE_HEIGHT*0.5)
	_vitals().rift_energy = 0.5
	await _ticks(_count(0.5))
	check(not player.flight.active and player.flight.catching,"an empty pool ends the flight, the wings catch the fall")
	await _caught_landing("an empty pool")
	# A staggering blow.
	_rest()
	await _place(OPEN)
	await _take_off()
	await _climb_to(DIVE_HEIGHT*0.5)
	player.status.staggered = true
	player.flight.update(step)
	check(not player.flight.active and player.flight.catching,"a staggering blow tears the wings, the fall is caught")
	player.status.staggered = false
	await _caught_landing("a staggering blow")
	# Water under the feet.
	_rest()
	await _place(OPEN)
	await _take_off()
	player.water_level = player.global_position.y+0.1
	player.flight.update(step)
	check(not player.flight.active and not player.flight.catching,"touching water ends the flight (nothing to catch)")
	await _until_grounded(_count(DOWN_S))
	# Coming under ground.
	_rest()
	await _place(OPEN)
	await _take_off()
	player.flight.underground = func() -> bool: return true
	player.flight.update(step)
	check(not player.flight.active,"under ground the flight ends")
	player.flight.underground = Callable()
	await _until_grounded(_count(DOWN_S))

## A fall the flight ended in, caught: the flare shows near the ground, the
## landing is soft and costs nothing (user 2026-10-29 after the play test).
func _caught_landing(cause: String) -> void:
	var player = app.player
	var before := _vitals().health
	var energy := _vitals().rift_energy
	var flared := false
	var winged := false
	var look := player.get_node_or_null(GlideLightning.NODE_NAME) as GlideLightning
	for tick in range(_count(DOWN_S)):
		await physics_frame
		if player.flight.catching and player.flight.flaring() and _shows(PlayerFlight.LAND_CLIP): flared = true
		if look!=null and player.flight.catching and look.phase in [GlideLightning.Phase.OPENING,GlideLightning.Phase.HOLDING] and look.shape()==look.wings: winged = true
		if player.grounded(): break
	await _ticks(_count(SETTLE_S))
	check(flared,"%s: the wings' flare shows as the fall is caught" % cause)
	check(winged,"%s: the wings' lightning opens to catch the fall (Codex 2026-10-29)" % cause)
	check(not player.flight.catching and absf(before-_vitals().health)<HEALTH_TOLERANCE,"%s: the caught fall lands without fall damage (lost %.2f)" % [cause,before-_vitals().health])
	check(_vitals().rift_energy>=energy-ENERGY_TOLERANCE,"%s: catching the fall costs nothing" % cause)

## Under ground the wings do not open: the press is refused.
func _check_underground() -> void:
	_unlock(true,false)
	_rest()
	await _place(OPEN)
	var player = app.player
	player.flight.underground = func() -> bool: return true
	var opened: int = player.flight.opened
	_refusals.clear()
	await _take_off()
	check(player.flight.opened==opened and _refusals.size()==1 and _refusals[0]==PlayerFlight.UNDERGROUND,"under ground the wings do not open (%s)" % [_refusals])
	player.flight.underground = Callable()
	await _until_grounded(_count(DOWN_S))

## Unlocked beside the glide: the held key from the tower glides with the
## umbrella; let go and pressed anew, the wings open and the glide ends.
func _check_glide_kept() -> void:
	_unlock(true,true)
	_rest()
	var player = app.player
	var face := LedgeStage.tower_face()
	await _place(Vector3(face.x-0.6,LedgeStage.tower_height(),face.z))
	var glides: int = player.glide.opened
	var flights: int = player.flight.opened
	_press(Vector3.RIGHT)
	await _ticks(_count(0.05))
	await _press_jump()
	await _until_below(LedgeStage.tower_height()-2.0,_count(DOWN_S))
	await _ticks(_count(0.3))
	check(player.glide.active and player.glide.opened==glides+1 and player.flight.opened==flights,"the held key from the tower glides with the umbrella")
	Input.action_release("jump")
	await _ticks(2)
	await _press_jump()
	await _ticks(1)
	check(player.flight.active and player.flight.opened==flights+1 and not player.glide.active,"pressed anew, the wings open and the glide ends")
	_release_all()
	await _until_grounded(_count(DOWN_S))
	_rest()

## A glide taken over by the flight between two frames (a release and a press
## inside one tick): the lightning opens the wings with their own sounds.
func _check_glide_into_flight() -> void:
	_unlock(true,true)
	_rest()
	var player = app.player
	var face := LedgeStage.tower_face()
	await _place(Vector3(face.x-0.6,LedgeStage.tower_height(),face.z))
	_press(Vector3.RIGHT)
	await _ticks(_count(0.05))
	await _press_jump()
	await _until_below(LedgeStage.tower_height()-2.0,_count(DOWN_S))
	await _ticks(_count(0.3))
	var look := player.get_node_or_null(GlideLightning.NODE_NAME) as GlideLightning
	check(player.glide.active and look!=null and not look._flown,"gliding, the lightning is the glide's")
	await physics_frame
	check(player.flight.press() and player.flight.active and not player.glide.active,"a press inside the tick opens the wings over the glide")
	for frame in range(LOOK_FRAMES): await process_frame
	check(look!=null and look._flown and look.shape()==look.wings,"the lightning switched to the wings and their sounds (Codex 2026-10-29)")
	_release_all()
	await _until_grounded(_count(DOWN_S))
	_rest()
	# Without a sound director (tests, tools) the wings still open and hold.
	app.audio.remove_from_group(AudioDirector.GROUP)
	await _place(OPEN)
	await _take_off()
	Input.action_press("jump")
	await _press_jump()
	var held := false
	for frame in range(LOOK_HOLD_FRAMES):
		await process_frame
		if look.phase==GlideLightning.Phase.HOLDING and look._flown: held = true
	check(held,"without a sound director the wings' lightning opens and holds (Codex 2026-10-29)")
	app.audio.add_to_group(AudioDirector.GROUP)
	_release_all()
	await _until_grounded(_count(DOWN_S))
	_rest()

## Landed from a flight, a jump or a tool action takes the body at once: the
## touch-down's poses end (Codex 2026-10-29).
func _check_land_then_act() -> void:
	_unlock(true,false)
	_rest()
	await _place(OPEN)
	await _take_off()
	var player = app.player
	for tick in range(_count(DOWN_S)):
		await physics_frame
		if player.grounded(): break
	await _ticks(1)
	check(player.flight.landing>=0.0,"the flight's landing shows on the ground")
	_release_all()
	await _press_jump()
	await _ticks(1)
	check(player.flight.landing<0.0 and player.jump_active and not _shows(PlayerFlight.LAND_CLIP),"a jump right after the landing takes the body (%s)" % player.visual.animation)
	await _until_grounded(_count(DOWN_S))
	await _take_off()
	for tick in range(_count(DOWN_S)):
		await physics_frame
		if player.grounded(): break
	await _ticks(1)
	await physics_frame
	player.action_locked = true
	await _ticks(1)
	check(player.flight.landing<0.0,"a tool action right after the landing ends it")
	player.action_locked = false
	await _until_grounded(_count(DOWN_S))

# --- helpers --------------------------------------------------------------------

func _unlock(flight: bool, glide: bool) -> void:
	var open := MovementUnlocks.new()
	open.flight = flight
	open.glide = glide
	app.player.unlocks = open

func _vitals() -> PlayerVitalsState:
	return app.session.world.player_vitals(app.session.actor_id)

## Full health and energy again.
func _rest() -> void:
	var vitals := _vitals()
	vitals.health = vitals.health_max
	vitals.rift_energy = vitals.rift_energy_max

## Energy without end (counted all the same), and the authority's again.
func _free_energy() -> void:
	app.player.rift_spender = func(cost: float) -> bool:
		_spent += cost
		return true
	app.player.rift_reader = func() -> float: return PlayerVitalsState.DEFAULT_MAX

func _real_energy() -> void:
	app.player.rift_spender = func(cost: float) -> bool:
		var granted: bool = _spender.call(cost)
		if granted: _spent += cost
		return granted
	app.player.rift_reader = _reader

## A jump, then the press that opens the wings once the jump no longer rises.
func _take_off() -> void:
	await _press_jump()
	for tick in range(_count(DOWN_S)):
		await physics_frame
		if not app.player.grounded() and not app.player.jump_windup and app.player.velocity.y<=0.0: break
	await _press_jump()
	await _ticks(1)

## Opens the wings and beats up to `height` over the ground, the key held.
func _climb_to(height: float) -> void:
	await _take_off()
	Input.action_press("jump")
	for beat in range(CLIMB_BEATS):
		if app.player.global_position.y>=height: break
		await _press_jump()
		await _ticks(_count(BEAT_EVERY_S))

func _until_grounded(most: int) -> void:
	await _ticks(2)
	for tick in range(most):
		await physics_frame
		# A jump's crouch stands on the ground too: wait for its landing.
		if app.player.grounded() and not app.player.jump_active: break
	_release_all()
	await _ticks(_count(SETTLE_S))

func _until_below(height: float, most: int) -> void:
	for tick in range(most):
		await physics_frame
		if app.player.global_position.y<height: return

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
	if screen.y>0.0: Input.action_press("move_down",screen.y)
	if screen.x<0.0: Input.action_press("move_left",-screen.x)
	if screen.y<0.0: Input.action_press("move_up",-screen.y)

## A jump press as an event, right after a physics tick (at 30 Hz a press
## pushed between two ticks is lost), and the key held as a real key is (a
## pushed event alone does not hold it).
func _press_jump() -> void:
	await physics_frame
	_push_jump()

## The jump press and the held key, now.
func _push_jump() -> void:
	var event := InputEventAction.new()
	event.action = "jump"
	event.pressed = true
	root.push_input(event)
	Input.action_press("jump")

## The pad's left trigger pulled.
func _trigger_left() -> InputEventJoypadMotion:
	var motion := InputEventJoypadMotion.new()
	motion.axis = JOY_AXIS_TRIGGER_LEFT
	motion.axis_value = 1.0
	return motion

## Whether the figure shows `state` (a clip without its facing).
func _shows(state: String) -> bool:
	return app.player.visual.animation==state+"_"+app.player.facing

func _release_all() -> void:
	for action: String in HELD_ACTIONS:
		if InputMap.has_action(action): Input.action_release(action)
