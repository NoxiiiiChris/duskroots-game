class_name RiftGates
extends Node3D
## The rift gates of one world (A4.8 caves, user 2026-10-09), shown and
## found: in the overworld the rifts of the generator round the focus
## (TerrainRifts), in a cave the one way back (exit_gate). A gate is drawn by
## dr_world_rift_gate.gdshader as the overlay of the terrain meshes it reaches, in the
## tones of its element and sized by its tier; a hard rift adds broken ground
## and crystal chips. Each gate carries a light. Presentation only: which
## rifts exist is the generator's, who steps through is WorldSpaces'.

const SHADER := preload("res://art/shaders/world/dr_world_rift_gate.gdshader")
const Typography := preload("res://scripts/presentation/duskroot_typography.gd")
## The shader's looks; from this tier on a rift breaks the ground round it.
const LOOK_DEPTH := 1
const LOOK_BROKEN := 2
const HARD_TIER := 2
## Rifts are shown within SHOW_METRES of the focus, looked up every
## SCAN_SECONDS; the terrain a gate marks reaches this far past its tear (m).
const SHOW_METRES := 96.0
const SCAN_SECONDS := 0.4
const MARK_REACH := 2.0
## A body steps through a gate from within this distance of its centre (m,
## on the ground), and no farther below or above it.
const ENTER_REACH := 2.6
const ENTER_HEIGHT := 2.5
## The gate's light: this far off its surface, its range (m, plus the tear's
## half length) and its energy by day and by night.
const LIGHT_OUT := 0.7
const LIGHT_RANGE := 2.6
const LIGHT_DAY := 0.45
const LIGHT_NIGHT := 1.7
## Tone shares of the deep below an element's edge tone.
const DEEP_SHARE := 0.6
const ABYSS_SHARE := 0.28
## Chips over a hard rift lying on the ground: [share of the half length
## along the tear, height over the ground (m), radius (m)], their height.
const CHIPS := [[-0.6,0.5,0.11],[-0.18,1.0,0.16],[0.22,0.45,0.09],[0.55,0.8,0.13],[0.02,0.3,0.07]]
const CHIP_TALL := 1.7
## The prompt over a gate in reach: its height over the tear (m).
const PROMPT_LIFT := 1.6

var world: GeneratedWorld
## The one gate of a cave (the way back); empty: the generator's rifts.
var fixed: Array[Dictionary] = []
var prompt: Label3D
## id -> {rift, material, light, chips (or null)}
var _shown := {}
var _scan := 0.0
## The rifts round the focus, looked up on a worker (a region's site costs
## too much for a frame): the last finished lookup, the running one's task
## id (-1: none) and its result.
var _near: Array[Dictionary] = []
var _task := -1
var _found: Array = []

static func create(owner: GeneratedWorld, gates: Array[Dictionary] = []) -> RiftGates:
	var result := RiftGates.new()
	result.name = "RiftGates"
	result.world = owner
	result.fixed = gates
	return result

## The way back out of a cave: the gate on its arrival hall's floor, in the
## look of the rift `through` that led in.
static func exit_gate(layout: CaveLayout, through: Dictionary) -> Dictionary:
	var centre := layout.exit_centre
	var at := Vector2i(floori(centre.x/CaveLayout.CELL),floori(centre.y/CaveLayout.CELL))
	var result := through.duplicate()
	result["centre"] = centre
	result["origin"] = Vector3(centre.x,float(layout.level(at.x,at.y))*CaveLayout.STEP,centre.y)
	result["normal"] = Vector3.UP
	result["along"] = Vector3(layout.exit_along.x,0.0,layout.exit_along.y)
	result["mount"] = TerrainRifts.GROUND
	return result

## The overlay material that draws `rift`.
static func material(rift: Dictionary) -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = SHADER
	var style := RiftFx.style(str(rift.element))
	var core: Color = style.core
	var mid: Color = style.mid
	var edge: Color = style.edge
	result.set_shader_parameter("rim_color",core)
	result.set_shader_parameter("light_color",core.lerp(mid,0.5))
	result.set_shader_parameter("mid_color",mid)
	result.set_shader_parameter("low_color",mid.lerp(edge,0.5))
	result.set_shader_parameter("edge_color",edge)
	result.set_shader_parameter("deep_color",Color(edge.r*DEEP_SHARE,edge.g*DEEP_SHARE,edge.b*DEEP_SHARE))
	result.set_shader_parameter("abyss_color",Color(edge.r*ABYSS_SHARE,edge.g*ABYSS_SHARE,edge.b*ABYSS_SHARE))
	var normal: Vector3 = (rift.normal as Vector3).normalized()
	var along: Vector3 = rift.along
	result.set_shader_parameter("rift_origin",rift.origin)
	result.set_shader_parameter("rift_normal",normal)
	result.set_shader_parameter("rift_along",(along-normal*along.dot(normal)).normalized())
	result.set_shader_parameter("rift_size",rift.size)
	result.set_shader_parameter("rift_seed",float(rift.seed))
	result.set_shader_parameter("look",LOOK_BROKEN if int(rift.tier)>=HARD_TIER else LOOK_DEPTH)
	return result

func _ready() -> void:
	prompt = Label3D.new()
	prompt.name = "RiftPrompt"
	prompt.font = Typography.LORE_BOLD
	prompt.font_size = 64
	prompt.pixel_size = 0.008
	prompt.outline_size = 12
	prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	prompt.no_depth_test = true
	prompt.text = "[E]"
	prompt.visible = false
	add_child(prompt)

## The shown rifts within `reach` (m) of a ground point.
func rifts_near(point: Vector2, reach: float) -> Array[Dictionary]:
	var known := fixed if world.cave!=null or not fixed.is_empty() else _near
	return known.filter(func(rift: Dictionary) -> bool: return (rift.centre as Vector2).distance_to(point)<=reach)

## Looks the generator's rifts round the focus up on a worker and takes the
## finished lookup over.
func _look_up() -> void:
	if world.cave!=null or not fixed.is_empty() or world.runtime==null or world.runtime.generator==null: return
	# Not round the nominal spawn: the world's focus follows its anchor.
	if world.anchor_pending(): return
	if _task>=0:
		if not WorkerThreadPool.is_task_completed(_task): return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_near.assign(_found)
	_found = []
	_task = WorkerThreadPool.add_task(_within.bind(world.runtime.generator,Vector2(world.focus.x,world.focus.z),_found))

static func _within(generator: TerracedWorldGenerator, point: Vector2, into: Array) -> void:
	into.append_array(generator.rift_sites().within(generator,point,SHOW_METRES))

func _exit_tree() -> void:
	if _task>=0: WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1

## The gate a body at `position` can step through, or {}.
func gate_at(position: Vector3) -> Dictionary:
	var best := {}
	var nearest := ENTER_REACH
	for rift: Dictionary in rifts_near(Vector2(position.x,position.z),ENTER_REACH):
		var origin: Vector3 = rift.origin
		# A wall's gate is entered from its foot.
		var foot := origin.y-(TerrainRifts.WALL_HEIGHT if rift.mount==TerrainRifts.WALL else 0.0)
		var distance := Vector2(origin.x-position.x,origin.z-position.z).length()
		if distance>=nearest or absf(position.y-foot)>ENTER_HEIGHT: continue
		nearest = distance
		best = rift
	return best

## Shows the prompt over the gate `position` reaches (hidden with `on` false).
func point_out(position: Vector3, on: bool) -> void:
	var gate := gate_at(position) if on else {}
	prompt.visible = not gate.is_empty()
	if prompt.visible: prompt.global_position = (gate.origin as Vector3)+Vector3.UP*PROMPT_LIFT

func _process(delta: float) -> void:
	_scan -= delta
	if _scan>0.0 or world==null: return
	_scan = SCAN_SECONDS
	_look_up()
	var near := {}
	for rift: Dictionary in rifts_near(Vector2(world.focus.x,world.focus.z),SHOW_METRES): near[rift.id] = rift
	for id: String in _shown.keys():
		if not near.has(id): _hide(id)
	var night := 1.0 if world.cave!=null else world.night_factor
	for id: String in near:
		if not _shown.has(id): _show(near[id])
		var entry: Dictionary = _shown[id]
		(entry.light as OmniLight3D).light_energy = lerpf(LIGHT_DAY,LIGHT_NIGHT,night)
		_cover(entry)

func _show(rift: Dictionary) -> void:
	var normal: Vector3 = (rift.normal as Vector3).normalized()
	var light := OmniLight3D.new()
	light.light_color = RiftFx.style(str(rift.element)).mid
	light.omni_range = LIGHT_RANGE+float((rift.size as Vector2).x)
	light.shadow_enabled = false
	add_child(light)
	light.global_position = (rift.origin as Vector3)+normal*LIGHT_OUT
	var chips: Node3D = null
	if int(rift.tier)>=HARD_TIER and rift.mount==TerrainRifts.GROUND: chips = _chips(rift)
	_shown[rift.id] = {"rift":rift,"material":material(rift),"light":light,"chips":chips}

func _hide(id: String) -> void:
	var entry: Dictionary = _shown[id]
	_shown.erase(id)
	for body: StaticBody3D in world.terrain.values():
		for mesh: MeshInstance3D in _meshes(body):
			if mesh.material_overlay==entry.material: mesh.material_overlay = null
	(entry.light as Node).queue_free()
	if entry.chips!=null: (entry.chips as Node).queue_free()

## Lays the gate's overlay over the resident chunks its marks reach.
func _cover(entry: Dictionary) -> void:
	var rift: Dictionary = entry.rift
	var centre: Vector2 = rift.centre
	var reach := float((rift.size as Vector2).x)+MARK_REACH
	var low := ChunkRuntimeCoordinator.coord_for_position(Vector3(centre.x-reach,0.0,centre.y-reach))
	var high := ChunkRuntimeCoordinator.coord_for_position(Vector3(centre.x+reach,0.0,centre.y+reach))
	for y in range(low.y,high.y+1):
		for x in range(low.x,high.x+1):
			var body: StaticBody3D = world.terrain.get(ChunkRuntimeCoordinator.key_for(ChunkCoord.create(x,y)))
			if body==null: continue
			for mesh: MeshInstance3D in _meshes(body):
				if mesh.material_overlay!=entry.material: mesh.material_overlay = entry.material

## The meshes of a chunk a gate is drawn on: its ground and the snow and
## sand layers lying on it (rebuilt with their ground, so looked up anew).
static func _meshes(body: StaticBody3D) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	var ground := body.get_node_or_null("GroundMesh") as MeshInstance3D
	if ground!=null: result.append(ground)
	for layer: Node in body.find_children("*"+GroundCoverLayer.LAYER_NAME,"MeshInstance3D",true,false): result.append(layer as MeshInstance3D)
	return result

## Crystal chips of the rift's energy hanging over a lying hard rift.
func _chips(rift: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "RiftChips"
	var look := ShaderMaterial.new()
	look.shader = RiftFx.FOCUS_SHADER
	var style := RiftFx.style(str(rift.element))
	for key: String in ["core","mid","edge"]: look.set_shader_parameter(key,style[key])
	var along: Vector3 = (rift.along as Vector3).normalized()
	add_child(root)
	for chip: Array in CHIPS:
		var shape := MeshInstance3D.new()
		shape.mesh = RiftFx.octahedron(float(chip[2]),float(chip[2])*CHIP_TALL)
		shape.material_override = look
		shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(shape)
		shape.global_position = (rift.origin as Vector3)+along*float(chip[0])*float((rift.size as Vector2).x)+Vector3.UP*float(chip[1])
		shape.rotation = Vector3(0.0,float(chip[0])*5.0,float(chip[1])*0.6)
	return root
