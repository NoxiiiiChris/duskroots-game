extends RefCounted
## Promo clip "moosling" (tests/capture_promo_clip.gd): meet the Moosling. The
## starter Moosling notices the calm player, grows curious and comes close,
## trusts after a while, is tamed through the real interact path, follows a
## few steps, then the light turns to dusk (the clip's quiet mystery ending).
## Beats: arrive, curious, close, trusted, tame, tamed, walk, rest, dusk; the
## Moosling's head is tracked on screen for the edit's close-ups.

## Moosling: where the player waits (m screen right, m screen up of the
## Moosling), how far the frame leans from the Moosling toward the player,
## the slack on "close", beats in frames, the walk and the dusk.
## The player comes from screen right (a little below), so the curious
## Moosling faces the camera side while it looks at the player, unhidden.
const MOOSLING_STAND := Vector2(6.0,-3.5)
const MOOSLING_APPROACH := ["move_left"]
const MOOSLING_APPROACH_FRAMES := 90
const MOOSLING_FACING := "west"
## Height (m) of the Moosling's head for its screen track in events.json.
const MOOSLING_HEAD := 0.45
const MOOSLING_FRAME_PLAYER := 0.3
const MOOSLING_CLOSE_SLACK := 0.3
const MOOSLING_MAX_FRAMES := 60*40
const MOOSLING_TRUST_BEAT := 30
const MOOSLING_HAPPY_HOLD := 60
## The tamed walk goes toward the camera and right, so the companion trails
## visibly up-left of the player.
const MOOSLING_WALK_ACTIONS := ["move_down","move_right"]
const MOOSLING_WALK_FRAMES := 80
const MOOSLING_REST_FRAMES := 90
const MOOSLING_DUSK_MINUTE := 1150
const MOOSLING_DUSK_FRAMES := 200
const MOOSLING_END_FRAMES := 120


## The capture (tests/capture_promo_clip.gd): frames, beats, camera and helpers.
var cap
var app: Node

func _init(capture: Object) -> void:
	cap = capture
	app = capture.app

func run() -> bool:
	var moosling: Moosling = null
	for candidate: Moosling in app.mobs.mooslings.values():
		if moosling==null or candidate.global_position.distance_to(app.player.global_position)<moosling.global_position.distance_to(app.player.global_position):
			moosling = candidate
	if moosling==null:
		push_error("No wild Moosling near the spawn")
		return false
	cap.keep_mob = moosling
	cap.sweep()
	var up := Vector3(-1,0,-1).normalized()
	var right := Vector3(1,0,-1).normalized()
	await cap.go(moosling.global_position+right*MOOSLING_STAND.x+up*MOOSLING_STAND.y)
	await cap.land()
	cap.frame_track = func() -> Vector3: return moosling.global_position.lerp(app.player.global_position,MOOSLING_FRAME_PLAYER)
	cap.track_node = moosling
	cap.track_lift = MOOSLING_HEAD
	for i in range(cap.SETTLE_FRAMES): await cap.step()
	cap.recording = true
	# The player walks in from screen up-right and stops; then the Moosling notices.
	cap.mark("arrive")
	await cap.walk(MOOSLING_APPROACH,MOOSLING_APPROACH_FRAMES)
	app.player.facing = MOOSLING_FACING
	var marks := {}
	var started: int = cap.frame
	while cap.frame-started<MOOSLING_MAX_FRAMES:
		await cap.step()
		if not marks.has("curious") and moosling.state==Moosling.State.CURIOUS: marks.curious = cap.mark("curious")
		if not marks.has("close") and moosling.global_position.distance_to(app.player.global_position)<=Moosling.COMFORT_DISTANCE+MOOSLING_CLOSE_SLACK:
			marks.close = cap.mark("close")
		if moosling.can_be_tamed():
			cap.mark("trusted")
			break
	if not moosling.can_be_tamed():
		push_error("The Moosling did not come to trust the player in time")
		return false
	for i in range(MOOSLING_TRUST_BEAT): await cap.step()
	cap.mark("tame")
	if not app.mobs.interact():
		push_error("Taming failed")
		return false
	while moosling.tame_playing: await cap.step()
	cap.mark("tamed")
	for i in range(MOOSLING_HAPPY_HOLD): await cap.step()
	# A few calm steps (the player's own input path); the companion follows.
	cap.mark("walk")
	await cap.walk(MOOSLING_WALK_ACTIONS,MOOSLING_WALK_FRAMES)
	cap.mark("rest")
	for i in range(MOOSLING_REST_FRAMES): await cap.step()
	# The light turns to dusk for the mystery ending.
	cap.mark("dusk")
	var day := int(cap.CLIPS.moosling.minute)
	for i in range(MOOSLING_DUSK_FRAMES):
		app.session.world.state.minute = int(lerpf(day,MOOSLING_DUSK_MINUTE,ease(float(i+1)/MOOSLING_DUSK_FRAMES,-1.8)))
		await cap.step()
	for i in range(MOOSLING_END_FRAMES): await cap.step()
	cap.recording = false
	return true
