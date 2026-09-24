class_name SlimeMotion
extends CharacterBody3D
## Small externally driven presentation/motion adapter, no enemy AI or damage model.
signal marker_reached(name: String)
signal contact_hit(target: Node3D)

const AnimationSystem = preload("res://scripts/presentation/sprite_animation_system.gd")
const DATA_ROOT := "res://assets/runtime/creatures/slime/v2/"
const PIXEL_SIZE := 0.025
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
var tint := Color.WHITE
var eye_material := ShaderMaterial.new()
var marker_log: Array[String] = []
var sun_shadow: SpriteSunShadow
var contact_shadow: ContactShadow
## Centre distance at which a lunge touches a target; bodies now collide, so
## this must exceed the sum of both capsule radii (0.46 + 0.32).
const CONTACT_REACH := 1.05

func _ready() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string(DATA_ROOT+"library.json"))
	var clips := {}
	var paths := {}
	for clip: String in data.timing_ms:
		for direction: String in data.directions:
			var key := clip+"_"+direction
			clips[key] = {"fps":10.0,"loop":clip in ["idle","walk"],"frame_durations_ms":data.timing_ms[clip]}
			paths[key] = []
			for i in data.timing_ms[clip].size():
				paths[key].append(DATA_ROOT+clip+"/"+direction+"/frame_%02d.png" % i)
	visual.sprite_frames = AnimationSystem.build_image_sequences(clips,paths,Vector2(96,96))
	visual.pixel_size = PIXEL_SIZE
	visual.offset = Vector2(0,24)
	visual.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	visual.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	visual.no_depth_test = false
	add_child(visual)
	var shader := Shader.new()
	# Upright (Y-axis) billboard like every other world sprite, lit by the
	# scene so it darkens at night; only the eyes keep a faint glow.
	shader.code = "shader_type spatial; render_mode cull_disabled,depth_prepass_alpha,specular_disabled; uniform sampler2D frame_texture: source_color,filter_nearest; uniform vec4 body_tint: source_color=vec4(1.0); void vertex(){vec3 r=normalize(vec3(INV_VIEW_MATRIX[0].x,0.0,INV_VIEW_MATRIX[0].z)); vec3 u=vec3(0.0,1.0,0.0); MODELVIEW_MATRIX=VIEW_MATRIX*mat4(vec4(r,0.0),vec4(u,0.0),vec4(cross(r,u),0.0),MODEL_MATRIX[3]); MODELVIEW_NORMAL_MATRIX=mat3(MODELVIEW_MATRIX);} void fragment(){vec4 c=texture(frame_texture,UV); float eye=step(0.90,c.r); ALBEDO=mix(c.rgb*body_tint.rgb,c.rgb,eye); EMISSION=c.rgb*eye*0.35; ALPHA=c.a; ALPHA_SCISSOR_THRESHOLD=0.5;}"
	eye_material.shader = shader
	visual.material_override = eye_material
	sun_shadow = SpriteSunShadow.attach(visual)
	contact_shadow = ContactShadow.create(Vector2(0.8,0.4))
	add_child(contact_shadow)
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.46
	capsule.height = 0.95
	shape.shape = capsule
	shape.position.y = 0.48
	add_child(shape)
	render_pose()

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
	if height_px<=0.001:
		update_facing(desired_direction)
		begin("attack")
	return true

func update_facing(direction: Vector3) -> void:
	facing = CardinalFacing.from_world(direction,facing)

func kill() -> void:
	if dead: return
	dead = true
	attack_pending = false
	moving = false
	hit_ids.clear()
	falling_after_death = height_px>0.001
	fall_speed = 0.0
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
		fall_speed += 160.0*delta
		height_px = maxf(0,height_px-fall_speed*delta)
		visual.position.y = height_px*PIXEL_SIZE
		if height_px<=0:
			falling_after_death = false
			begin("death")
		return
	var remaining := delta*1000.0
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
			var speed := 4.0 if state=="attack" else 2.0
			move_and_collide(direction*speed*weight*step_ms/1000.0)
		if hit_window(time_ms):
			for target in contact_targets:
				if not is_instance_valid(target): continue
				var nearest := Geometry3D.get_closest_point_to_segment(target.global_position,previous,global_position)
				if nearest.distance_to(target.global_position)<=CONTACT_REACH:
					register_hit(target)
					if dead:
						render_pose()
						return
		time_ms += step_ms
		remaining -= step_ms
		if state=="attack" and not dead:
			for key: String in data.events.attack:
				if is_equal_approx(time_ms,float(data.events.attack[key])): emit_marker(key)
		height_px = sample_height(time_ms)
		if attack_pending and state=="walk" and height_px<=0.001:
			update_facing(desired_direction)
			begin("attack")
	render_pose()

func render_pose() -> void:
	if data.is_empty(): return
	var animation := state+"_"+facing
	if not visual.sprite_frames.has_animation(animation): return
	visual.animation = animation
	visual.pause()
	visual.set_frame_and_progress(frame_at(time_ms),0)
	visual.position.y = height_px*PIXEL_SIZE
	if sun_shadow!=null: sun_shadow.sync()
	if contact_shadow!=null: contact_shadow.follow(visual.position.y)
	eye_material.set_shader_parameter("frame_texture",visual.sprite_frames.get_frame_texture(animation,visual.frame))
	eye_material.set_shader_parameter("body_tint",tint)

func _physics_process(delta: float) -> void:
	advance(delta)
