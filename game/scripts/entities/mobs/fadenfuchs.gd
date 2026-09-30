class_name Fadenfuchs
extends CharacterBody3D
## Fadenfuchs: shy wild fox (Blender-pipeline creature, user decisions
## 2026-09-26, tools/blender_pixel/characters/fadenfuchs/character.json).
## Wanders, rests (sit, sleep), pounces at mice, comes closer to a calm player,
## flees a hectic one and hops up or drops down terrain steps (jump, fall).
## Each individual carries its own element: the thread lines glow in the tint.
## Taming comes later as its own mechanic (user decision 2026-09-26); with it
## the companion behaviour (follow, attack against slimes, the tame clip). The
## clips are exported already and stay unused until then.

enum State { IDLE, WANDER, CURIOUS, WARY, REST, POUNCE }
const STATE_NAMES := ["IDLE","WANDER","CURIOUS","WARY","REST","POUNCE"]
const DATA_ROOT := "res://assets/runtime/creatures/fadenfuchs/v1/"
## Uniformly smaller render of the same master (70 %, user decision).
const JUVENILE_DATA_ROOT := "res://assets/runtime/creatures/fadenfuchs/v1_juvenile/"
const CRACK_SHADER := preload("res://art/shaders/character/dr_creature_crack_glow.gdshader")
const HALO_SHADER := preload("res://art/shaders/character/dr_creature_crack_halo.gdshader")
## character.json bands.thread (sRGB): the cream thread lines glow.
const THREAD_COLOUR := Vector3(250.0,242.0,214.0)
## World metres per texel (user 2026-09-29, prop stage: ~0.9 m to the tail
## tip beside the player; the juvenile's frames are 0.7 of that).
const PIXEL_SIZE := 0.0079
## Speeds (m/s). Walk and flee play at the rate that keeps the paws planted
## (library.json ground_cycle_m), capped at MAX_ANIMATION_RATE. The wander
## pace scaled with the 0.9 m body (user 2026-09-29; was 0.75), flee and
## pounce stayed.
const WANDER_SPEED := 0.3
## A wander leg gives up after this distance at WANDER_SPEED (a timeout).
const WANDER_LEG_METRES := 4.5
## Fallback when library.json has no ground_cycle_m for a clip (the walk).
const WALK_CYCLE_METRES := 0.1493
const FLEE_SPEED := 2.6
const JUVENILE_SPEED := 0.85
const MAX_ANIMATION_RATE := 3.5
const ACCELERATION := 9.0
const CURIOUS_RADIUS := 6.0
const COMFORT_DISTANCE := 3.0
const WARY_RADIUS := 5.5
const SAFE_DISTANCE := 9.0
## A sleeping fox only notices a calm player this close.
const WAKE_RADIUS := 2.5
## Rest and pounce choices when an idle spell ends (the rest wanders).
const SIT_CHANCE := 0.25
const SLEEP_CHANCE := 0.15
const POUNCE_CHANCE := 0.15
const POUNCE_SPEED := 3.0
## Terrain steps: mobs ray-snap over step faces (only cliffs collide). Rises
## of at least HOP_MIN are jumped (phases of the jump clip), drops fall with
## gravity; the fall clip plays from the clip's own min_height.
const HOP_MIN := 0.4
const HOP_MAX := 1.3
const HOP_CLEARANCE := 0.15
const HOP_LOOKAHEAD := 0.45
const GRAVITY := 24.0
## Body of an adult at the 0.9 m size, scaled by library.json variant_scale
## (user 2026-09-29: collision, depth and shadow follow the visible size).
const BODY_RADIUS := 0.13
const BODY_HEIGHT := 0.48
const CONTACT_SHADOW_SIZE := Vector2(0.28,0.13)
## Grass push radius: the default 0.5 m x the body's size ratio (0.395).
const PUSH_RADIUS := 0.2

var entity: Entity
var juvenile := false
var data: Dictionary
var visual := AnimatedSprite3D.new()
var state := State.IDLE
## A8 sounds: sniffing, flight and the pounce yip on state changes, paw
## steps, an occasional call.
var _voice := CreatureVoice.new({"WARY": &"sfx_cr_fox_flee", "CURIOUS": &"sfx_cr_fox_sniff", "POUNCE": &"sfx_cr_fox_idle"},
	&"sfx_cr_fox_step",0.45,&"sfx_cr_fox_idle",PackedStringArray(["IDLE","WANDER"]),14.0,30.0)
var facing := "south"
var player: CharacterBody3D
var home := Vector3.ZERO
var timer := 1.0
var wander_to := Vector3.ZERO
## (x, z, from_y) -> Dictionary: MobFooting ground (MobDirector.ground).
var ground_probe: Callable
var rng_state := 1
var crack_material := ShaderMaterial.new()
var halo_material := ShaderMaterial.new()
var contact_shadow: ContactShadow
var sun_shadow: SpriteSunShadow
## animation name -> [clip, source frame indices] (sit/sleep split into enter/loop)
var frame_maps: Dictionary = {}
## Rest: "sit" or "sleep"; phase "enter" -> "loop" -> "exit" (enter backwards).
var rest_kind := "sit"
var rest_phase := ""
var pounce_dir := Vector3.ZERO
## Vertical motion over steps: "" on the ground, "windup", "jump", "fall", "land".
var air := ""
var air_vy := 0.0
var air_time := 0.0
var air_start_y := 0.0
## Sprite height (world y) while hopping or falling; the body stays grounded.
var air_y := 0.0
var land_frames: Array = []
var land_elapsed := 0.0
var hop_motion := Vector3.ZERO
var body_radius := BODY_RADIUS

## Called before add_child (the juvenile flag picks the sprite set in _ready);
## the spawner sets `home` once the fox stands in the world.
func configure(record: Entity, local_player: CharacterBody3D, ground: Callable, seed_value: int, is_juvenile: bool = false) -> void:
	entity = record
	player = local_player
	ground_probe = ground
	rng_state = seed_value|1
	juvenile = is_juvenile

func _ready() -> void:
	# Stands in the ground cover (pushes and tramples it).
	add_to_group(GroundCoverField.ACTOR_GROUP)
	collision_layer = PhysicsLayers.MOBS
	collision_mask = PhysicsLayers.MOB_MASK
	var root := JUVENILE_DATA_ROOT if juvenile else DATA_ROOT
	data = JSON.parse_string(FileAccess.get_file_as_string(root+"library.json"))
	var clips := {}
	var paths := {}
	for clip: String in data.timing_ms:
		var durations: Array = data.timing_ms[clip]
		var phases: Dictionary = data.get("phases",{}).get(clip,{})
		var parts := {}
		if phases.has("enter") and phases.has("loop"):
			parts[clip+"_enter"] = [phases.enter,false]
			parts[clip+"_loop"] = [phases.loop,true]
		else:
			parts[clip] = [range(durations.size()),bool(data.get("loop",{}).get(clip,true))]
		for part: String in parts:
			var indices: Array = parts[part][0]
			frame_maps[part] = [clip,indices]
			for direction: String in data.directions:
				var key := part+"_"+direction
				clips[key] = {"fps":10.0,"loop":parts[part][1],"frame_durations_ms":indices.map(func(i) -> int: return int(durations[int(i)]))}
				paths[key] = indices.map(func(i) -> String: return root+clip+"/"+direction+"/frame_%02d.png" % int(i))
	visual.sprite_frames = SpriteAnimationSystem.build_image_sequences(clips,paths,Vector2(data.frame_size[0],data.frame_size[1]))
	visual.pixel_size = PIXEL_SIZE
	visual.scale = CardinalFacing.UPRIGHT_SCALE
	visual.centered = false
	visual.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	visual.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	visual.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	# Lit like the ground it stands on (WorldSpriteLight rule); only the thread
	# lines glow in the element tint (lit pass + additive pixel halo).
	crack_material.shader = CRACK_SHADER
	halo_material.shader = HALO_SHADER
	for material in [crack_material,halo_material]:
		material.set_shader_parameter("crack_colour",THREAD_COLOUR)
	halo_material.set_shader_parameter("texel_size",Vector2(1.0/float(data.frame_size[0]),1.0/float(data.frame_size[1])))
	halo_material.set_shader_parameter("halo_radius",1.0)
	crack_material.next_pass = halo_material
	visual.material_override = crack_material
	add_child(visual)
	sun_shadow = SpriteSunShadow.attach(visual)
	var scale_factor := float(data.get("variant_scale",1.0))
	contact_shadow = ContactShadow.create(CONTACT_SHADOW_SIZE*scale_factor)
	add_child(contact_shadow)
	visual.animation_finished.connect(_on_animation_finished)
	_play("idle")
	_apply_pivot()
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	body_radius = BODY_RADIUS*scale_factor
	capsule.radius = body_radius
	capsule.height = maxf(body_radius*2.0,BODY_HEIGHT*scale_factor)
	# Sprite depth rule (A4): depth from the body capsule's front; the ground
	# cover yields around the same radius.
	for material: ShaderMaterial in [crack_material,halo_material]: material.set_shader_parameter("depth_radius",body_radius)
	set_meta(GroundCoverField.DEPTH_RADIUS_META,body_radius)
	set_meta(GroundCoverField.PUSH_RADIUS_META,PUSH_RADIUS*scale_factor)
	shape.shape = capsule
	shape.position.y = capsule.height*0.5
	add_child(shape)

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

func _speed(base: float) -> float:
	return base*(JUVENILE_SPEED if juvenile else 1.0)

func _physics_process(delta: float) -> void:
	if entity==null: return
	var distance := _player_distance()
	var to_player := (player.global_position-global_position) if is_instance_valid(player) else Vector3.ZERO
	to_player.y = 0.0
	var hectic := distance<=WARY_RADIUS and _player_hectic()
	var move := Vector3.ZERO
	var speed := _speed(WANDER_SPEED)
	timer -= delta
	match state:
		State.IDLE, State.WANDER:
			if hectic:
				state = State.WARY
			elif distance<=CURIOUS_RADIUS:
				state = State.CURIOUS
			elif state==State.IDLE and timer<=0.0:
				_choose_idle_action()
			elif state==State.WANDER:
				var to_target := wander_to-global_position
				to_target.y = 0.0
				if to_target.length()<0.3 or timer<=0.0:
					state = State.IDLE
					timer = 2.0+_roll()*3.0
				else:
					move = to_target.normalized()
		State.REST:
			# Startled foxes bolt at once; otherwise they stand up first.
			if hectic:
				rest_phase = ""
				state = State.WARY
			elif rest_phase=="loop" and (timer<=0.0 or distance<=(WAKE_RADIUS if rest_kind=="sleep" else CURIOUS_RADIUS)):
				rest_phase = "exit"
				visual.play_backwards(rest_kind+"_enter_"+facing)
		State.POUNCE:
			var weights: Array = data.movement_weights.get("pounce",[])
			var source := _source_frame()
			if source<weights.size() and float(weights[source])>0.0:
				move = pounce_dir
				speed = _speed(POUNCE_SPEED)*float(weights[source])
		State.CURIOUS:
			if hectic:
				state = State.WARY
			elif distance>CURIOUS_RADIUS*1.3:
				state = State.IDLE
				timer = 1.0
			elif distance>COMFORT_DISTANCE:
				move = to_player.normalized()
				speed = _speed(WANDER_SPEED)*0.8
			else:
				_face(to_player)
		State.WARY:
			if distance>=SAFE_DISTANCE or (not _player_hectic() and distance>WARY_RADIUS):
				state = State.IDLE
				timer = 1.5
			else:
				move = -to_player.normalized()
				speed = _speed(FLEE_SPEED)
	if air=="windup" or air=="land": move = Vector3.ZERO
	var target := Vector2(move.x,move.z)*speed
	if air=="jump": target = Vector2(hop_motion.x,hop_motion.z)
	var eased := Vector2(velocity.x,velocity.z).move_toward(target,ACCELERATION*delta*(3.0 if state==State.POUNCE else 1.0))
	velocity = Vector3(eased.x,0,eased.y)
	var before := global_position
	move_and_slide()
	global_position.y = before.y
	# Real ground speed after the footing guard (plate edges are no collision).
	var travel := MobFooting.guard(self,before,body_radius,ground_probe)/delta
	if move.length_squared()>0.0 and state!=State.POUNCE:
		_face(move)
	_update_vertical(delta,move)
	_animate(move.length_squared()>0.0 or Vector2(travel.x,travel.z).length()>0.15,Vector2(travel.x,travel.z).length())

func _choose_idle_action() -> void:
	var roll := _roll()
	if roll<SIT_CHANCE:
		_start_rest("sit",8.0+_roll()*8.0)
	elif roll<SIT_CHANCE+SLEEP_CHANCE:
		_start_rest("sleep",18.0+_roll()*20.0)
	elif roll<SIT_CHANCE+SLEEP_CHANCE+POUNCE_CHANCE and data.timing_ms.has("pounce"):
		var angle := _roll()*TAU
		pounce_dir = Vector3(cos(angle),0,sin(angle))
		_face(pounce_dir)
		state = State.POUNCE
		_play("pounce",false,true)
	else:
		var angle := _roll()*TAU
		wander_to = home+Vector3(cos(angle),0,sin(angle))*(1.5+_roll()*4.0)
		state = State.WANDER
		timer = WANDER_LEG_METRES/WANDER_SPEED

func _start_rest(kind: String, seconds: float) -> void:
	if not frame_maps.has(kind+"_enter"): return
	state = State.REST
	rest_kind = kind
	rest_phase = "enter"
	timer = seconds
	_play(kind+"_enter",false,true)

func _face(direction: Vector3) -> void:
	var before := facing
	facing = OctantFacing.from_world(direction,facing)
	if facing!=before: _apply_pivot()

## The paws stand on the ground in every direction (library.json pivot_by_direction).
func _apply_pivot() -> void:
	var pivot: Array = data.get("pivot_by_direction",{}).get(facing,data.pivot)
	visual.offset = Vector2(-float(pivot[0]),-(float(data.frame_size[1])-float(pivot[1])))

func _ground_y(x: float, z: float) -> float:
	if not ground_probe.is_valid(): return global_position.y
	var hit: Dictionary = ground_probe.call(x,z,global_position.y)
	return float(hit.position.y) if hit.has("position") else global_position.y

## Steps: hop up rises of HOP_MIN..HOP_MAX ahead, fall down drops, snap the
## rest. The body stays on the ground; the sprite rises by air_y - ground.
func _update_vertical(delta: float, move: Vector3) -> void:
	var previous := global_position.y
	var here := _ground_y(global_position.x,global_position.z)
	global_position.y = here
	var phases: Dictionary = data.get("phases",{})
	match air:
		"":
			if move.length_squared()>0.0 and state!=State.POUNCE and phases.has("jump"):
				var ahead := global_position+move.normalized()*HOP_LOOKAHEAD*float(data.get("variant_scale",1.0))
				var rise := _ground_y(ahead.x,ahead.z)-here
				if rise>=HOP_MIN and rise<=HOP_MAX:
					air = "windup"
					air_time = 0.0
					air_y = here
					air_start_y = here
					air_vy = sqrt(2.0*GRAVITY*(rise+HOP_CLEARANCE))
					hop_motion = move.normalized()*maxf(1.6,Vector2(velocity.x,velocity.z).length())
					_hold_frame("jump",int(phases.jump.get("ground",[0,0])[0]))
					return
			if previous-here>=HOP_MIN:
				air = "fall"
				air_vy = 0.0
				air_time = 0.0
				air_y = previous
				air_start_y = previous
		"windup":
			air_y = here
			air_time += delta
			if air_time>=0.1:
				air = "jump"
				air_time = 0.0
		"jump", "fall":
			air_time += delta
			air_vy -= GRAVITY*delta
			air_y += air_vy*delta
			if air_vy<0.0 and air_y<=here:
				_land(here)
		"land":
			land_elapsed += delta
			air_y = here
	_air_frames()

func _land(ground_y: float) -> void:
	var phases: Dictionary = data.get("phases",{})
	var drop := air_start_y-ground_y
	air_y = ground_y
	land_frames = []
	if air=="jump":
		land_frames = phases.get("jump",{}).get("landing",[])
	elif phases.has("fall") and drop>=float(phases.fall.get("min_height",0.7)):
		land_frames = phases.fall.get("land_heavy" if drop>=float(phases.fall.get("heavy_height",2.0)) else "land_light",[])
	var clip := "jump" if air=="jump" else "fall"
	air = "land" if not land_frames.is_empty() else ""
	land_elapsed = 0.0
	if air=="land": _hold_frame(clip,int(land_frames[0]))

## Jump and fall frames follow the physics phase, not the clip timing.
func _air_frames() -> void:
	var phases: Dictionary = data.get("phases",{})
	if air=="jump":
		var p: Dictionary = phases.jump
		var frame := int(p.takeoff[0]) if air_time<0.1 else int(p.rise_hold)
		if absf(air_vy)<=float(p.get("apex_speed",1.4)): frame = int(p.apex)
		elif air_vy<0.0: frame = int(p.fall_hold)
		_hold_frame("jump",frame)
	elif air=="fall" and phases.has("fall"):
		var p: Dictionary = phases.fall
		# Short drops keep the walk; the fall clip starts after its delay.
		if air_start_y-global_position.y<float(p.get("min_height",0.7)) or air_time<float(p.get("start_delay",0.12)): return
		_hold_frame("fall",int(p.enter) if air_time<0.2 else int(p.hold))
	elif air=="land":
		var clip := visual.animation.get_slice("_",0)
		var durations: Array = data.timing_ms[clip]
		var t := land_elapsed
		for index in range(land_frames.size()):
			var source := int(land_frames[index])
			t -= float(durations[source])/1000.0
			if t<0.0:
				_hold_frame(clip,source)
				return
		air = ""

func _hold_frame(clip: String, source: int) -> void:
	var name := clip+"_"+facing
	if visual.animation!=name: visual.play(name)
	visual.pause()
	visual.frame = source

## Source frame index (library.json frame order) of the current animation frame.
func _source_frame() -> int:
	var part := visual.animation.trim_suffix("_"+facing)
	var entry: Array = frame_maps.get(part,["",[]])
	return int(entry[1][visual.frame]) if visual.frame<entry[1].size() else visual.frame

## A finished one-shot stays on its last frame until restart (pounce, rest enter).
func _play(part: String, keep_frame: bool = false, restart: bool = false) -> void:
	var name := part+"_"+facing
	if visual.animation==name and not restart and (visual.is_playing() or not visual.sprite_frames.get_animation_loop(name)): return
	var frame := visual.frame if keep_frame else 0
	visual.play(name)
	visual.frame = frame

func _animate(moving: bool, speed: float) -> void:
	_voice.update(self,STATE_NAMES[state],speed if moving and air=="" else 0.0,get_physics_process_delta_time())
	if air!="": return
	var part := "idle"
	match state:
		State.REST:
			if rest_phase=="exit":
				var exit_name := rest_kind+"_enter_"+facing
				if visual.animation!=exit_name: visual.play_backwards(exit_name)
				return
			part = rest_kind+("_loop" if rest_phase=="loop" else "_enter")
		State.POUNCE:
			part = "pounce"
		_:
			if moving: part = "flee" if state==State.WARY else "walk"
			elif state==State.CURIOUS: part = "curious"
	# A facing change mid-clip keeps the frame (pounce, rest enter).
	var keep := visual.animation.begins_with(part+"_") and part in ["pounce","sit_enter","sleep_enter"]
	_play(part,keep)
	if part=="walk" or part=="flee":
		var cycle_seconds := 0.0
		for ms in data.timing_ms[part]: cycle_seconds += float(ms)/1000.0
		var metres := float(data.get("ground_cycle_m",{}).get(part,WALK_CYCLE_METRES))
		visual.speed_scale = clampf(speed/(metres/maxf(0.05,cycle_seconds)),0.5,MAX_ANIMATION_RATE)
	else:
		visual.speed_scale = 1.0

func _process(_delta: float) -> void:
	if data.is_empty() or visual.sprite_frames==null: return
	var part := visual.animation.trim_suffix("_"+facing)
	var clip: String = frame_maps.get(part,[part,[]])[0]
	# The game lifts the sprite for the pounce (library.json height_px, game pixels).
	var heights: Array = data.get("height_px",{}).get(clip,[])
	var source := _source_frame()
	visual.position.y = CardinalFacing.upright_metres(float(heights[source]),visual.pixel_size) if air=="" and source<heights.size() else maxf(0.0,air_y-global_position.y)
	if sun_shadow!=null: sun_shadow.sync()
	if contact_shadow!=null: contact_shadow.follow(visual.position.y)
	var texture := visual.sprite_frames.get_frame_texture(visual.animation,visual.frame)
	var element := entity.primary_element if entity!=null else "nature"
	var tint: Color = Entity.ELEMENT_TINTS.get(element,Color.WHITE)
	for material in [crack_material,halo_material]:
		material.set_shader_parameter("frame_texture",texture)
		material.set_shader_parameter("element_tint",tint)

func _on_animation_finished() -> void:
	var part := visual.animation.trim_suffix("_"+facing)
	if state==State.REST and part==rest_kind+"_enter":
		if rest_phase=="enter":
			rest_phase = "loop"
			_play(rest_kind+"_loop")
		elif rest_phase=="exit":
			rest_phase = ""
			state = State.IDLE
			timer = 1.0+_roll()*2.0
	elif state==State.POUNCE and part=="pounce":
		state = State.IDLE
		timer = 1.0+_roll()*2.0
