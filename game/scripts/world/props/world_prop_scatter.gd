class_name WorldPropScatter
extends RefCounted
## Deterministic prop placement per chunk: a jittered grid, one candidate per
## cell, decided only by world seed + chunk + cell. Load order never matters.
## `biome_at(x, z) -> String` picks each candidate's biome (density and prop
## weights); an empty biome skips the candidate. Props render as wind-swayed
## Y-billboard quads (world_prop_wind.gdshader).
## Spacing (2026-09-23, no more piles): a main prop yields to any stronger
## main candidate (higher digest priority) of this or a neighbouring chunk
## within MAIN_SPACING, and ground cover keeps COVER_CLEARANCE from main props.
## Neighbours are judged with `spacing_biome` (terrain-only, no residency), so
## the result never depends on which chunks happen to be loaded.

const CELLS_PER_AXIS := {"main":4,"cover":8}
const CHUNK_METRES := 16.0
const MARGIN := 0.6
const MAIN_SPACING := 3.2
const COVER_CLEARANCE := 1.5
## Contact shadow: share of the sprite width (non-trees) and forward shift
## as a share of its depth.
const CONTACT_WIDTH := 0.85
const CONTACT_FORWARD := 0.3
## Height of the contact shadow above the ground (m).
const CONTACT_LIFT := 0.03
## A contact shadow is this share as deep as wide; under one of several
## colliders it is this much wider than the collider's longer side.
const CONTACT_DEPTH := 0.5
const COLLIDER_CONTACT := 1.5
## Prop colliders are this tall (m); the first is named FOOTPRINT, further
## ones FOOTPRINT + "2", ... (GroundCoverProps reads them by this prefix).
const COLLIDER_HEIGHT := 2.0
const FOOTPRINT := GroundCoverProps.FOOTPRINT_PREFIX
const WIND_SHADER := "res://scripts/world/props/world_prop_wind.gdshader"
## Spare texels left and right of each sprite for swayed rows.
const WIND_PAD := 4
## Largest sway (texels at the top row) per category at wind 1.0.
const SWAY_PX := {"tree":3.0,"bush":1.5,"plant":1.0,"rock":0.0,"prop":0.0,"ruin":0.0}
## Trees take their true depth up to this height (above the tallest grass,
## GroundCover); their crowns keep the volume model. Compact props (rocks,
## bushes, traces) take it at every height.
const TREE_TRUE_DEPTH := 1.0
const COMPACT_TRUE_DEPTH := 1000.0
## Running shakes (world_prop_wind.gdshader shakes: x, z, start s, radius m),
## the newest MAX_SHAKES (the size of the shader's array); the clock they run
## on and when the last one ends.
const MAX_SHAKES := 4
const SHAKE_SECONDS := 1.2
static var _materials: Dictionary = {}
static var _shakes := PackedVector4Array()
static var _next_shake := 0
static var _shake_end := -1.0

static func candidates(seed: WorldSeed, catalog: WorldPropCatalog, coord: ChunkCoord, clearing: Vector3, clearing_radius: float, biome_at: Callable = Callable(), spacing_biome: Callable = Callable()) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if seed==null or catalog==null or catalog.is_empty() or coord==null: return result
	var judge := spacing_biome if spacing_biome.is_valid() else biome_at
	# Main candidates of the 3x3 chunk neighbourhood (before local filters).
	var nearby: Array[Dictionary] = []
	for dy in range(-1,2):
		for dx in range(-1,2):
			var other := ChunkCoord.create(coord.x+dx,coord.y+dy)
			if other!=null: _layer(nearby,seed,catalog,other,Vector3.ZERO,0.0,"main",judge)
	var main: Array[Dictionary] = []
	_layer(main,seed,catalog,coord,clearing,clearing_radius,"main",biome_at)
	for candidate: Dictionary in main:
		if not _yields(candidate,nearby): result.append(candidate)
	var cover: Array[Dictionary] = []
	_layer(cover,seed,catalog,coord,clearing,clearing_radius,"cover",biome_at)
	for candidate: Dictionary in cover:
		var clear := true
		for other: Dictionary in nearby:
			if Vector2(candidate.x-other.x,candidate.z-other.z).length()<COVER_CLEARANCE:
				clear = false
				break
		if clear: result.append(candidate)
	return result

## True when a stronger main candidate stands within MAIN_SPACING.
static func _yields(candidate: Dictionary, nearby: Array[Dictionary]) -> bool:
	for other: Dictionary in nearby:
		if other.key==candidate.key: continue
		if Vector2(candidate.x-other.x,candidate.z-other.z).length()>=MAIN_SPACING: continue
		if other.priority>candidate.priority or (other.priority==candidate.priority and str(other.key)>str(candidate.key)):
			return true
	return false

static func _layer(result: Array[Dictionary], seed: WorldSeed, catalog: WorldPropCatalog, coord: ChunkCoord, clearing: Vector3, clearing_radius: float, layer: String, biome_at: Callable) -> void:
	var cells: int = CELLS_PER_AXIS[layer]
	var cell := CHUNK_METRES/cells
	var margin := minf(MARGIN,cell*0.25)
	var domain := "props" if layer=="main" else "props-"+layer
	for gy in range(cells):
		for gx in range(cells):
			var digest := seed.domain_hash(domain,coord.key()+"/"+str(gx)+","+str(gy))
			var chance := digest.substr(0,7).hex_to_int()/float(0x10000000)
			var jx := digest.substr(7,7).hex_to_int()/float(0x10000000)
			var jz := digest.substr(14,7).hex_to_int()/float(0x10000000)
			var x := coord.x*CHUNK_METRES+gx*cell+margin+jx*(cell-2.0*margin)
			var z := coord.y*CHUNK_METRES+gy*cell+margin+jz*(cell-2.0*margin)
			var biome := str(biome_at.call(x,z)) if biome_at.is_valid() else WorldPropCatalog.ANY
			if biome.is_empty() or catalog.layer_empty(layer,biome) or chance>=catalog.layer_density(layer,biome): continue
			if Vector2(x-clearing.x,z-clearing.z).length()<clearing_radius: continue
			var prop := catalog.pick(digest.substr(21,7).hex_to_int(),layer,biome)
			if prop.is_empty(): continue
			var flip: bool = prop.get("mirror",true) and digest.substr(28,1).hex_to_int()%2==1
			result.append({"prop":prop,"x":x,"z":z,"flip":flip,"biome":biome,"key":layer+":"+coord.key()+"/"+str(gx)+","+str(gy),
				"priority":digest.substr(35,7).hex_to_int()})

## Every prop within `radius` m of `at` rocks for SHAKE_SECONDS (a blow struck
## the ground there); `now` is the shake clock (s), fed on by shake_tick.
static func shake(at: Vector3, radius: float, now: float) -> void:
	if _shakes.is_empty():
		_shakes.resize(MAX_SHAKES)
		_shakes.fill(Vector4.ZERO)
	_shakes[_next_shake] = Vector4(at.x,at.z,now,radius)
	_next_shake = (_next_shake+1)%MAX_SHAKES
	_shake_end = now+SHAKE_SECONDS
	for material: ShaderMaterial in _materials.values():
		material.set_shader_parameter("shakes",_shakes)
		material.set_shader_parameter("shake_seconds",SHAKE_SECONDS)
	shake_tick(now)

## Moves the shake clock on while a shake runs; false once none does (the
## clock then stands past every shake's end).
static func shake_tick(now: float) -> bool:
	if _shake_end<0.0: return false
	for material: ShaderMaterial in _materials.values(): material.set_shader_parameter("shake_now",now)
	if now<_shake_end: return true
	_shake_end = -1.0
	return false

## Ends every shake at once (the world closes; the materials are shared with
## the next one).
static func shake_clear() -> void:
	if _shakes.is_empty(): return
	_shakes.fill(Vector4.ZERO)
	_next_shake = 0
	_shake_end = -1.0
	for material: ShaderMaterial in _materials.values(): material.set_shader_parameter("shakes",_shakes)

## One shared wind material per prop texture, orientation and crystal element.
static func wind_material(prop: Dictionary, mirrored: bool, element: String = "") -> ShaderMaterial:
	var crystal: Texture2D = prop.get("crystal_mask")
	if crystal==null or not Entity.ELEMENT_TINTS.has(element): element = ""
	var key: String = prop.id+("/m" if mirrored else "")+("/"+element if element!="" else "")
	if _materials.has(key): return _materials[key]
	var texture: Texture2D = prop.texture
	var material := ShaderMaterial.new()
	material.shader = load(WIND_SHADER)
	material.set_shader_parameter("albedo_tex",texture)
	material.set_shader_parameter("tex_width",float(texture.get_width()))
	material.set_shader_parameter("tex_height",float(texture.get_height()))
	material.set_shader_parameter("pad",float(WIND_PAD))
	material.set_shader_parameter("max_sway_px",float(SWAY_PX.get(prop.category,0.0)))
	material.set_shader_parameter("sway",float(prop.get("wind",0.0)))
	material.set_shader_parameter("mirrored",mirrored)
	material.set_shader_parameter("view_yaw",CardinalFacing.SCREEN_YAW)
	material.set_shader_parameter("camera_back",CardinalFacing.CAMERA_BACK)
	if not _shakes.is_empty(): material.set_shader_parameter("shakes",_shakes)
	var glow: Texture2D = prop.get("glow_mask")
	if glow!=null:
		material.set_shader_parameter("glow_tex",glow)
		material.set_shader_parameter("has_glow",true)
		var strength := float(prop.get("glow_strength",0.0))
		if strength>0.0: material.set_shader_parameter("glow_strength",strength)
	if element!="":
		material.set_shader_parameter("crystal_tex",crystal)
		material.set_shader_parameter("has_crystal",true)
		material.set_shader_parameter("crystal_tint",Entity.ELEMENT_TINTS[element])
	var normal: Texture2D = prop.get("normal_texture")
	if normal!=null and float(prop.get("depth_strength",0.0))>0.0:
		var footprint: Vector2 = prop.get("footprint",Vector2.ZERO)
		var offset: Vector2 = prop.get("footprint_offset",Vector2.ZERO)
		material.set_shader_parameter("normal_tex",normal)
		material.set_shader_parameter("has_normal",true)
		material.set_shader_parameter("depth_strength",float(prop.depth_strength))
		material.set_shader_parameter("footprint_depth",footprint.y)
		material.set_shader_parameter("plane_behind",-offset.y)
		material.set_shader_parameter("depth_metres",float(prop.get("depth_metres",0.0)))
		material.set_shader_parameter("depth_origin",float(prop.get("depth_origin",0.0)))
		# Trees keep their crown's volume model above the grass (TREE_TRUE_DEPTH).
		material.set_shader_parameter("true_depth_metres",TREE_TRUE_DEPTH if str(prop.get("category",""))=="tree" else COMPACT_TRUE_DEPTH)
	_materials[key] = material
	return material

## Builds the node for one candidate at ground height y.
static func build(candidate: Dictionary, y: float) -> StaticBody3D:
	var prop: Dictionary = candidate.prop
	var body := StaticBody3D.new()
	body.name = "Prop_"+str(prop.id)
	body.position = Vector3(candidate.x,y,candidate.z)
	var footprint: Vector2 = prop.get("footprint",Vector2.ZERO)
	var flat: bool = prop.get("flat",false)
	var solid := not flat and (footprint!=Vector2.ZERO or float(prop.collision_radius)>0.0)
	body.collision_layer = 2 if solid else 0
	body.set_meta("prop_id",prop.id)
	body.set_meta("flip",bool(candidate.flip))
	if flat:
		# Paving is the ground itself: nobody collides with it (layer 0); its
		# footprint shape only tells the cover where to stay away (tufts and
		# the snow, sand and ash layers: GroundCoverProps' paving rule reads
		# the group and the shape).
		body.add_child(ground_quad(prop))
		body.add_child(_cylinder(footprint.x/2.0))
		body.add_to_group(GroundCoverProps.PAVED_GROUP)
		return body
	var elements: Dictionary = prop.get("crystal_elements",{})
	body.add_child(sprite(prop,candidate.flip,str(elements.get(candidate.get("biome",""),""))))
	# Bodies stand in their ground; small cover plants only grow in it.
	if prop.layer=="main" or solid:
		var at := footprint_offset(prop,candidate.flip) if footprint!=Vector2.ZERO else Vector2.ZERO
		# The ground the prop stands in (user 2026-09-27: really connected).
		var decal := PropGroundDecal.create(prop,str(candidate.get("biome","")),str(candidate.get("key","")))
		if decal!=null:
			var forward: float = (decal.mesh as QuadMesh).size.y*PropGroundDecal.FORWARD
			var centre := Vector3(at.x,0.0,at.y+forward).rotated(Vector3.UP,CardinalFacing.SCREEN_YAW)
			decal.position = Vector3(centre.x,PropGroundDecal.LIFT,centre.z)
			body.add_child(decal)
		# The ground it sits in (user 2026-09-28: grass round the stand).
		var nest := PropGroundNest.create(prop,str(candidate.get("biome","")),str(candidate.get("key","")),candidate.flip)
		if nest!=null: body.add_child(nest)
		for shadow: Node3D in contact_shadows(prop,candidate.flip): body.add_child(shadow)
	if solid:
		for shape: CollisionShape3D in collision_shapes(prop,candidate.flip): body.add_child(shape)
	return body

## A flat prop (paving) as a quad lying on the ground: its sprite is rendered
## at the game camera's elevation, so one texel row covers pixel_size /
## sin(elevation) of ground depth and the paving shows at its rendered size
## with square texels, like the terrain's own screen-aligned texels. Lit and
## shadowed like the ground; the anchor texel lies on the node origin.
static func ground_quad(prop: Dictionary) -> MeshInstance3D:
	var texture: Texture2D = prop.texture
	var size := Vector2(texture.get_size())
	var anchor: Vector2 = prop.anchor
	var pixel: float = prop.pixel_size
	var row := pixel/CardinalFacing.VIEW_SIN
	var quad := QuadMesh.new()
	quad.orientation = PlaneMesh.FACE_Y
	quad.size = Vector2(size.x*pixel,size.y*row)
	quad.center_offset = Vector3((size.x/2.0-anchor.x)*pixel,0.0,(size.y/2.0-anchor.y)*row)
	var visual := MeshInstance3D.new()
	visual.name = "Ground"
	visual.mesh = quad
	visual.rotation.y = CardinalFacing.SCREEN_YAW
	visual.position.y = PropGroundDecal.LIFT
	visual.material_override = _ground_material(prop)
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return visual

static func _ground_material(prop: Dictionary) -> StandardMaterial3D:
	var key: String = prop.id+"/ground"
	if _materials.has(key): return _materials[key]
	var material := StandardMaterial3D.new()
	material.albedo_texture = prop.texture
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	material.alpha_scissor_threshold = 0.5
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.roughness = 1.0
	material.metallic_specular = 0.0
	_materials[key] = material
	return material

## World metres per texel row of a prop's upright quad. The sprites are
## rendered at the game camera's elevation, pixel_size metres per texel in
## the view plane; an upright quad shows its height foreshortened by
## cos(elevation), so its rows stand pixel_size / cos(elevation) tall: the
## texels are square on screen and the prop shows at its rendered (true)
## size (user 2026-09-29, prop stage: props looked 0.82x too flat).
static func row_metres(prop: Dictionary) -> float:
	return float(prop.pixel_size)*CardinalFacing.UPRIGHT_ROW_SCALE

## The sprite quad of a prop (also furniture, FurnitureSprites): its anchor
## texel (foot of the sprite) at the node origin, the wind material.
static func sprite(prop: Dictionary, flip: bool, element: String = "") -> MeshInstance3D:
	var texture: Texture2D = prop.texture
	var size := Vector2(texture.get_size())
	var anchor: Vector2 = prop.anchor
	var pixel: float = prop.pixel_size
	var row := row_metres(prop)
	var ax := size.x-anchor.x if flip else anchor.x
	var quad := QuadMesh.new()
	quad.size = Vector2((size.x+2.0*WIND_PAD)*pixel,size.y*row)
	quad.center_offset = Vector3(quad.size.x/2.0-(WIND_PAD+ax)*pixel,anchor.y*row-quad.size.y/2.0,0.0)
	var visual := MeshInstance3D.new()
	visual.name = "Sprite"
	visual.mesh = quad
	visual.material_override = wind_material(prop,flip,element)
	# Every prop casts the real sun/moon shadow (same model as mobs, animals
	# and the player); the shader keeps the caster off its own sprite.
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return visual

## The small contact shadows the sun shadow grows out of (world props and
## furniture): one round the footprint centre, shifted toward the camera so
## it shows below the sprite's base instead of hiding behind it (user
## 2026-09-27: props looked pasted on); a prop of several colliders (an
## arch's legs) gets one under each. Their names begin with
## GroundCoverProps.CONTACT_PREFIX (the cover shades its tufts under them).
static func contact_shadows(prop: Dictionary, flip: bool) -> Array[Node3D]:
	var result: Array[Node3D] = []
	var colliders: Array = prop.get("colliders",[])
	if colliders.size()<2:
		result.append(contact_shadow(prop,flip))
		return result
	for collider: Dictionary in colliders:
		var box: Vector2 = collider.size
		var width := maxf(box.x,box.y)*COLLIDER_CONTACT
		result.append(_contact(Vector2(width,width*CONTACT_DEPTH),collider.offset,result.size()))
	return result

static func contact_shadow(prop: Dictionary, flip: bool) -> Node3D:
	var footprint: Vector2 = prop.get("footprint",Vector2.ZERO)
	return _contact(contact_size(prop),footprint_offset(prop,flip) if footprint!=Vector2.ZERO else Vector2.ZERO,0)

static func _contact(size: Vector2, at: Vector2, index: int) -> Node3D:
	var contact := ContactShadow.create(size,true)
	contact.name = _numbered(GroundCoverProps.CONTACT_PREFIX,index)
	contact.position = Vector3(at.x,CONTACT_LIFT,at.y+size.y*CONTACT_FORWARD).rotated(Vector3.UP,CardinalFacing.SCREEN_YAW)
	return contact

## Contact shadow ellipse: trees around the trunk and roots, everything else
## across most of its visible width (it must reach past the silhouette).
static func contact_size(prop: Dictionary) -> Vector2:
	var footprint: Vector2 = prop.get("footprint",Vector2.ZERO)
	var width: float = prop.texture.get_width()*float(prop.pixel_size)*CONTACT_WIDTH
	if prop.category=="tree" and footprint!=Vector2.ZERO: width = maxf(1.2,footprint.x*2.4)
	return Vector2(width,width*CONTACT_DEPTH)

## Footprint centre relative to the anchor; mirrored sprites mirror it.
static func footprint_offset(prop: Dictionary, flip: bool) -> Vector2:
	var offset: Vector2 = prop.get("footprint_offset",Vector2.ZERO)
	return Vector2(-offset.x if flip else offset.x,offset.y)

## Collision matching the sprite's ground footprint (schema 3): a trunk
## cylinder for trees, a box along the screen axes for rocks, bushes and
## wood, or the prop's own turned boxes (colliders). Schema-2 props keep
## their centred cylinder. The first shape is named "Footprint", further
## ones "Footprint2", ... (GroundCoverProps keeps their cores free of cover).
static func collision_shapes(prop: Dictionary, flip: bool) -> Array[CollisionShape3D]:
	var result: Array[CollisionShape3D] = []
	var footprint: Vector2 = prop.get("footprint",Vector2.ZERO)
	var colliders: Array = prop.get("colliders",[])
	if footprint==Vector2.ZERO:
		result.append(_cylinder(prop.collision_radius))
	elif not colliders.is_empty():
		for collider: Dictionary in colliders:
			result.append(_box(collider.size,collider.offset,collider.yaw,_numbered(FOOTPRINT,result.size())))
	elif prop.category=="tree":
		var trunk := _cylinder(footprint.x/2.0)
		var offset := footprint_offset(prop,flip)
		trunk.position = Vector3(offset.x,COLLIDER_HEIGHT/2.0,offset.y).rotated(Vector3.UP,CardinalFacing.SCREEN_YAW)
		result.append(trunk)
	else:
		result.append(_box(footprint,footprint_offset(prop,flip),0.0,FOOTPRINT))
	return result

## The first node of a kind carries the bare name, the next ones "2", "3", ...
static func _numbered(name: String, index: int) -> String:
	return name if index==0 else name+str(index+1)

static func _cylinder(radius: float) -> CollisionShape3D:
	var cylinder := CylinderShape3D.new()
	cylinder.radius = radius
	cylinder.height = COLLIDER_HEIGHT
	var collision := CollisionShape3D.new()
	collision.name = FOOTPRINT
	collision.shape = cylinder
	collision.position.y = COLLIDER_HEIGHT/2.0
	return collision

## A box along the screen axes (isometric: rotated 45°), turned by `yaw`.
static func _box(size: Vector2, offset: Vector2, yaw: float, name: String) -> CollisionShape3D:
	var box := BoxShape3D.new()
	box.size = Vector3(size.x,COLLIDER_HEIGHT,size.y)
	var collision := CollisionShape3D.new()
	collision.name = name
	collision.shape = box
	collision.rotation.y = CardinalFacing.SCREEN_YAW+yaw
	collision.position = Vector3(offset.x,COLLIDER_HEIGHT/2.0,offset.y).rotated(Vector3.UP,CardinalFacing.SCREEN_YAW)
	return collision
