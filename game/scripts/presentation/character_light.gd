extends Node3D

const GLOW_SHADER := preload("res://art/shaders/character/dr_character_glow.gdshader")
const LIGHT_COLOR := Color("ffd08a")
const GLOW_COLOR := Color(1.0,0.56,0.20,0.18)

var target_height := 1.9
var light_energy := 0.50
var omni: OmniLight3D
var halo: MeshInstance3D
var halo_material: ShaderMaterial
var halo_enabled := true

func configure(height: float = 1.9, energy: float = 0.50, enable_halo: bool = true) -> void:
	target_height = height
	light_energy = energy
	halo_enabled = enable_halo
	if is_inside_tree():
		apply_settings()

func _ready() -> void:
	# Its halo turns to the camera each frame: drawn as placed on its actor (PhysicsRate).
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	omni = OmniLight3D.new()
	omni.name = "WarmCharacterLight"
	omni.light_color = LIGHT_COLOR
	omni.shadow_enabled = false
	add_child(omni)

	if halo_enabled:
		halo = MeshInstance3D.new()
		halo.name = "CharacterGlow"
		var quad := QuadMesh.new()
		quad.size = Vector2(2.8,2.8)
		halo.mesh = quad
		halo_material = ShaderMaterial.new()
		halo_material.shader = GLOW_SHADER
		halo_material.set_shader_parameter("glow_color",GLOW_COLOR)
		halo.material_override = halo_material
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		halo.position = Vector3(0,1.0,0)
		add_child(halo)
	apply_settings()

func _process(_delta: float) -> void:
	if halo==null:
		return
	var camera := get_viewport().get_camera_3d()
	if camera!=null:
		# QuadMesh faces +Z; point its front toward the active camera while
		# keeping the halo independent from the animated actor sprite.
		halo.look_at(halo.global_position*2.0-camera.global_position,Vector3.UP)

func apply_settings() -> void:
	var height_scale := clampf(target_height/1.9,0.75,1.35)
	if omni!=null:
		omni.position = Vector3(0,target_height*0.56,0)
		omni.light_energy = light_energy
		# The renderer pairs every visible light with the meshes it reaches,
		# energy or not (8 a mesh): a dark one stays hidden (the farmer's).
		omni.visible = light_energy>0.0
		omni.omni_range = 3.2*height_scale
	if halo!=null:
		halo.position = Vector3(0,target_height*0.54,0)
		(halo.mesh as QuadMesh).size = Vector2(2.8,2.8)*height_scale
