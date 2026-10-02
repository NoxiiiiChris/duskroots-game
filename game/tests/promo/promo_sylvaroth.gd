extends RefCounted
## Clip 06 "Sylvaroth" (tests/capture_promo_clip.gd -- sylvaroth shot=<camera>):
## the Warden of Roots introduced in one organic performance on the Ancients'
## test stage (user 2026-10-02), steered through the AncientActor script API
## only. Only the Ancient is in the picture: the Rifthollow is invisible and
## stands aside (user 2026-10-01). The performance is the same in every run
## (fixed frame rate, scripted), so each run records it with another camera
## and Remotion cuts between them. events.json carries the beats, his sound
## cues ("cue:<id>") and his blows ("blow:<clip>") for the mix and the effects.

const ANCIENT := "sylvaroth"
## Per camera: ortho height (m; 28.8 / 11.52 / 7.2 show his texels at exactly
## 2x / 5x / 8x), how far ahead of his feet the frame looks (screen metres
## toward the camera: room for what his blows do to the ground) and how far up
## his body (m). The vista shows the trees round his glade; the edit crops it
## by 1.5 for the 3x wide shot.
const CAMERAS := {
	"vista":{"zoom":28.8,"ahead":2.0,"lift":2.0},
	"hero":{"zoom":11.52,"ahead":0.5,"lift":2.8},
	"chest":{"zoom":7.2,"ahead":0.0,"lift":4.1},
}
## The light falls from dusk into night while he rises: minutes of the day
## over this many recorded frames.
const MINUTE_FROM := 1000
const MINUTE_TO := 1210
const LIGHT_FRAMES := 2000
## The invisible Rifthollow stands beside the Ancient's spot (screen metres:
## right, down), dropped from PLAYER_LIFT_M onto the ground.
const PLAYER_ASIDE := Vector2(9.0,-3.0)
const PLAYER_LIFT_M := 1.0
## The glade before anything happens (frames), then his heart under the soil.
const DARK_FRAMES := 120
const PULSES := 9
const PULSE_S := 1.2
## Awakening: from this pose on his glow flares and eases back (share per frame).
const AWAKEN_CLIP := "resonance_awaken"
const AWAKEN_FLARE_POSE := 5
const GLOW_FLARE := 2.2
const GLOW_EASE := 0.04
## Breathing loops (the narrator's room): after the awakening (name card,
## tags), after the walk and before he is calmed.
const INTRO_LOOPS := 4
const PAUSE_LOOPS := 3
const STILL_LOOPS := 1
## His walk toward the camera (m) and the frames a walk may take at most.
const WALK_M := 5.5
const WALK_LIMIT_FRAMES := 1200
## His wrath, in this order, with a breath in the stance between two clips.
const WRATH := ["roar","swipe_combo","root_spikes","thorn_volley","attack_primordial"]
const BETWEEN_FRAMES := 60
## Calmed: frames resting in the bow before he sinks back.
const REST_FRAMES := 60
## The empty glade afterwards, his heart beating on under the soil.
const AFTER_PULSES := 6
const AFTER_PULSE_S := 1.6
const AFTER_FRAMES := 600

var cap
var app: Node
var actor: AncientActor
var _flared := false

func _init(capture: Object) -> void:
	cap = capture
	app = capture.app

func run() -> bool:
	if not CAMERAS.has(cap.shot):
		push_error("Unknown sylvaroth camera '%s' (one of %s)" % [cap.shot,CAMERAS.keys()])
		return false
	var camera: Dictionary = CAMERAS[cap.shot]
	AncientStage.steady(app)
	actor = AncientActor.spawn(app,ANCIENT,AncientStage.spot(app),"south",true)
	if actor==null:
		push_error("No runtime export for "+ANCIENT)
		return false
	app.player.visible = false
	app.player.position = actor.global_position+CardinalFacing.screen_to_world(PLAYER_ASIDE)+Vector3.UP*PLAYER_LIFT_M
	app.zoom_target = float(camera.zoom)
	app.camera.size = app.zoom_target
	app.session.world.state.minute = MINUTE_FROM
	var aim := CardinalFacing.screen_to_world(Vector2(0,float(camera.ahead)))+Vector3.UP*float(camera.lift)
	cap.frame_track = func() -> Vector3: return actor.global_position+aim
	actor.cue.connect(func(id: String, semantic: String, _at: Vector3) -> void: cap.mark("cue:"+(id if id!="" else semantic)))
	actor.struck.connect(func(_blow: Dictionary, _report: Dictionary) -> void: cap.mark("blow:"+actor.clip))
	for i in range(cap.SETTLE_FRAMES): await cap.step()
	cap.recording = true
	cap.mark("dark")
	await _hold(DARK_FRAMES)
	cap.mark("pulses")
	actor.pulse_crystal(PULSES,PULSE_S)
	await _hold(roundi(PULSES*PULSE_S*cap.FPS))
	await _play("emerge")
	await _play(AWAKEN_CLIP)
	await _breathe("idle",INTRO_LOOPS)
	cap.mark("walk")
	var arrived := [false]
	actor.arrived.connect(func() -> void: arrived[0] = true,CONNECT_ONE_SHOT)
	actor.walk_to(actor.global_position+CardinalFacing.screen_to_world(Vector2(0,WALK_M)))
	for i in range(WALK_LIMIT_FRAMES):
		if arrived[0]: break
		await _step()
	await _breathe("pause",PAUSE_LOOPS)
	for clip: String in WRATH:
		await _play(clip)
		actor.play(str(actor.runtime.rest_clip))
		await _hold(BETWEEN_FRAMES)
	await _breathe("still",STILL_LOOPS)
	await _play("calm")
	await _hold(REST_FRAMES)
	await _play("submerge")
	cap.mark("gone")
	actor.shown = false
	actor.pulse_crystal(AFTER_PULSES,AFTER_PULSE_S)
	await _hold(AFTER_FRAMES)
	cap.recording = false
	print("Sylvaroth camera %s: %d frames, ortho %.2f m" % [cap.shot,cap.frame,app.camera.size])
	return true

## One recorded frame: the light falls toward night, a glow flare eases back.
func _step() -> void:
	app.session.world.state.minute = roundi(lerpf(MINUTE_FROM,MINUTE_TO,minf(1.0,float(cap.frame)/LIGHT_FRAMES)))
	if actor.clip==AWAKEN_CLIP and actor.pose>=AWAKEN_FLARE_POSE and not _flared:
		_flared = true
		actor.glow = GLOW_FLARE
	actor.glow = lerpf(actor.glow,AncientActor.DEFAULT_GLOW,GLOW_EASE)
	await cap.step()

func _hold(frames: int) -> void:
	for i in range(frames): await _step()

## A one-shot clip from its first pose to its last, marked by its name.
func _play(clip: String) -> void:
	cap.mark(clip)
	actor.play(clip)
	while not actor.is_done(): await _step()

## Whole loops of his breathing, marked by `beat`.
func _breathe(beat: String, loops: int) -> void:
	var idle := str(actor.runtime.idle_clip)
	cap.mark(beat)
	actor.play(idle)
	await _hold(roundi(actor.clip_seconds(idle)*cap.FPS)*loops)
