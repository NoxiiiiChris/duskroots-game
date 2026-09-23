extends Node3D

const CONE_SHADER := preload("res://art/shaders/lighting/dr_lighting_flashlight_cone.gdshader")
const GROUND_HEIGHT := 0.04
const MAX_AIM_DISTANCE := 9.0
const CONE_WIDTH := 1.8
const FADE_SPEED := 9.0

var owner_app: Node
var player: Node3D
var camera: Camera3D
var cone: MeshInstance3D
var cone_material: ShaderMaterial
var target := Vector3.ZERO
var requested_intensity := 0.0
var current_intensity := 0.0

func _ready() -> void:
	cone = MeshInstance3D.new()
	cone.name = "DuskrootFlashlightFallback"
	var mesh := QuadMesh.new()
	mesh.size = Vector2(CONE_WIDTH, 1.0)
	cone.mesh = mesh
	cone_material = ShaderMaterial.new()
	cone_material.shader = CONE_SHADER
	cone.material_override = cone_material
	cone.rotation.x = -PI / 2.0
	cone.visible = false
	add_child(cone)

func configure(app_node: Node, followed_player: Node3D, active_camera: Camera3D) -> void:
	owner_app = app_node
	player = followed_player
	camera = active_camera
	if player != null:
		target = player.global_position + Vector3(0, GROUND_HEIGHT, -1)

func set_night_factor(value: float) -> void:
	requested_intensity = clampf(value, 0.0, 1.0)

func _process(delta: float) -> void:
	if player == null or camera == null or owner_app == null:
		return
	var blocked := not bool(owner_app.get("started")) or bool(owner_app.get("menu_open"))
	var desired := 0.0 if blocked else requested_intensity
	current_intensity = lerpf(current_intensity, desired, 1.0 - exp(-FADE_SPEED * delta))
	if current_intensity < 0.01:
		cone.visible = false
		return
	update_aim_from_viewport(get_viewport().get_mouse_position())
	update_fallback_geometry()
	cone.visible = true
	cone_material.set_shader_parameter("opacity", 0.16 * current_intensity)

func update_aim_from_viewport(screen_position: Vector2) -> bool:
	if camera == null or player == null:
		return false
	var ray_origin := camera.project_ray_origin(screen_position)
	var ray_direction := camera.project_ray_normal(screen_position)
	if absf(ray_direction.y) < 0.001:
		return false
	var distance := (GROUND_HEIGHT - ray_origin.y) / ray_direction.y
	if distance <= 0.0:
		return false
	var hit := ray_origin + ray_direction * distance
	var offset := hit - player.global_position
	offset.y = 0.0
	if offset.length_squared() < 0.04:
		return false
	if offset.length() > MAX_AIM_DISTANCE:
		offset = offset.normalized() * MAX_AIM_DISTANCE
	target = player.global_position + offset
	target.y = GROUND_HEIGHT
	return true

func update_fallback_geometry() -> void:
	var offset := target - player.global_position
	offset.y = 0.0
	var distance := maxf(offset.length(), 0.2)
	cone.global_position = player.global_position + Vector3(0, GROUND_HEIGHT + 0.01, 0) + offset * 0.5
	cone.scale = Vector3(1.0, distance, 1.0)
	cone.rotation = Vector3(-PI / 2.0, atan2(offset.x, offset.z), 0.0)
