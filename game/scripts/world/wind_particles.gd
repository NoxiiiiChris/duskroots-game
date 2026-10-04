class_name WindParticles
extends Node3D
## Subtle ambient particles around the view focus. The biome under the focus
## picks the particle groups from the biome registry (seeds, snow, dust;
## fireflies or wisps at night). Leaves fall from tree crowns instead
## (TreeLeafEmitter) and spray rises at waterfalls (WaterfallSpray); this
## node only switches those on near the focus.
## The box emitter stays world-anchored and jumps in whole SNAP_METRES steps,
## so live particles are never dragged along with the view; emitters are
## rebuilt only when the biome's group set changes. Few particles,
## pixel-exact size (24 px per metre), nearest filtering, no shadows.

const FOLLOW_SECONDS := 0.75
const SNAP_METRES := 8.0
const PX_PER_METRE := 24.0
const EXTENT := Vector3(15.0,4.0,15.0)
const TEXTURES_PER_GROUP := 3
const WIND := Vector3(1.0,0.0,0.35)
## Emitter groups switched on near the focus -> their radius (m).
const LOCAL_EMITTERS := {TreeLeafEmitter.GROUP:TreeLeafEmitter.ACTIVE_METRES,WaterfallSpray.GROUP:WaterfallSpray.ACTIVE_METRES,
	MeetSteam.GROUP:MeetSteam.ACTIVE_METRES}
## Motion per group: [amount per texture, gravity y, speed, spin, glows].
const MOTION := {
	"leaf_green":[3,-0.35,1.3,1.6,false],"leaf_orange":[3,-0.35,1.3,1.6,false],"leaf_red":[3,-0.35,1.3,1.6,false],
	"petal":[3,-0.25,1.1,2.0,false],"needle":[2,-0.5,1.0,2.4,false],"seed":[2,0.05,1.4,0.6,false],
	"dust":[3,0.0,1.8,0.0,false],"snow":[6,-0.7,0.6,0.4,false],
	"firefly":[3,0.05,0.25,0.0,true],"wisp":[3,0.08,0.2,0.0,true],
	"spark_blue":[3,0.1,0.3,0.0,true],"spark_purple":[3,0.1,0.3,0.0,true],"ember":[2,0.3,0.4,0.0,true],
}

var world: GeneratedWorld
var catalog: WorldPropCatalog
var night := 0.0
var active: PackedStringArray = []
var _emitters: Dictionary = {}   # group -> Array[CPUParticles3D]
var _timer := 0.0

func configure(owner_world: GeneratedWorld, props: WorldPropCatalog) -> void:
	world = owner_world
	catalog = props

func set_night_factor(value: float) -> void:
	night = clampf(value,0.0,1.0)

## Groups for a biome at the current time of day.
func groups_for(biome: String) -> PackedStringArray:
	var entry: Dictionary = catalog.biomes.get(biome,{}) if catalog!=null else {}
	if entry.is_empty(): return PackedStringArray()
	var result: PackedStringArray = entry.night_particles if night>0.5 else entry.particles
	var available := PackedStringArray()
	for group: String in result:
		if catalog.particles.has(group) and MOTION.has(group) and group not in TreeLeafEmitter.LEAF_GROUPS: available.append(group)
	return available

func _process(delta: float) -> void:
	if world==null: return
	var snapped := Vector3(snappedf(world.focus.x,SNAP_METRES),0.0,snappedf(world.focus.z,SNAP_METRES))
	if not global_position.is_equal_approx(snapped): global_position = snapped
	_timer -= delta
	if _timer>0.0: return
	_timer = FOLLOW_SECONDS
	update_local_emitters()
	var cell := world.cell_at(world.focus.x,world.focus.z)
	var wanted := groups_for(str(cell.get("biome","")))
	if wanted==active: return
	active = wanted
	for group: String in _emitters:
		for emitter: CPUParticles3D in _emitters[group]: emitter.emitting = group in wanted
	for group: String in wanted:
		if not _emitters.has(group): _emitters[group] = _build(group)
		for emitter: CPUParticles3D in _emitters[group]: emitter.emitting = true

## Tree crowns and waterfalls near the focus shed leaves and spray; distant
## ones stay idle.
func update_local_emitters() -> void:
	if not is_inside_tree(): return
	for group: String in LOCAL_EMITTERS:
		var limit := float(LOCAL_EMITTERS[group])*float(LOCAL_EMITTERS[group])
		for node: Node in get_tree().get_nodes_in_group(group):
			var emitter := node as CPUParticles3D
			if emitter==null: continue
			var offset := emitter.global_position-world.focus
			emitter.emitting = offset.x*offset.x+offset.z*offset.z<limit

func _build(group: String) -> Array[CPUParticles3D]:
	var result: Array[CPUParticles3D] = []
	var textures: Array = catalog.particles[group]
	var motion: Array = MOTION[group]
	for index in range(mini(TEXTURES_PER_GROUP,textures.size())):
		# Spread the picks over the group's variety deterministically.
		var texture: Texture2D = textures[index*textures.size()/TEXTURES_PER_GROUP]
		var emitter := CPUParticles3D.new()
		emitter.name = "%s_%d" % [group,index]
		emitter.amount = int(motion[0])
		emitter.lifetime = 7.0
		# Built once per group; preprocess fills the box without re-running on moves.
		emitter.preprocess = 7.0
		emitter.randomness = 1.0
		emitter.local_coords = false
		emitter.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		emitter.emission_box_extents = EXTENT
		emitter.position = Vector3(-4.0,EXTENT.y*0.6,-2.0)
		emitter.direction = WIND
		emitter.spread = 20.0
		emitter.initial_velocity_min = float(motion[2])*0.6
		emitter.initial_velocity_max = float(motion[2])
		emitter.gravity = Vector3(0.0,float(motion[1]),0.0)
		emitter.angular_velocity_min = -float(motion[3])*60.0
		emitter.angular_velocity_max = float(motion[3])*60.0
		# Fade in/out by scale so particles never pop in at full size.
		var curve := Curve.new()
		curve.add_point(Vector2(0.0,0.0))
		curve.add_point(Vector2(0.12,1.0))
		curve.add_point(Vector2(0.85,1.0))
		curve.add_point(Vector2(1.0,0.0))
		emitter.scale_amount_curve = curve
		var quad := QuadMesh.new()
		quad.size = Vector2(texture.get_width(),texture.get_height())/PX_PER_METRE
		var material := StandardMaterial3D.new()
		material.albedo_texture = texture
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		material.alpha_scissor_threshold = 0.5
		material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		# Fireflies, wisps and sparks glow; leaves and snow take scene light.
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if motion[4] else BaseMaterial3D.SHADING_MODE_PER_PIXEL
		quad.material = material
		emitter.mesh = quad
		emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(emitter)
		result.append(emitter)
	return result
