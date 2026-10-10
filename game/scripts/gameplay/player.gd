extends CharacterBody3D

## A body event for the presentation (PlayerBodyFx: sounds and particles):
## "sit", "rise", "skid", "stretch", "shiver", "yawn", "dissolve", "assemble".
signal body_event(kind: StringName)
## The body came down after falling `height` m (PlayerFall).
signal fell(height: float)
const AssetCatalog := preload("res://scripts/assets/asset_loader.gd")
const CharacterLight := preload("res://scripts/presentation/character_light.gd")
## Sprite depth rule (A4): the default sprite look plus depth that never sinks
## into walls or objects behind the figure; radius = the body capsule.
const SPRITE_SHADER := preload("res://art/shaders/character/dr_character_sprite.gdshader")
const OCCLUDED_SHADER := preload("res://art/shaders/character/dr_character_occluded.gdshader")
## Body capsule radius (m); slime lunges measure their contact against it.
const BODY_RADIUS := 0.32
## The weight a foot sets down with (Footfalls: 1 is the Rifthollow).
const FOOT_WEIGHT := 1.0
const SPRITE_DEPTH_RADIUS := BODY_RADIUS
## Farthest drop the ground blob shadow follows (m).
const SHADOW_REACH := 6.0
const CHARACTER_ID := "rifthollow"
## Ground speeds (m/s; user decision 2026-09-23: calmer, grounded movement).
## The planned gaits are built for them (gaits.py): the figure's poses
## advance with the way the body covers (PlayerStride).
const WALK_SPEED := 1.9
const RUN_SPEED := 3.9
## Speed changes ease in and out instead of snapping (m/s per second).
const ACCELERATION := 14.0
const DECELERATION := 20.0
## World height of one 192 px frame. 3.4 m (user 2026-09-29, size check on
## the prop stage): the Rifthollow reads as a ~1.75 m figure beside
## true-scale geometry (4.2 m read as 2.2 m, 1.64x the Blender frame).
## godot_export.py GAME_FRAME_METRES must match.
const VISUAL_LOGICAL_HEIGHT := 3.4
const IDLE_BREATH_CYCLES_PER_SECOND := 0.32
const GRAVITY := 24.0
const JUMP_VELOCITY := 7.0
## Fall guard: below the lowest ground there can be (TerrainEdits.MIN_HEIGHT,
## A4.8: dug pits and depth forms reach 16 m below the lakes) by this much
## (m), the player has left the world and goes back to the spawn.
const FALL_GUARD_METRES := 4.0
# Recovery after landing. Without it a held Space key retriggers on the first
# grounded frame and the character chain-hops.
const JUMP_COOLDOWN := 0.15
## Frame layout of jump clips without registry "clip_phases": 0-3 timed take-off,
## 4 held while rising, 5 held while falling, 6-7 landing (the original contract).
const LEGACY_JUMP_PHASES := {"takeoff":[0,3],"rise_hold":4,"fall_hold":5,"landing":[6,7]}
## Sprinting shows the run once the body is this much faster than a walk
## (and from a stand, and for as long as the run is shown).
const RUN_FROM_PACE := 1.15
## No sitting down in water.
const NO_SIT_GAITS := ["swim"]
## Gaits in which the feet touch no ground.
const NO_FEET_GAITS := ["swim"]
## How far off the ground the feet count while the body is in the air (m).
const AIR_FEET_LIFT := 1.0
## Terrain steps up to this height are climbed without a ramp (0.5 m steps by
## walking; 1.0 m ledges from a jump). Cliff rails stay out of reach.
const STEP_UP := 0.55
## A step is hopped, not teleported: the hop clears the step by this margin (m).
const STEP_HOP_CLEARANCE := 0.12
# The Rifthollow faces all eight directions (user decision 2026-09-24).
const DIRECTIONS := OctantFacing.DIRECTIONS
## Why the body's input is blocked and why its physics rests.
var stillness := PlayerStillness.new(self)
## True while nothing blocks the input (read only for the game: owners use
## `stillness`). A stage script may still set it: true frees the input for
## good, false blocks it as the stage.
var controls_enabled: bool:
	get: return not stillness.input_blocked()
	set(value):
		if value: stillness.free_input()
		else: stillness.block_input(PlayerStillness.STAGE)
## The actor this body belongs to at the world authority (the app gives it
## the session's; a body nobody owns has none).
var actor_id := ""
## What the player wants this tick (LocalPlayerInput hands it in; a body
## without one stands on this neutral intent).
var intent := PlayerIntent.new()
var bounds := Vector4(-24, 24, -22, 20)
var safe_spawn := WorldRoot.SPAWN
## Ground speed factor supplied by the world (e.g. wading in shallow water).
var terrain_speed_scale := 1.0
## Gait of the ground under the feet and the water surface there (read_ground).
var gait := ""
var water_level := NAN
## How far the figure is dissolved into pixels (set_figure_dissolve).
var figure_dissolve := 0.0
## Set each physics step by the vitals authority; without one, sprint is free.
var sprint_allowed := true
## Status effects (fragment mobs, user go 2026-09-29 for movement changes by
## effects): speed factor, stagger lock and shove (PlayerStatusBody).
var status := PlayerStatusBody.new()
## Optional authority hook for strenuous actions: func(cost: float) -> bool.
var stamina_spender: Callable
var visual: AnimatedSprite3D
var occluded_outline: AnimatedSprite3D
var action_locked := false
## The strike combo (rift tool fight mode, PlayerStrike).
var strike: PlayerStrike
## Read by the animals (a strike startles them).
var attack_active: bool:
	get: return strike!=null and strike.active
## Presentation layers: the planned gaits (walking, turning, starting and
## stopping) with each foot's own ground contact; idle variants and gestures;
## the sit variants; death and respawn.
var stride: PlayerStride
var feet: ActorFeet
var clips: PlayerClips
var seat: PlayerSeat
var fate: PlayerFate
var tumble: PlayerTumble
var fall_watch: PlayerFall
var air_poses: PlayerAirPoses
var jump_state := "jump"
## The jump's phase; the flags below read it (PlayerPhases).
var jump_phase := PlayerPhases.Jump.NONE
var jump_active: bool:
	get: return jump_phase==PlayerPhases.Jump.WINDUP or jump_phase==PlayerPhases.Jump.AIR
var jump_landing: bool:
	get: return jump_phase==PlayerPhases.Jump.LANDING
var jump_pose_elapsed := 0.0
var jump_landing_elapsed := 0.0
var jump_motion := Vector3.ZERO
var jump_cooldown := 0.0
# Ground crouch before the impulse (only for clips whose phases define "ground").
var jump_windup: bool:
	get: return jump_phase==PlayerPhases.Jump.WINDUP
var jump_windup_elapsed := 0.0
# Ledge falls (walking off an edge, no jump); only with a "fall" clip.
var fall_phase := PlayerPhases.Fall.NONE
var fall_active: bool:
	get: return fall_phase==PlayerPhases.Fall.FALLING
var fall_landing: bool:
	get: return fall_phase==PlayerPhases.Fall.LANDING
var fall_heavy := false
var fall_airborne := 0.0
var fall_elapsed := 0.0
var fall_land_elapsed := 0.0
var fall_start_y := 0.0
# Small hop onto a step (only for characters whose jump phases define "step").
var step_phase := PlayerPhases.Step.NONE
var step_hop_active: bool:
	get: return step_phase==PlayerPhases.Step.HOP
var step_land_active: bool:
	get: return step_phase==PlayerPhases.Step.LAND
var step_land_elapsed := 0.0
var step_hop_elapsed := 0.0
# Movement input this physics frame (landings brake only without input).
var move_input := false
var sitting := false
var showcase_active := false
var showcase_clip := ""
var facing := "south"
var contact_shadow: ContactShadow
var sprite_material: ShaderMaterial
var occluded_material: ShaderMaterial
## Target ground velocity from input this tick (before easing).
var desired_motion := Vector3.ZERO
## The night glow, the rift's light and the element accents (PlayerGlow).
var glow: PlayerGlow
## Primary element shown by the accents; set from the PlayerEntity only.
var element: String:
	get: return glow.element if glow!=null else ""
var idle_breath_elapsed := 0.0
var visual_assets_ready := false
# The feet were off the ground last step (they set down again without a footfall).
var _feet_lifted := true
static var _frames: SpriteFrames
var _asset_error_reported := false

func _ready() -> void:
	# Stands in the ground cover (pushes and tramples it).
	add_to_group(GroundCoverField.ACTOR_GROUP)
	set_meta(GroundCoverField.DEPTH_RADIUS_META,SPRITE_DEPTH_RADIUS)
	# Sinks as deep as a layer is (only its feet, user 2026-09-29).
	set_meta(GroundCoverField.SINK_META,0.0)
	collision_layer = PhysicsLayers.PLAYER
	collision_mask = PhysicsLayers.GROUND|PhysicsLayers.CLIFFS|PhysicsLayers.SOLID_PROPS|PhysicsLayers.MOBS|PhysicsLayers.STRUCTURES
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = BODY_RADIUS
	capsule.height = 1.6
	shape.shape = capsule
	shape.position.y = 0.8
	add_child(shape)
	var light := CharacterLight.new()
	light.name = "PlayerLight"
	light.configure(VISUAL_LOGICAL_HEIGHT,0.0,false)
	add_child(light)
	glow = PlayerGlow.new(self)
	glow.build_light()
	visual = AnimatedSprite3D.new()
	visual.sprite_frames = shared_sprite_frames()
	visual_assets_ready = has_required_visual_assets()
	if visual_assets_ready:
		visual.animation = "idle_south"
		visual.play(visual.animation)
	else:
		report_missing_visual_assets_once()
		visual.visible = false
	visual.pixel_size = AssetCatalog.render_pixel_size("characters",CHARACTER_ID,VISUAL_LOGICAL_HEIGHT)
	visual.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	AssetCatalog.apply_pivot(visual,"characters",CHARACTER_ID)
	visual.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	visual.no_depth_test = false
	visual.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	visual.flip_h = false
	sprite_material = ShaderMaterial.new()
	sprite_material.shader = SPRITE_SHADER
	sprite_material.set_shader_parameter("depth_radius",SPRITE_DEPTH_RADIUS)
	visual.material_override = sprite_material
	add_child(visual)
	# Real sun/moon shadow from a camera-yaw twin (no self-shadowed half),
	# growing out of a small contact shadow at the feet.
	SpriteSunShadow.attach(visual)
	contact_shadow = ContactShadow.create(Vector2(0.62,0.3))
	add_child(contact_shadow)
	glow.build_overlay()
	visual.animation_finished.connect(_on_animation_finished)
	stride = PlayerStride.new(self,AssetCatalog.motion("characters",CHARACTER_ID))
	if stride.walks_planned():
		# Each foot lands by itself (the print, the dust, the step); the
		# body's shadow and its push in the cover cover both feet.
		feet = ActorFeet.new()
		add_child(feet)
		feet.configure((stride.runtime.rest_feet_m as Array).size(),float(stride.runtime.foot_radius_m),FOOT_WEIGHT,Vector2.ZERO,float(stride.runtime.footfall_surface_db),false)
		feet.planted_m = float(stride.runtime.foot_planted_m)
	clips = PlayerClips.new(self,CHARACTER_ID)
	strike = PlayerStrike.new(self,CHARACTER_ID)
	fate = PlayerFate.new(self)
	tumble = PlayerTumble.new(self)
	fall_watch = PlayerFall.new(self)
	air_poses = PlayerAirPoses.new(self,CHARACTER_ID)
	seat = PlayerSeat.new(self,CHARACTER_ID)
	occluded_outline = AnimatedSprite3D.new()
	occluded_outline.sprite_frames = visual.sprite_frames
	if visual_assets_ready:
		occluded_outline.animation = visual.animation
		occluded_outline.play(visual.animation)
	occluded_outline.pixel_size = visual.pixel_size
	occluded_outline.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	occluded_outline.position = visual.position
	occluded_outline.offset = visual.offset
	occluded_outline.texture_filter = visual.texture_filter
	# Only the part really behind something shows (inverted depth test).
	occluded_material = ShaderMaterial.new()
	occluded_material.shader = OCCLUDED_SHADER
	occluded_material.set_shader_parameter("depth_radius",SPRITE_DEPTH_RADIUS)
	occluded_outline.material_override = occluded_material
	occluded_outline.visible = true
	occluded_outline.stop()
	occluded_outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(occluded_outline)
	visual.frame_changed.connect(sync_occlusion)
	visual.frame_changed.connect(glow.sync_sprite)
	visual.animation_changed.connect(sync_occlusion)
	visual.animation_changed.connect(glow.sync_sprite)
	sync_occlusion()
	glow.sync_sprite()

func has_required_visual_assets() -> bool:
	if visual == null or visual.sprite_frames == null:
		return false
	for direction: String in DIRECTIONS:
		var clip := "idle_"+direction
		if not visual.sprite_frames.has_animation(clip) or visual.sprite_frames.get_frame_count(clip)<1 or visual.sprite_frames.get_frame_texture(clip,0)==null:
			return false
	return true

func report_missing_visual_assets_once() -> void:
	if _asset_error_reported:
		return
	_asset_error_reported = true
	push_error("Player asset '%s' is missing required directional idle frames; rendering is disabled safely." % CHARACTER_ID)

## The blob shadow stays on the ground under the player (A4 shadow decision
## 2026-09-27): airborne it lies where the feet will land and shrinks and
## fades in steps with the height; beyond SHADOW_REACH it is gone.
func update_contact_shadow() -> void:
	if contact_shadow==null: return
	if grounded() and (not jump_active or jump_windup):
		contact_shadow.visible = true
		contact_shadow.position.y = 0.03
		contact_shadow.follow(0.0)
		return
	var from := global_position+Vector3.UP*0.1
	var query := PhysicsRayQueryParameters3D.create(from,from+Vector3.DOWN*SHADOW_REACH,PhysicsLayers.GROUND|PhysicsLayers.STRUCTURES,[get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	contact_shadow.visible = not hit.is_empty()
	if hit.is_empty(): return
	var ground: Vector3 = hit.position
	contact_shadow.global_position.y = ground.y+0.03
	contact_shadow.follow(global_position.y-ground.y)

func sync_occlusion() -> void:
	if not visual_assets_ready or occluded_outline==null or visual==null:
		return
	occluded_outline.animation = visual.animation
	occluded_outline.set_frame_and_progress(visual.frame,visual.frame_progress)
	if sprite_material!=null and visual.sprite_frames.has_animation(visual.animation) and visual.frame<visual.sprite_frames.get_frame_count(visual.animation):
		var frame_texture := visual.sprite_frames.get_frame_texture(visual.animation,visual.frame)
		sprite_material.set_shader_parameter("sprite_texture",frame_texture)
		occluded_material.set_shader_parameter("sprite_texture",frame_texture)

## The ground cover's height where the player stands (GroundCoverField):
## the see-through silhouette shows only where what hides the body rises
## above it, so feet in grass, reeds or snow never shine through it.
func set_cover_height(metres: float) -> void:
	if occluded_material!=null: occluded_material.set_shader_parameter("floor_metres",metres)

## The figure's frames, built once and shared by every player instance (the
## sprite, its see-through outline and its glow read them; nothing changes
## them once built). The App builds them while the title shows.
static func shared_sprite_frames() -> SpriteFrames:
	if _frames==null: _frames = AssetCatalog.sprite_frames("characters",CHARACTER_ID)
	return _frames

func play_tool_action(verb: String = "hoe") -> void:
	if showcase_active or jump_active or jump_landing or attack_active:
		return
	if sitting:
		stop_sitting()
	var clip := directional_animation("gather" if verb=="harvest" else "action")
	if not visual.sprite_frames.has_animation(clip) or visual.sprite_frames.get_animation_loop(clip):
		return
	action_locked = true
	visual.speed_scale = 1.0
	visual.stop()
	visual.play(clip)
	visual.set_frame_and_progress(0,0)

func _on_animation_finished() -> void:
	if strike.active and visual.animation==strike.clip():
		strike.finish()
	elif visual.animation.begins_with("action") or visual.animation.begins_with("gather"):
		action_locked = false

func _process(delta: float) -> void:
	glow.process(delta)

## Applies the PlayerEntity's element to the presentation (never the reverse).
func apply_element(element_id: String) -> void:
	glow.apply_element(element_id)

## Dissolves the figure into pixels: 0 whole, 1 gone (death and respawn,
## stepped by PlayerFate). The see-through silhouette and the glow hide
## meanwhile; the gone figure casts no shadow.
func set_figure_dissolve(amount: float) -> void:
	figure_dissolve = amount
	sprite_material.set_shader_parameter("dissolve",amount)
	occluded_outline.visible = amount<=0.0
	glow.refresh_visibility()
	visual.visible = visual_assets_ready and amount<1.0

## The ground under the feet, read from the world each physics frame (App).
func read_ground(world: WorldRoot) -> void:
	gait = world.gait_at(position)
	terrain_speed_scale = WorldGait.SPEED[gait]
	water_level = world.water_level_at(position)

## Turns to face a world direction while standing (the rift tool's channel pose).
func face_toward(world_direction: Vector3) -> void:
	if action_locked or sitting or jump_active or move_input: return
	facing = facing_for_world_direction(world_direction)

## One strike of the combo (see PlayerStrike); `release` fires the slash.
func start_strike(world_direction: Vector3, release: Callable) -> bool:
	return strike.start(world_direction,release)

## Raw player intent, before the stamina authority decides.
func wants_sprint() -> bool:
	return controls_enabled and intent.sprint and not (action_locked or sitting or showcase_active) \
		and intent.move.length_squared()>0.0001

## This tick's intent, at the tick's start: its presses act at once, in
## their order (a refused one is lost).
func receive_intent(value: PlayerIntent) -> void:
	intent = value
	for action: StringName in value.actions:
		if action==PlayerIntent.JUMP: start_jump()
		elif action==PlayerIntent.SIT: toggle_sit()

func sprinting() -> bool:
	return sprint_allowed and wants_sprint()

func spend_stamina(cost: float) -> bool:
	return not stamina_spender.is_valid() or bool(stamina_spender.call(cost))

## Brief hit feedback; health itself is owned by the vitals authority.
func show_hurt(_from: Vector3) -> void:
	var audio := AudioDirector.of(self)
	if audio!=null:
		audio.play(&"sfx_ply_hurt_hit")
		audio.play(&"sfx_vox_hurt")
	if visual==null: return
	clips.play_gesture("hurt")
	var tween := create_tween()
	visual.modulate = Color(1.0,0.35,0.35)
	tween.tween_property(visual,"modulate",Color.WHITE,0.25)

func has_directional_clip(state: String) -> bool:
	return visual!=null and visual.sprite_frames!=null and visual.sprite_frames.has_animation(state+"_"+facing)

## Standing on the ground, or wedged on two rims of a hole narrower than the
## capsule (A4, user 2026-09-27: never get stuck in a hole). Each rim alone is
## steeper than the floor angle, but their contacts together carry the body.
var wedged := false

func grounded() -> bool:
	return is_on_floor() or wedged

## After move_and_slide: wedged when two or more ground contacts, none of
## them floor, add up to a floor normal and the body is not rising.
func _update_wedged() -> void:
	wedged = false
	if is_on_floor() or velocity.y>0.0: return
	var sum := Vector3.ZERO
	var contacts := 0
	for index in range(get_slide_collision_count()):
		var hit := get_slide_collision(index)
		var body := hit.get_collider() as CollisionObject3D
		if body==null or not body.collision_layer&(PhysicsLayers.GROUND|PhysicsLayers.STRUCTURES): continue
		sum += hit.get_normal()
		contacts += 1
	wedged = contacts>=2 and sum.length()>0.01 and sum.normalized().y>=cos(floor_max_angle)

func start_jump() -> bool:
	if not controls_enabled or action_locked or sitting or showcase_active or status.staggered or jump_active or jump_landing or jump_cooldown>0.0 or not grounded() or not has_directional_clip("jump"):
		return false
	jump_phase = PlayerPhases.Jump.AIR
	jump_pose_elapsed = 0.0
	jump_state = "sprint_jump" if sprinting() and Vector2(velocity.x,velocity.z).length()>walk_speed() and has_directional_clip("sprint_jump") and spend_stamina(PlayerVitalsState.SPRINT_JUMP_COST) else "jump"
	# Take off along the intended direction: a player pressed against a step
	# (eased velocity ~0) still jumps up onto it instead of straight up.
	var eased := status.without_push(Vector2(velocity.x,velocity.z))
	var current := Vector3(eased.x,0,eased.y)
	jump_motion = desired_motion if desired_motion.length()>current.length() else current
	# A clip with a ground phase crouches first; the impulse follows in
	# _physics_process once that crouch has played (or the ground vanishes).
	if jump_phases().has("ground"): jump_phase = PlayerPhases.Jump.WINDUP
	jump_windup_elapsed = 0.0
	if not jump_windup:
		velocity.y = JUMP_VELOCITY
	play_directional_state(jump_state,1.0)
	visual.pause()
	return true

## Sit key: sits down (ground, rest or edge, PlayerSeat) or stands up again.
func toggle_sit() -> bool:
	if not controls_enabled or action_locked or showcase_active:
		return false
	if sitting:
		seat.stand()
		return true
	if jump_active or jump_landing or not is_on_floor() or gait in NO_SIT_GAITS or not seat.begin():
		return false
	sitting = true
	velocity.x = 0.0
	velocity.z = 0.0
	clips.interrupt()
	return true

## Ends sitting at once (scripted states, sleep and tool actions take the body).
func stop_sitting() -> void:
	if not sitting:
		return
	sitting = false
	seat.clear()
	play_directional_state("idle",1.0)

# --- A4.5 scripted states (bed, rope ladder) ------------------------------------
# BaseController drives the body and the approved clips (lie_down, sleep,
# get_up, climb, climb_exit; user pose approval 2026-09-28). Physics and every
# other action are held (action_locked) until end_scripted.
var scripted := false

func begin_scripted(at: Vector3, face: String) -> void:
	# Before the lock: ending a strike or a sit releases action_locked.
	strike.finish()
	stop_sitting()
	clips.interrupt()
	scripted = true
	action_locked = true
	velocity = Vector3.ZERO
	fall_watch.forget()
	stillness.hold_physics(PlayerStillness.SCRIPTED)
	position = at
	facing = face

## Plays a directional clip of the scripted state; `backwards` for climbing
## down; speed 0 holds the current pose.
func play_scripted(state: String, speed: float = 1.0, backwards: bool = false) -> bool:
	var clip := directional_animation(state)
	if visual==null or visual.sprite_frames==null or not visual.sprite_frames.has_animation(clip): return false
	if speed<=0.0:
		if visual.animation!=clip: visual.play(clip)
		visual.speed_scale = 0.0
		return true
	visual.speed_scale = speed
	# Same clip: play()/play_backwards() resume from the current frame.
	if backwards: visual.play_backwards(clip)
	else: visual.play(clip)
	return true

## Last frame reached of a one-shot scripted clip.
func scripted_clip_done() -> bool:
	return visual!=null and not visual.is_playing()

func end_scripted(at: Vector3) -> void:
	scripted = false
	action_locked = false
	position = at
	velocity = Vector3.ZERO
	set_depth_radius(SPRITE_DEPTH_RADIUS)
	stillness.release_physics(PlayerStillness.SCRIPTED)
	# The physics (and with it the clip layer) paused: start it fresh.
	clips.interrupt()
	play_directional_state("idle",1.0)

## Sprite depth radius (A4 depth rule): lying in a bed the body reaches half
## the bed toward the camera, so the bed does not hide the legs.
func set_depth_radius(radius: float) -> void:
	for material: ShaderMaterial in [sprite_material,occluded_material,glow.material]:
		if material!=null: material.set_shader_parameter("depth_radius",radius)

func reset_local_animation_state() -> void:
	if strike!=null: strike.reset()
	if fate!=null: fate.end()
	if tumble!=null: tumble.end()
	if fall_watch!=null: fall_watch.forget()
	if seat!=null: seat.clear()
	if clips!=null: clips.interrupt()
	jump_phase = PlayerPhases.Jump.NONE
	reset_fall_state()
	jump_pose_elapsed = 0.0
	action_locked = false
	jump_motion = Vector3.ZERO
	jump_cooldown = 0.0
	sitting = false
	if scripted: stillness.release_physics(PlayerStillness.SCRIPTED)
	scripted = false
	set_depth_radius(SPRITE_DEPTH_RADIUS)
	showcase_active = false
	showcase_clip = ""
	facing = "south"
	velocity = Vector3.ZERO
	if visual!=null:
		play_directional_state("idle",1.0)

func open_animation_showcase(clip: String) -> bool:
	if visual==null or visual.sprite_frames==null or not visual.sprite_frames.has_animation(clip):
		return false
	# The laboratory owns only transient presentation state. Entering it always
	# leaves gameplay actions in a clean local state and never touches DuskrootWorld.
	strike.finish()
	seat.clear()
	action_locked = false
	jump_phase = PlayerPhases.Jump.NONE
	reset_fall_state()
	sitting = false
	showcase_active = true
	showcase_clip = clip
	velocity = Vector3.ZERO
	visual.speed_scale = 1.0
	visual.play(clip)
	visual.set_frame_and_progress(0,0)
	return true

func close_animation_showcase() -> void:
	if not showcase_active:
		return
	showcase_active = false
	showcase_clip = ""
	play_directional_state("idle",1.0)

func play_directional_state(state: String, speed: float) -> bool:
	var clip := directional_animation(state)
	if visual==null or visual.sprite_frames==null or not visual.sprite_frames.has_animation(clip):
		return false
	visual.speed_scale = speed
	if visual.animation!=clip or not visual.is_playing():
		visual.play(clip)
		visual.set_frame_and_progress(0,0)
	return true

func directional_animation(state: String) -> String:
	var candidate := state+"_"+facing
	return candidate if visual.sprite_frames.has_animation(candidate) else state

## Eight-direction facing: W+D faces north-east (see OctantFacing).
func facing_for_input(input: Vector2) -> String:
	return OctantFacing.from_screen(input,facing)

func facing_for_world_direction(world_direction: Vector3) -> String:
	return OctantFacing.from_world(world_direction,facing)

# Accepts a direction, never an externally supplied position/result.
func movement_vector(direction: Vector2, running: bool) -> Vector3:
	var limited := direction.limit_length(1.0)
	return CardinalFacing.screen_to_world(limited) * (run_speed() if running else walk_speed())

## Lifts the body onto a terrain step it walked into, if the raised body
## fits and lands on a floor. Only ground-layer walls count (not props/mobs).
func step_up(motion: Vector3) -> bool:
	if motion.length_squared()<0.000001 or not (is_on_wall() or wedged): return false
	# Wedged on rims: stepping out over the lower rim is always worth a try.
	var blocked := wedged
	for index in range(get_slide_collision_count()):
		var hit := get_slide_collision(index)
		var body := hit.get_collider() as CollisionObject3D
		if body==null or not body.collision_layer&(PhysicsLayers.GROUND|PhysicsLayers.STRUCTURES): continue
		# A wall, or a rim edge above the feet too steep to stand on (the
		# capsule rounds against the lip of a narrow hole, A4).
		var normal := hit.get_normal()
		if absf(normal.y)<0.3 or (normal.y<cos(floor_max_angle) and hit.get_position().y>global_position.y+0.02):
			blocked = true
	if not blocked: return false
	# Far enough that the capsule base clears the step edge, not its rim.
	var forward := motion.normalized()*maxf(motion.length(),0.2)
	# A step under a cliff's rail is part of the cliff.
	if CliffRails.blocks(self,forward): return false
	var raised := global_transform.translated(Vector3.UP*STEP_UP)
	if test_move(global_transform,Vector3.UP*STEP_UP) or test_move(raised,forward): return false
	var landing := KinematicCollision3D.new()
	var moved := raised.translated(forward)
	if not test_move(moved,Vector3.DOWN*(STEP_UP+0.05),landing) or landing.get_normal().y<0.7: return false
	var step_height := (moved.origin+landing.get_travel()).y-global_position.y
	if step_hop_available() and step_height>0.05:
		# A short real hop instead of a teleport; the horizontal motion carries on.
		velocity.y = sqrt(2.0*GRAVITY*(step_height+STEP_HOP_CLEARANCE))
		step_phase = PlayerPhases.Step.HOP
		step_hop_elapsed = 0.0
		return true
	global_position = moved.origin+landing.get_travel()
	return true

func step_hop_available() -> bool:
	return has_directional_clip("jump") and AssetCatalog.clip_phases("characters",CHARACTER_ID,"jump").has("step")

func walk_speed() -> float:
	return AssetCatalog.locomotion_speed("characters",CHARACTER_ID,"walkSpeed",WALK_SPEED)

func run_speed() -> float:
	return AssetCatalog.locomotion_speed("characters",CHARACTER_ID,"runSpeed",RUN_SPEED)

func idle_breath_scale(elapsed: float) -> Vector3:
	var breath := maxf(0.0,sin(elapsed*TAU*IDLE_BREATH_CYCLES_PER_SECOND))
	return Vector3.ONE*(1.0+breath*0.012)

func apply_idle_breathing(delta: float, idle: bool) -> void:
	# Authored breathing pixels already contain the motion; never scale them again.
	if has_directional_clip("idle") and visual.sprite_frames.get_frame_count("idle_"+facing)>1:
		visual.scale = Vector3.ONE
		idle_breath_elapsed = 0.0
		return
	if idle:
		idle_breath_elapsed += delta
		visual.scale = idle_breath_scale(idle_breath_elapsed)
	else:
		idle_breath_elapsed = 0.0
		visual.scale = Vector3.ONE

func _physics_process(delta: float) -> void:
	var direction := Vector2.ZERO
	jump_cooldown = maxf(0.0,jump_cooldown-delta)
	if controls_enabled:
		direction = intent.move
	if direction.length_squared()>0.0001:
		# A one-shot jump keeps its take-off direction until landing.
		if not jump_active and not jump_landing and not action_locked and not sitting:
			facing = facing_for_input(direction)
		if sitting:
			seat.stand()
	move_input = controls_enabled and direction.length_squared()>0.0001
	seat.track_sprint(delta,sprinting())
	strike.update(delta,move_input)
	var movement_blocked := action_locked or sitting or showcase_active or status.staggered
	var motion := Vector3.ZERO if movement_blocked else movement_vector(direction, sprinting())*terrain_speed_scale*status.speed_scale
	# The arc is committed at take-off: input during the jump steers neither the
	# sprite nor the body, so a jump cannot be turned mid-air.
	if jump_active:
		motion = jump_motion
	if not jump_active: desired_motion = Vector3(motion.x,0,motion.z)
	if jump_active or movement_blocked or not controls_enabled:
		velocity.x = motion.x
		velocity.z = motion.z
	else:
		# Ease toward the target speed: starts, stops and walk<->run blend
		# (without last step's shove, which is added again below).
		var current := status.without_push(Vector2(velocity.x,velocity.z))
		var target := Vector2(motion.x,motion.z)
		var rate := ACCELERATION if target.length()>=current.length() else DECELERATION
		current = current.move_toward(target,rate*delta)
		velocity.x = current.x
		velocity.z = current.y
	# A landing plants the feet: without input the body stops on touch-down
	# instead of sliding under the landing pose.
	if (jump_landing or fall_landing) and not move_input:
		velocity.x = 0.0
		velocity.z = 0.0
	# A shove adds on top of the eased motion, so the easing cannot eat it.
	var shove := status.step_push(jump_active)
	if status.shove_began: facing = facing_for_world_direction(-status.push)
	velocity.x += shove.x
	velocity.z += shove.z
	if jump_windup:
		jump_windup_elapsed += delta
		if jump_windup_elapsed>=jump_ground_seconds() or not grounded():
			jump_phase = PlayerPhases.Jump.AIR
			jump_pose_elapsed = 0.0
			velocity.y = JUMP_VELOCITY
	if showcase_active:
		velocity.y = 0.0
	elif is_on_floor() and (not jump_active or jump_windup) and not (step_hop_active and velocity.y>0.0):
		velocity.y = 0.0
	elif wedged and (not jump_active or jump_windup) and not (step_hop_active and velocity.y>0.0):
		# Keep pressing onto the rims (contacts stay) without building up speed.
		velocity.y = -1.0
	else:
		velocity.y -= GRAVITY * delta
	# A cliff's rail holds the body only from below: it drops from every edge.
	velocity = CliffRails.hold(self,velocity,delta)
	var horizontal := Vector3(velocity.x,0.0,velocity.z)
	var before := global_position
	move_and_slide()
	_update_wedged()
	if grounded() and not jump_active and not step_hop_active:
		step_up(horizontal*delta)
	if step_hop_active:
		step_hop_elapsed += delta
		if grounded() and velocity.y<=0.0 and step_hop_elapsed>0.05:
			step_phase = PlayerPhases.Step.LAND
			step_land_elapsed = 0.0
	position.x = clampf(position.x, bounds.x, bounds.y)
	position.z = clampf(position.z, bounds.z, bounds.w)
	if position.y < float(TerrainEdits.MIN_HEIGHT)*TerrainEdits.STEP_METRES-FALL_GUARD_METRES:
		position = safe_spawn
		velocity = Vector3.ZERO
		fall_watch.forget()
	var actual := get_real_velocity()
	var moving := Vector2(actual.x,actual.z).length_squared()>0.01
	update_contact_shadow()
	update_fall_state(delta)
	if jump_active and not jump_windup and grounded() and velocity.y<=0.0:
		if not move_input:
			velocity.x = 0.0
			velocity.z = 0.0
		jump_motion = Vector3.ZERO
		jump_cooldown = JUMP_COOLDOWN
		jump_phase = PlayerPhases.Jump.LANDING
		jump_landing_elapsed = 0.0
	fall_watch.watch()
	if not visual_assets_ready:
		return
	# Jumps, falls, hops, sleep, sitting and the lab own the sprite: the clip
	# layer starts fresh when locomotion returns.
	if showcase_active or jump_active or jump_landing or fall_active or fall_landing or step_hop_active \
			or step_land_active or sitting or action_locked or status.staggered:
		clips.interrupt()
	if fate.active():
		fate.update(delta)
	elif tumble.active():
		tumble.update(delta)
	elif showcase_active:
		if visual.animation!=showcase_clip or not visual.is_playing():
			visual.play(showcase_clip)
		visual.speed_scale = 1.0
	elif jump_active or jump_landing:
		air_poses.jump(delta)
	elif fall_active or fall_landing:
		air_poses.fall(delta)
	elif step_hop_active or step_land_active:
		air_poses.step(delta)
	elif sitting:
		if not seat.update(delta):
			sitting = false
	elif strike.active:
		pass   # the strike clip plays out (PlayerStrike ends it)
	elif status.staggered and play_directional_state("stagger",1.0):
		pass   # stunned: the stagger loop (StatusFeedback circles the stars)
	elif not action_locked:
		# The gait under the feet while the key is held and the body moves. A
		# sprint out of a walk shows the run only once the body is actually
		# faster than a walk; a reversal or a slowed body keeps the run.
		var pace := Vector2(actual.x,actual.z).length()
		var fast := sprinting() and (pace>walk_speed()*RUN_FROM_PACE or stride.state()!="walk")
		var role := clips.gait_state(gait,fast) if moving and move_input else ""
		var walking := stride.walk(delta,global_position-before,role,facing,pace)
		var state: String = stride.state() if walking else (role if not role.is_empty() else clips.idle_state(gait))
		# An overlay (a gesture, an idle variant) shows over the figure's gait or stance.
		if not clips.present(state,delta) and not walking:
			var animation := directional_animation(state)
			if visual.animation!=animation or not visual.is_playing():
				visual.play(animation)
			visual.speed_scale = 1.0
	apply_idle_breathing(delta,not action_locked and not moving and not jump_active and not jump_landing and not fall_active and not fall_landing and not step_hop_active and not step_land_active and not sitting and not showcase_active)
	visual.rotation = Vector3.ZERO
	# The edge sit moves the figure onto the lip; swimming floats it at the
	# surface.
	visual.position = seat.offset if sitting else clips.update_float()
	contact_shadow.position.x = visual.position.x
	contact_shadow.position.z = visual.position.z
	_place_feet()
	sync_occlusion()
	occluded_outline.flip_h = false
	occluded_outline.rotation = Vector3.ZERO
	occluded_outline.scale = visual.scale
	occluded_outline.position = visual.position
	glow.sync_geometry()

## The feet where the pose shown has them: each sets down by itself (its
## print, its dust or splash, the surface's step). In the air, seated or
## afloat they touch nothing, and they come back down without a footfall
## (the landing has its own sound, FootstepDust).
func _place_feet() -> void:
	if feet==null: return
	var airborne := not grounded() or jump_active or step_hop_active
	var standing := visual.visible and not sitting and not gait in NO_FEET_GAITS
	var heading := CardinalFacing.screen_to_world(OctantFacing.screen_vector(stride.shown_facing))
	feet.place(stride.foot_spots(),_floor_y,heading,standing,_feet_lifted,AIR_FEET_LIFT if airborne else 0.0)
	_feet_lifted = airborne or not standing

## The ground under a foot: the floor the body stands on (the feet are a step apart at most).
func _floor_y(_x: float, _z: float) -> float:
	return global_position.y

func jump_phases() -> Dictionary:
	var phases := AssetCatalog.clip_phases("characters",CHARACTER_ID,jump_state)
	return phases if not phases.is_empty() else LEGACY_JUMP_PHASES

func jump_frame_seconds(index: int) -> float:
	return clip_frame_seconds(jump_state+"_"+facing,index)

func clip_frame_seconds(clip: String, index: int) -> float:
	return visual.sprite_frames.get_frame_duration(clip,index)/visual.sprite_frames.get_animation_speed(clip)

func phase_seconds(clip: String, span: Array) -> float:
	var seconds := 0.0
	for index in range(int(span[0]),int(span[1])+1):
		seconds += clip_frame_seconds(clip,index)
	return seconds

func jump_ground_seconds() -> float:
	var phases := jump_phases()
	return phase_seconds(jump_state+"_"+facing,phases.ground) if phases.has("ground") and visual!=null else 0.0

func reset_fall_state() -> void:
	step_phase = PlayerPhases.Step.NONE
	fall_phase = PlayerPhases.Fall.NONE
	fall_heavy = false
	fall_airborne = 0.0
	fall_elapsed = 0.0
	fall_land_elapsed = 0.0

# Walking off an edge: after a short airborne delay the fall clip takes over;
# the landing strength follows the drop height. Jumps never enter this path.
func update_fall_state(delta: float) -> void:
	if showcase_active or jump_active or jump_landing or step_hop_active or not has_directional_clip("fall"):
		if fall_active or fall_landing: reset_fall_state()
		return
	var phases := AssetCatalog.clip_phases("characters",CHARACTER_ID,"fall")
	if phases.is_empty():
		return
	if not grounded():
		if fall_airborne==0.0:
			fall_start_y = position.y
		fall_airborne += delta
		if not fall_active and velocity.y<0.0 and fall_airborne>=float(phases.get("start_delay",0.12)):
			fall_phase = PlayerPhases.Fall.FALLING
			fall_elapsed = 0.0
		return
	if fall_active:
		var height := fall_start_y-position.y
		fall_phase = PlayerPhases.Fall.NONE
		if height>=float(phases.get("min_height",0.7)):
			fall_phase = PlayerPhases.Fall.LANDING
			fall_heavy = height>=float(phases.get("heavy_height",2.0))
			fall_land_elapsed = 0.0
	fall_airborne = 0.0
