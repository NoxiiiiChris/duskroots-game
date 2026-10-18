class_name CavePillarLook
extends RefCounted
## The placeholder look of a warden chamber's pillars (CaveChamber; user
## 2026-10-16: placeholders like the elementals' test stage, their look
## reviewed on a capture, props later through the Blender pipeline): a
## solid cylinder on the cave's rock layer that bodies, fists and splinters
## meet. Presentation and collision only: where a pillar stands lies in
## CaveChamber, that it is protected in WorldPropField.

const SHADER := preload("res://art/shaders/world/dr_world_cave_pillar.gdshader")
const SIDES := 8
const COLOUR := Color("5a4b46")
const NAME := "ChamberPillar%d"

## The `index`th pillar of its chamber, standing on `at` (its foot).
static func build(at: Vector3, index: int) -> StaticBody3D:
	var pillar := StaticBody3D.new()
	pillar.name = NAME % index
	pillar.collision_layer = PhysicsLayers.SOLID_PROPS
	pillar.collision_mask = 0
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = CaveChamber.PILLAR_RADIUS
	cylinder.height = CaveChamber.PILLAR_HEIGHT
	shape.shape = cylinder
	var mesh := MeshInstance3D.new()
	var form := CylinderMesh.new()
	form.top_radius = CaveChamber.PILLAR_RADIUS
	form.bottom_radius = CaveChamber.PILLAR_RADIUS
	form.height = CaveChamber.PILLAR_HEIGHT
	form.radial_segments = SIDES
	form.rings = 0
	form.material = material()
	mesh.mesh = form
	for part: Node3D in [shape,mesh]:
		part.position.y = CaveChamber.PILLAR_HEIGHT*0.5
		pillar.add_child(part)
	pillar.position = at
	return pillar

## A pillar's material (one each: a chamber holds six at most, and nothing
## static outlives the world).
static func material() -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = SHADER
	made.set_shader_parameter("colour",COLOUR)
	made.set_shader_parameter("height",CaveChamber.PILLAR_HEIGHT)
	return made
