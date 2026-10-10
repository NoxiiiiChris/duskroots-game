class_name PlayerAirPoses
extends RefCounted
## The airborne poses of the player's figure, moved out of player.gd
## (2026-09-30, file size): the jump clip driven by its phases and the
## vertical speed, the ledge-fall hold and landings, and the step hop. The
## Player owns the state (jump_*, fall_*, step_* and their phases,
## PlayerPhases); these only pick frames and end the landings.

const AssetCatalog := preload("res://scripts/assets/asset_loader.gd")

## The owning player (player.gd has no class_name, so it stays untyped).
var player
var _character := ""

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
