extends SceneTree
## The player's trajectory (player simulation plan, P1), headless in the real
## app on a fixed stage (MotionStage): scripted input, one row per physics
## tick, compared with the golden record in tests/fixtures.
##   * held input (movement, sprint) is pressed on the global Input;
##   * jump and sit arrive as events through the viewport, where the app's
##     _unhandled_input handles them;
##   * a strike is started on the body directly (the stage has no rift tool).
## After the record, the written invariants of the body's condition (plan,
## P5) are driven on the same stage, unrecorded: what a strike holds and
## what ends it, a hurt during a landing, a reset during a jump.
## The record proves that the body repeats itself on this stage. It does
## not prove equality with live play, and the stage has no base (bed, seat,
## ladder), no tool, no mobs and no streamed terrain.
##
## Run with `--fixed-fps 60 ... -- --physics-60`: one physics tick and one
## frame per iteration at the record's rate, so the sprite's clips advance
## in step with the body.
## `-- --record[=<absolute path>]` writes the record instead of comparing.
## A new golden record is written only after the user accepted the changed
## movement in a play test (user 2026-10-10); date and reason go into the
## commit and into RELEASED below.

## Loaded while the test runs and let go before it ends: a script that
## names the app or the stage keeps their assets until the engine exits.
const STAGE_APP := "res://tests/fixtures/motion_stage_app.gd"
const STAGE := "res://tests/fixtures/motion_stage.gd"
const ASSET_CATALOG := "res://scripts/assets/asset_loader.gd"
const FIXTURE := "res://tests/fixtures/player_motion_golden.json"
## Who released the golden record and why (kept in the fixture's head).
const RELEASED := "2026-10-10: first record of the unchanged code (player simulation plan, P1); head rewritten the same day for Rifthollow runtime v5 (user release; every row and transition unchanged); 2026-10-13: the flag showcase_active left the head with the animation lab (user: removed completely; every row and transition unchanged); 2026-10-17: head rewritten for Rifthollow runtime v6 (spells v1 cast clips and hold walk; user release; every row and transition unchanged); 2026-10-25: head rewritten for Rifthollow runtime v7 (pull-up and glide clips, movement package II; user release; every row and transition unchanged); 2026-10-29: head rewritten for Rifthollow runtime v8 (the pull-ups at the 100 ms beat after the play test; user release; every row and transition unchanged); 2026-10-29: head rewritten for the flight clips added to Rifthollow runtime v8 (fly_beat, fly_hold, fly_dive, fly_land, movement package III; user release; every row and transition unchanged)"
const TICK_RATE := 60
const FIXED_FPS_FLAG := "--fixed-fps"
const RECORD_FLAG := "--record"
## Frames measured before the app starts, and how far one may be off (s).
const PROBE_FRAMES := 5
const FRAME_TOLERANCE := 0.000001
## Rows are stored to this step and compared within these tolerances.
const STORE_STEP := 0.00001
const POSITION_TOLERANCE := 0.0005
const VELOCITY_TOLERANCE := 0.005
## The clip layer's idle variants are random: a fixed seed for the run.
const CLIP_SEED := 20261010
const WAIT_FRAMES := 4000
const WAIT_MSEC := 90000
const QUIET_FRAMES := 30
const QUIET_MSEC := 600
## The invariant checks: ticks to settle, the longest a phase may take, and
## what counts as standing and as walking (m/s).
const SETTLE_TICKS := 10
const PHASE_TICKS := 120
const STILL_SPEED := 0.01
const MOVING_SPEED := 1.0
## How high (m) the jump is when the reset comes.
const RESET_HEIGHT := 0.3
const HELD_ACTIONS: Array[String] = ["move_left","move_right","move_up","move_down","sprint"]
## The keys of the eight directions.
const DIRECTION_KEYS := {
	"north":["move_up"],"north_east":["move_up","move_right"],"east":["move_right"],
	"south_east":["move_down","move_right"],"south":["move_down"],"south_west":["move_down","move_left"],
	"west":["move_left"],"north_west":["move_up","move_left"]}
## The body's condition, one bit each in a row's mask (in this order).
const FLAGS: Array[String] = ["on_floor","wedged","move_input","jump_active","jump_windup","jump_landing",
	"fall_active","fall_landing","fall_heavy","step_hop_active","step_land_active","sitting",
	"action_locked","strike_active","scripted"]

var checks := 0
var failures := 0
var app: Node
var _stage: GDScript
var _frames := 0
var _ticks := 0
var _odd_frames := 0
var _combined := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

## Every frame of a `--fixed-fps` run lasts exactly one physics tick.
func _process(delta: float) -> bool:
	if absf(delta-1.0/TICK_RATE)>FRAME_TOLERANCE: _odd_frames += 1
	return false

func run() -> void:
	# The golden record is the movement at 60 ticks a second: it is compared
	# with the developer switch back to that rate (`-- --physics-60`,
	# PhysicsRate) until the user releases a record at 30 Hz after a play
	# test (user 2026-10-27: global 30 Hz physics).
	if PhysicsRate.old: Engine.physics_ticks_per_second = PhysicsRate.OLD_TICKS
	# The engine does not hand its own switches on: the frames are measured.
	for frame in range(PROBE_FRAMES): await process_frame
	check(_odd_frames==0 and Engine.physics_ticks_per_second==TICK_RATE,
		"the run needs `%s %d` (one tick per frame)" % [FIXED_FPS_FLAG,TICK_RATE])
	if failures==0:
		await _start()
		if failures==0:
			var record := await _play()
			check(_frames==_ticks and _odd_frames==0,"one frame per physics tick (%d frames, %d ticks, %d odd frames)" % [_frames,_ticks,_odd_frames])
			check(_combined==0,"no tick shows sitting with a jump, a fall or a hop, or a strike with a jump (%d do)" % _combined)
			await _invariants()
			var target := _record_target()
			if target.is_empty(): _compare(record)
			elif failures==0: _write(target,record)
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

func _end() -> void:
	_release_all()
	if app!=null:
		for player: Node in app.find_children("*","AudioStreamPlayer",true,false)+app.find_children("*","AudioStreamPlayer3D",true,false):
			player.call("stop")
		app.queue_free()
	app = null
	_stage = null
	# The audio server lets go of a stopped stream in its own real time,
	# which a fixed-step run outpaces.
	var quiet_from := Time.get_ticks_msec()
	var frame := 0
	while frame<QUIET_FRAMES or Time.get_ticks_msec()-quiet_from<QUIET_MSEC:
		frame += 1
		await process_frame
	print("PLAYER MOTION TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

# --- the sequences --------------------------------------------------------------

## One sequence: where the body starts, how many ticks it runs and its steps
## [tick, operation, argument]: "press"/"release" (actions), "event" (an
## action pressed as an event) or "strike" (along the stage's AHEAD).
func _sequence(sequence_name: String, start: Vector3, ticks: int, steps: Array) -> Dictionary:
	return {"name":sequence_name,"start":start,"ticks":ticks,"steps":steps}

func _sequences() -> Array[Dictionary]:
	var right: Array = ["move_right"]
	var left: Array = ["move_left"]
	var sprint_right: Array = ["move_right","sprint"]
	var list: Array[Dictionary] = []
	for direction: String in DIRECTION_KEYS:
		list.append(_sequence("walk_"+direction,_stage.FIELD,85,[[10,"press",DIRECTION_KEYS[direction]],[60,"release",DIRECTION_KEYS[direction]]]))
	list.append(_sequence("sprint_and_stop",_stage.FIELD,140,[[10,"press",sprint_right],[100,"release",sprint_right]]))
	list.append(_sequence("sprint_reversal",_stage.FIELD,160,[[10,"press",sprint_right],[70,"release",right],[70,"press",left],[130,"release",["move_left","sprint"]]]))
	list.append(_sequence("walk_into_sprint",_stage.FIELD,150,[[10,"press",right],[50,"press",["sprint"]],[100,"release",["sprint"]],[125,"release",right]]))
	list.append(_sequence("jump_standing",_stage.FIELD,100,[[10,"event","jump"]]))
	list.append(_sequence("jump_walking",_stage.FIELD,160,[[10,"press",right],[50,"event","jump"],[130,"release",right]]))
	list.append(_sequence("jump_released_in_air",_stage.FIELD,130,[[10,"press",right],[40,"event","jump"],[50,"release",right]]))
	list.append(_sequence("sprint_jump",_stage.FIELD,190,[[10,"press",sprint_right],[70,"event","jump"],[160,"release",sprint_right]]))
	list.append(_sequence("jump_held_key",_stage.FIELD,170,[[10,"event","jump"],[60,"event","jump"],[62,"event","jump"],[90,"event","jump"]]))
	list.append(_sequence("ledge_light_fall",_stage.LEDGE_LOW_START,180,[[10,"press",right],[100,"release",right]]))
	list.append(_sequence("ledge_heavy_fall",_stage.LEDGE_HIGH_START,200,[[10,"press",right],[100,"release",right]]))
	list.append(_sequence("step_up",_stage.STEP_START,140,[[10,"press",right],[110,"release",right]]))
	list.append(_sequence("step_up_sprinting",_stage.STEP_START,120,[[10,"press",sprint_right],[90,"release",sprint_right]]))
	list.append(_sequence("wall",_stage.WALL_START,140,[[10,"press",right],[110,"release",right]]))
	list.append(_sequence("wall_jump_against",_stage.WALL_START,170,[[10,"press",right],[90,"event","jump"],[140,"release",right]]))
	list.append(_sequence("sit_and_stand",_stage.FIELD,200,[[10,"event","sit"],[130,"event","sit"]]))
	list.append(_sequence("sit_and_walk_off",_stage.FIELD,170,[[10,"event","sit"],[120,"press",right],[150,"release",right]]))
	list.append(_sequence("sit_refused_in_air",_stage.FIELD,110,[[10,"event","jump"],[30,"event","sit"]]))
	list.append(_sequence("strike_standing",_stage.FIELD,100,[[10,"strike",null]]))
	list.append(_sequence("strike_while_walking",_stage.FIELD,150,[[10,"press",right],[50,"strike",null],[120,"release",right]]))
	list.append(_sequence("strike_twice",_stage.FIELD,140,[[10,"strike",null],[40,"strike",null]]))
	return list

func _release_all() -> void:
	for action: String in HELD_ACTIONS:
		if InputMap.has_action(action): Input.action_release(action)

func _apply(step: Array) -> void:
	match str(step[1]):
		"press":
			for action: String in step[2]: Input.action_press(action)
		"release":
			for action: String in step[2]: Input.action_release(action)
		"event":
			var event := InputEventAction.new()
			event.action = str(step[2])
			event.pressed = true
			root.push_input(event)
		"strike":
			app.player.start_strike(_stage.AHEAD,Callable())

## Puts the body at a sequence's start as the app's own reset does.
func _place(start: Vector3) -> void:
	app.player.reset_local_animation_state()
	app.player.position = start
	app.player.velocity = Vector3.ZERO
	app.last_safe_position = start

# --- the written invariants -----------------------------------------------------

## Conditions that never hold together after a tick.
func _excluded(player: CharacterBody3D) -> bool:
	var in_phase: bool = player.jump_active or player.jump_landing or player.fall_active or player.fall_landing \
		or player.step_hop_active or player.step_land_active
	return (player.sitting and in_phase) or (player.strike.active and player.jump_active)

func _no_phase(player: CharacterBody3D) -> bool:
	return player.jump_phase==PlayerPhases.Jump.NONE and player.fall_phase==PlayerPhases.Fall.NONE and player.step_phase==PlayerPhases.Step.NONE

func _press_event(action: String) -> void:
	_apply([0,"event",action])

func _tick(count: int = 1) -> void:
	for tick in range(count): await physics_frame

func _speed() -> float:
	return Vector2(app.player.velocity.x,app.player.velocity.z).length()

func _invariants() -> void:
	var player = app.player
	# A strike holds the body until its cancel frame: no step, no jump.
	_release_all()
	_place(_stage.FIELD)
	await _tick(SETTLE_TICKS)
	check(player.start_strike(_stage.AHEAD,Callable()),"a strike starts on the ground")
	Input.action_press("move_right")
	await _tick(3)
	check(player.action_locked and player.strike.active and _speed()<STILL_SPEED,"the strike holds the body against the held key")
	_press_event("jump")
	await _tick()
	check(not player.jump_active and player.strike.active,"the strike holds a jump back before its cancel frame")
	for tick in range(PHASE_TICKS):
		if not player.action_locked: break
		await _tick()
	await _tick()
	check(not player.action_locked and not player.strike.active,"from the cancel frame the held movement ends the strike")
	await _tick(SETTLE_TICKS)
	check(_speed()>MOVING_SPEED,"and the body walks on (%.2f m/s)" % _speed())
	# After the cancel frame a jump takes the sprite and ends the strike.
	_release_all()
	_place(_stage.FIELD)
	await _tick(SETTLE_TICKS)
	player.start_strike(_stage.AHEAD,Callable())
	for tick in range(PHASE_TICKS):
		await _tick()
		if not player.action_locked: break
	check(player.strike.active and not player.action_locked,"standing, the strike plays on past its cancel frame")
	_press_event("jump")
	await _tick()
	check(player.jump_active and not player.strike.active,"a jump from there ends the strike")
	# A hurt during a landing changes no phase: the landing ends by itself.
	_place(_stage.FIELD)
	await _tick(SETTLE_TICKS)
	_press_event("jump")
	for tick in range(PHASE_TICKS):
		await _tick()
		if player.jump_landing: break
	check(player.jump_phase==PlayerPhases.Jump.LANDING,"the jump lands")
	player.show_hurt(_stage.FIELD)
	await _tick()
	check(player.jump_phase==PlayerPhases.Jump.LANDING and str(player.visual.animation).begins_with("jump"),"a hurt leaves the landing its pose")
	for tick in range(PHASE_TICKS):
		await _tick()
		if not player.jump_landing: break
	check(_no_phase(player),"the landing ends by itself")
	# A reset during a jump clears every phase; the body comes down as a fall.
	_place(_stage.FIELD)
	await _tick(SETTLE_TICKS)
	_press_event("jump")
	for tick in range(PHASE_TICKS):
		await _tick()
		if player.jump_phase==PlayerPhases.Jump.AIR and player.position.y>RESET_HEIGHT: break
	check(player.jump_phase==PlayerPhases.Jump.AIR and not player.is_on_floor(),"the body is in the air")
	player.reset_local_animation_state()
	check(_no_phase(player) and not player.action_locked and not player.sitting and player.velocity==Vector3.ZERO,"a reset in the air clears every phase and the velocity")
	for tick in range(PHASE_TICKS):
		await _tick()
		if player.is_on_floor(): break
	await _tick(PHASE_TICKS)
	check(player.is_on_floor() and _no_phase(player) and not player.jump_active,"the body comes down and stands, in no phase")

# --- recording ------------------------------------------------------------------

func _on_frame() -> void:
	_frames += 1

func _play() -> Dictionary:
	var player = app.player
	player.clips._rng.seed = CLIP_SEED
	player.clips._idle_due = player.clips._next_idle_due()
	var clips: Array[String] = []
	var sequences: Array = []
	var transitions: Array = []
	_release_all()
	await physics_frame
	process_frame.connect(_on_frame)
	for sequence: Dictionary in _sequences():
		_release_all()
		_place(sequence.start as Vector3)
		var rows: Array = []
		var last_mask := -1
		var last_facing := ""
		var last_clip := ""
		for tick in range(int(sequence.ticks)):
			for step: Array in sequence.steps:
				if int(step[0])==tick: _apply(step)
			# The tick runs, then its frame; the row is the body after both.
			await physics_frame
			_ticks += 1
			var mask := _mask(player)
			if _excluded(player): _combined += 1
			var facing := str(player.facing)
			var clip := str(player.visual.animation)
			if not clip in clips: clips.append(clip)
			rows.append([_stored(player.position.x),_stored(player.position.y),_stored(player.position.z),
				_stored(player.velocity.x),_stored(player.velocity.y),_stored(player.velocity.z),
				OctantFacing.DIRECTIONS.find(facing),mask,clips.find(clip)])
			if tick>0:
				for index in range(FLAGS.size()):
					var bit := 1<<index
					if (mask&bit)!=(last_mask&bit): transitions.append([str(sequence.name),tick,("+" if mask&bit else "-")+FLAGS[index]])
				if facing!=last_facing: transitions.append([str(sequence.name),tick,"facing "+facing])
				if clip!=last_clip: transitions.append([str(sequence.name),tick,"clip "+clip])
			last_mask = mask
			last_facing = facing
			last_clip = clip
		sequences.append({"name":str(sequence.name),"start":_vector(sequence.start as Vector3),"rows":rows})
	process_frame.disconnect(_on_frame)
	_release_all()
	return {"head":_head(player,clips),"sequences":sequences,"transitions":transitions}

func _flag(player: CharacterBody3D, flag: String) -> bool:
	match flag:
		"on_floor": return player.is_on_floor()
		"strike_active": return bool(player.strike.active)
	return bool(player.get(flag))

func _mask(player: CharacterBody3D) -> int:
	var mask := 0
	for index in range(FLAGS.size()):
		if _flag(player,FLAGS[index]): mask |= 1<<index
	return mask

static func _stored(value: float) -> float:
	var snapped := snappedf(value,STORE_STEP)
	return 0.0 if snapped==0.0 else snapped

static func _vector(value: Vector3) -> Array:
	return [_stored(value.x),_stored(value.y),_stored(value.z)]

## What the record depends on besides the code.
func _head(player: CharacterBody3D, clips: Array[String]) -> Dictionary:
	var entry: Dictionary = load(ASSET_CATALOG).entry("characters",str(player.CHARACTER_ID))
	var motion_path := str(entry.get("motion",""))
	var boxes: Array = []
	for box: Dictionary in _stage.boxes():
		boxes.append({"name":box.name,"centre":_vector(box.centre as Vector3),"size":_vector(box.size as Vector3)})
	var ticks := 0
	for sequence: Dictionary in _sequences(): ticks += int(sequence.ticks)
	return {
		"released":RELEASED,
		"tick_rate":TICK_RATE,
		"ticks":ticks,
		"spawn":_vector(_stage.FIELD),
		"row":["x","y","z","vx","vy","vz","facing","flags","clip"],
		"facings":OctantFacing.DIRECTIONS,
		"flags":FLAGS,
		"clips":clips,
		"tolerance":{"position":POSITION_TOLERANCE,"velocity":VELOCITY_TOLERANCE},
		"shapes":{"capsule_radius":float(player.BODY_RADIUS),"capsule_height":1.6,
			"floor":_vector(app.world_root.SURFACE_SIZE),"ahead":_vector(_stage.AHEAD),"boxes":boxes},
		"asset":{"character":str(player.CHARACTER_ID),"entry_sha256":JSON.stringify(entry,"",true).sha256_text(),
			"motion_sha256":FileAccess.get_sha256(motion_path) if FileAccess.file_exists(motion_path) else ""},
	}

# --- the golden record ----------------------------------------------------------

## Where `--record` writes ("" compares instead).
func _record_target() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument==RECORD_FLAG: return ProjectSettings.globalize_path(FIXTURE)
		if argument.begins_with(RECORD_FLAG+"="): return argument.trim_prefix(RECORD_FLAG+"=")
	return ""

## One row per line, so a changed tick shows as a changed line.
func _write(path: String, record: Dictionary) -> void:
	var lines := PackedStringArray()
	lines.append("{")
	lines.append("\"head\": "+JSON.stringify(record.head,"",true)+",")
	lines.append("\"sequences\": [")
	var sequences: Array = record.sequences
	for index in range(sequences.size()):
		var sequence: Dictionary = sequences[index]
		lines.append("{\"name\": %s, \"start\": %s, \"rows\": [" % [JSON.stringify(sequence.name),JSON.stringify(sequence.start)])
		var rows: Array = sequence.rows
		for row in range(rows.size()):
			lines.append(JSON.stringify(rows[row])+("," if row<rows.size()-1 else ""))
		lines.append("]}"+("," if index<sequences.size()-1 else ""))
	lines.append("],")
	lines.append("\"transitions\": [")
	var transitions: Array = record.transitions
	for index in range(transitions.size()):
		lines.append(JSON.stringify(transitions[index])+("," if index<transitions.size()-1 else ""))
	lines.append("]")
	lines.append("}")
	var file := FileAccess.open(path,FileAccess.WRITE)
	check(file!=null,"the record is written to "+path)
	if file==null: return
	file.store_string("\n".join(lines)+"\n")
	file.close()
	print("PLAYER MOTION RECORD: %d ticks in %d sequences, %d transitions -> %s" % [_ticks,sequences.size(),transitions.size(),path])

func _compare(record: Dictionary) -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE)) if FileAccess.file_exists(FIXTURE) else null
	check(parsed is Dictionary,"the golden record exists (%s)" % FIXTURE)
	if not parsed is Dictionary: return
	var golden: Dictionary = parsed
	# The record went through JSON once as well, so both sides hold the same types.
	var head: Dictionary = JSON.parse_string(JSON.stringify(record.head))
	var golden_head: Dictionary = golden.head
	for key: String in ["tick_rate","ticks","spawn","row","facings","flags","shapes","tolerance"]:
		check(head[key]==golden_head.get(key),"the record's %s is the golden one's" % key)
	check(head.asset==golden_head.get("asset"),"the figure's assets are those of the golden record (a new record needs the user's release)")
	var golden_clips: Array = golden_head.get("clips",[])
	var clips: Array = head.clips
	var golden_sequences: Array = golden.sequences
	var sequences: Array = record.sequences
	check(sequences.size()==golden_sequences.size(),"the same sequences (%d, golden %d)" % [sequences.size(),golden_sequences.size()])
	for index in range(mini(sequences.size(),golden_sequences.size())):
		var difference := _first_difference(sequences[index],golden_sequences[index],clips,golden_clips)
		check(difference.is_empty(),"%s: %s" % [str(sequences[index].name),difference])
	var transitions: Array = JSON.parse_string(JSON.stringify(record.transitions))
	var golden_transitions: Array = golden.transitions
	var first := ""
	for index in range(maxi(transitions.size(),golden_transitions.size())):
		var mine: Variant = transitions[index] if index<transitions.size() else null
		var theirs: Variant = golden_transitions[index] if index<golden_transitions.size() else null
		if mine!=theirs:
			first = "transition %d is %s, golden %s" % [index,str(mine),str(theirs)]
			break
	check(first.is_empty(),"the transitions are the golden ones (%s)" % first)

## "" when the sequence equals the golden one, else its first differing tick.
func _first_difference(sequence: Dictionary, golden: Dictionary, clips: Array, golden_clips: Array) -> String:
	if str(sequence.name)!=str(golden.name): return "the golden sequence here is "+str(golden.name)
	var rows: Array = sequence.rows
	var golden_rows: Array = golden.rows
	if rows.size()!=golden_rows.size(): return "%d ticks, golden %d" % [rows.size(),golden_rows.size()]
	for tick in range(rows.size()):
		var row: Array = rows[tick]
		var expected: Array = golden_rows[tick]
		for field in range(6):
			var tolerance := POSITION_TOLERANCE if field<3 else VELOCITY_TOLERANCE
			if absf(float(row[field])-float(expected[field]))>tolerance:
				return "tick %d: %s is %s, golden %s" % [tick,["x","y","z","vx","vy","vz"][field],str(row[field]),str(expected[field])]
		if int(row[6])!=int(expected[6]):
			return "tick %d: facing %s, golden %s" % [tick,OctantFacing.DIRECTIONS[int(row[6])],OctantFacing.DIRECTIONS[int(expected[6])]]
		if int(row[7])!=int(expected[7]):
			return "tick %d: condition %s, golden %s" % [tick,_flag_names(int(row[7])),_flag_names(int(expected[7]))]
		var clip := str(clips[int(row[8])])
		var golden_clip := str(golden_clips[int(expected[8])]) if int(expected[8])<golden_clips.size() else "?"
		if clip!=golden_clip: return "tick %d: clip %s, golden %s" % [tick,clip,golden_clip]
	return ""

func _flag_names(mask: int) -> String:
	var names := PackedStringArray()
	for index in range(FLAGS.size()):
		if mask&(1<<index): names.append(FLAGS[index])
	return "[%s]" % ",".join(names)
