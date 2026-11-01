class_name PlayerAirPoses
extends RefCounted
## The airborne poses of the player's figure, moved out of player.gd
## (2026-09-30, file size): the jump clip driven by its phases and the
## vertical speed, the ledge-fall hold and landings, the step hop, the ledge
## pull-up and the glide (movement package II, 2026-10-24), the rift
## wings' flight (movement package III, 2026-10-29). The
## Player owns the state (jump_*, fall_*, step_* and their phases,
## PlayerPhases); these only pick frames and end the landings.

const AssetCatalog := preload("res://scripts/assets/asset_loader.gd")
## The sound each phase of a ledge climb starts with (user 2026-10-25; the
## hang has none).
const LEDGE_SOUNDS := {"grab":&"sfx_ply_ledge_grab","pull":&"sfx_ply_ledge_pull","mantle":&"sfx_ply_ledge_knee"}
## The flight's sounds at the figure (user 2026-10-29): each paid beat, the
## wings folding into the dive, the touch-down.
const BEAT_SOUND := &"sfx_ply_wings_beat"
const FOLD_SOUND := &"sfx_ply_wings_fold"
const LAND_SOUND := &"sfx_ply_wings_land"

## The owning player (player.gd has no class_name, so it stays untyped).
var player
var _character := ""
# The climb's phase whose sound has played.
var _ledge_phase := ""
# The glide's rift lightning, hung under the player at its first glide.
var _glide_look: GlideLightning
# The flight's beats sounded and whether its fold has.
var _beats_heard := 0
var _fold_heard := false

func _init(owner: CharacterBody3D, character: String) -> void:
	player = owner
	_character = character

# Frame inside a timed span: [frame, finished].
func timed_frame(clip: String, span: Array, elapsed: float) -> Array:
	var remaining := elapsed
	var index := int(span[0])
	while index<int(span[1]) and remaining>=player.clip_frame_seconds(clip,index):
		remaining -= player.clip_frame_seconds(clip,index)
		index += 1
	return [index,index==int(span[1]) and remaining>=player.clip_frame_seconds(clip,index)]

func jump(delta: float) -> void:
	var clip: String = player.jump_state+"_"+player.facing
	if player.visual.animation!=clip:
		player.visual.animation = clip
	player.visual.speed_scale = 1.0
	player.visual.pause()
	var phases: Dictionary = player.jump.phases()
	if player.jump_windup:
		player.visual.set_frame_and_progress(int(timed_frame(clip,phases.ground,player.jump_windup_elapsed)[0]),0.0)
		return
	if player.jump_landing:
		player.jump_landing_elapsed += delta
		var landing := timed_frame(clip,phases.landing,player.jump_landing_elapsed)
		player.visual.set_frame_and_progress(int(landing[0]),0.0)
		# Moving on: only the impact frame shows, then locomotion takes over.
		if landing[1] or (player.move_input and player.jump_landing_elapsed>=player.clip_frame_seconds(clip,int(phases.landing[0]))):
			player.jump_phase = PlayerPhases.Jump.NONE
		return
	player.jump_pose_elapsed += delta
	var takeoff := timed_frame(clip,phases.takeoff,player.jump_pose_elapsed)
	var index := int(takeoff[0])
	# Airborne timing can stretch without ever displaying a grounded pose.
	if takeoff[1]:
		if phases.has("apex") and absf(player.velocity.y)<=float(phases.get("apex_speed",0.0)):
			index = int(phases.apex)
		else:
			index = int(phases.rise_hold) if player.velocity.y>0.0 else int(phases.fall_hold)
	player.visual.set_frame_and_progress(index,0.0)

## The ledge pull-up (PlayerLedge): its clip's frame by the running phase
## and the time into it. The figure goes with the body, which starts and
## stops softly in each phase (user 2026-10-29 after the play test: a figure
## kept where the body began each pose jumped after it, up to 0.64 m).
func ledge() -> void:
	var climb: PlayerLedge = player.ledge
	var clip: String = climb.clip+"_"+player.facing
	if not player.visual.sprite_frames.has_animation(clip): return
	if climb.phase_name()!=_ledge_phase:
		_ledge_phase = climb.phase_name()
		var audio := AudioDirector.of(player)
		if audio!=null and LEDGE_SOUNDS.has(_ledge_phase): audio.play(LEDGE_SOUNDS[_ledge_phase])
	var span: Array = AssetCatalog.clip_phases("characters",_character,climb.clip).get(climb.phase_name(),[])
	if span.is_empty(): return
	if player.visual.animation!=clip:
		player.visual.animation = clip
	player.visual.speed_scale = 1.0
	player.visual.pause()
	var frame := int(timed_frame(clip,span,climb.elapsed)[0])
	player.visual.set_frame_and_progress(frame,0.0)

## No climb: the next climb's sounds start anew.
func end_ledge() -> void:
	_ledge_phase = ""

## The glide (PlayerGlide): its opening by the time glided, then its loop;
## its look's lightning (GlideLightning) follows the glide by itself.
func glide() -> void:
	_spread(player.glide,1.0)

## The flight (PlayerFlight; its clips: user pose approval 2026-10-29): folded,
## the dive (the wings laid in, then the held dive); spread, a beat's four
## poses from its start, else the wings' opening, the landing's flare once the
## ground is FLARE_HEIGHT under the sinking body, else the hold's loop. The
## look's lightning follows by itself.
func flight() -> void:
	var flyer: PlayerFlight = player.flight
	if not is_instance_valid(_glide_look): _glide_look = GlideLightning.attach(player)
	if flyer.beats!=_beats_heard:
		_beats_heard = flyer.beats
		_sound(BEAT_SOUND)
	if flyer.folded!=_fold_heard:
		_fold_heard = flyer.folded
		if flyer.folded: _sound(FOLD_SOUND)
	if flyer.folded:
		_timed(PlayerFlight.DIVE_CLIP,flyer.folded_for())
		return
	if flyer.since_beat<_length(PlayerFlight.BEAT_CLIP):
		_timed(PlayerFlight.BEAT_CLIP,flyer.since_beat)
		return
	if _opening(flyer): return
	var phases: Dictionary = AssetCatalog.clip_phases("characters",_character,PlayerFlight.LAND_CLIP)
	if flyer.height<float(phases.get("flare_height_m",0.0)) and player.velocity.y<=0.0:
		flare()
		return
	_loop(flyer.clip(),1.0)

## The landing's flare (near the ground; a caught fall braking).
func flare() -> void:
	_pose(PlayerFlight.LAND_CLIP,int(AssetCatalog.clip_phases("characters",_character,PlayerFlight.LAND_CLIP).get("flare",0)))

## The flight's landing after the ground ended it (PlayerFlight.landing): the
## touch-down's poses; moving on, only the first shows, then locomotion takes
## over; anything that takes the body (a jump, a strike, a cast, a tool
## action, a stagger, a seat, water, a glide) ends it at once (Codex
## 2026-10-29). False once it is over.
func flight_land(delta: float) -> bool:
	var flyer: PlayerFlight = player.flight
	if player.jump_active or player.jump_landing or player.strike.active or player.cast.active or player.action_locked \
			or player.status.staggered or player.sitting or player.swim.active or player.glide.active:
		flyer.landing = -1.0
		return false
	var clip: String = PlayerFlight.LAND_CLIP+"_"+player.facing
	var span: Array = AssetCatalog.clip_phases("characters",_character,PlayerFlight.LAND_CLIP).get("touch",[])
	if span.is_empty() or not player.visual.sprite_frames.has_animation(clip):
		flyer.landing = -1.0
		return false
	if flyer.landing==0.0:
		_fold_heard = false
		_sound(LAND_SOUND)
	flyer.landing += delta
	var shown := timed_frame(clip,span,flyer.landing)
	if shown[1] or (player.move_input and flyer.landing>=player.clip_frame_seconds(clip,int(span[0]))):
		flyer.landing = -1.0
		return false
	_pose(PlayerFlight.LAND_CLIP,int(shown[0]))
	return true

## An air part's spread look (`part`: PlayerGlide or PlayerFlight, with
## clip(), opening() and elapsed): its opening by the time since it opened,
## then its loop at `speed`; the look's lightning follows by itself.
func _spread(part, speed: float) -> void:
	if not is_instance_valid(_glide_look): _glide_look = GlideLightning.attach(player)
	if _opening(part): return
	_loop(part.clip(),speed)

## The part's opening by the time since it opened; false once it is over.
func _opening(part) -> bool:
	var opening: String = part.opening()+"_"+player.facing
	if not player.visual.sprite_frames.has_animation(opening): return false
	var count: int = player.visual.sprite_frames.get_frame_count(opening)
	var shown := timed_frame(opening,[0,count-1],part.elapsed)
	if shown[1]: return false
	_pose(part.opening(),int(shown[0]))
	return true

## A looping clip played on (`state` without the facing).
func _loop(state: String, speed: float) -> void:
	var held: String = state+"_"+player.facing
	if not player.visual.sprite_frames.has_animation(held): return
	player.visual.speed_scale = speed
	if player.visual.animation!=held or not player.visual.is_playing():
		player.visual.play(held)

## A clip's frame by the time into it, its last held after its end.
func _timed(state: String, elapsed: float) -> void:
	var clip: String = state+"_"+player.facing
	if not player.visual.sprite_frames.has_animation(clip): return
	var count: int = player.visual.sprite_frames.get_frame_count(clip)
	_pose(state,int(timed_frame(clip,[0,count-1],elapsed)[0]))

## One frame of a clip shown and held (`state` without the facing).
func _pose(state: String, frame: int) -> void:
	var clip: String = state+"_"+player.facing
	if not player.visual.sprite_frames.has_animation(clip): return
	if player.visual.animation!=clip:
		player.visual.animation = clip
	player.visual.speed_scale = 1.0
	player.visual.pause()
	player.visual.set_frame_and_progress(frame,0.0)

## A sound at the figure.
func _sound(id: StringName) -> void:
	var audio := AudioDirector.of(player)
	if audio!=null: audio.play(id,player.global_position)

## A clip's whole length (s; 0 without it).
func _length(state: String) -> float:
	var clip: String = state+"_"+player.facing
	if not player.visual.sprite_frames.has_animation(clip): return 0.0
	var seconds := 0.0
	for index in range(player.visual.sprite_frames.get_frame_count(clip)): seconds += player.clip_frame_seconds(clip,index)
	return seconds

func fall(delta: float) -> void:
	var clip: String = "fall_"+player.facing
	if player.visual.animation!=clip:
		player.visual.animation = clip
	player.visual.speed_scale = 1.0
	player.visual.pause()
	var phases := AssetCatalog.clip_phases("characters",_character,"fall")
	if player.fall_landing:
		player.fall_land_elapsed += delta
		var span: Array = phases.land_heavy if player.fall_heavy else phases.land_light
		var landing := timed_frame(clip,span,player.fall_land_elapsed)
		player.visual.set_frame_and_progress(int(landing[0]),0.0)
		if landing[1] or (player.move_input and player.fall_land_elapsed>=player.clip_frame_seconds(clip,int(span[0]))):
			player.fall_phase = PlayerPhases.Fall.NONE
		return
	player.fall_elapsed += delta
	var enter := int(phases.enter)
	player.visual.set_frame_and_progress(enter if player.fall_elapsed<player.clip_frame_seconds(clip,enter) else int(phases.hold),0.0)

# Step hop: launch while rising fast, the air pose near the top, a short settle on landing.
func step(delta: float) -> void:
	var clip: String = "jump_"+player.facing
	if player.visual.animation!=clip:
		player.visual.animation = clip
	player.visual.speed_scale = 1.0
	player.visual.pause()
	var hop: Dictionary = AssetCatalog.clip_phases("characters",_character,"jump").get("step",{})
	if player.step_land_active:
		player.step_land_elapsed += delta
		var land := int(hop.get("land",0))
		player.visual.set_frame_and_progress(land,0.0)
		if player.step_land_elapsed>=player.clip_frame_seconds(clip,land):
			player.step_phase = PlayerPhases.Step.NONE
		return
	player.visual.set_frame_and_progress(int(hop.get("up",0)) if player.step_hop_elapsed<player.clip_frame_seconds(clip,int(hop.get("up",0))) else int(hop.get("air",0)),0.0)
