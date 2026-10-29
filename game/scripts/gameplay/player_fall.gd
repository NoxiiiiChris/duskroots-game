class_name PlayerFall
extends RefCounted
## Follows the player's body through the air and reports its fall when it
## comes down (the player's `fell` signal): the height from the highest
## point of its time in the air to the landing. What that costs is the
## vitals authority's to decide (FallDamage, DuskrootSession). A figure
## that is dying, arriving or shown in the lab does not fall; a body that
## was set down somewhere else starts afresh (forget).
## It also runs the ledge fall's phases (`update`, moved out of player.gd
## 2026-10-10, player simulation plan P6): it reads whether the body is
## grounded, its vertical speed and height and the jump and step phases,
## and writes fall_phase, fall_heavy and the fall's timers, which the body
## still owns. In the tick it runs after the body has moved and stepped and
## before the jump's landing is read.

const AssetCatalog := preload("res://scripts/assets/asset_loader.gd")

## The owning player (player.gd has no class_name, so it stays untyped).
var player
# The highest the feet have been since the body left the ground (NAN on it).
var _top := NAN

func _init(owner: CharacterBody3D) -> void:
	player = owner

## The body was moved by something other than its own motion (a respawn, a
## ladder, a bed, the streaming guard, a passage): its time in the air does
## not count, nor its stand over a gap (PlayerStep), a rescue hop it was in
## (PlayerUnstuck), its swim (PlayerSwim: the next tick reads the water
## anew), a climb (PlayerLedge), a glide (PlayerGlide) or a flight (PlayerFlight).
func forget() -> void:
	_top = NAN
	player.bridged = false
	player.support_y = NAN
	if player.unstuck!=null: player.unstuck.reset()
	if player.swim!=null: player.swim.leave()
	if player.ledge!=null: player.ledge.reset()
	if player.glide!=null: player.glide.stop()
	if player.flight!=null: player.flight.stop()

## The fall counts from the body's height now (a glide brakes it: PlayerGlide).
func hold_top() -> void:
	_top = player.position.y
	player.fall_start_y = player.position.y

## Ends the ledge fall's and the step hop's phases (moved out of player.gd,
## movement package II): the body stands as if it had never left the ground.
func reset_state() -> void:
	player.step_phase = PlayerPhases.Step.NONE
	player.fall_phase = PlayerPhases.Fall.NONE
	player.fall_heavy = false
	player.fall_airborne = 0.0
	player.fall_elapsed = 0.0
	player.fall_land_elapsed = 0.0

## Called every physics frame after the body has moved.
func watch() -> void:
	if player.fate.active():
		_top = NAN
	elif not player.grounded():
		_top = player.position.y if is_nan(_top) else maxf(_top,player.position.y)
	elif not is_nan(_top):
		var height: float = _top-player.position.y
		_top = NAN
		if height>0.0: player.fell.emit(height)

# Walking off an edge: after a short airborne delay the fall clip takes over;
# the landing strength follows the drop height. Jumps never enter this path.
func update(delta: float) -> void:
	if player.jump_active or player.jump_landing or player.step_hop_active or player.ledge.active() or player.glide.active or player.flight.active or not player.has_directional_clip("fall"):
		if player.fall_active or player.fall_landing: reset_state()
		return
	var phases := AssetCatalog.clip_phases("characters",player.CHARACTER_ID,"fall")
	if phases.is_empty():
		return
	if not player.grounded():
		if player.fall_airborne==0.0:
			player.fall_start_y = player.position.y
		player.fall_airborne += delta
		if not player.fall_active and player.velocity.y<0.0 and player.fall_airborne>=float(phases.get("start_delay",0.12)):
			player.fall_phase = PlayerPhases.Fall.FALLING
			player.fall_elapsed = 0.0
		return
	if player.fall_active:
		var height: float = player.fall_start_y-player.position.y
		player.fall_phase = PlayerPhases.Fall.NONE
		if height>=float(phases.get("min_height",0.7)):
			player.fall_phase = PlayerPhases.Fall.LANDING
			player.fall_heavy = height>=float(phases.get("heavy_height",2.0))
			player.fall_land_elapsed = 0.0
	player.fall_airborne = 0.0
