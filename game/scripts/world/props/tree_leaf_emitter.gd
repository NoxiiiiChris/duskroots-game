class_name TreeLeafEmitter
extends CPUParticles3D
## Leaves falling from one tree crown (user feedback 2026-09-23: leaves come
## FROM trees, not from a box around the camera). A few world-space particles
## spawn inside the crown and drift down with the wind. Child of its prop, so
## it is freed with the chunk; WindParticles only switches emitting on near
## the view focus.

const GROUP := "tree_leaf_emitters"
## Particle groups that are leaves (the rest stays ambient in WindParticles).
const LEAF_GROUPS := ["leaf_green","leaf_orange","leaf_red","needle","petal"]
const PX_PER_METRE := 24.0
const ACTIVE_METRES := 22.0
## A shaken crown drops this many leaves at once (burst).
const BURST_LEAVES := 8
static var _meshes: Dictionary = {}   # texture path -> QuadMesh

## Leaf group for a tree in a biome, or "" when the biome has no leaves.
static func group_for(catalog: WorldPropCatalog, biome: String) -> String:
	var entry: Dictionary = catalog.biomes.get(biome,{}) if catalog!=null else {}
	for group: String in entry.get("particles",[]):
		if group in LEAF_GROUPS and catalog.particles.has(group): return group
	return ""

## Emitter for a tree prop placed at world (x, z); null without leaves.
static func create(prop: Dictionary, catalog: WorldPropCatalog, biome: String, x: float, z: float) -> TreeLeafEmitter:
	if prop.get("category","")!="tree": return null
	var group := group_for(catalog,biome)
	if group.is_empty(): return null
	var textures: Array = catalog.particles[group]
	if textures.is_empty(): return null
	var sprite: Texture2D = prop.texture
	var metres := Vector2(sprite.get_width()*float(prop.pixel_size),sprite.get_height()*WorldPropScatter.row_metres(prop))
	var pick := absi(hash(Vector2i(roundi(x*10.0),roundi(z*10.0))))
	var emitter := TreeLeafEmitter.new()
	emitter.name = "Leaves"
	emitter.add_to_group(GROUP)
	emitter.mesh = _mesh(textures[pick%textures.size()])
	emitter.amount = 3
	emitter.lifetime = 6.0
	emitter.randomness = 1.0
	emitter.local_coords = false
	emitter.emitting = false
	emitter.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	emitter.emission_sphere_radius = maxf(0.3,metres.x*0.3)
	emitter.position = Vector3(0.0,metres.y*0.68,0.0)
	emitter.direction = WindParticles.WIND
	emitter.spread = 35.0
	emitter.initial_velocity_min = 0.15
	emitter.initial_velocity_max = 0.5
	emitter.gravity = Vector3(0.0,-0.45,0.0)
	emitter.angular_velocity_min = -100.0
	emitter.angular_velocity_max = 100.0
	var curve := Curve.new()
	curve.add_point(Vector2(0.0,0.0))
	curve.add_point(Vector2(0.1,1.0))
	curve.add_point(Vector2(0.85,1.0))
	curve.add_point(Vector2(1.0,0.0))
	emitter.scale_amount_curve = curve
	emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return emitter

## The crown was shaken: a handful of leaves come down at once.
func burst() -> void:
	var shower := duplicate() as CPUParticles3D
	shower.remove_from_group(GROUP)
	shower.amount = BURST_LEAVES
	shower.one_shot = true
	shower.explosiveness = 1.0
	get_parent().add_child(shower)
	shower.global_position = global_position
	shower.finished.connect(shower.queue_free)
	shower.emitting = true

static func _mesh(texture: Texture2D) -> QuadMesh:
	var key: Variant = texture.resource_path if not texture.resource_path.is_empty() else texture.get_instance_id()
	if _meshes.has(key): return _meshes[key]
	var quad := QuadMesh.new()
	quad.size = Vector2(texture.get_width(),texture.get_height())/PX_PER_METRE
	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	material.alpha_scissor_threshold = 0.5
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = material
	_meshes[key] = quad
	return quad
