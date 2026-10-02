class_name Moosling
extends CharacterBody3D
## Friendly M4 reference Entity: curious, cautious, tameable companion.
## Trust grows from calm proximity; E (interact) tames it once it trusts
## the player; a tamed Moosling follows. No attack, no damage.

signal tamed(moosling: Moosling)

enum State { IDLE, WANDER, CURIOUS, WARY, FOLLOW }
const STATE_NAMES := ["IDLE","WANDER","CURIOUS","WARY","FOLLOW"]
const Typography = preload("res://scripts/presentation/duskroot_typography.gd")
## Blender-pipeline rebuild (user decisions 2026-09-26): eight directions
## (OctantFacing), clips idle/walk/flee/curious/tame, library.json schema 2
## (tools/blender_pixel/characters/moosling/character.json is the source).
const DATA_ROOT := "res://assets/runtime/creatures/moosling/v3/"
const CRACK_SHADER := preload("res://art/shaders/character/dr_creature_crack_glow.gdshader")
const HALO_SHADER := preload("res://art/shaders/character/dr_creature_crack_halo.gdshader")
## World metres per texel (user 2026-09-29, prop stage: ~0.9 m tall beside the player).
const PIXEL_SIZE := 0.0105
## Waddle speed (m/s), scaled with the 0.9 m body (user 2026-09-29; was 1.1).
## Walk and flee play at the speed that keeps the feet planted (library.json
## ground_cycle_m per loop, user decision 2026-09-26); faster moves are capped
## at MAX_ANIMATION_RATE.
const WALK_SPEED := 0.58
## Moving away from a hectic player: kept when the body shrank (user
## 2026-09-29); the flee clip plays at MAX_ANIMATION_RATE until the A7 strides.
const FLEE_SPEED := 1.65
## Following a tamed player within FOLLOW_NEAR..FOLLOW_FAR: the old pace, kept
## so the companion keeps up; the walk clip plays at MAX_ANIMATION_RATE there.
const FOLLOW_SPEED := 1.1
## A wander leg gives up after this distance at WALK_SPEED (a timeout).
const WANDER_LEG_METRES := 5.5
## Fallback when library.json has no ground_cycle_m for a clip.
const WALK_CYCLE_METRES := 0.2205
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
## A companion rejoins the player by a jump through the rift only from really
## far away (user 2026-10-01: no teleporting otherwise): well beyond the
## screen. Blocked by a cliff or a wall, it waits FOLLOW_WAIT_SECONDS after
## FOLLOW_STUCK_SECONDS without progress, then tries again.
const FOLLOW_TELEPORT := 30.0
const FOLLOW_STUCK_SECONDS := 1.2
const FOLLOW_WAIT_SECONDS := 2.0
## Making less than this share of its pace toward the player counts as stuck.
const STUCK_SPEED_SHARE := 0.25
## Footfall weight (Footfalls: 1 is the Rifthollow).
const WEIGHT := 0.4
## Body at the 0.9 m size (user 2026-09-29: collision, depth, shadow and
## prompt follow the visible size).
const BODY_RADIUS := 0.16
const BODY_HEIGHT := 0.58
const CONTACT_SHADOW_SIZE := Vector2(0.29,0.15)
## Grass push radius: the default 0.5 m x the body's size ratio (0.525).
const PUSH_RADIUS := 0.26
const PROMPT_HEIGHT := 1.3

var entity: Entity
var data: Dictionary
var visual := AnimatedSprite3D.new()
var prompt: Label3D
var state := State.IDLE
## A8 sounds: startle, curiosity and joy on state changes, soft steps, murmurs.
var _voice := CreatureVoice.new({"WARY": &"sfx_cr_moos_startle", "CURIOUS": &"sfx_cr_moos_idle", "FOLLOW": &"sfx_cr_moos_happy"},
	&"sfx_cr_moos_walk",0.3,&"sfx_cr_moos_idle",PackedStringArray(["IDLE","WANDER"]),8.0,18.0)
var facing := "south"
var player: CharacterBody3D
var home := Vector3.ZERO
var trust := 0.0
var timer := 1.0
var wander_to := Vector3.ZERO
## Its ground, steps, water and lava (the rule of every mob).
var contact: ActorContact
var rng_state := 1
var stuck_time := 0.0
var wait_time := 0.0
var crack_material := ShaderMaterial.new()
var halo_material := ShaderMaterial.new()
var contact_shadow: ContactShadow
var sun_shadow: SpriteSunShadow
## One-shot joy jump after taming (clip "tame"); the body stays put meanwhile.
var tame_playing := false

func configure(record: Entity, local_player: CharacterBody3D, ground: Callable, seed_value: int) -> void:
	entity = record
	player = local_player
	contact = ActorContact.new(self,BODY_RADIUS,ground)
	Footfalls.follow(self,contact,WEIGHT)
	_voice.weight = WEIGHT
	rng_state = seed_value|1
	home = global_position

func _ready() -> void:
	# Stands in the ground cover (pushes and tramples it).
	add_to_group(GroundCoverField.ACTOR_GROUP)
	set_meta(GroundCoverField.DEPTH_RADIUS_META,BODY_RADIUS)
	set_meta(GroundCoverField.PUSH_RADIUS_META,PUSH_RADIUS)
	collision_layer = PhysicsLayers.MOBS
	collision_mask = PhysicsLayers.MOB_MASK
	data = JSON.parse_string(FileAccess.get_file_as_string(DATA_ROOT+"library.json"))
	var clips := {}
	var paths := {}
	for clip: String in data.timing_ms:
		for direction: String in data.directions:
			var key := clip+"_"+direction
			clips[key] = {"fps":10.0,"loop":bool(data.get("loop",{}).get(clip,true)),"frame_durations_ms":data.timing_ms[clip]}
			paths[key] = []
			for i in data.timing_ms[clip].size():
				paths[key].append(DATA_ROOT+clip+"/"+direction+"/frame_%02d.png" % i)
	visual.sprite_frames = SpriteAnimationSystem.build_image_sequences(clips,paths,Vector2(data.frame_size[0],data.frame_size[1]))
	visual.pixel_size = PIXEL_SIZE
	visual.scale = CardinalFacing.UPRIGHT_SCALE
	visual.centered = false
	visual.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	visual.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	visual.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	# Lit like the ground it stands on (WorldSpriteLight rule): at night the body
	# darkens; only the cracks glow in the element tint (lit pass + additive pixel
	# halo as next pass).
	crack_material.shader = CRACK_SHADER
	halo_material.shader = HALO_SHADER
	halo_material.set_shader_parameter("texel_size",Vector2(1.0/float(data.frame_size[0]),1.0/float(data.frame_size[1])))
	crack_material.next_pass = halo_material
	# Sprite depth rule (A4): depth from the body capsule's front.
	for pass_material: ShaderMaterial in [crack_material,halo_material]: pass_material.set_shader_parameter("depth_radius",BODY_RADIUS)
	visual.material_override = crack_material
	add_child(visual)
	sun_shadow = SpriteSunShadow.attach(visual)
	contact_shadow = ContactShadow.create(CONTACT_SHADOW_SIZE)
	add_child(contact_shadow)
	visual.animation_finished.connect(_on_animation_finished)
	visual.play("idle_south")
	_apply_pivot()
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = BODY_RADIUS
	capsule.height = BODY_HEIGHT
	shape.shape = capsule
	shape.position.y = BODY_HEIGHT*0.5
	add_child(shape)
	prompt = Label3D.new()
	prompt.font = Typography.LORE_BOLD
	prompt.font_size = 64
	prompt.pixel_size = 0.008
	prompt.outline_size = 12
	prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	prompt.no_depth_test = true
	prompt.position.y = PROMPT_HEIGHT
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
	tame_playing = visual.sprite_frames.has_animation("tame_"+facing)
	tamed.emit(self)
	return true

## Restores an already-tamed companion (save load) without the trust ritual.
func follow() -> void:
	state = State.FOLLOW
	entity.faction_id = "player_companion"

## A blow threw it back (WorldImpacts): it is no fighter and takes no
## damage, but a wild one is startled and flees.
func knocked(from: Vector3, push: float) -> void:
	contact.knock(from,push)
	if state!=State.FOLLOW: state = State.WARY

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
				timer = WANDER_LEG_METRES/WALK_SPEED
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
				speed = FLEE_SPEED
		State.FOLLOW:
			wait_time = maxf(0.0,wait_time-delta)
			if distance>FOLLOW_TELEPORT:
				# Straight below or above the player there is no direction: land south of it.
				var away := -to_player.normalized() if to_player.length_squared()>0.01 else Vector3.BACK
				global_position = player.global_position+away*FOLLOW_NEAR
				contact.reset()
				stuck_time = 0.0
				wait_time = 0.0
			elif stuck_time>FOLLOW_STUCK_SECONDS:
				stuck_time = 0.0
				wait_time = FOLLOW_WAIT_SECONDS
			elif wait_time>0.0:
				_face(to_player)
			elif distance>FOLLOW_FAR:
				move = to_player.normalized()
				speed = clampf(distance*1.2,WALK_SPEED,CATCH_UP_SPEED)
			elif distance>FOLLOW_NEAR:
				move = to_player.normalized()
				speed = FOLLOW_SPEED
			else:
				_face(to_player)
	if tame_playing or contact.lava_ahead(move): move = Vector3.ZERO
	speed *= contact.pace()
	# Ease into and out of motion instead of snapping to full speed.
	var target := contact.steer(Vector2(move.x,move.z)*speed)
	var eased := Vector2(velocity.x,velocity.z).move_toward(target,ACCELERATION*delta)
	velocity = Vector3(eased.x,0,eased.y)
	var before := global_position
	move_and_slide()
	# Real ground speed after the footing guard (plate edges are no collision).
	var travel := contact.guard(before)/delta
	# Cliffs, walls and doors: following into them makes no progress, and a
	# player on another level (upper floor, cliff top) is out of reach: the
	# companion waits there (FOLLOW_WAIT_SECONDS).
	var other_level := is_instance_valid(player) and absf(player.global_position.y-global_position.y)>MobFooting.CLIMB
	var blocked := state==State.FOLLOW and wait_time<=0.0 and ((distance>FOLLOW_FAR and travel.length()<speed*STUCK_SPEED_SHARE) or other_level)
	stuck_time = stuck_time+delta if blocked else 0.0
	if move.length_squared()>0.0:
		_face(move)
	contact.settle(delta,move)
	# In the air of a hop or a fall no step falls.
	_animate(move.length_squared()>0.0 or Vector2(travel.x,travel.z).length()>0.15,Vector2(travel.x,travel.z).length() if contact.air==ActorContact.Air.NONE else 0.0)
	prompt.visible = can_be_tamed()
	prompt.text = "[E]"
	prompt.modulate = Color("f6e7b8")

func _face(direction: Vector3) -> void:
	var before := facing
	facing = OctantFacing.from_world(direction,facing)
	if facing!=before: _apply_pivot()

## The feet stand on the ground in every direction: the pivot row differs per
## direction (library.json pivot_by_direction, from the rest frame).
func _apply_pivot() -> void:
	var pivot: Array = data.get("pivot_by_direction",{}).get(facing,data.pivot)
	# Sprite3D offsets use +y up: the pivot pixel sits on the ground.
	visual.offset = Vector2(-float(pivot[0]),-(float(data.frame_size[1])-float(pivot[1])))

func _clip_base(moving: bool) -> String:
	if tame_playing: return "tame"
	if moving: return "flee" if state==State.WARY and data.timing_ms.has("flee") else "walk"
	if state==State.CURIOUS and data.timing_ms.has("curious"): return "curious"
	return "idle"

func _animate(moving: bool, speed: float) -> void:
	_voice.update(self,STATE_NAMES[state],speed if moving else 0.0,get_physics_process_delta_time())
	var base := _clip_base(moving)
	var clip := base+"_"+facing
	if visual.animation!=clip:
		var keep := visual.frame if base=="tame" and visual.animation.begins_with("tame_") else 0
		visual.play(clip)
		visual.frame = keep
	# Walk and flee follow the real ground speed so the feet stay planted.
	var locomotion := base=="walk" or base=="flee"
	if locomotion:
		var cycle_seconds := 0.0
		var fps := maxf(1.0,visual.sprite_frames.get_animation_speed(clip))
		for index in range(visual.sprite_frames.get_frame_count(clip)):
			cycle_seconds += visual.sprite_frames.get_frame_duration(clip,index)/fps
		var metres := float(data.get("ground_cycle_m",{}).get(base,WALK_CYCLE_METRES))
		visual.speed_scale = clampf(speed/(metres/maxf(0.05,cycle_seconds)),0.5,MAX_ANIMATION_RATE)
	else:
		visual.speed_scale = 1.0

func _process(_delta: float) -> void:
	if data.is_empty() or visual.sprite_frames==null: return
	var clip := visual.animation
	# The game lifts the sprite for jumps (library.json height_px, game pixels).
	var heights: Array = data.get("height_px",{}).get(clip.get_slice("_",0),[])
	var jump := CardinalFacing.upright_metres(float(heights[visual.frame]),visual.pixel_size) if visual.frame<heights.size() else 0.0
	visual.position.y = jump+(contact.lift() if contact!=null else 0.0)
	if sun_shadow!=null: sun_shadow.sync()
	if contact_shadow!=null: contact_shadow.follow(visual.position.y)
	var texture := visual.sprite_frames.get_frame_texture(clip,visual.frame)
	var element := entity.primary_element if entity!=null else "nature"
	var tint: Color = Entity.ELEMENT_TINTS.get(element,Color.WHITE)
	for material in [crack_material,halo_material]:
		material.set_shader_parameter("frame_texture",texture)
		material.set_shader_parameter("element_tint",tint)

func _on_animation_finished() -> void:
	if visual.animation.begins_with("tame_"):
		tame_playing = false
