class_name WorldPropScatter
extends RefCounted
## Deterministic prop placement per chunk: a jittered grid, one candidate per
## cell, decided only by world seed + chunk + cell. Load order never matters.
## `biome_at(x, z) -> String` picks each candidate's biome (density and prop
## weights); an empty biome skips the candidate. Props render as wind-swayed
## Y-billboard quads (world_prop_wind.gdshader). The water plants are a layer
## of their own (WorldWaterPlants); `build` makes their nodes too.
## Spacing (2026-09-23, no more piles): a main prop yields to any stronger
## main candidate (higher digest priority) of this or a neighbouring chunk
## within MAIN_SPACING, and ground cover keeps COVER_CLEARANCE from main props.
## Neighbours are judged with `spacing_biome` (terrain-only, no residency), so
## the result never depends on which chunks happen to be loaded.
## Groves (2026-10-03, WorldGroves): in worlds that have them, trees stand in
## stands on a "grove" layer of their own (a finer grid), the main layer
## keeps only the open ground outside the stands and their edge bands, and
## the cover keeps its clearance from the stands' trees too.

const CELLS_PER_AXIS := {"main":4,"cover":8,"grove":6}
## A grove candidate stays this share of its cell away from the cell's sides,
## so two trees of neighbouring cells never stand closer than 2x that.
const GROVE_JITTER := 0.2
const CHUNK_METRES := 16.0
## The memo key of the grove field (candidates); chunk keys hold the rest.
const MEMO_GROVES := "groves"
## A candidate's rolls are slices of its cell's digest: ROLL_DIGITS hex
## characters from these offsets, a unit roll divided by ROLL_SCALE ("mix"
## is the grove layer's leading-model roll, "flip" one character).
const ROLL_DIGITS := 7
const ROLL_SCALE := 0x10000000
const SLOTS := {"chance":0,"x":7,"z":14,"pick":21,"flip":28,"priority":35,"mix":42}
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
## Floating leaves ride the water on a shader of their own.
const AFLOAT_SHADER := "res://scripts/world/props/world_prop_afloat.gdshader"
## Spare texels left and right of each sprite for swayed rows.
const WIND_PAD := 4
## Largest sway (texels at the top row) per category at wind 1.0.
const SWAY_PX := {"tree":3.0,"bush":1.5,"plant":1.0,"rock":0.0,"prop":0.0,"ruin":0.0}
## Trees take their true depth up to this height (above the tallest grass,
## GroundCover); their crowns keep the volume model. Compact props (rocks,
## bushes, traces) take it at every height.
const TREE_TRUE_DEPTH := 1.0
const COMPACT_TRUE_DEPTH := 1000.0
## Running shakes (world_prop_wind.gdshader shakes: x, z, start s, radius m)
## and their kicks (0: a blow's tremble; else a touch's first swing), the
## newest MAX_SHAKES (the size of the shader's arrays); the clock they run
## on (the global shader uniform SHAKE_CLOCK) and when the last one ends.
const MAX_SHAKES := 16
const SHAKE_SECONDS := 1.2
const SHAKE_CLOCK := &"prop_shake_now"
## Touches (user 2026-10-08: every prop it makes sense for is walked through
## and answers a passing body; solid ones answer a body running into them).
## A touch shakes the props within TOUCH_RADIUS of the touched one's origin.
## Rigid categories and props the catalogue calls rigid (stumps) never
## answer; a walk-through prop is touched within
## TOUCH_WIDTH of its sprite's width (inside TOUCH_REACH, m), a solid one
## within BUMP_MARGIN of its foot. Bushes are walked through: they keep
## their footprint shapes (the cover and their nest read them) and collide
## with nothing.
const TOUCH_RADIUS := 0.3
const RIGID := ["rock","ruin"]
const SOFT := ["bush"]
const TOUCH_WIDTH := 0.3
const TOUCH_REACH := Vector2(0.2,0.75)
const BUMP_MARGIN := 0.2
## The sounds of a touch (sfx-master-plan 4.12) and the props that take the
## cactus's and the dry plants' (by id).
const RUSTLE_REED := &"sfx_prop_rustle_reed"
const RUSTLE_BUSH := &"sfx_prop_rustle_bush"
const RUSTLE_LEAFY := &"sfx_prop_rustle_leafy"
const RUSTLE_DRY := &"sfx_prop_rustle_dry"
const BUMP_TREE := &"sfx_prop_bump_tree"
const BUMP_CACTUS := &"sfx_prop_bump_cactus"
const LEAF_PLOP := &"sfx_prop_leaf_plop"
const CACTUS := "cactus"
const DRY_PLANTS := ["thorn_bush","seed_stalks"]
static var _materials: Dictionary = {}
static var _shakes := PackedVector4Array()
static var _kicks := PackedFloat32Array()
static var _next_shake := 0
static var _shake_end := -1.0
## The shakes changed since the materials last took them.
static var _shakes_stale := false

## `memo` keeps what the spacing rule reads of each chunk (its main and grove
## candidates before the local filters, and the grove field) between calls:
## they depend on the seed, the catalogue and `spacing_biome` alone, and
## every chunk is asked for again by its eight neighbours. A caller that
## passes one keeps it to one world and bounds its size.
static func candidates(seed: WorldSeed, catalog: WorldPropCatalog, coord: ChunkCoord, clearing: Vector3, clearing_radius: float, biome_at: Callable = Callable(), spacing_biome: Callable = Callable(), groves: bool = WorldGroves.enabled(), memo: Dictionary = {}) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if seed==null or catalog==null or catalog.is_empty() or coord==null: return result
	var judge := spacing_biome if spacing_biome.is_valid() else biome_at
	if groves and not memo.has(MEMO_GROVES): memo[MEMO_GROVES] = WorldGroves.create(seed,catalog)
	var field: WorldGroves = memo[MEMO_GROVES] if groves else null
	# Main (and grove) candidates of the 3x3 chunk neighbourhood (before local filters).
	var nearby: Array[Dictionary] = []
	var stands: Array[Dictionary] = []
	for dy in range(-1,2):
		for dx in range(-1,2):
			var other := ChunkCoord.create(coord.x+dx,coord.y+dy)
			if other==null: continue
			var known: Dictionary = memo.get(other.key(),{})
			if known.is_empty():
				var mains: Array[Dictionary] = []
				var groved: Array[Dictionary] = []
				_layer(mains,seed,catalog,other,Vector3.ZERO,0.0,"main",judge)
				if field!=null: _grove_layer(groved,seed,catalog,field,other,Vector3.ZERO,0.0,judge)
				known = {"main":mains,"stands":groved}
				memo[other.key()] = known
			nearby.append_array(known.main)
			stands.append_array(known.stands)
	var main: Array[Dictionary] = []
	_layer(main,seed,catalog,coord,clearing,clearing_radius,"main",biome_at)
	if field!=null:
		nearby = _open(nearby,field)
		main = _open(main,field)
	for candidate: Dictionary in main:
		if not _yields(candidate,nearby): result.append(candidate)
	if field!=null: _grove_layer(result,seed,catalog,field,coord,clearing,clearing_radius,biome_at)
	var blockers := nearby+stands
	var cover: Array[Dictionary] = []
	_layer(cover,seed,catalog,coord,clearing,clearing_radius,"cover",biome_at)
	for candidate: Dictionary in cover:
		var clear := true
		for other: Dictionary in blockers:
			if Vector2(candidate.x-other.x,candidate.z-other.z).length()<COVER_CLEARANCE:
				clear = false
				break
		if clear: result.append(candidate)
	return result

## The main candidates on open ground: none in a stand or its edge band
## (where the grove layer stands), all in a biome without groves.
static func _open(layer: Array[Dictionary], field: WorldGroves) -> Array[Dictionary]:
	return layer.filter(func(candidate: Dictionary) -> bool:
		return field.zone_of(field.above(candidate.x,candidate.z,candidate.biome)) in [WorldGroves.Zone.NONE,WorldGroves.Zone.OPEN])

## The grove layer of a chunk: on its own grid, a tree where a stand holds
## one (WorldGroves.tree), a bush in a cell of a stand's edge band.
static func _grove_layer(result: Array[Dictionary], seed: WorldSeed, catalog: WorldPropCatalog, field: WorldGroves, coord: ChunkCoord, clearing: Vector3, clearing_radius: float, biome_at: Callable) -> void:
	var cells: int = CELLS_PER_AXIS.grove
	var cell := CHUNK_METRES/cells
	for gy in range(cells):
		for gx in range(cells):
			var cell_key := coord.key()+"/"+str(gx)+","+str(gy)
			var digest := seed.domain_hash("props-grove",cell_key)
			var chance := roll_unit(digest,"chance")
			var x := coord.x*CHUNK_METRES+(gx+GROVE_JITTER+roll_unit(digest,"x")*(1.0-2.0*GROVE_JITTER))*cell
			var z := coord.y*CHUNK_METRES+(gy+GROVE_JITTER+roll_unit(digest,"z")*(1.0-2.0*GROVE_JITTER))*cell
			var biome := str(biome_at.call(x,z)) if biome_at.is_valid() else WorldPropCatalog.ANY
			if biome.is_empty() or Vector2(x-clearing.x,z-clearing.z).length()<clearing_radius: continue
			var above := field.above(x,z,biome)
			var pick := roll(digest,"pick")
			var prop := {}
			match field.zone_of(above):
				WorldGroves.Zone.STAND:
					if chance<WorldGroves.tree_chance(above): prop = field.tree(x,z,biome,roll_unit(digest,"mix"),pick)
				WorldGroves.Zone.EDGE:
					if chance<WorldGroves.EDGE_BUSH: prop = catalog.pick_kind(pick,"bush","main",biome)
			if not prop.is_empty(): result.append(_candidate(prop,x,z,biome,"grove:"+cell_key,digest))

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
			var cell_key := coord.key()+"/"+str(gx)+","+str(gy)
			var digest := seed.domain_hash(domain,cell_key)
			var x := coord.x*CHUNK_METRES+gx*cell+margin+roll_unit(digest,"x")*(cell-2.0*margin)
			var z := coord.y*CHUNK_METRES+gy*cell+margin+roll_unit(digest,"z")*(cell-2.0*margin)
			var biome := str(biome_at.call(x,z)) if biome_at.is_valid() else WorldPropCatalog.ANY
			if biome.is_empty() or catalog.layer_empty(layer,biome) or roll_unit(digest,"chance")>=catalog.layer_density(layer,biome): continue
			if Vector2(x-clearing.x,z-clearing.z).length()<clearing_radius: continue
			var prop := catalog.pick(roll(digest,"pick"),layer,biome)
			if not prop.is_empty(): result.append(_candidate(prop,x,z,biome,layer+":"+cell_key,digest))

## A candidate of a cell: its prop at (x, z), mirrored by the digest's flip
## roll where the prop may be, and its priority for the spacing rule.
static func _candidate(prop: Dictionary, x: float, z: float, biome: String, key: String, digest: String) -> Dictionary:
	var flip: bool = prop.get("mirror",true) and digest.substr(SLOTS.flip,1).hex_to_int()%2==1
	return {"prop":prop,"x":x,"z":z,"flip":flip,"biome":biome,"key":key,"priority":roll(digest,"priority")}

## A digest's roll in the named slot, in [0, ROLL_SCALE).
static func roll(digest: String, slot: String) -> int:
	return roll_at(digest,SLOTS[slot])

## A digest's roll from the character offset `at`, in [0, ROLL_SCALE).
static func roll_at(digest: String, at: int) -> int:
	return digest.substr(at,ROLL_DIGITS).hex_to_int()

## A digest's roll in the named slot, in [0, 1).
static func roll_unit(digest: String, slot: String) -> float:
	return roll(digest,slot)/float(ROLL_SCALE)

## Every prop within `radius` m of `at` rocks for SHAKE_SECONDS (a blow struck
## the ground there; with a `kick` a touch, see TOUCH_RADIUS); `now` is the
## shake clock (shake_clock), moved on by shake_tick, which also hands the
## new shake to the materials.
static func shake(at: Vector3, radius: float, now: float, kick: float = 0.0) -> void:
	if _shakes.is_empty():
		_shakes.resize(MAX_SHAKES)
		_shakes.fill(Vector4.ZERO)
		_kicks.resize(MAX_SHAKES)
		_kicks.fill(0.0)
	_shakes[_next_shake] = Vector4(at.x,at.z,now,radius)
	_kicks[_next_shake] = kick
	_next_shake = (_next_shake+1)%MAX_SHAKES
	_shake_end = now+SHAKE_SECONDS
	_shakes_stale = true

## A body touched the prop standing at `at`: it swings out by `kick`
## (positive: towards the screen's right; its size the share of the full
## swing) and back.
static func touch(at: Vector3, kick: float, now: float) -> void:
	shake(at,TOUCH_RADIUS,now,kick)

## The shakes' clock (s).
static func shake_clock() -> float:
	return Time.get_ticks_msec()/1000.0

## Moves the shake clock on while a shake runs and hands new shakes to the
## materials (once per frame, however many began); false once none runs
## (the clock then stands past every shake's end).
static func shake_tick(now: float) -> bool:
	if _shake_end<0.0: return false
	if _shakes_stale: _hand_shakes()
	RenderingServer.global_shader_parameter_set(SHAKE_CLOCK,now)
	if now<_shake_end: return true
	_shake_end = -1.0
	return false

static func _hand_shakes() -> void:
	_shakes_stale = false
	# The shared materials also hold paving's plain ground materials and the
	# floating leaves' own.
	for entry: Variant in _materials.values():
		var material := entry as ShaderMaterial
		if material==null or material.shader==null or material.shader.resource_path!=WIND_SHADER: continue
		material.set_shader_parameter("shakes",_shakes)
		material.set_shader_parameter("shake_kicks",_kicks)
		material.set_shader_parameter("shake_seconds",SHAKE_SECONDS)

## Ends every shake at once (the world closes; the materials are shared with
## the next one).
static func shake_clear() -> void:
	if _shakes.is_empty(): return
	_shakes.fill(Vector4.ZERO)
	_kicks.fill(0.0)
	_next_shake = 0
	_shake_end = -1.0
	_hand_shakes()

## How a passing body touches a prop: {} for the rigid ones and paving, else
## {reach (m round its origin), bump (a solid prop: a body only runs into
## it), bush (walked through, slowly: WorldGait), lying (floating leaves:
## they drift, PropTouches), sound (the event it answers with, &"" for
## none)}.
static func touch_of(prop: Dictionary) -> Dictionary:
	var category := str(prop.get("category",""))
	if category in RIGID or prop.get("rigid",false) or prop.get("flat",false): return {}
	var footprint: Vector2 = prop.get("footprint",Vector2.ZERO)
	var foot := maxf(float(prop.get("collision_radius",0.0)),maxf(footprint.x,footprint.y)*0.5)
	if foot>0.0 and not category in SOFT: return {"reach":foot+BUMP_MARGIN,"bump":true,"bush":false,"lying":false,"sound":_bump_sound(prop)}
	var width: float = (prop.texture as Texture2D).get_width()*float(prop.pixel_size)
	var touch := {"reach":clampf(maxf(foot,width*TOUCH_WIDTH),TOUCH_REACH.x,TOUCH_REACH.y),"bump":false,"bush":category in SOFT,
		"lying":bool(prop.get("lying",false))}
	touch.sound = _brush_sound(prop,touch)
	return touch

## The sound of a body running into a solid prop: trees and cacti answer
## (user 2026-10-09), other solid props stay silent.
static func _bump_sound(prop: Dictionary) -> StringName:
	if str(prop.get("category",""))=="tree": return BUMP_TREE
	return BUMP_CACTUS if str(prop.id).contains(CACTUS) else &""

## The sound of a body passing through a prop: a plop for floating leaves, a
## full rustle for a bush, the reeds' for water plants standing in the air
## (plants on the bed are under water: silent), a brittle one for the dry
## plants, a leafy one for the rest.
static func _brush_sound(prop: Dictionary, touch: Dictionary) -> StringName:
	if touch.lying: return LEAF_PLOP
	if touch.bush: return RUSTLE_BUSH
	if str(prop.get("layer",""))==WorldPropCatalog.WATER_LAYER:
		return &"" if str(prop.get("habitat",""))==WorldPropCatalog.BED else RUSTLE_REED
	for dry: String in DRY_PLANTS:
		if str(prop.id).contains(dry): return RUSTLE_DRY
	return RUSTLE_LEAFY

## One shared wind material per prop texture, orientation, crystal element
## and water motion (WorldWaterPlants.motion_of: "" in the air, "swell" under
## water, "flow" in running water).
static func wind_material(prop: Dictionary, mirrored: bool, element: String = "", motion: String = "") -> ShaderMaterial:
	var crystal: Texture2D = prop.get("crystal_mask")
	if crystal==null or not Entity.ELEMENT_TINTS.has(element): element = ""
	var key: String = prop.id+("/m" if mirrored else "")+("/"+element if element!="" else "")+("/"+motion if motion!="" else "")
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
	if motion!="": material.set_shader_parameter(motion,1.0)
	material.set_shader_parameter("view_yaw",CardinalFacing.SCREEN_YAW)
	material.set_shader_parameter("camera_back",CardinalFacing.CAMERA_BACK)
	if not _shakes.is_empty():
		material.set_shader_parameter("shakes",_shakes)
		material.set_shader_parameter("shake_kicks",_kicks)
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
	# A soft prop (a bush) has a foot, but bodies walk through it.
	body.collision_layer = 2 if solid and not str(prop.category) in SOFT else 0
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
	if prop.get("lying",false):
		# Floating leaves lie on the water: a quad on its surface that rides
		# it, nothing to collide with.
		var leaves := ground_quad(prop)
		leaves.material_override = _afloat_material(prop)
		body.add_child(leaves)
		return body
	var elements: Dictionary = prop.get("crystal_elements",{})
	body.add_child(sprite(prop,candidate.flip,str(elements.get(candidate.get("biome",""),"")),WorldWaterPlants.motion_of(candidate)))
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

## A flat prop (paving, floating leaves) as a quad lying on the ground: its sprite is rendered
## at the game camera's elevation, so one texel row covers pixel_size /
## sin(elevation) of ground depth and the paving shows at its rendered size
## with square texels, like the terrain's own screen-aligned texels. Lit and
## shadowed like the ground; the anchor texel lies on the node origin.
static func ground_quad(prop: Dictionary) -> MeshInstance3D:
	var rect := ground_rect(prop)
	var quad := QuadMesh.new()
	quad.orientation = PlaneMesh.FACE_Y
	quad.size = rect.size
	quad.center_offset = Vector3(rect.get_center().x,0.0,rect.get_center().y)
	var visual := MeshInstance3D.new()
	visual.name = "Ground"
	visual.mesh = quad
	visual.rotation.y = CardinalFacing.SCREEN_YAW
	visual.position.y = PropGroundDecal.LIFT
	visual.material_override = _ground_material(prop)
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return visual

## The ground a lying sprite covers, in its quad's own axes (x along the
## screen's right, y towards the camera; m from the prop's origin).
static func ground_rect(prop: Dictionary) -> Rect2:
	var size := Vector2((prop.texture as Texture2D).get_size())
	var anchor: Vector2 = prop.anchor
	var pixel: float = prop.pixel_size
	var row := pixel/CardinalFacing.VIEW_SIN
	return Rect2(-anchor.x*pixel,-anchor.y*row,size.x*pixel,size.y*row)

## The corners of that ground as world offsets (x, z) from the prop's origin.
static func ground_corners(prop: Dictionary) -> PackedVector2Array:
	var rect := ground_rect(prop)
	var corners := PackedVector2Array()
	for corner: Vector2 in [rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)]:
		var turned := Vector3(corner.x,0.0,corner.y).rotated(Vector3.UP,CardinalFacing.SCREEN_YAW)
		corners.append(Vector2(turned.x,turned.z))
	return corners

static func _afloat_material(prop: Dictionary) -> ShaderMaterial:
	var key: String = prop.id+"/afloat"
	if _materials.has(key): return _materials[key]
	var material := ShaderMaterial.new()
	material.shader = load(AFLOAT_SHADER)
	material.set_shader_parameter("albedo_tex",prop.texture)
	material.set_shader_parameter("texel_metres",Vector2(float(prop.pixel_size),float(prop.pixel_size)/CardinalFacing.VIEW_SIN))
	material.set_shader_parameter("view_yaw",CardinalFacing.SCREEN_YAW)
	_materials[key] = material
	return material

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
static func sprite(prop: Dictionary, flip: bool, element: String = "", motion: String = "") -> MeshInstance3D:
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
	visual.material_override = wind_material(prop,flip,element,motion)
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
