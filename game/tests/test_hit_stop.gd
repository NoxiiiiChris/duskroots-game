extends SceneTree
## Strong hits hold the world a beat (spells improvement plan, package 5; user
## 2026-10-24: the full Rissentladung, Erdstoß, Bruchwelle's strike and the
## Rissschild's parry, 100 ms), headless:
##   * the four spells name a hit stop of a beat, the others none;
##   * alone the world nearly stops (UltTempo) for the stop's real time and
##     runs at its pace again; a blow that hit nobody stops nothing, nor does
##     a spell naming none; a strike's stop comes with its return stroke, not
##     before;
##   * in co-op the time scale never changes: the picture holds instead
##     (PictureHold), never longer than MAX_HOLD_S, a longer hold in force
##     stays, and it lets go by itself; while an earlier hold stands, a
##     strike's stroke and its stop wait for it (Codex 2026-10-24);
##   * while the picture holds, particles, effect clips, burning marks,
##     lightning and the spells' effects stand still, and go on after it.

## A beat of the world (s): the stop's length (user 2026-10-24).
const BEAT_S := 0.1
## Real time past a hold of a beat (ms), for its end.
const PAST_BEAT_MS := 130
## A frame (s).
const FRAME := 0.05
## A port nothing listens on: the co-op peer only connects (never a host, so
## nothing listens here).
const CLOSED_PORT := 1
## Where a test strike comes from, and the most frames its return stroke may
## take to show.
const SKY := Vector3(0.0,6.0,0.0)
const STROKE_FRAMES := 20

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	_check_specs()
	var tool := RiftTool.new()
	root.add_child(tool)
	tool.set_process_input(false)
	var magic := RiftToolMagic.new()
	magic.tool = tool
	var stage := Node3D.new()
	root.add_child(stage)
	_check_solo(magic,stage)
	await _check_coop(magic,stage)
	_check_hold()
	await _check_presenters()
	stage.free()
	tool.free()
	Engine.time_scale = 1.0
	print("HIT STOP TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

func _check_specs() -> void:
	for id: String in ["discharge","earth_thrust","break_wave","rift_shield"]:
		check(is_equal_approx(SpellBook.spec(id).value("hit_stop_s"),BEAT_S),"%s holds the world a beat on a strong hit" % id)
	for id: String in ["element_bolt","ember_breath"]:
		check(SpellBook.spec(id).value("hit_stop_s")==0.0,"%s holds nothing" % id)

## Runs `strike` on until its return stroke shows (STROKE_FRAMES at most).
func _strike_out(strike: SpellLightning) -> void:
	for frame in range(STROKE_FRAMES):
		if strike._struck: return
		strike._process(FRAME)

## The tempo of the tree and every request it has gone (each check alone).
func _calm() -> UltTempo:
	var tempo := UltTempo.of(root)
	tempo.release_all()
	return tempo

func _check_solo(magic: RiftToolMagic, stage: Node3D) -> void:
	var thrust := SpellKinds.of(SpellBook.spec("earth_thrust"))
	var tempo := _calm()
	check(UltTempo.solo(magic.tool),"a game without a network peer plays alone")
	thrust.hit_stop(magic,{"hit":[],"player":false})
	check(is_equal_approx(Engine.time_scale,1.0),"a blow that hit nobody stops nothing")
	thrust.hit_stop(magic,{"hit":[magic.tool],"player":false})
	check(is_equal_approx(Engine.time_scale,UltTempo.HIT_STOP_SCALE),"alone a strong hit nearly stops the world")
	check(not PictureHold.held(magic.tool),"and holds no picture beside it")
	OS.delay_msec(PAST_BEAT_MS)
	tempo._apply()
	check(is_equal_approx(Engine.time_scale,1.0),"it runs at its pace again after the stop's real time")
	SpellKinds.of(SpellBook.spec("element_bolt")).hit_stop(magic,{"hit":[magic.tool],"player":false})
	check(is_equal_approx(Engine.time_scale,1.0),"a spell naming no stop holds nothing")
	var strike := SpellLightning.strike(stage,SKY,Vector3.ZERO,"star")
	SpellKinds.of(SpellBook.spec("discharge")).hit_stop(magic,{"hit":[magic.tool],"player":false},strike.struck)
	check(is_equal_approx(Engine.time_scale,1.0),"a strike's stop waits for its return stroke")
	_strike_out(strike)
	check(strike._struck and is_equal_approx(Engine.time_scale,UltTempo.HIT_STOP_SCALE),"and comes with it")
	tempo.release_all()
	SpellKinds.of(SpellBook.spec("rift_shield")).hold_hit(magic)
	check(is_equal_approx(Engine.time_scale,UltTempo.HIT_STOP_SCALE),"a parry holds the world whoever was hit")
	tempo.release_all()

func _check_coop(magic: RiftToolMagic, stage: Node3D) -> void:
	var peer := WebSocketMultiplayerPeer.new()
	check(peer.create_client("ws://127.0.0.1:%d" % CLOSED_PORT)==OK,"a co-op peer connects")
	root.multiplayer.multiplayer_peer = peer
	var tempo := _calm()
	check(not UltTempo.solo(magic.tool),"with a network peer the game is not alone")
	SpellKinds.of(SpellBook.spec("break_wave")).hit_stop(magic,{"hit":[magic.tool],"player":false})
	check(is_equal_approx(Engine.time_scale,1.0) and tempo._requests.is_empty(),"in co-op the world never slows")
	check(PictureHold.held(magic.tool),"the picture holds instead")
	OS.delay_msec(PAST_BEAT_MS)
	check(not PictureHold.held(magic.tool),"and lets go by itself after the stop's real time")
	await process_frame
	check(is_equal_approx(Engine.time_scale,1.0),"the world ran at its pace all along")
	# A stop waiting for a strike's stroke keeps to the picture: while an
	# earlier hold stands, the stroke and its stop wait (Codex 2026-10-24).
	var hold := PictureHold.of(magic.tool)
	hold.hold(BEAT_S)
	var earlier := hold._until_ms
	var strike := SpellLightning.strike(stage,SKY,Vector3.ZERO,"star")
	SpellKinds.of(SpellBook.spec("discharge")).hit_stop(magic,{"hit":[magic.tool],"player":false},strike.struck)
	for frame in range(STROKE_FRAMES): strike._process(FRAME)
	check(not strike._struck and hold._until_ms==earlier,"while an earlier hold stands, a strike's stroke and its stop wait")
	hold._until_ms = 0
	_strike_out(strike)
	check(strike._struck and PictureHold.held(magic.tool) and is_equal_approx(Engine.time_scale,1.0),
		"the stop holds the picture as the stroke shows")
	hold._until_ms = 0
	root.multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	peer.close()

func _check_hold() -> void:
	var loose := Node.new()
	check(PictureHold.of(loose)==null and not PictureHold.held(loose),"outside a tree nothing holds")
	loose.free()
	var hold := PictureHold.of(root)
	check(hold!=null and PictureHold.of(root)==hold,"one hold per tree")
	hold.hold(PictureHold.MAX_HOLD_S*10.0)
	check(hold.holding() and hold._until_ms-Time.get_ticks_msec()<=int(PictureHold.MAX_HOLD_S*1000.0),"a hold never lasts longer than its cap")
	hold.hold(BEAT_S)
	check(hold._until_ms-Time.get_ticks_msec()>int(BEAT_S*1000.0),"a longer hold in force stays")
	hold._until_ms = 0
	check(not hold.holding() and not PictureHold.held(root),"a hold that ended holds nothing")

## Every presenter holds its picture while the hold lasts and goes on after.
func _check_presenters() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var hold := PictureHold.of(stage)
	# Particles.
	var particles := PixelParticles.new()
	stage.add_child(particles)
	particles.emit("chunks",Vector3(0.0,2.0,0.0),[Color.WHITE])
	var spot := particles._position[0]
	var life := particles._life[0]
	hold.hold(BEAT_S)
	particles._process(FRAME)
	check(particles.active>0 and particles._position[0]==spot and particles._life[0]==life,"held, particles stand still and keep their life")
	hold._until_ms = 0
	particles._process(FRAME)
	check(particles._position[0]!=spot and particles._life[0]<life,"after the hold they move on")
	# Effect clips and burning marks.
	var sprites := SpellSprites.of(stage,null)
	var sprite := sprites._make()
	var light := OmniLight3D.new()
	stage.add_child(light)
	sprites._burns.append({"light":light,"left":FRAME})
	hold.hold(BEAT_S)
	sprites._process(FRAME*2.0)
	check(sprite.process_mode==Node.PROCESS_MODE_DISABLED and sprites._burns.size()==1,"held, the clips stand on their frames and a mark burns on")
	hold._until_ms = 0
	sprites._process(FRAME*2.0)
	check(sprite.process_mode==Node.PROCESS_MODE_INHERIT and sprites._burns.is_empty(),"after the hold the clips play on and the mark goes out")
	# Lightning.
	var strike := SpellLightning.strike(stage,Vector3(0.0,6.0,0.0),Vector3.ZERO,"star")
	var left := strike._left
	hold.hold(BEAT_S)
	strike._process(FRAME)
	check(strike._left==left,"held, a strike stands")
	hold._until_ms = 0
	strike._process(FRAME)
	check(strike._left<left,"after the hold it runs out")
	# The spells' own effects (Bruchwelle's wave).
	var fx := SpellFx.new()
	fx.world = stage
	fx.break_wave(Vector3.ZERO,3.0,"flame")
	var age := float(fx._waves[0].age)
	hold.hold(BEAT_S)
	fx.tick(FRAME)
	check(float(fx._waves[0].age)==age,"held, a wave stands")
	hold._until_ms = 0
	fx.tick(FRAME)
	check(float(fx._waves[0].age)>age,"after the hold it opens on")
	fx.clear()
	stage.queue_free()
	await process_frame
