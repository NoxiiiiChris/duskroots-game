class_name ElementalStage
extends Node
## The elementals' test stage (user 2026-10-10: a test stage first, the real
## chamber comes with the cave session): the generator makes the stone biome
## everywhere (the caves' ground), a round place of the chamber's size is kept
## free of props and a ring of placeholder pillars stands in it as cover
## against the fists. The elemental rests as a heap at its centre; the player
## starts outside its chamber. Never part of a saved world. Opened by
## `--stage=elemental` (with `--element=<element>` for another than earth) or by a script that sets
## `app.developer_stage = ElementalStage.ID` before `app.open_world(null)`
## and calls `ElementalStage.build(app)` itself.

const ID := "elemental"
const SEED := "1"
const BIOME := "stone"
const ELEMENT := "earth"
## `--element=flame` beside `--stage=elemental` starts another element.
const ELEMENT_ARGUMENT := "--element="
const FIRE_KEY := KEY_F9
## Half the stage's side (m) and the chamber's centre, this far screen-up of
## the stage centre (m): the player starts outside the chamber.
const HALF_M := 26.0
const SPOT_UP_M := 10.0
## The ground kept free of props round the chamber's centre (m).
const CLEARING_M := 9.5
## The placeholder pillars: how many, on a ring this far from the centre,
## their size (m) and colour (the real ones are the cave session's rock).
const PILLARS := 5
const PILLAR_RING_M := 4.6
const PILLAR_RADIUS_M := 0.45
const PILLAR_HEIGHT_M := 2.4
const PILLAR_COLOUR := Color("5a4b46")
const PILLAR_SIDES := 8
## Pillars are set on the ground probed from this far above it (m).
const PROBE_M := 40.0

var app: Node
var actor: ElementalActor
var _pending := false
var _fire_alive := true

static func configure(world: GeneratedWorld) -> void:
	world.seed_text = SEED
	world.stage_biome = BIOME
	world.stage_half_m = HALF_M
	world.spawn_biome = BIOME

static func prepare(world: GeneratedWorld, owner_app: Node) -> void:
	world.prop_field.clearings.append([spot(owner_app),CLEARING_M])

## The chamber's centre on the stage.
static func spot(owner_app: Node) -> Vector3:
	var centre: Vector3 = owner_app.world_root.spawn_anchor
	return centre+CardinalFacing.screen_to_world(Vector2(0,-SPOT_UP_M))

## The stage controller of an opened stage world: the mobs stay off; a
## `--stage=` launch also builds the chamber once the world is ready.
static func attach(owner_app: Node) -> ElementalStage:
	owner_app.mobs.process_mode = Node.PROCESS_MODE_DISABLED
	owner_app.mobs.visible = false
	var stage := ElementalStage.new()
	stage.app = owner_app
	stage.name = "ElementalStage"
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--stage="): stage._pending = true
	owner_app.add_child(stage)
	return stage

func _process(_delta: float) -> void:
	if not _pending or app==null or not app.world_ready or not app.started: return
	_pending = false
	var element := ELEMENT
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(ELEMENT_ARGUMENT): element = argument.trim_prefix(ELEMENT_ARGUMENT)
	# Its library is loaded and built ahead; the chamber comes when it is there.
	# The stage keeps it while it stands (CreatureLibraries).
	ElementalActor.when_loaded(app,element,func() -> void:
		if CreatureFrameLoader.failed_roots.has(ElementalActor.data_root(element)):
			push_warning("ElementalStage: the library of %s failed to load; no chamber" % element)
			return
		actor = build(app,element)
		if actor==null: push_warning("ElementalStage: no runtime export for "+element),self)

## FIRE_KEY switches the living fire of a figure of fire on and off (the
## shader's rising noise; user 2026-10-10: to be judged on the stage).
func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode==FIRE_KEY): return
	_fire_alive = not _fire_alive
	for sprite: Node in app.world_root.find_children("*","AnimatedSprite3D",true,false):
		var material := (sprite as AnimatedSprite3D).material_override as ShaderMaterial
		if material==null or material.shader not in CreatureLookProfile.FIRE_LIT_SHADERS: continue
		# Every pass of a figure of fire reads the living noise (lit and see-through).
		while material!=null:
			material.set_shader_parameter("fire_alive",_fire_alive)
			material = material.next_pass as ShaderMaterial

## The chamber on the ready stage world: the pillars and the heap at its centre.
static func build(owner_app: Node, element: String = ELEMENT) -> ElementalActor:
	var centre := spot(owner_app)
	var space: PhysicsDirectSpaceState3D = owner_app.world_root.get_world_3d().direct_space_state
	for index in range(PILLARS):
		# None stands straight in front of the heap as the camera sees it.
		var around := (CardinalFacing.screen_to_world(Vector2(0.0,1.0))*PILLAR_RING_M).rotated(Vector3.UP,TAU*(float(index)+0.5)/float(PILLARS))
		var hit := MobFooting.probe(space,centre.x+around.x,centre.z+around.z,centre.y+PROBE_M)
		owner_app.world_root.add_child(_pillar(Vector3(centre.x+around.x,float(hit.position.y) if hit.has("position") else centre.y,centre.z+around.z)))
	return ElementalActor.spawn(owner_app,element,centre,"south")

static func _pillar(at: Vector3) -> StaticBody3D:
	var pillar := StaticBody3D.new()
	pillar.name = "StagePillar"
	pillar.collision_layer = PhysicsLayers.SOLID_PROPS
	pillar.collision_mask = 0
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = PILLAR_RADIUS_M
	cylinder.height = PILLAR_HEIGHT_M
	shape.shape = cylinder
	var mesh := MeshInstance3D.new()
	var form := CylinderMesh.new()
	form.top_radius = PILLAR_RADIUS_M
	form.bottom_radius = PILLAR_RADIUS_M
	form.height = PILLAR_HEIGHT_M
	form.radial_segments = PILLAR_SIDES
	var material := StandardMaterial3D.new()
	material.albedo_color = PILLAR_COLOUR
	form.material = material
	mesh.mesh = form
	for part: Node3D in [shape,mesh]:
		part.position.y = PILLAR_HEIGHT_M*0.5
		pillar.add_child(part)
	pillar.position = at
	return pillar
