class_name PlayerCast
extends RefCounted
## The body's part of casting (spells v1, Documentation/plan/spells.md §3,
## §4, §7.1), built like PlayerStrike: stepped cast clips whose "contact"
## frame releases the spell (the release callable, called with the hand) and
## whose "cancel" frame hands the body back. A phase that roots holds the body
## through `action_locked` like the strike (the body's physics runs on:
## gravity, pushes); it never stops the body's tick.
##
## Two archetypes (spells.md §4):
##   one-shot (flick, slam): one clip, contact and cancel;
##   charge: in (once) -> hold (a loop while held; walking slowly it is the
##     planned gait "cast_hold_walk" of PlayerStride, whose stop plays before
##     the release) -> release (contact, cancel). While it charges the figure
##     turns in steps toward the aim (`aim`, user 2026-10-16) and keeps that
##     facing whatever way it walks.
##
## Fail closed: `ready_for` names what is missing before anything is paid
## (Codex 2026-10-16: the slash pays first and fires at once without a clip;
## a spell does neither).

## The clip states per archetype; a flick alternates hands.
const FLICK := "cast_flick_"
const SLAM := "cast_slam"
const CHARGE_IN := "cast_charge_in"
const CHARGE_HOLD := "cast_charge_hold"
const CHARGE_RELEASE := "cast_charge_release"
## The planned gait of the hold walk (PlayerStride role).
const HOLD_WALK := "cast_hold_walk"
const FIRST_HAND := "right"
const ONE_SHOT: Array[String] = ["flick","slam"]
## Where a charged cast stands.
enum Phase {NONE, ONCE, IN, HOLD, STOPPING, RELEASE}
## Why a cast cannot start (RiftToolMagic shows it).
const NOT_NOW := "busy"
const NO_CLIP := "art"
const COMING := "coming"
## Where the spell leaves the body while no hand anchor is known: above the
## feet (m, the slash's height) and ahead of them toward the cast (m).
const HAND_M := 0.55
const HAND_AHEAD_M := 0.35
## The hand anchors of the cast clips (the export's hands.json, registry key
## "hand_anchors"; docs/pipeline/README.md): per clip, direction and runtime
## frame each hand's pixel [x, y, depth toward the camera, seen]. Read once;
## a file that is missing or of another schema leaves the fallback above.
const HANDS_KEY := "hand_anchors"
const HANDS_SCHEMA := 1
## How far in front of the body's depth plane what a seen hand holds is
## drawn (m; held_point).
const HELD_FRONT_M := 0.05
static var _hands: Dictionary = {}
static var _hands_read := false

const AssetCatalog := preload("res://scripts/assets/asset_loader.gd")

## The owning player (player.gd has no class_name, so it stays untyped).
var player
var _character := ""
var active := false
var phase := Phase.NONE
var spec: SpellSpec
var hand := ""
var direction := ""
var next_hand := FIRST_HAND
var heading := Vector3.ZERO
var _state := ""
var _elapsed := 0.0
var _release := Callable()
var _contact_at := 0.0
var _cancel_at := 0.0
## The contact callback may take one last facing sample in this same frame.
var _contacting: bool = false

func _init(owner: CharacterBody3D, character: String) -> void:
	player = owner
	_character = character

## The running cast clip's animation name (the hold loop while held).
func clip() -> String:
	return _state+"_"+direction

## "" when a cast of `cast_spec` toward `world_direction` can start now, else
## why not (NOT_NOW, NO_CLIP, COMING). Nothing is changed.
func ready_for(cast_spec: SpellSpec, world_direction: Vector3) -> String:
	if cast_spec==null or not (cast_spec.cast in ONE_SHOT or cast_spec.cast=="charge"): return COMING
	if not player.controls_enabled or not player.is_on_floor() or player.jump_active or player.jump_landing \
			or player.fall_active or player.fall_landing or player.step_hop_active or player.step_land_active \
			or player.sitting or player.scripted or player.status.staggered or player.strike.active:
		return NOT_NOW
	if player.action_locked and not (active and not locked()): return NOT_NOW
	if active and phase in [Phase.IN,Phase.HOLD,Phase.STOPPING]: return NOT_NOW
	if not world_direction.is_finite() or Vector2(world_direction.x,world_direction.z).length_squared()<=0.0001: return NOT_NOW
	var facing: String = player.facing_for_world_direction(world_direction)
	if cast_spec.cast=="charge": return "" if _chargeable(cast_spec,facing) else NO_CLIP
	return "" if _playable(_state_for(cast_spec),facing) else NO_CLIP

## Starts the cast; false (and nothing changed) when `ready_for` refuses.
## A one-shot's `release` is called with the hand at its contact frame; a
## charge takes its release at `let_go`.
func begin(cast_spec: SpellSpec, world_direction: Vector3, release: Callable = Callable()) -> bool:
	if not ready_for(cast_spec,world_direction).is_empty(): return false
	finish()
	spec = cast_spec
	heading = Vector3(world_direction.x,0.0,world_direction.z).normalized()
	direction = player.facing_for_world_direction(world_direction)
	player.facing = direction
	active = true
	player.clips.interrupt()
	if cast_spec.cast=="charge":
		hand = ""
		phase = Phase.IN
		player.action_locked = cast_spec.move_in("hold")==SpellSpec.ROOT
		_play(CHARGE_IN)
		return true
	# The flick's clip is the hand's the spell leaves from (the user's play
	# test 2026-10-23: the other hand's clip played, the spell left from the
	# hand held back); the next flick takes the other hand.
	hand = next_hand if cast_spec.cast=="flick" else ""
	var state := _state_for(cast_spec)
	if cast_spec.cast=="flick": next_hand = "left" if next_hand=="right" else "right"
	phase = Phase.ONCE
	_start_timed(state,release)
	return true

## The held charge is let go: the release plays (after the hold walk's stop
## when it walks) and `release` is called with the hand at its contact frame.
func let_go(release: Callable) -> void:
	if not active or not phase in [Phase.IN,Phase.HOLD,Phase.STOPPING]: return
	_release = release
	if player.stride!=null and player.stride.state()==HOLD_WALK:
		phase = Phase.STOPPING
		return
	_begin_release()

## The figure turns toward `world_direction` until contact (in steps, with
## the facing's hysteresis); the cast's heading follows, its time stays.
func aim(world_direction: Vector3) -> void:
	if not active: return
	if phase in [Phase.ONCE,Phase.RELEASE]:
		if not _contacting and (not _release.is_valid() or _elapsed>=_contact_at): return
	elif not phase in [Phase.IN,Phase.HOLD,Phase.STOPPING]: return
	if not world_direction.is_finite() or Vector2(world_direction.x,world_direction.z).length_squared()<=0.0001: return
	heading = Vector3(world_direction.x,0.0,world_direction.z).normalized()
	var facing: String = player.facing_for_world_direction(world_direction)
	if facing==direction: return
	var shown := clip()
	direction = facing
	player.facing = facing
	# Standing, the pose shown turns at once; walking, the stride turns it.
	if player.visual.animation==shown:
		var frame: int = player.visual.frame
		var progress: float = player.visual.frame_progress
		player.visual.play(clip())
		player.visual.set_frame_and_progress(mini(frame,player.visual.sprite_frames.get_frame_count(clip())-1),progress)

## Before the "cancel" frame the cast holds the body (when it roots).
func locked() -> bool:
	return active and phase in [Phase.ONCE,Phase.RELEASE] and _elapsed<_cancel_at

## Whether the figure keeps the cast's facing (held input does not turn it).
func holds_facing() -> bool:
	return active and phase in [Phase.IN,Phase.HOLD,Phase.STOPPING]

## Share of its speed the body keeps (spells.md §3: slow while it charges).
## Walking slowly it goes exactly the hold walk's planned pace, so the feet
## stay planted (user 2026-10-17: the spell follows the gait); the spell's
## slow_scale stands in where the export plans no hold walk.
func speed_scale() -> float:
	if active and phase in [Phase.IN,Phase.HOLD] and spec.move_in("hold")==SpellSpec.SLOW: return _hold_pace_share()
	if active and phase==Phase.STOPPING: return 0.0
	return 1.0

## One physics tick (Player._read_held_input, beside the strike).
func update(delta: float, move_input: bool) -> void:
	if not active: return
	# A jump, a fall, a stagger or a scripted state takes the body in any
	# phase: a release cut short releases nothing.
	if player.jump_active or player.fall_active or player.status.staggered or player.sitting or player.scripted:
		finish()
		return
	if phase in [Phase.IN,Phase.HOLD,Phase.STOPPING]: return
	# A one-shot or a release: the sprite taken by anything else ends it.
	if player.visual.animation!=clip():
		finish()
		return
	_elapsed += delta
	if _release.is_valid() and _elapsed>=_contact_at:
		# The sprite shows the contact frame as the spell leaves the hand: this
		# tick runs before the sprite steps on in the frame, which read the
		# hand still held back.
		var contact := int(_phases(_state).get("contact",0))
		if player.visual.frame<contact: player.visual.set_frame_and_progress(contact,0.0)
		var release := _release
		_release = Callable()
		_contacting = true
		release.call(hand)
		_contacting = false
	if not locked():
		player.action_locked = false
		if move_input: finish()

## What the figure shows while it charges (Player._show): the hold loop
## standing, the hold walk walking (`moved` this step at `pace`), the walk's
## stop before a release.
func show(delta: float, moved: Vector3, pace: float, moving: bool) -> void:
	match phase:
		Phase.IN:
			# The in clip plays out (clip_finished); a step's hop that took
			# the sprite meanwhile hands it back to the hold.
			if player.visual.animation!=CHARGE_IN+"_"+direction:
				phase = Phase.HOLD
				_hold_loop()
		Phase.HOLD:
			var walking: bool = player.stride!=null and player.stride.walk(delta,_along_facing(moved),HOLD_WALK if moving else "",direction,pace)
			if not walking: _hold_loop()
		Phase.STOPPING:
			var still_walking: bool = player.stride!=null and player.stride.walk(delta,_along_facing(moved),"",direction,pace)
			if not still_walking: _begin_release()

## The sprite finished a clip that does not loop (Player._on_animation_finished).
func clip_finished(animation: String) -> void:
	if not active: return
	if phase==Phase.IN and animation==CHARGE_IN+"_"+direction:
		phase = Phase.HOLD
		_hold_loop()
	elif phase in [Phase.ONCE,Phase.RELEASE] and animation==clip():
		finish()

## How far a one-shot cast has wound up to its contact frame (0..1; whole
## without a contact time, and for any other phase): read-only, for what
## shows meanwhile (spells improvement plan, package 4a).
func windup_share() -> float:
	if not active or phase!=Phase.ONCE or _contact_at<=0.0: return 1.0
	return clampf(_elapsed/_contact_at,0.0,1.0)

## The world point the spell leaves the body from: the casting hand of the
## frame shown (both hands' middle for a two-handed cast), placed on the
## billboard as the camera sees it; without anchors or a camera a point
## above the feet toward the cast.
func hand_point() -> Vector3:
	var fallback: Vector3 = player.global_position+Vector3.UP*HAND_M+heading*HAND_AHEAD_M
	var pixel := hand_pixel()
	var camera: Camera3D = player.get_viewport().get_camera_3d() if player.is_inside_tree() else null
	if pixel.is_empty() or camera==null or player.visual==null: return fallback
	return on_billboard(hands(),player.visual,camera,pixel)

## The anchor `pixel` ([x, y, depth, ...] in `data`'s frames) as a world
## point on the billboard `sprite` as `camera` sees it (the glide's effects
## hang from the hands as well, GlideLightning).
static func on_billboard(data: Dictionary, sprite: SpriteBase3D, camera: Camera3D, pixel: Array) -> Vector3:
	var pivot: Vector2 = Vector2(float(data.pivot[0]),float(data.pivot[1]))
	var size: float = sprite.pixel_size
	var basis := camera.global_basis
	return sprite.global_position+basis.x*(float(pixel[0])-pivot.x)*size+basis.y*(pivot.y-float(pixel[1]))*size+basis.z*float(pixel[2])*size

## Where what the casting hand holds is drawn (a charge gathering at it): its
## point, moved along the view toward the camera to just in front of the
## body's depth plane (Player.SPRITE_DEPTH_RADIUS, dr_sprite_depth) while the
## hand is seen, the same spot on screen; the body would hide it otherwise
## (spells improvement plan, package 4a). A covered hand's stays behind it.
func held_point() -> Vector3:
	var at := hand_point()
	var pixel := hand_pixel()
	var camera: Camera3D = player.get_viewport().get_camera_3d() if player.is_inside_tree() else null
	if pixel.is_empty() or float(pixel[3])<=0.0 or camera==null: return at
	var back := camera.global_basis.z
	var level := Vector2(back.x,back.z).length()
	if level<=0.001: return at
	var ahead: float = (at-player.global_position).dot(Vector3(back.x,0.0,back.z)/level)
	var short: float = player.SPRITE_DEPTH_RADIUS+HELD_FRONT_M-ahead
	return at+back*(short/level) if short>0.0 else at

## The anchor [x, y, depth, seen] of the casting hand in the frame shown ([]
## when the clip shown has none; seen 1.0 or 0.0, for both hands only when
## both are seen): the clip and direction are read from the animation's name
## (`<clip>_<direction>`), so the hold walk's anchors count.
func hand_pixel() -> Array:
	if not active or player.visual==null: return []
	var both := frame_hands(hands(),str(player.visual.animation),int(player.visual.frame))
	if both.is_empty(): return []
	var picks: Array = [both.get(hand)] if not hand.is_empty() else [both.get("left"),both.get("right")]
	var sum := Vector3.ZERO
	var seen := 1.0
	for pick: Variant in picks:
		if not pick is Array or (pick as Array).size()<3: return []
		sum += Vector3(float(pick[0]),float(pick[1]),float(pick[2]))
		if (pick as Array).size()>3 and int(pick[3])==0: seen = 0.0
	sum /= float(picks.size())
	return [sum.x,sum.y,sum.z,seen]

## The hands.json of the character's export ({} when missing or invalid).
func hands() -> Dictionary:
	return character_hands(_character)

## The hands.json of `character`'s export, read once ({} when missing or
## invalid; the player's figure is the only one with hands).
static func character_hands(character: String) -> Dictionary:
	if not _hands_read:
		_hands_read = true
		_hands = parse_hands(str(AssetCatalog.entry("characters",character).get(HANDS_KEY,"")))
	return _hands

## Both hands' anchors {hand: [x, y, depth, seen]} in frame `frame` of the
## animation `animation` (`<clip>_<direction>`) of `data` ({} when that clip
## or frame has none).
static func frame_hands(data: Dictionary, animation: String, frame: int) -> Dictionary:
	if data.is_empty(): return {}
	var parts: PackedStringArray = animation.rsplit("_",true,1)
	if parts.size()!=2: return {}
	var by_direction: Variant = data.clips.get(parts[0])
	var frames: Variant = by_direction.get(parts[1],[]) if by_direction is Dictionary else []
	if not frames is Array or frame<0 or frame>=(frames as Array).size() or not frames[frame] is Dictionary: return {}
	return frames[frame]

## The anchors at `path`, checked: schema, pivot and a clip table ({} else).
static func parse_hands(path: String) -> Dictionary:
	if path.is_empty() or not FileAccess.file_exists(path): return {}
	var root: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not root is Dictionary or int(root.get("schema_version",0))!=HANDS_SCHEMA: return {}
	if not root.get("pivot") is Array or (root.pivot as Array).size()!=2 or not root.get("clips") is Dictionary: return {}
	return root

## Ends the cast; one cut short before its contact frame releases nothing.
func finish() -> void:
	if not active: return
	active = false
	phase = Phase.NONE
	player.action_locked = false
	hand = ""
	direction = ""
	_state = ""
	spec = null
	_release = Callable()

func reset() -> void:
	finish()
	next_hand = FIRST_HAND

## The body's way this step laid along the figure's facing: walking to a side
## or back while it faces the aim, the hold walk's poses still advance by the
## way made (user 2026-10-16: the same pose whatever way it walks).
func _along_facing(moved: Vector3) -> Vector3:
	var way := Vector2(moved.x,moved.z).length()
	return CardinalFacing.screen_to_world(OctantFacing.screen_vector(direction)).normalized()*way

func _hold_pace_share() -> float:
	var gaits: Variant = player.stride.runtime.get("gaits",{}) if player.stride!=null else {}
	var planned := float(gaits.get(HOLD_WALK,{}).get("speed_mps",0.0)) if gaits is Dictionary and gaits.get(HOLD_WALK) is Dictionary else 0.0
	var walk: float = player.walk_speed()
	return clampf(planned/walk,0.0,1.0) if planned>0.0 and walk>0.0 else spec.slow_scale

func _begin_release() -> void:
	phase = Phase.RELEASE
	_start_timed(CHARGE_RELEASE,_release)

## Plays the timed clip `state` (contact and cancel from its phases).
func _start_timed(state: String, release: Callable) -> void:
	_state = state
	player.action_locked = (spec.move_in("release") if spec!=null else SpellSpec.ROOT)==SpellSpec.ROOT
	_elapsed = 0.0
	_contact_at = player.phase_seconds(clip(),[0,int(_phases(state).contact)-1])
	_cancel_at = player.phase_seconds(clip(),[0,int(_phases(state).cancel)-1])
	_release = release
	if player.action_locked:
		player.velocity.x = 0.0
		player.velocity.z = 0.0
	if player.stride!=null: player.stride.rest()
	_play(state)

func _hold_loop() -> void:
	_state = CHARGE_HOLD
	if player.visual.animation!=clip() or not player.visual.is_playing(): _play(CHARGE_HOLD)

func _play(state: String) -> void:
	_state = state
	player.visual.speed_scale = 1.0
	player.visual.stop()
	player.visual.play(clip())
	player.visual.set_frame_and_progress(0,0)

func _state_for(cast_spec: SpellSpec) -> String:
	return FLICK+next_hand if cast_spec.cast=="flick" else SLAM

## The clip of `state` toward `facing` exists, plays once and names its phases.
func _playable(state: String, facing: String) -> bool:
	var frames: SpriteFrames = player.visual.sprite_frames if player.visual!=null else null
	var animation := state+"_"+facing
	return frames!=null and frames.has_animation(animation) and not frames.get_animation_loop(animation) \
		and _phases(state).has("contact") and _phases(state).has("cancel")

## A charge can play toward `facing`: its in clip and hold loop, its timed
## release, and the hold walk's planned gait where it walks slowly.
func _chargeable(cast_spec: SpellSpec, facing: String) -> bool:
	var frames: SpriteFrames = player.visual.sprite_frames if player.visual!=null else null
	if frames==null or not frames.has_animation(CHARGE_IN+"_"+facing) or not frames.has_animation(CHARGE_HOLD+"_"+facing): return false
	if not frames.get_animation_loop(CHARGE_HOLD+"_"+facing) or not _playable(CHARGE_RELEASE,facing): return false
	if cast_spec.move_in("hold")==SpellSpec.SLOW:
		return player.stride!=null and player.stride.walks_planned() and player.stride.runtime.gaits.has(HOLD_WALK)
	return true

func _phases(state: String) -> Dictionary:
	return AssetCatalog.clip_phases("characters",_character,state)
