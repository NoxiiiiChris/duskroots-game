extends Node3D
## Explicit test-only environment. Never loaded by normal production startup.
## reference_3d is diagnostic only, never a production environment alternative.
## Blockout bakes are references, not approved high-quality pixel-art assets.

const SPRITE_SHADER := preload("res://scripts/world/spike_sprite.gdshader")
const BAKE_ROOT := "res://../artifacts/render-spike/r3-bake-v02"
const MODES := ["reference_3d","spatial_2d"]
const PLACEMENTS := [
	["plateau",Vector3(-6,0,-4)],
	["ramp",Vector3(-6,0,2)],
	["bridge",Vector3(2,0,-4)],
	["tree",Vector3(-7,3,-5)],
	["tree",Vector3(7,0,1)],
	["bed",Vector3(-5,3,-4)],
	["object",Vector3(1,0,3)],
	["roof",Vector3(1,0,3)],
]
var mode := "reference_3d"
var manifest: Dictionary = {}
var visuals: Array[Node3D] = []
var bodies: Array[StaticBody3D] = []
var objects: Array[Dictionary] = []
var error := ""
var moving_light: OmniLight3D
var roof_hidden := false
var interaction_state: WorldInteractionState
var interaction_config: WorldGenerationConfig
var interaction_origin: WorldAddress
var interaction_records: Dictionary = {}
var surface_bodies: Dictionary = {}
var _curve: CurvePresentationSystem
var _curve_focus := Vector3.ZERO

func load_contract() -> bool:
	var decoded: Variant = JSON.parse_string(FileAccess.get_file_as_string(BAKE_ROOT+"/manifest.json"))
	if typeof(decoded)!=TYPE_DICTIONARY or decoded.get("version")!=1: return false
	manifest = decoded
	for path: String in manifest.hashes:
		if path.contains("..") or path.is_absolute_path(): return false
		if FileAccess.get_sha256(BAKE_ROOT+"/"+path)!=manifest.hashes[path]: return false
	return true

func configure(selected: String) -> bool:
	if selected not in MODES or not objects.is_empty(): return false
	if not load_contract():
		error = "Invalid/missing bake manifest or source hashes"
		return false
	mode = selected
	for placement in PLACEMENTS:
		if not add_object(placement[0],placement[1]): return false
	moving_light = OmniLight3D.new()
	moving_light.name = "SpikeMovableLight"
	moving_light.position = Vector3(4,4,2)
	moving_light.omni_range = 14
	moving_light.light_energy = 3.0
	moving_light.shadow_enabled = true
	add_child(moving_light)
	return true

func geometry(kind: String) -> ArrayMesh:
	var rows: Variant = JSON.parse_string(FileAccess.get_file_as_string(BAKE_ROOT+"/"+kind+"/geometry.json"))
	if typeof(rows)!=TYPE_ARRAY or rows.is_empty(): return null
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	for triangle: Dictionary in rows:
		var n: Array = triangle.normal
		var c: Array = triangle.color
		for p: Array in triangle.vertices:
			builder.set_normal(Vector3(n[0],n[1],n[2]))
			builder.set_color(Color(c[0],c[1],c[2]))
			builder.add_vertex(Vector3(p[0],p[1],p[2]))
	return builder.commit()

func texture(kind: String, file: String) -> ImageTexture:
	var image := Image.load_from_file(ProjectSettings.globalize_path(BAKE_ROOT+"/"+kind+"/"+file))
	return null if image==null or image.is_empty() else ImageTexture.create_from_image(image)

func add_object(kind: String, location: Vector3) -> bool:
	if not location.is_finite(): return false
	var visual_drop := 0.0 if _curve==null else _curve.drop(location,_curve_focus)
	if not is_finite(visual_drop): return false
	var source_mesh := geometry(kind)
	if source_mesh==null: return false
	var root := Node3D.new()
	root.name = "Spike_"+kind+"_"+str(objects.size())
	root.position = location
	add_child(root)
	var reference := MeshInstance3D.new()
	reference.name = "ReferenceGeometry"
	reference.mesh = source_mesh
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	material.roughness = 1
	reference.material_override = material
	reference.position.y = -visual_drop
	root.add_child(reference)
	var body := StaticBody3D.new()
	body.name = "SpatialCollision"
	root.add_child(body)
	var shape := CollisionShape3D.new()
	shape.shape = source_mesh.create_trimesh_shape()
	shape.shape.backface_collision = true
	body.add_child(shape)
	bodies.append(body)
	var sprite := MeshInstance3D.new()
	sprite.name = "VisibleBakedSprite"
	var bounds: Array = manifest.assets[kind].bounds
	var quad := QuadMesh.new()
	quad.size = Vector2(bounds[1]-bounds[0],bounds[3]-bounds[2])
	sprite.mesh = quad
	var right := Vector3(1,0,-1).normalized()
	var up := Vector3(-1,2,-1).normalized()
	var toward := Vector3.ONE.normalized()
	sprite.basis = Basis(right,up,toward)
	sprite.position = right*(bounds[0]+bounds[1])*0.5+up*(bounds[2]+bounds[3])*0.5
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sprite.extra_cull_margin = 8.0+visual_drop
	var shader := ShaderMaterial.new()
	shader.shader = SPRITE_SHADER
	shader.set_shader_parameter("albedo_map",texture(kind,"albedo.png"))
	shader.set_shader_parameter("normal_map",texture(kind,"normal.exr"))
	shader.set_shader_parameter("position_map",texture(kind,"position.exr"))
	shader.set_shader_parameter("object_origin",location)
	shader.set_shader_parameter("curve_drop",visual_drop)
	sprite.material_override = shader
	root.add_child(sprite)
	visuals.append(sprite)
	objects.append({"kind":kind,"reference":reference,"sprite":sprite,"body":body,"root":root})
	apply_mode()
	return true

func set_curve(profile: CurvePresentationSystem, focus: Vector3 = Vector3.ZERO) -> bool:
	# This fixture's baked positions are local coordinates in an identity world.
	# Reject unsupported parent transforms; never quietly bend collision roots.
	if not is_inside_tree() or not global_transform.is_equal_approx(Transform3D.IDENTITY): return false
	var candidate := profile.copy() if profile!=null else null
	if profile!=null and (candidate==null or not candidate.local_pair(focus,focus)): return false
	var drops: Array[float] = []
	for record in objects:
		if not record.root.basis.is_equal_approx(Basis.IDENTITY): return false
		var amount := 0.0 if candidate==null else candidate.drop(record.root.position,focus)
		if not is_finite(amount): return false
		drops.append(amount)
	# Validate the entire batch before any presentation mutation.
	for index in range(objects.size()):
		var record: Dictionary = objects[index]
		record.reference.position.y = -drops[index]
		record.sprite.material_override.set_shader_parameter("curve_drop",drops[index])
		record.sprite.extra_cull_margin = 8.0+drops[index]
	_curve = candidate
	_curve_focus = focus if candidate!=null else Vector3.ZERO
	return true

func apply_mode() -> void:
	for record in objects:
		var hidden: bool = record.kind=="roof" and roof_hidden
		record.reference.visible = true
		# Hiding roof affects visibility only. Its collision and shadow stay.
		record.reference.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if mode=="spatial_2d" or hidden else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		record.sprite.visible = mode=="spatial_2d" and not hidden

func switch_mode(selected: String) -> bool:
	if selected not in MODES: return false
	mode = selected
	apply_mode()
	return true

func set_roof_hidden(hidden: bool) -> void:
	roof_hidden = hidden
	apply_mode()

func configure_interactions(config: WorldGenerationConfig, origin: WorldAddress, floor_body: StaticBody3D) -> bool:
	if interaction_state!=null or config==null or not config.valid() or origin==null or not origin.valid(config): return false
	if floor_body==null or not floor_body.is_inside_tree(): return false
	interaction_config = WorldGenerationConfig.from_data(config.as_data())
	interaction_origin = WorldAddress.from_data(origin.as_data(config),config)
	interaction_state = WorldInteractionState.new(config)
	surface_bodies[floor_body.get_rid()] = "ground"
	for record in objects:
		if record.kind=="bridge": surface_bodies[record.body.get_rid()] = "bridge"
	# Added only after traversal/light probes, never to normal startup or R4.
	for entry in [["probe-lower",0.0,"ground"],["probe-upper",3.0,"bridge"]]:
		var location := Vector3(4,entry[1],-3)
		var address := WorldCoordinates.from_local(location,interaction_origin,entry[2],config)
		if not interaction_state.register_target(entry[0],address,roundi(entry[1]*1000)): return false
		if not add_object("object",location): return false
		var record: Dictionary = objects[-1]
		record.body.set_meta("spike_target_id",entry[0])
		interaction_records[entry[0]] = record
	return true

func pick_target(cursor: Vector2, camera: Camera3D, player: CharacterBody3D) -> Dictionary:
	if interaction_state==null or camera==null or player==null or not cursor.is_finite(): return {}
	if not camera.is_inside_tree() or not player.is_inside_tree(): return {}
	if not camera.get_viewport().get_visible_rect().has_point(cursor): return {}
	var start := camera.project_ray_origin(cursor)
	var query := PhysicsRayQueryParameters3D.create(start,start+camera.project_ray_normal(cursor)*200)
	query.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or not hit.collider.has_meta("spike_target_id"): return {}
	var id: String = hit.collider.get_meta("spike_target_id")
	if not interaction_records.has(id) or interaction_records[id].body!=hit.collider: return {}
	return {"target_id":id,"address":interaction_state.target(id).address,"hit_position":hit.position}

func interact_screen(cursor: Vector2, camera: Camera3D, player: CharacterBody3D,
		actor_id: String, request_id: String, expected_revision: int, tool_id: String, enabled: bool = true) -> Dictionary:
	var picked := pick_target(cursor,camera,player)
	if picked.is_empty(): return {"accepted":false,"reason":"no_target"}
	if not player.is_on_floor(): return {"accepted":false,"reason":"actor_not_grounded"}
	var floor_query := PhysicsRayQueryParameters3D.create(player.global_position+Vector3.UP*0.05,player.global_position-Vector3.UP*0.2)
	floor_query.exclude = [player.get_rid()]
	var floor_hit := get_world_3d().direct_space_state.intersect_ray(floor_query)
	if floor_hit.is_empty() or not surface_bodies.has(floor_hit.rid): return {"accepted":false,"reason":"surface_not_ready"}
	var actor_address := WorldCoordinates.from_local(player.global_position,interaction_origin,surface_bodies[floor_hit.rid],interaction_config)
	if actor_address==null: return {"accepted":false,"reason":"invalid_actor_position"}
	var anchor: Vector3 = WorldCoordinates.to_local(actor_address,interaction_origin,0,interaction_config)
	var offset := Vector2(player.global_position.x-anchor.x,player.global_position.z-anchor.z)
	var record: Dictionary = interaction_records[picked.target_id]
	var sight_query := PhysicsRayQueryParameters3D.create(player.global_position+Vector3.UP*0.8,record.root.global_position+Vector3.UP*0.7)
	sight_query.exclude = [player.get_rid()]
	var obstruction := get_world_3d().direct_space_state.intersect_ray(sight_query)
	var visible: bool = not obstruction.is_empty() and obstruction.collider==record.body
	var data := {"request_id":request_id,"target_id":picked.target_id,"address":picked.address,
		"expected_revision":expected_revision,"verb":"set_enabled","enabled":enabled}
	var result := interaction_state.apply(data,actor_id,actor_address,offset,roundi(player.global_position.y*1000),tool_id,visible)
	if result.accepted:
		# Visible feedback is derived from committed state; pixels/colliders unchanged.
		var tint := Color(0.25,1.0,0.7) if interaction_state.target(picked.target_id).enabled else Color.WHITE
		record.sprite.material_override.set_shader_parameter("interaction_tint",tint)
		record.reference.material_override.albedo_color = tint
	return result
