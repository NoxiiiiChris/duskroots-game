class_name GroundCoverField
extends Node3D
## Drives the standing ground cover (GroundCover) for everything that walks
## through it (user 2026-09-28): the nearest actors push the tufts aside and
## flatten them, their steps leave a trail that stands up again over a few
## seconds, and moving actors on covered ground kick up the odd blade bit
## (the existing CPU particle system, like the tree leaves). Actors register
## themselves in ACTOR_GROUP (player, slime, fox, moosling).

const ACTOR_GROUP := "ground_cover_actors"
const MAX_ACTORS := 16
const MAX_TRAIL := 48
const ACTIVE_METRES := 30.0
## Push radius round a foot, trail stamp spacing and radius.
const PUSH_METRES := 0.5
const TRAIL_STEP := 0.35
const TRAIL_METRES := 0.4
const TRAIL_SECONDS := 5.0
## Blade bits: only above this speed, at most this many emitters.
const PARTICLE_SPEED := 0.6
const MAX_EMITTERS := 6

var world: GeneratedWorld
var _trail: Array[Vector4] = []
var _next_trail := 0
var _last_stamp: Dictionary = {}     # instance id -> Vector2
var _emitters: Dictionary = {}       # instance id -> CPUParticles3D
static var _bit_mesh: QuadMesh

func configure(owner_world: GeneratedWorld) -> void:
	world = owner_world
	# The world's catalogue (loading it again cost the first cover build ~15 ms).
	GroundCover.catalog = owner_world.props
	GroundCover.material()
	_trail.resize(MAX_TRAIL)
	_trail.fill(Vector4.ZERO)

func _process(_delta: float) -> void:
	if world==null: return
	var now := Time.get_ticks_msec()/1000.0
	var material := GroundCover.material()
	var focus: Vector3 = world.focus
	var actors: Array = []
	for node: Node in get_tree().get_nodes_in_group(ACTOR_GROUP):
		var actor := node as Node3D
		if actor==null or not actor.is_inside_tree() or not actor.visible: continue
		if Vector2(actor.global_position.x-focus.x,actor.global_position.z-focus.z).length()>ACTIVE_METRES: continue
		actors.append(actor)
	actors.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_squared_to(focus)<b.global_position.distance_squared_to(focus))
	var slots := PackedVector4Array()
	slots.resize(MAX_ACTORS)
	var shadows := PackedVector4Array()
	shadows.resize(MAX_ACTORS)
	var seen := {}
	for index in range(mini(actors.size(),MAX_ACTORS)):
		var actor: Node3D = actors[index]
		var feet := actor.global_position
		slots[index] = Vector4(feet.x,feet.y,feet.z,PUSH_METRES)
		# Its contact shadow (shrinks while airborne) falls on the grass.
		var shadow := actor.get("contact_shadow") as Node3D
		if shadow!=null and shadow.is_inside_tree() and shadow.visible:
			var at := shadow.global_position
			var scale := shadow.global_transform.basis.get_scale()
			shadows[index] = Vector4(at.x,at.z,scale.x*0.5,scale.z*0.5)
		var id := actor.get_instance_id()
		seen[id] = true
		var covered := on_cover(feet)
		var here := Vector2(feet.x,feet.z)
		if covered and (not _last_stamp.has(id) or (_last_stamp[id] as Vector2).distance_to(here)>=TRAIL_STEP):
			_last_stamp[id] = here
			_trail[_next_trail] = Vector4(feet.x,feet.z,now,TRAIL_METRES)
			_next_trail = (_next_trail+1)%MAX_TRAIL
		_blade_bits(actor,id,covered)
	for id: int in _emitters.keys():
		if not seen.has(id):
			(_emitters[id] as Node).queue_free()
			_emitters.erase(id)
	material.set_shader_parameter("actors",slots)
	material.set_shader_parameter("actor_shadows",shadows)
	material.set_shader_parameter("trail",PackedVector4Array(_trail))
	material.set_shader_parameter("now",now)
	material.set_shader_parameter("trail_seconds",TRAIL_SECONDS)

## True on ground that carries standing cover.
func on_cover(position: Vector3) -> bool:
	var cell := world.cell_at(position.x,position.z)
	if cell.is_empty() or str(cell.get("kind",""))!="ground": return false
	var surface: Array = TerrainPresenter.SURFACES.get(str(cell.get("biome","")),[""])
	return GroundCover.covers(str(surface[0]))

## A few blade bits at the feet of a moving actor on covered ground.
func _blade_bits(actor: Node3D, id: int, covered: bool) -> void:
	var speed := 0.0
	if actor is CharacterBody3D: speed = Vector2((actor as CharacterBody3D).velocity.x,(actor as CharacterBody3D).velocity.z).length()
	var emitter: CPUParticles3D = _emitters.get(id)
	var wanted := covered and speed>=PARTICLE_SPEED
	if emitter==null:
		if not wanted or _emitters.size()>=MAX_EMITTERS: return
		emitter = _make_emitter()
		add_child(emitter)
		_emitters[id] = emitter
	emitter.global_position = actor.global_position+Vector3(0.0,0.08,0.0)
	emitter.emitting = wanted

func _make_emitter() -> CPUParticles3D:
	var emitter := CPUParticles3D.new()
	emitter.name = "BladeBits"
	emitter.mesh = _bits()
	emitter.amount = 3
	emitter.lifetime = 0.8
	emitter.randomness = 1.0
	emitter.local_coords = false
	emitter.emitting = false
	emitter.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	emitter.emission_sphere_radius = 0.2
	emitter.direction = Vector3.UP
	emitter.spread = 55.0
	emitter.initial_velocity_min = 0.6
	emitter.initial_velocity_max = 1.3
	emitter.gravity = Vector3(0.0,-3.2,0.0)
	emitter.angular_velocity_min = -180.0
	emitter.angular_velocity_max = 180.0
	emitter.color = TerrainPresenter.SURFACES.grass[1]
	emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return emitter

## A 1x2 px blade bit in the grass tones (props' pixel grid).
static func _bits() -> QuadMesh:
	if _bit_mesh!=null: return _bit_mesh
	var image := Image.create(1,2,false,Image.FORMAT_RGBA8)
	image.set_pixel(0,0,Color("8cb45a"))
	image.set_pixel(0,1,Color("6c9745"))
	_bit_mesh = QuadMesh.new()
	_bit_mesh.size = Vector2(1.0,2.0)/GroundCover.PX_PER_METRE
	var material := StandardMaterial3D.new()
	material.albedo_texture = ImageTexture.create_from_image(image)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	material.alpha_scissor_threshold = 0.5
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_bit_mesh.material = material
	return _bit_mesh
