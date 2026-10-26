class_name BossRoomLook
extends RefCounted
## The placeholder look of a boss room's pieces (A4.8 boss rooms, BossRoom)
## until each prop passes its art gate: standing and lying pieces as blocks
## on the cave's rock layer that bodies, fists and splinters meet (as
## CavePillarLook) where the kit calls them solid, flat ones as floor discs,
## the seal's frame as two posts with a band between them that never blocks
## a body, and every light island with a real light. They go with the cave's
## cut like the rock (dr_world_cave_pillar.gdshader). Presentation and
## collision only: where a piece stands lies in BossRoom, which pieces are
## protected in ChamberProps.

const SHADER := preload("res://art/shaders/world/dr_world_cave_pillar.gdshader")
const NAME := "BossProp_%s_%d"
const SIDES := 8
## The room's state the seal and the shrine show (user 2026-10-25; set by
## CaveResidents through ChamberProps.show): the warden READY to be
## challenged, in a FIGHT, or CALM (an empty chamber's too). The seal is lit in
## a fight only, dim when ready and dark when calm; the shrine glows while the
## warden is there and is dark while it is calm. What is lit glows in its kit
## prop's lit_colour with a small real light (STATE_LIGHT: reach m, energy).
const READY := "ready"
const FIGHT := "fight"
const CALM := "calm"
const SEAL_GROUP := &"boss_room_seal"
const SHRINE_GROUP := &"boss_room_shrine"
const STATE_LIGHT := Vector2(2.5,0.8)
## How far a dark seal or shrine falls below its tone (share kept).
const DARK_SHARE := 0.55
const LIT_NAME := "StateGlow"
## Every light a room's piece gives (its light islands' and its state
## lights), for the per-chunk light budget once it lands.
const LIGHT_GROUP := &"boss_room_light"
const PROP_META := &"boss_prop"
## The seal's band: its height over the posts' and its thickness (m).
const BAND_SHARE := 0.85
const BAND_THICKNESS := 0.08
## A light island's light: its height over the piece's (share).
const LIGHT_LIFT := 0.8

## The piece `prop` (a BossRoom entry) standing on `foot`, its `index`th;
## `across` is the way across the neck (the seal's frame stands along it).
static func build(prop: Dictionary, foot: Vector3, across: Vector2, index: int) -> Node3D:
	var kit: Dictionary = BossRoomKit.PROPS[str(prop.prop)]
	var solid := bool(kit.solid)
	var root: Node3D = StaticBody3D.new() if solid else Node3D.new()
	# The cover pillars keep the chamber pillars' name (they are found by it).
	root.name = CavePillarLook.NAME % index if str(prop.role)==BossRoomKit.COVER else NAME % [str(prop.prop),index]
	if solid:
		(root as StaticBody3D).collision_layer = PhysicsLayers.SOLID_PROPS
		(root as StaticBody3D).collision_mask = 0
	var radius := float(kit.radius)
	var height := float(kit.height)
	match str(kit.shape):
		BossRoomKit.GATE:
			var reach := CaveLayout.NECK_RADIUS-BossRoomKit.POST_IN-radius
			for side: float in [1.0,-1.0]:
				_part(root,_cylinder(radius,height),Vector3(across.x,0.0,across.y)*reach*side+Vector3.UP*height*0.5,0.0,solid,kit)
			var band := BoxMesh.new()
			band.size = Vector3(reach*2.0,height*BAND_SHARE,BAND_THICKNESS)
			_part(root,band,Vector3.UP*height*BAND_SHARE*0.5,-across.angle(),false,kit)
		BossRoomKit.LYING:
			var slab := BoxMesh.new()
			slab.size = Vector3(radius*BossRoomKit.LYING_LENGTH,height,radius*BossRoomKit.LYING_WIDTH)
			_part(root,slab,Vector3.UP*height*0.5,-float(prop.turn),solid,kit)
		_:
			_part(root,_cylinder(radius,height),Vector3.UP*height*0.5,0.0,solid,kit)
	var light: Vector2 = kit.light
	if light.x>0.0:
		var glow := OmniLight3D.new()
		glow.name = "Glow"
		glow.light_color = kit.get("light_colour",kit.colour)
		glow.light_energy = light.y
		glow.omni_range = light.x
		glow.shadow_enabled = false
		glow.light_specular = 0.0
		glow.position.y = height*LIGHT_LIFT
		glow.add_to_group(LIGHT_GROUP)
		root.add_child(glow)
		CutawayPieces.follow(glow,root)
	var role := str(prop.role)
	if role==BossRoomKit.SEAL or role==BossRoomKit.SHRINE:
		root.add_to_group(SEAL_GROUP if role==BossRoomKit.SEAL else SHRINE_GROUP)
		root.set_meta(PROP_META,str(prop.prop))
		var lit := OmniLight3D.new()
		lit.name = LIT_NAME
		lit.light_color = kit.get("lit_colour",kit.colour)
		lit.light_energy = STATE_LIGHT.y
		lit.omni_range = STATE_LIGHT.x
		lit.shadow_enabled = false
		lit.light_specular = 0.0
		lit.position.y = height*LIGHT_LIFT
		lit.visible = false
		lit.add_to_group(LIGHT_GROUP)
		root.add_child(lit)
		CutawayPieces.follow(lit,root)
	root.position = foot
	return root

## Shows `state` (READY, FIGHT, CALM) on a seal or a shrine built by `build`.
static func show_state(node: Node3D, state: String) -> void:
	var kit: Dictionary = BossRoomKit.PROPS.get(str(node.get_meta(PROP_META,"")),{})
	if kit.is_empty(): return
	var lit := state==FIGHT if node.is_in_group(SEAL_GROUP) else state!=CALM
	var dark := state==CALM
	var base: Color = kit.colour
	var tone: Color = (kit.get("lit_colour",base) as Color) if lit else (base*DARK_SHARE if dark else base)
	tone.a = 1.0
	for part: Node in node.get_children():
		var form := (part as MeshInstance3D).mesh as PrimitiveMesh if part is MeshInstance3D else null
		var made := form.material as ShaderMaterial if form!=null else null
		if made!=null: made.set_shader_parameter("colour",tone)
	var glow := node.get_node_or_null(LIT_NAME) as OmniLight3D
	if glow!=null: glow.visible = lit

static func _cylinder(radius: float, height: float) -> CylinderMesh:
	var form := CylinderMesh.new()
	form.top_radius = radius
	form.bottom_radius = radius
	form.height = height
	form.radial_segments = SIDES
	form.rings = 0
	return form

## A mesh of the piece at `at` (from its foot) turned by `yaw` (radians),
## with its collision when solid.
static func _part(root: Node3D, mesh: PrimitiveMesh, at: Vector3, yaw: float, solid: bool, kit: Dictionary) -> void:
	var cylinder := mesh as CylinderMesh
	var box := mesh as BoxMesh
	var made := ShaderMaterial.new()
	made.shader = SHADER
	made.set_shader_parameter("colour",kit.colour)
	made.set_shader_parameter("height",cylinder.height if cylinder!=null else box.size.y)
	mesh.material = made
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	var parts: Array[Node3D] = [instance]
	if solid:
		var shape := CollisionShape3D.new()
		if cylinder!=null:
			var form := CylinderShape3D.new()
			form.radius = cylinder.top_radius
			form.height = cylinder.height
			shape.shape = form
		else:
			var form := BoxShape3D.new()
			form.size = box.size
			shape.shape = form
		parts.append(shape)
	for part: Node3D in parts:
		part.position = at
		part.rotation.y = yaw
		root.add_child(part)
