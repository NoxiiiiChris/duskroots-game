class_name Moosling
extends CharacterBody3D
## Friendly M4 reference Entity: curious, cautious, tameable companion.
## Trust grows from calm proximity; E (interact) tames it once it trusts
## the player; a tamed Moosling follows. No attack, no damage.

signal tamed(moosling: Moosling)

enum State { IDLE, WANDER, CURIOUS, WARY, FOLLOW }
const Typography = preload("res://scripts/presentation/duskroot_typography.gd")
const DATA_ROOT := "res://assets/runtime/creatures/moosling/v3/"
const PIXEL_SIZE := 0.02
## Waddle speed (m/s). The walk loop shows WALK_CYCLE_METRES per loop
## (two ~8 px steps at 0.02 m/px), so it plays at ~3x at this speed and
## the feet stay planted; faster catch-up is capped at MAX_ANIMATION_RATE.
const WALK_SPEED := 1.1
const WALK_CYCLE_METRES := 0.32
const MAX_ANIMATION_RATE := 3.5
const CATCH_UP_SPEED := 4.4
const ACCELERATION := 9.0
const CURIOUS_RADIUS := 7.0
const COMFORT_DISTANCE := 2.4
const WARY_RADIUS := 5.0
const SAFE_DISTANCE := 7.5
const TRUST_RADIUS := 4.0
const TRUST_NEEDED := 10.0
const INTERACT_RADIUS := 2.6
const FOLLOW_NEAR := 2.0
const FOLLOW_FAR := 3.2
const FOLLOW_TELEPORT := 22.0
## A companion blocked by a cliff rejoins the player after this long.
const FOLLOW_STUCK_SECONDS := 1.2

var entity: Entity
var data: Dictionary
var visual := AnimatedSprite3D.new()
var prompt: Label3D
var state := State.IDLE
var facing := "south"
var player: CharacterBody3D
var home := Vector3.ZERO
var trust := 0.0
var timer := 1.0
var wander_to := Vector3.ZERO
var ground_probe: Callable
var rng_state := 1
var stuck_time := 0.0

func configure(record: Entity, local_player: CharacterBody3D, ground: Callable, seed_value: int) -> void:
	entity = record
	player = local_player
	ground_probe = ground
	rng_state = seed_value|1
	home = global_position

func _ready() -> void:
	collision_layer = PhysicsLayers.MOBS
	collision_mask = PhysicsLayers.CLIFFS|PhysicsLayers.SOLID_PROPS|PhysicsLayers.PLAYER
	data = JSON.parse_string(FileAccess.get_file_as_string(DATA_ROOT+"library.json"))
	var clips := {}
	var paths := {}
	for clip: String in data.timing_ms:
		for direction: String in data.directions:
			var key := clip+"_"+direction
			clips[key] = {"fps":10.0,"loop":true,"frame_durations_ms":data.timing_ms[clip]}
			paths[key] = []
			for i in data.timing_ms[clip].size():
				paths[key].append(DATA_ROOT+clip+"/"+direction+"/frame_%02d.png" % i)
	visual.sprite_frames = SpriteAnimationSystem.build_image_sequences(clips,paths,Vector2(data.frame_size[0],data.frame_size[1]))
	visual.pixel_size = PIXEL_SIZE
	visual.centered = false
	# Sprite3D offsets use +y up: the pivot pixel sits on the ground.
	visual.offset = Vector2(-float(data.pivot[0]),-(float(data.frame_size[1])-float(data.pivot[1])))
	visual.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	visual.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	visual.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	# Lit like the world: at night the Moosling darkens instead of glowing.
	visual.shaded = true
	add_child(visual)
	SpriteSunShadow.attach(visual)
	add_child(ContactShadow.create(Vector2(0.55,0.28)))
	visual.play("idle_south")
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 0.9
	shape.shape = capsule
	shape.position.y = 0.45
	add_child(shape)
	prompt = Label3D.new()
	prompt.font = Typography.LORE_BOLD
	prompt.font_size = 64
	prompt.pixel_size = 0.008
	prompt.outline_size = 12
	prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	prompt.no_depth_test = true
	prompt.position.y = 2.0
	prompt.visible = false
	add_child(prompt)

func is_tamed() -> bool:
	return state==State.FOLLOW

func can_be_tamed() -> bool:
	return not is_tamed() and trust>=TRUST_NEEDED and _player_distance()<=INTERACT_RADIUS

func tame() -> bool:
	if not can_be_tamed(): return false
	state = State.FOLLOW
	entity.faction_id = "player_companion"
	entity.entity_revision += 1
	tamed.emit(self)
	return true

## Restores an already-tamed companion (save load) without the trust ritual.
func follow() -> void:
	state = State.FOLLOW
	entity.faction_id = "player_companion"

func _roll() -> float:
	rng_state ^= rng_state<<13
	rng_state ^= rng_state>>7
	rng_state ^= rng_state<<17
	return float(absi(rng_state)%10000)/10000.0

func _player_distance() -> float:
	if not is_instance_valid(player): return INF
	return Vector2(player.global_position.x-global_position.x,player.global_position.z-global_position.z).length()

func _player_hectic() -> bool:
	return is_instance_valid(player) and player.has_method("sprinting") and player.sprinting() or (is_instance_valid(player) and player.get("attack_active")==true)

func _physics_process(delta: float) -> void:
	if entity==null: return
	var distance := _player_distance()
	var to_player := (player.global_position-global_position) if is_instance_valid(player) else Vector3.ZERO
	to_player.y = 0.0
	var move := Vector3.ZERO
	var speed := WALK_SPEED
	timer -= delta
	if state!=State.FOLLOW:
		if distance<=TRUST_RADIUS and not _player_hectic():
			trust = minf(TRUST_NEEDED*1.5,trust+delta)
		elif distance<=WARY_RADIUS and _player_hectic():
			trust = maxf(0.0,trust-delta*2.0)
	match state:
		State.IDLE, State.WANDER:
			if distance<=WARY_RADIUS and _player_hectic():
				state = State.WARY
			elif distance<=CURIOUS_RADIUS:
				state = State.CURIOUS
			elif state==State.IDLE and timer<=0.0:
				var angle := _roll()*TAU
				wander_to = home+Vector3(cos(angle),0,sin(angle))*(1.0+_roll()*3.0)
				state = State.WANDER
				timer = 5.0
			elif state==State.WANDER:
				var to_target := wander_to-global_position
				to_target.y = 0.0
				if to_target.length()<0.3 or timer<=0.0:
					state = State.IDLE
					timer = 2.0+_roll()*3.0
				else:
					move = to_target.normalized()
		State.CURIOUS:
			if _player_hectic() and distance<=WARY_RADIUS:
				state = State.WARY
			elif distance>CURIOUS_RADIUS*1.3:
				state = State.IDLE
				timer = 1.0
			elif distance>COMFORT_DISTANCE:
				move = to_player.normalized()
				speed = WALK_SPEED*0.7
			else:
				_face(to_player)
		State.WARY:
			if distance>=SAFE_DISTANCE or (not _player_hectic() and distance>WARY_RADIUS):
				state = State.IDLE
				timer = 1.5
			else:
				move = -to_player.normalized()
				speed = WALK_SPEED*1.5
		State.FOLLOW:
			if distance>FOLLOW_TELEPORT or stuck_time>FOLLOW_STUCK_SECONDS:
				stuck_time = 0.0
				global_position = player.global_position-to_player.normalized()*FOLLOW_NEAR
			elif distance>FOLLOW_FAR:
				move = to_player.normalized()
				speed = clampf(distance*1.2,WALK_SPEED,CATCH_UP_SPEED)
			elif distance>FOLLOW_NEAR:
				move = to_player.normalized()
				speed = WALK_SPEED
			else:
				_face(to_player)
	# Ease into and out of motion instead of snapping to full speed.
	var target := Vector2(move.x,move.z)*speed
	var eased := Vector2(velocity.x,velocity.z).move_toward(target,ACCELERATION*delta)
	velocity = Vector3(eased.x,0,eased.y)
	move_and_slide()
	# Terraces: following into a cliff face makes no progress, so it catches up.
	var blocked := state==State.FOLLOW and distance>FOLLOW_FAR and get_real_velocity().length()<speed*0.25
	stuck_time = stuck_time+delta if blocked else 0.0
	if move.length_squared()>0.0:
		_face(move)
	_snap_to_ground()
	var ground := get_real_velocity()
	_animate(move.length_squared()>0.0 or Vector2(ground.x,ground.z).length()>0.15,Vector2(ground.x,ground.z).length())
	prompt.visible = can_be_tamed()
	prompt.text = "[E]"
	prompt.modulate = Color("f6e7b8")

func _face(direction: Vector3) -> void:
	facing = CardinalFacing.from_world(direction,facing)

func _animate(moving: bool, speed: float) -> void:
	var clip := ("walk_" if moving else "idle_")+facing
	if visual.animation!=clip:
		visual.play(clip)
	# Playback follows the real ground speed so the waddle matches the travel.
	var cycle_seconds := 0.0
	var fps := maxf(1.0,visual.sprite_frames.get_animation_speed(clip))
	for index in range(visual.sprite_frames.get_frame_count(clip)):
		cycle_seconds += visual.sprite_frames.get_frame_duration(clip,index)/fps
	visual.speed_scale = clampf(speed/(WALK_CYCLE_METRES/maxf(0.05,cycle_seconds)),0.5,MAX_ANIMATION_RATE) if moving else 1.0

func _snap_to_ground() -> void:
	if not ground_probe.is_valid(): return
	var hit: Dictionary = ground_probe.call(global_position.x,global_position.z)
	if not hit.is_empty():
		global_position.y = float(hit.position.y)
