class_name WorldRoot
extends Node3D
## Explicit bounded bootstrap; no content or generation is implied.

const GROUP := "world_root"
const SPAWN := TerracedWorldGenerator.SPAWN
const BOUNDS := Vector4(-24, 24, -22, 20)
const SURFACE_SIZE := Vector3(52, 1, 48)
var generation_config := WorldGenerationConfig.new()
var chunk_manager := ChunkManager.new(generation_config)
var origin_address := WorldAddress.from_cells("overworld",0,0,"ground",generation_config)

func configure_substrate(value: Variant) -> bool:
	# Only while empty: never silently discard a live lifecycle on config change.
	if chunk_manager.live_count()!=0: return false
	var settings := WorldGenerationConfig.from_data(value)
	if settings==null: return false
	generation_config = settings
	chunk_manager = ChunkManager.new(settings)
	origin_address = WorldAddress.from_cells("overworld",0,0,"ground",settings)
	return true

func spawn_point() -> Vector3:
	return SPAWN

func play_bounds() -> Vector4:
	return BOUNDS

func is_ready_for_play() -> bool:
	return true

func set_focus(_position: Vector3) -> void:
	pass

func set_night_factor(_value: float) -> void:
	pass

func prepare_spawn_for(_player: CharacterBody3D) -> void:
	pass

func has_ground(_position: Vector3) -> bool:
	return true

## Gait under the feet (GeneratedWorld: WorldGait).
func gait_at(_position: Vector3) -> String:
	return ""

func water_level_at(_position: Vector3) -> float:
	return NAN

## Inside lava (GeneratedWorld has it; a plain world has none).
func lava_at(_position: Vector3) -> bool:
	return false

## The water a swimmer swims in (FishSwim): water_level_at's surface, NAN
## without water and in lava (GeneratedWorld reads the two together).
func swim_level_at(position: Vector3) -> float:
	var level := water_level_at(position)
	return NAN if is_nan(level) or lava_at(position) else level

## The world of the scene tree `node` lives in, or null (tools, stages).
static func of(node: Node) -> WorldRoot:
	if node==null or not node.is_inside_tree(): return null
	return node.get_tree().get_first_node_in_group(GROUP) as WorldRoot

func _ready() -> void:
	name = "WorldRoot"
	add_to_group(GROUP)
	var floor_body := StaticBody3D.new()
	floor_body.name = "BootstrapSurface"
	floor_body.position.y = -0.5
	add_child(floor_body)
	var shape := BoxShape3D.new()
	shape.size = SURFACE_SIZE
	var collision := CollisionShape3D.new()
	collision.name = "GroundCollision"
	collision.shape = shape
	floor_body.add_child(collision)
	var mesh := BoxMesh.new()
	mesh.size = SURFACE_SIZE
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("707b72")
	material.roughness = 1.0
	mesh.material = material
	var surface := MeshInstance3D.new()
	surface.name = "NeutralSurface"
	surface.mesh = mesh
	floor_body.add_child(surface)
