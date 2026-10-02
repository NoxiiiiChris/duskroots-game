class_name SlimeMotion
extends CharacterBody3D
## Small externally driven presentation/motion adapter, no enemy AI or damage model.
signal marker_reached(name: String)
signal contact_hit(target: Node3D)

const AnimationSystem = preload("res://scripts/presentation/sprite_animation_system.gd")
const DATA_ROOT := "res://assets/runtime/creatures/slime/v3/"
const RAMP_SHADER := preload("res://art/shaders/character/dr_creature_palette_ramp.gdshader")
## The player's body radius (contact_reach).
const PlayerScript := preload("res://scripts/gameplay/player.gd")
## Clips that play once and then hand back to idle/walk (death holds its last pose).
const ONE_SHOT_INTERRUPTS := ["hurt","spawn"]
## World metres per texel (user 2026-09-29, prop stage: the normal slime
## reads 0.7 m beside the player; SlimeBrain.SIZES scale the classes).
const PIXEL_SIZE := 0.0144
## Body of the normal class at 0.7 m (user 2026-09-29: collision, depth, grass
## push and contact shadow follow the visible size); set_body_scale scales it
## per SlimeBrain size class.
const BODY_RADIUS := 0.27
const BODY_HEIGHT := 0.67
const CONTACT_SHADOW_SIZE := Vector2(0.46,0.23)
const PUSH_RADIUS := 0.29
## Share of its height the slime sinks into snow or sand at most: its eyes
## sit low on the body and stay free (GroundCoverField.SINK_META).
const COVER_SINK_SHARE := 0.1
## A lunge touches the player when the centres come within both body radii
## plus CONTACT_MARGIN (bodies collide, so the reach must exceed their sum).
const CONTACT_MARGIN := 0.27
## Footfall weight of the normal class (Footfalls: 1 is the Rifthollow).
const WEIGHT := 0.5
## Ground speed of its hops and of its lunge (m/s, times the clip's movement
## weight) and the gravity a slime killed in the air falls with (texels/s²).
const WALK_SPEED := 2.0
const ATTACK_SPEED := 4.0
const DEATH_FALL := 160.0
var data: Dictionary
var visual := AnimatedSprite3D.new()
var state := "idle"
var facing := "south"
var time_ms := 0.0
var height_px := 0.0
var dead := false
var falling_after_death := false
var fall_speed := 0.0
var moving := false
var desired_direction := Vector3.ZERO
var committed_direction := Vector3.ZERO
var attack_pending := false
var hit_ids := {}
var contact_targets: Array[Node3D] = []
var paused := false
var locomotion_enabled := true
var preview_loop := false
## Element colour (Entity.ELEMENT_TINTS) mapped through the palette ramp; flash 0..1 = hit flash.
var element_tint := Color.WHITE
var flash := 0.0
var eye_material := ShaderMaterial.new()
var marker_log: Array[String] = []
var sun_shadow: SpriteSunShadow
var contact_shadow: ContactShadow
var body_scale := 1.0
## Set by its driver (SlimeBrain, from the slime's ActorContact): the share of
## its speed the ground leaves it (wading) and the sprite's lift over the body
## while it falls down a drop or eases after a step (m).
var pace := 1.0
var ground_lift := 0.0
## (amount, from, element, push, attacker) -> float damage dealt: what a blow
## does to this slime (SlimeBrain.take_hit); unset: nothing.
var hit_handler: Callable
var body_radius := BODY_RADIUS
var capsule := CapsuleShape3D.new()
var body_shape := CollisionShape3D.new()

func _ready() -> void:
	# Stands in the ground cover (pushes and tramples it).
	add_to_group(GroundCoverField.ACTOR_GROUP)
	data = JSON.parse_string(FileAccess.get_file_as_string(DATA_ROOT+"library.json"))
	var clips := {}
	var paths := {}
	for clip: String in data.timing_ms:
		for direction: String in data.directions:
			var key := clip+"_"+direction
			clips[key] = {"fps":10.0,"loop":bool(data.loop[clip]),"frame_durations_ms":data.timing_ms[clip]}
			paths[key] = []
			for i in data.timing_ms[clip].size():
				paths[key].append(DATA_ROOT+clip+"/"+direction+"/frame_%02d.png" % i)
	visual.sprite_frames = AnimationSystem.build_image_sequences(clips,paths,Vector2(96,96))
	visual.scale = CardinalFacing.UPRIGHT_SCALE
	visual.offset = Vector2(0,24)
	visual.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	visual.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	visual.no_depth_test = false
	add_child(visual)
	# Upright (Y-axis) billboard like every other world sprite, lit by the
	# scene so it darkens at night; grey bands map onto the element ramp and
	# only the eyes keep a faint glow.
	eye_material.shader = RAMP_SHADER
	var ramp: Dictionary = data.get("palette_ramp",{})
	for key in ["lo","hi","dark","mid","white"]:
		if ramp.has(key): eye_material.set_shader_parameter("ramp_"+key,float(ramp[key]))
	for key in ["outline_max","eye_min"]:
		if ramp.has(key): eye_material.set_shader_parameter(key,float(ramp[key]))
	visual.material_override = eye_material
	sun_shadow = SpriteSunShadow.attach(visual)
	contact_shadow = ContactShadow.create(CONTACT_SHADOW_SIZE)
	add_child(contact_shadow)
	body_shape.shape = capsule
	add_child(body_shape)
	_apply_body()
	render_pose()

## Sprite, collision, depth, grass push and contact shadow at one scale
## (SlimeBrain size classes). Before _ready it is only stored; _ready applies it.
func set_body_scale(factor: float) -> void:
	body_scale = factor
	if contact_shadow!=null: _apply_body()

func _apply_body() -> void:
	body_radius = BODY_RADIUS*body_scale
	visual.pixel_size = PIXEL_SIZE*body_scale
	capsule.radius = body_radius
	capsule.height = maxf(body_radius*2.0,BODY_HEIGHT*body_scale)
	body_shape.position.y = capsule.height*0.5
	contact_shadow.base_size = CONTACT_SHADOW_SIZE*body_scale
	contact_shadow.follow(visual.position.y)
	# Sprite depth rule (A4): depth from the body capsule's front.
	eye_material.set_shader_parameter("depth_radius",body_radius)
	set_meta(GroundCoverField.DEPTH_RADIUS_META,body_radius)
	set_meta(GroundCoverField.PUSH_RADIUS_META,PUSH_RADIUS*body_scale)
	set_meta(GroundCoverField.SINK_META,capsule.height*COVER_SINK_SHARE)

## A blow met the body (WorldImpacts): its driver decides what it does.
func take_hit(amount: float, from: Vector3, element: String = "", push: float = 0.0, attacker: Node = null) -> float:
	return float(hit_handler.call(amount,from,element,push,attacker)) if hit_handler.is_valid() else 0.0

## Its footfall weight (Footfalls), grown with its size class.
func footfall_weight() -> float:
	return WEIGHT*body_scale

## Centre distance at which a lunge touches the player.
func contact_reach() -> float:
	return body_radius+PlayerScript.BODY_RADIUS+CONTACT_MARGIN

func duration_ms() -> float:
	var total := 0.0
	for t in data.timing_ms[state]: total += float(t)
	return total

func frame_at(t: float) -> int:
	var total := 0.0
	var times: Array = data.timing_ms[state]
	for i in times.size():
		total += float(times[i])
		if t<total: return i
	return times.size()-1

func begin(clip: String) -> void:
	state = clip
	time_ms = 0.0
	if clip=="attack":
		hit_ids.clear()
		committed_direction = desired_direction
		attack_pending = false
		marker_log.clear()
		emit_marker("anticipation")
	render_pose()

## Hit reaction: interrupts idle and walk on the ground only (user decision 2026-09-25).
func play_hurt() -> bool:
	if dead or not state in ["idle","walk","hurt"] or height_px>0.001 or not data.timing_ms.has("hurt"): return false
	begin("hurt")
	_sfx(&"sfx_cr_slime_hurt")
	return true

## Emerges from the ground; locomotion and attacks wait until it has finished.
func play_spawn() -> void:
	if dead or not data.timing_ms.has("spawn"): return
	height_px = 0.0
	begin("spawn")

func busy() -> bool:
	return state in ONE_SHOT_INTERRUPTS

func request_walk(direction: Vector3) -> void:
	if dead or not direction.is_finite(): return
	moving = direction.length_squared()>0.0001
	if moving: desired_direction = Vector3(direction.x,0,direction.z).normalized()
	if moving and state=="idle": begin("walk")
	if moving and state in ["idle","walk"]: update_facing(desired_direction)

func request_attack(direction: Vector3) -> bool:
	if dead or state=="attack" or attack_pending or not direction.is_finite() or direction.length_squared()<0.0001: return false
	desired_direction = Vector3(direction.x,0,direction.z).normalized()
	if desired_direction.is_zero_approx(): return false
	attack_pending = true
	if height_px<=0.001 and not busy():
		update_facing(desired_direction)
		begin("attack")
	return true

func update_facing(direction: Vector3) -> void:
	facing = OctantFacing.from_world(direction,facing)

func kill() -> void:
	if dead: return
	dead = true
	attack_pending = false
	moving = false
	hit_ids.clear()
	falling_after_death = height_px>0.001
	fall_speed = 0.0
	_sfx(&"sfx_cr_slime_death")
	if not falling_after_death: begin("death")

func hit_window(t: float) -> bool:
	return not dead and state=="attack" and t>=float(data.events.attack.active_start) and t<float(data.events.attack.active_end)

func register_hit(target: Node3D) -> bool:
	if not is_instance_valid(target) or not hit_window(time_ms) or hit_ids.has(target.get_instance_id()): return false
	hit_ids[target.get_instance_id()] = true
	contact_hit.emit(target)
	return true

func emit_marker(label: String) -> void:
	marker_log.append(label)
	marker_reached.emit(label)

func sample_height(t: float) -> float:
	var index := frame_at(t)
	var start := 0.0
	for i in index: start += float(data.timing_ms[state][i])
	var values: Array = data.height_px[state]
	var next_index := mini(index+1,values.size()-1)
	return lerpf(float(values[index]),float(values[next_index]),clampf((t-start)/float(data.timing_ms[state][index]),0,1))

func advance(delta: float) -> void:
	if paused or not is_finite(delta) or delta<=0: return
	if falling_after_death:
		fall_speed += DEATH_FALL*delta
		height_px = maxf(0,height_px-fall_speed*delta)
		visual.position.y = CardinalFacing.upright_metres(height_px,visual.pixel_size)+ground_lift
		if height_px<=0:
			falling_after_death = false
			begin("death")
		return
	var remaining := delta*1000.0
	var from := global_position
	# Split at timeline boundaries. Markers/contact intervals survive skipped renders.
	while remaining>0.00001:
		var finish := duration_ms()
		if time_ms>=finish-0.00001:
			if state=="death":
				render_pose()
				return
			if state=="attack" and preview_loop:
				begin("attack")
			elif attack_pending:
				update_facing(desired_direction)
				begin("attack")
			else:
				begin("walk" if moving else "idle")
			finish = duration_ms()
		var boundary := finish
		var frame_end := 0.0
		for t in data.timing_ms[state]:
			frame_end += float(t)
			if frame_end>time_ms+0.00001: boundary = minf(boundary,frame_end)
		if state=="attack":
			for key: String in data.events.attack:
				var moment := float(data.events.attack[key])
				if moment>time_ms+0.00001: boundary = minf(boundary,moment)
		var step_ms := minf(remaining,boundary-time_ms)
		if step_ms<=0: break
		var previous := global_position
		var direction := committed_direction if state=="attack" else desired_direction
		var weight := float(data.movement_weights[state][frame_at(time_ms)])
		if locomotion_enabled and not dead and not direction.is_zero_approx():
			var speed := (ATTACK_SPEED if state=="attack" else WALK_SPEED)*pace
			move_and_collide(direction*speed*weight*step_ms/1000.0)
		if hit_window(time_ms):
			for target in contact_targets:
				if not is_instance_valid(target): continue
				var nearest := Geometry3D.get_closest_point_to_segment(target.global_position,previous,global_position)
				if nearest.distance_to(target.global_position)<=contact_reach():
					register_hit(target)
					if dead:
						render_pose()
						return
		time_ms += step_ms
		remaining -= step_ms
		if state=="attack" and not dead:
			for key: String in data.events.attack:
				if is_equal_approx(time_ms,float(data.events.attack[key])): emit_marker(key)
		var airborne := height_px>0.001
		height_px = sample_height(time_ms)
		if not airborne and height_px>0.001: _sfx(&"sfx_cr_slime_hop")
		elif airborne and height_px<=0.001:
			_sfx(&"sfx_cr_slime_land")
			var falls := Footfalls.of(self)
			if falls!=null: falls.land(global_position,footfall_weight(),0.0,direction,Footfalls.CREATURE_STEP_DB)
		if attack_pending and state=="walk" and height_px<=0.001:
			update_facing(desired_direction)
			begin("attack")
	# The pace of this step, for what reads a body's speed (cover particles).
	velocity = Vector3(global_position.x-from.x,0.0,global_position.z-from.z)/delta
	render_pose()

## Positional creature sound (A8); silent outside a scene with an AudioDirector.
func _sfx(id: StringName) -> void:
	var audio := AudioDirector.of(self)
	if audio!=null: audio.play(id,global_position)

func render_pose() -> void:
	if data.is_empty(): return
	var animation := state+"_"+facing
	if not visual.sprite_frames.has_animation(animation): return
	visual.animation = animation
	visual.pause()
	visual.set_frame_and_progress(frame_at(time_ms),0)
	visual.position.y = CardinalFacing.upright_metres(height_px,visual.pixel_size)+ground_lift
	if sun_shadow!=null: sun_shadow.sync()
	if contact_shadow!=null: contact_shadow.follow(visual.position.y)
	eye_material.set_shader_parameter("frame_texture",visual.sprite_frames.get_frame_texture(animation,visual.frame))
	eye_material.set_shader_parameter("element_tint",element_tint)
	eye_material.set_shader_parameter("flash",flash)

func _physics_process(delta: float) -> void:
	advance(delta)
