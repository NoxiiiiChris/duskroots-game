class_name BossRoomLook
extends RefCounted
## The look of a boss room's pieces (A4.8 boss rooms, BossRoom): the
## approved sprites of the bossroom prop set (BR7/BR8, user 2026-10-26;
## tools/blender_pixel/props/bossroom_props.py, catalogue ids boss_<prop>
## and boss_<prop>_r<turn>) where the catalogue holds them, else the
## placeholders: standing and lying pieces as blocks
## on the cave's rock layer that bodies, fists and splinters meet (as
## CavePillarLook) where the kit calls them solid, flat ones as floor discs,
## the seal's frame as two posts with a band between them that never blocks
## a body, and every light island with a real light. They go with the cave's
## cut like the rock (dr_world_cave_pillar.gdshader). Presentation and
## collision only: where a piece stands lies in BossRoom, which pieces are
## protected in ChamberProps. With its sprites a piece keeps the kit's
## collision; the seal shows its two posts and, while lit, a rune band between
## them (dr_boss_seal_band.gdshader, user 2026-10-26).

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
const BAND_SHADER := preload("res://art/shaders/world/dr_boss_seal_band.gdshader")
const BAND_NAME := "Band"
const GROUND_GLOW_SHADER := preload("res://art/shaders/world/dr_boss_ground_glow.gdshader")
const GROUND_GLOW_NAME := "GroundGlow"
## The ground glow's lift over its ground quad (m).
const GROUND_GLOW_LIFT := 0.005
## The sprites' catalogue ids and the most turns a prop is rendered in
## (bossroom_props.LYING_YAWS).
const ART_ID := "boss_%s"
const ART_TURN := "boss_%s_r%d"
const MAX_TURNS := 8
## The catalogue prop a piece shows (WorldPropField touches it by this).
const ART_META := &"boss_art"
## A ready seal's runes glow at this share of their full glow, a calm one's
## not at all.
const READY_GLOW := 0.35

## The piece `prop` (a BossRoom entry) standing on `foot`, its `index`th;
## `across` is the way across the neck (the seal's frame stands along it).
static func build(prop: Dictionary, foot: Vector3, across: Vector2, index: int, catalog: WorldPropCatalog = null) -> Node3D:
	var kit: Dictionary = BossRoomKit.PROPS[str(prop.prop)]
	var art := art_of(catalog,str(prop.prop),float(prop.get("turn",0.0)),index,str(kit.shape)==BossRoomKit.LYING)
	var drawn := art.is_empty()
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
				var post := Vector3(across.x,0.0,across.y)*reach*side
				_part(root,_cylinder(radius,height),post+Vector3.UP*height*0.5,0.0,solid,kit,drawn)
				if not drawn: _show(root,art,post)
			if drawn:
				var band := BoxMesh.new()
				band.size = Vector3(reach*2.0,height*BAND_SHARE,BAND_THICKNESS)
				_part(root,band,Vector3.UP*height*BAND_SHARE*0.5,-across.angle(),false,kit)
			else: root.add_child(_band(reach*2.0,height*BAND_SHARE,-across.angle(),kit))
		BossRoomKit.LYING:
			var slab := BoxMesh.new()
			slab.size = Vector3(radius*BossRoomKit.LYING_LENGTH,height,radius*BossRoomKit.LYING_WIDTH)
			_part(root,slab,Vector3.UP*height*0.5,-float(prop.turn),solid,kit,drawn)
		_:
			_part(root,_cylinder(radius,height),Vector3.UP*height*0.5,0.0,solid,kit,drawn)
	if not drawn and str(kit.shape)!=BossRoomKit.GATE:
		_show(root,art,Vector3.ZERO)
		root.set_meta(ART_META,art)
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
	# The sprites: their runes glow while lit, dimly while ready, not when calm
	# (one room per cave, so the shared material of its prop is the room's).
	for part: Node in node.get_children():
		var shown := (part as MeshInstance3D).material_override as ShaderMaterial if part is MeshInstance3D else null
		if shown==null or shown.shader==BAND_SHADER or not shown.get_shader_parameter("has_glow"): continue
		var full := _full_glow(node)
		shown.set_shader_parameter("glow_strength",full if lit else (0.0 if dark else full*READY_GLOW))
	var band := node.get_node_or_null(BAND_NAME) as MeshInstance3D
	if band!=null: band.visible = lit

## The full glow of a piece's sprite (its catalogue prop's glow strength).
static func _full_glow(node: Node3D) -> float:
	var art: Dictionary = node.get_meta(ART_META,{}) if node.has_meta(ART_META) else node.get_meta(&"boss_post_art",{})
	return float(art.get("glow_strength",0.0))

## The approved sprite of kit prop `id` from `catalog`, {} without it (the
## placeholder then): a lying piece shows the rendered turn nearest its
## `turn` (radians, the way it faces), another one turn picked by `index`.
static func art_of(catalog: WorldPropCatalog, id: String, turn: float, index: int, lying: bool) -> Dictionary:
	if catalog==null: return {}
	var single := catalog.by_id(ART_ID % id)
	if not single.is_empty(): return single
	var count := 0
	while count<MAX_TURNS and not catalog.by_id(ART_TURN % [id,count]).is_empty(): count += 1
	if count==0: return {}
	var pick := index
	if lying:
		# The sprites turn round the screen's axes, the room round the world's.
		var shown := rad_to_deg(-turn-CardinalFacing.SCREEN_YAW)
		pick = roundi(shown/(360.0/count))
	return catalog.by_id(ART_TURN % [id,posmod(pick,count)])

## Adds the sprite (a flat piece: its ground quad) of `art` at `at` with
## its contact shadows.
static func _show(root: Node3D, art: Dictionary, at: Vector3) -> void:
	var parts: Array[Node3D] = []
	if art.get("flat",false):
		parts.append(WorldPropScatter.ground_quad(art))
		var glow: Texture2D = art.get("glow_mask")
		if glow!=null: parts.append(_ground_glow(art,glow))
	else:
		parts.append(WorldPropScatter.sprite(art,false))
		parts.append_array(WorldPropScatter.contact_shadows(art,false))
	for part: Node3D in parts:
		part.position += at
		root.add_child(part)
	if at!=Vector3.ZERO: root.set_meta(&"boss_post_art",art)

## A flat piece's glowing texels over its ground quad (the ground's own
## material has no glow).
static func _ground_glow(art: Dictionary, glow: Texture2D) -> MeshInstance3D:
	var shown := WorldPropScatter.ground_quad(art)
	shown.name = GROUND_GLOW_NAME
	shown.position.y += GROUND_GLOW_LIFT
	var made := ShaderMaterial.new()
	made.shader = GROUND_GLOW_SHADER
	made.set_shader_parameter("albedo_tex",art.texture)
	made.set_shader_parameter("glow_tex",glow)
	made.set_shader_parameter("glow_strength",float(art.get("glow_strength",1.0)))
	shown.material_override = made
	return shown

## The seal's rune band between its posts: `width` by `height` m, turned by
## `yaw`; shown while the seal is lit (show_state), never a body's wall.
static func _band(width: float, height: float, yaw: float, kit: Dictionary) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(width,height)
	var made := ShaderMaterial.new()
	made.shader = BAND_SHADER
	made.set_shader_parameter("colour",kit.get("lit_colour",kit.colour))
	made.set_shader_parameter("size",quad.size)
	var band := MeshInstance3D.new()
	band.name = BAND_NAME
	band.mesh = quad
	band.material_override = made
	band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	band.position.y = height*0.5
	band.rotation.y = yaw
	band.visible = false
	return band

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
static func _part(root: Node3D, mesh: PrimitiveMesh, at: Vector3, yaw: float, solid: bool, kit: Dictionary, drawn := true) -> void:
	var cylinder := mesh as CylinderMesh
	var box := mesh as BoxMesh
	var made := ShaderMaterial.new()
	made.shader = SHADER
	made.set_shader_parameter("colour",kit.colour)
	made.set_shader_parameter("height",cylinder.height if cylinder!=null else box.size.y)
	mesh.material = made
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	var parts: Array[Node3D] = []
	if drawn: parts.append(instance)
	else: instance.free()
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
