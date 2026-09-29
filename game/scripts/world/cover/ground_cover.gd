class_name GroundCover
extends RefCounted
## Standing ground cover per terrain chunk (user 2026-09-28, binding): grass
## is higher and everything standing in it — creatures and props — really
## stands IN it. Upright pixel tufts (MultiMesh, one per ~0.4 m) grow on the
## covered texture sets; each faces the screen, so the depth test does the
## rest: a tuft in front of a foot or a prop's base covers it, one behind is
## covered. Tufts are lit like the ground and tinted like its biome, so the
## cover and the terrain are the same colour (no double overlay: props on
## covered ground get no flat decal or nest). Wind, bending away from actors
## and trampled trails live in ground_cover.gdshader, fed by GroundCoverField.
##
## Heights come from a 1 m ray grid over the chunk; tufts skip water, edited
## columns and steep spots (terrace edges). Props stand in the grass, each
## computed from its own sprite and collision shape (user 2026-09-28): the
## ground stays free only inside a trunk or a rock's core (bushes hang into
## the grass), a rim of tufts roots along each prop's own bottom contour and
## is drawn a little nearer along the view ray (same screen pixels), so it
## grows over roots, a bush's or a rock's bottom edge like grass in front of
## it; every other tuft sorts against the prop by its true depth. In a low prop's
## stand the grass stays short, so no rock vanishes in tall grass.

const SHADER := "res://scripts/world/cover/ground_cover.gdshader"
## Texture sets with standing cover (grass, grove and forest use "grass").
const COVERED_SETS := ["grass"]
## Props' pixel grid; atlas cell incl. the bend pad on both sides.
const PX_PER_METRE := 24.0
const CELL := Vector2i(18,16)
const PAD := 3
## Short tufts (~0.25-0.4 m) and tall ones (~0.45-0.65 m).
const SHORT_VARIANTS := 4
const TALL_VARIANTS := 4
## Tuft spacing (jittered grid) and tall-patch share of the ground.
const SPACING := 0.33
const TALL_SHARE := 0.3
const PATCH_METRES := 5.0
## A 1 m height cell steeper than this carries no tufts (terrace edges).
const MAX_RISE := 0.3
## Share of a rock's collision box kept free: its middle only. Rocks take
## their true depth all over (world_prop_wind.gdshader), so tufts inside
## the rock stay hidden behind it and grass grows up to its real outline
## (the box is coarse: bays between chunks are open ground). Trees keep only
## the trunk's core free (their collision circle spans the roots, grass
## grows between).
const ROCK_CORE := 0.5
const TRUNK_CORE := 0.45
## Props this far outside a quadrant still shape its cover (stands reach
## across chunk borders).
const PROP_REACH := 4.0
## Stand zone (short grass round a low prop): past the base's half width
## and in front of its front edge.
const STAND_MARGIN := 0.2
const STAND_FRONT := 0.15
## Props lower than this keep short grass in their stand.
const TALL_PROP_METRES := 2.0
## Rim: a tuft roots on the prop's bottom contour every RIM_PX sprite pixels
## (grass is densest where ground and prop meet), right under the contour's
## true 3D point (the depth map, as world_prop_wind.gdshader); contour
## points higher than RIM_FLOAT above the ground (crowns, overhangs) get
## none. Without depth data: contour stretches higher than RIM_REACH above
## the lowest row get none.
const RIM_PX := 2
const RIM_FLOAT := 0.15
## A second rim row this far in front of the contour (m).
const RIM_SECOND := 0.1
const RIM_REACH := 0.45
## Rim tufts are drawn this much nearer along the view ray (view depth, m):
## a prop's base row sits world_prop_wind.gdshader base_clearance (0.08) in
## front of the ground point on its ray, the tuft's root row on the same
## ground point, so the tuft needs a little more to cover the lowest row.
## Every higher tuft pixel is in front of the base anyway (1.73 m per metre).
const RIM_BIAS := 0.12
## Stands in metres per prop id and flip (pure cache of sprite data).
static var _stands: Dictionary = {}
const NAME := "GroundCover"
## A point moved d toward the camera rises d*SCREEN_RISE on the same pixel.
const SCREEN_RISE := 0.70710678
## Sine and cosine of the view's elevation (iso camera, 35.26 deg).
const VIEW_SIN := CardinalFacing.VIEW_SIN
const VIEW_COS := CardinalFacing.VIEW_COS

static var _material: ShaderMaterial
static var _mesh: QuadMesh

static func covers(texture_set: String) -> bool:
	return texture_set in COVERED_SETS

## The shared material (GroundCoverField updates its actor/trail uniforms).
static func material() -> ShaderMaterial:
	if _material!=null: return _material
	_material = ShaderMaterial.new()
	_material.shader = load(SHADER)
	_material.set_shader_parameter("atlas",ImageTexture.create_from_image(atlas()))
	_material.set_shader_parameter("cell_px",Vector2(CELL))
	_material.set_shader_parameter("view_yaw",CardinalFacing.SCREEN_YAW)
	_material.set_shader_parameter("actor_shadow_core",ContactShadow.CORE)
	_material.set_shader_parameter("actor_shadow_rim",ContactShadow.RIM)
	_material.set_shader_parameter("shadow_core_radius",ContactShadow.CORE_RADIUS)
	_material.set_shader_parameter("shadow_rim_radius",ContactShadow.RIM_RADIUS)
	return _material

static func mesh() -> QuadMesh:
	if _mesh!=null: return _mesh
	_mesh = QuadMesh.new()
	_mesh.size = Vector2(CELL)/PX_PER_METRE
	_mesh.center_offset = Vector3(0.0,_mesh.size.y*0.5,0.0)
	_mesh.material = material()
	return _mesh

## Tuft atlas, one row: SHORT_VARIANTS short tufts, then TALL_VARIANTS tall
## ones, drawn in the calm grass palette (ground_decals.json nest tones =
## terrain_art PALETTES) and tinted per biome by the instance colour.
static func atlas() -> Image:
	var data := PropGroundDecal.index()
	var tones := {"outline":Color("263f22"),"shade":Color("3f6530"),"base":Color("55803a"),"light":Color("6c9745"),"high":Color("8cb45a")}
	var style: Dictionary = data.get("sets",{}).get("grass",{}).get("nest",{})
	for key: String in style.get("tones",{}): tones[key] = Color.html(str(style.tones[key]))
	var count := SHORT_VARIANTS+TALL_VARIANTS
	var image := Image.create(CELL.x*count,CELL.y,false,Image.FORMAT_RGBA8)
	for index in range(count):
		var tall := index>=SHORT_VARIANTS
		var height := (11+index-SHORT_VARIANTS)+int(index%2) if tall else 6+index
		_tuft(image,index*CELL.x,height,index,tones)
	return image

## One tuft: a fan of blades from a shared root, back blades darker, tips
## light with the odd bright one (the ground texture's clumps, upright).
static func _tuft(image: Image, left: int, height: int, salt: int, tones: Dictionary) -> void:
	var half := 3+(salt%3)
	var centre := left+CELL.x/2
	var bottom := CELL.y-1
	for layer in range(2):
		for dx in range(-half,half+1):
			# Alternate columns: back blades (layer 0), then front blades.
			if posmod(dx+salt,2)!=layer: continue
			var side := float(dx)/(half+0.5)
			var jitter := _hash(dx,salt,layer)
			var length := maxi(2,roundi(height*(1.0-0.55*side*side)*(0.7+0.3*jitter)*(0.85 if layer==0 else 1.0)))
			for k in range(length):
				var t := float(k)/float(maxi(1,length-1))
				var colour: Color
				if layer==0: colour = tones.outline if t<0.3 else (tones.shade if t<0.75 else tones.base)
				else: colour = tones.shade if t<0.25 else (tones.base if t<0.6 else (tones.light if t<0.92 or jitter<0.6 else tones.high))
				var x := centre+dx+roundi(side*k*0.45)
				if x>=left+PAD and x<left+CELL.x-PAD: image.set_pixel(x,bottom-k,colour)

static func _hash(x: int, y: int, z: int) -> float:
	return float(_hash_bits(x,y,z))/float(0x1000000)

## 24 hash bits of a grid point.
static func _hash_bits(x: int, y: int, z: int = 11) -> int:
	var h := (x*374761393+y*668265263+z*144269504) & 0xFFFFFFFF
	h = ((h ^ (h >> 13))*1274126177) & 0xFFFFFFFF
	return (h ^ (h >> 16)) & 0xFFFFFF

## Heights on a 1 m grid over one chunk quadrant (world metres), from rays
## that hit terrain ground (this chunk or, on its border, the neighbour's).
## NAN where nothing was hit.
static func heights(world: GeneratedWorld, body: StaticBody3D, origin: Vector2, size: float) -> PackedFloat32Array:
	var n := int(size)+1
	var result := PackedFloat32Array()
	result.resize(n*n)
	for j in range(n):
		for i in range(n):
			var hit := world.terrain_ray(origin.x+i,origin.y+j)
			var ground: bool = not hit.is_empty() and (hit.collider==body or (hit.collider as Node).has_meta("chunk_key"))
			result[j*n+i] = hit.position.y if ground else NAN
	return result

## Builds the cover for one quadrant of a chunk (a child of the chunk body,
## freed with it); null when nothing grows there. What does not change per
## tuft is looked up once: the 2 m ground cells (cover tint), the chunk's
## edited columns, and the props near the quadrant sorted into 1 m buckets,
## so each tuft tests only the few props reaching its bucket (a dense
## forest quadrant stays well inside a frame).
static func build(world: GeneratedWorld, body: StaticBody3D, origin: Vector2, size: float) -> MultiMeshInstance3D:
	var grid := heights(world,body,origin,size)
	var n := int(size)+1
	var offset := body.global_position
	var near := _props_near(world,origin,size)
	var stands := _stand_zones(near,body,world.props)
	var buckets := _buckets(origin-Vector2(offset.x,offset.z),size,_solids(near,body,world.props),stands,_contacts(near,body))
	var tints := _ground_tints(world,origin,size)
	var chunk := TerrainEdits.chunk_of(TerrainEdits.column_at(origin.x,origin.y))
	var edited: Dictionary = (world.edits.chunks.get(chunk,{}) as Dictionary).get("columns",{})
	var edited_base := chunk*TerrainEdits.CHUNK_COLUMNS
	var patches := {}
	var spots: Array = []
	var steps := int(size/SPACING)
	var seed_x := floori(origin.x/SPACING)
	var seed_z := floori(origin.y/SPACING)
	for j in range(steps):
		for i in range(steps):
			# One hash per tuft: jitter x, jitter z, variant pick, mirror.
			var bits := _hash_bits(seed_x+i,seed_z+j)
			var x := origin.x+(i+float(bits & 0xFF)/256.0)*SPACING
			var z := origin.y+(j+float((bits >> 8) & 0xFF)/256.0)*SPACING
			var tint: Variant = _tint_at(tints,origin,size,x,z)
			if tint==null: continue
			if not edited.is_empty() and edited.has(TerrainEdits.column_at(x,z)-edited_base): continue
			var y := _height_at(grid,n,x-origin.x,z-origin.y)
			if is_nan(y): continue
			var local := Vector3(x-offset.x,y-offset.y,z-offset.z)
			var bucket: Array = buckets[_bucket_of(origin,size,x,z)]
			if inside_solid(bucket[0],local): continue
			var tall: bool = _patch(x,z,patches)>1.0-TALL_SHARE and not in_low_stand(bucket[1],local)
			var pick := float((bits >> 16) & 0x7F)/128.0
			var variant := SHORT_VARIANTS+int(pick*TALL_VARIANTS) if tall else int(pick*SHORT_VARIANTS)
			# Field tufts stand where they grow; only the rim (below) grows over
			# a prop's base.
			spots.append([local,variant,float((bits >> 23) & 1),0.0,(tint as Color)*_contact_shade(bucket[2],local)])
	# Rim tufts along every stand's bottom contour inside this quadrant.
	var area := Rect2(origin,Vector2(size,size))
	for zone: Array in stands:
		var stand: Dictionary = zone[1]
		for index in range((stand.rim as Array).size()):
			var rim: Vector2 = stand.rim[index]
			var local: Vector3 = zone[0]+Vector3(rim.x,0.0,rim.y).rotated(Vector3.UP,CardinalFacing.SCREEN_YAW)
			var world_at := local+offset
			if not area.has_point(Vector2(world_at.x,world_at.z)): continue
			var tint: Variant = _tint_at(tints,origin,size,world_at.x,world_at.z)
			if tint==null: continue
			if not edited.is_empty() and edited.has(TerrainEdits.column_at(world_at.x,world_at.z)-edited_base): continue
			var y := _height_at(grid,n,world_at.x-origin.x,world_at.z-origin.y)
			if is_nan(y): continue
			local.y = y-offset.y
			var pick := _hash(index,roundi(world_at.x*8.0),roundi(world_at.z*8.0))
			var variant := int(pick*SHORT_VARIANTS) if bool(stand.low) else SHORT_VARIANTS/2+int(pick*SHORT_VARIANTS)
			var bucket: Array = buckets[_bucket_of(origin,size,world_at.x,world_at.z)]
			spots.append([local,variant,1.0 if pick<0.5 else 0.0,RIM_BIAS,(tint as Color)*_contact_shade(bucket[2],local)])
	if spots.is_empty(): return null
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = mesh()
	multimesh.instance_count = spots.size()
	var basis := Basis(Vector3.UP,CardinalFacing.SCREEN_YAW)
	for index in range(spots.size()):
		var spot: Array = spots[index]
		multimesh.set_instance_transform(index,Transform3D(basis,spot[0]))
		multimesh.set_instance_color(index,spot[4])
		multimesh.set_instance_custom_data(index,Color(float(spot[1]),float(spot[2]),float(spot[3]),0.0))
	var node := MultiMeshInstance3D.new()
	node.name = NAME
	node.multimesh = multimesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

## Cover tint per 2 m ground cell of the area (row-major, 2 m cells from
## `origin`), null where nothing grows (no ground, uncovered set).
static func _ground_tints(world: GeneratedWorld, origin: Vector2, size: float) -> Array:
	var cells := int(ceilf(size/2.0))
	var result: Array = []
	for j in range(cells):
		for i in range(cells):
			var cell := world.cell_at(origin.x+i*2.0+1.0,origin.y+j*2.0+1.0)
			var tint: Variant = null
			# Stream cells stay clear: their water and bed show (user 2026-09-29).
			if not cell.is_empty() and str(cell.get("kind",""))=="ground" and not cell.has("stream"):
				var surface: Array = TerrainPresenter.SURFACES.get(str(cell.get("biome","")),[""])
				if covers(str(surface[0])): tint = surface[1]
			result.append(tint)
	return result

static func _tint_at(tints: Array, origin: Vector2, size: float, x: float, z: float) -> Variant:
	var cells := int(ceilf(size/2.0))
	return tints[clampi(floori((z-origin.y)/2.0),0,cells-1)*cells+clampi(floori((x-origin.x)/2.0),0,cells-1)]

## The props' solids, low stands and contact shadows sorted into 1 m
## buckets over the area (chunk space `from`): [[solids], [stands],
## [contacts]] per bucket, each element in every bucket its reach touches.
static func _buckets(from: Vector2, size: float, solids: Array, stands: Array, contacts: Array) -> Array:
	var cells := int(size)
	var result: Array = []
	for index in range(cells*cells): result.append([[],[],[]])
	var sorted := func(kind: int, element: Array, centre: Vector3, reach: float) -> void:
		var low := Vector2i(floori(centre.x-reach-from.x),floori(centre.z-reach-from.y))
		var high := Vector2i(floori(centre.x+reach-from.x),floori(centre.z+reach-from.y))
		for j in range(maxi(low.y,0),mini(high.y,cells-1)+1):
			for i in range(maxi(low.x,0),mini(high.x,cells-1)+1):
				(result[j*cells+i][kind] as Array).append(element)
	for solid: Array in solids:
		var shape: Shape3D = solid[1]
		var reach: float = (shape as CylinderShape3D).radius if shape is CylinderShape3D else Vector2((shape as BoxShape3D).size.x,(shape as BoxShape3D).size.z).length()*0.5
		sorted.call(0,solid,(solid[0] as Transform3D).affine_inverse().origin,reach*float(solid[2]))
	for zone: Array in stands:
		var stand: Dictionary = zone[1]
		if bool(stand.low): sorted.call(1,zone,zone[0],absf(float(stand.x))+float(stand.half)+STAND_MARGIN+absf(float(stand.front))+STAND_FRONT+0.05)
	for contact: Array in contacts:
		var basis := (contact[0] as Transform3D).affine_inverse().basis
		sorted.call(2,contact,(contact[0] as Transform3D).affine_inverse().origin,maxf(basis.x.length(),basis.z.length())*0.5)
	return result

static func _bucket_of(origin: Vector2, size: float, x: float, z: float) -> int:
	var cells := int(size)
	return clampi(floori(z-origin.y),0,cells-1)*cells+clampi(floori(x-origin.x),0,cells-1)

## The ground kept free under the given props, in the chunk's space:
## [inverse transform, shape, share]. Trunk cores, rock box cores, bushes
## nothing.
static func _solids(props: Array, body: Node3D, catalog: WorldPropCatalog) -> Array:
	var result: Array = []
	var into := body.global_transform.affine_inverse()
	for child: Node3D in props:
		var footprint := child.get_node_or_null("Footprint") as CollisionShape3D
		if footprint==null or footprint.shape==null: continue
		var prop := catalog.by_id(str(child.get_meta("prop_id")))
		var category := str(prop.get("category",""))
		if category=="bush": continue
		var share := TRUNK_CORE if category=="tree" else (1.0 if footprint.shape is CylinderShape3D else ROCK_CORE)
		result.append([(into*child.global_transform*footprint.transform).affine_inverse(),footprint.shape,share])
	return result

## Props standing on the resident chunks round a quadrant (its own and its
## neighbours'), within PROP_REACH of it.
static func _props_near(world: GeneratedWorld, origin: Vector2, size: float) -> Array:
	var result: Array = []
	var area := Rect2(origin,Vector2(size,size)).grow(PROP_REACH)
	var low := ChunkRuntimeCoordinator.coord_for_position(Vector3(area.position.x,0.0,area.position.y))
	var high := ChunkRuntimeCoordinator.coord_for_position(Vector3(area.end.x,0.0,area.end.y))
	for cy in range(low.y,high.y+1):
		for cx in range(low.x,high.x+1):
			var body: Node = world.terrain.get(ChunkRuntimeCoordinator.key_for(ChunkCoord.create(cx,cy)))
			if body==null: continue
			for child: Node in body.get_children():
				if not child.has_meta("prop_id") or not child is Node3D or not (child as Node3D).visible: continue
				var at := (child as Node3D).global_position
				if area.has_point(Vector2(at.x,at.z)): result.append(child)
	return result

## True inside the free ground of a solid (cylinder or box, x/z only).
static func inside_solid(solids: Array, point: Vector3) -> bool:
	for solid: Array in solids:
		var local: Vector3 = (solid[0] as Transform3D)*point
		var shape: Shape3D = solid[1]
		var share: float = solid[2] if solid.size()>2 else 1.0
		if shape is CylinderShape3D:
			if Vector2(local.x,local.z).length()<(shape as CylinderShape3D).radius*share: return true
		elif shape is BoxShape3D:
			var half := (shape as BoxShape3D).size*0.5*share
			if absf(local.x)<half.x and absf(local.z)<half.z: return true
	return false

## The props' contact shadows in the chunk's space: [inverse transform,
## core alpha, rim alpha] (ContactShadow: unit quad, ellipse to its rim).
static func _contacts(props: Array, body: Node3D) -> Array:
	var result: Array = []
	var into := body.global_transform.affine_inverse()
	for child: Node3D in props:
		var shadow := child.get_node_or_null("ContactShadow") as Node3D
		if shadow==null: continue
		var strong := (shadow as ContactShadow).strong
		result.append([(into*shadow.global_transform).affine_inverse(),ContactShadow.STRONG_CORE if strong else ContactShadow.CORE,ContactShadow.STRONG_RIM if strong else ContactShadow.RIM])
	return result

## Colour factor of a tuft rooted at `point` under the props' contact
## shadows (the flat shadow itself is hidden by the tufts), same two steps.
static func _contact_shade(contacts: Array, point: Vector3) -> float:
	var shade := 1.0
	for contact: Array in contacts:
		var local: Vector3 = (contact[0] as Transform3D)*point
		var r := Vector2(local.x,local.z).length()*2.0
		if r<ContactShadow.CORE_RADIUS: shade = minf(shade,1.0-float(contact[1]))
		elif r<ContactShadow.RIM_RADIUS: shade = minf(shade,1.0-float(contact[2]))
	return shade

## Stand zones of the given props: [origin (chunk space), stand].
static func _stand_zones(props: Array, body: Node3D, catalog: WorldPropCatalog) -> Array:
	var result: Array = []
	for child: Node3D in props:
		var stand := stand_of(catalog.by_id(str(child.get_meta("prop_id"))),bool(child.get_meta("flip",false)))
		if not stand.is_empty(): result.append([child.global_position-body.global_position,stand])
	return result

## A prop's stand in metres from its sprite (PropGroundNest.stand), in the
## screen frame round its origin: x right, z toward the camera. {x, z (the
## base's front edge), half (half width), low (prop lower than
## TALL_PROP_METRES)}; empty without a sprite.
static func stand_of(prop: Dictionary, flip: bool) -> Dictionary:
	if prop.is_empty(): return {}
	var key := "%s|%s" % [prop.id,flip]
	if _stands.has(key): return _stands[key]
	var image := _image(prop.texture,flip)
	var result := {}
	if image!=null:
		var ellipse := PropGroundNest.stand(image,prop,flip,1.0)
		if not ellipse.is_empty():
			var pixel: float = prop.pixel_size
			var row := WorldPropScatter.row_metres(prop)
			var anchor: Vector2 = prop.anchor
			var ax: float = image.get_width()-anchor.x if flip else anchor.x
			var depth := _image(prop.get("normal_texture"),flip) if float(prop.get("depth_metres",0.0))>0.0 else null
			result = {"x":(ellipse.cx-ax)*pixel,"front":(ellipse.lowest+1-anchor.y)*row/SCREEN_RISE,
				"half":ellipse.a*pixel,"low":image.get_height()*row<TALL_PROP_METRES,
				"rim":_rim(image,depth,prop,ax,int(ellipse.lowest))}
	_stands[key] = result
	return result

static func _image(texture: Texture2D, flip: bool) -> Image:
	if texture==null: return null
	var image := texture.get_image()
	if image==null: return null
	if image.is_compressed(): image.decompress()
	if flip: image.flip_x()
	return image

## Root points (screen frame, metres: x right, z toward the camera) along
## the sprite's bottom contour, every RIM_PX columns, where the contour
## lies on the ground: under its true point (depth map `depth`, see
## world_prop_wind.gdshader), else on the ground point of its view ray in
## front of the stand's middle.
static func _rim(image: Image, depth: Image, prop: Dictionary, ax: float, lowest: int) -> PackedVector2Array:
	var result := PackedVector2Array()
	var pixel: float = prop.pixel_size
	var row := WorldPropScatter.row_metres(prop)
	var anchor_y: float = (prop.anchor as Vector2).y
	var reach := roundi(RIM_REACH/row)
	for x in range(0,image.get_width(),RIM_PX):
		var bottom := -1
		var at := -1
		for column in range(x,mini(x+RIM_PX,image.get_width())):
			for y in range(image.get_height()-1,-1,-1):
				if image.get_pixel(column,y).a>=PropGroundNest.ALPHA_SOLID:
					if y>bottom:
						bottom = y
						at = column
					break
		if bottom<0: continue
		# The contour's lower edge, sprite metres above the anchor.
		var height := (anchor_y-bottom-1)*row
		var z := -height/SCREEN_RISE
		var alpha := _depth_at(depth,at,bottom)
		if alpha>0.0:
			var point := true_point(prop,alpha,height)
			if point.y>RIM_FLOAT: continue
			z = point.x
		elif lowest-bottom>reach or z<-0.05: continue
		result.append(Vector2((x+RIM_PX*0.5-ax)*pixel,z))
		result.append(Vector2((x+RIM_PX-ax)*pixel,z+RIM_SECOND))
	return result

## The true point of a sprite pixel with depth map alpha `alpha` at quad
## height `height` above the anchor (world_prop_wind.gdshader: its view
## depth is depth_origin - (1 - alpha) * depth_metres in front of the ground
## origin; the quad's rows stand WorldPropScatter.row_metres tall, so that
## point lies on the pixel's view ray): (z toward the camera, height above
## the ground), metres.
static func true_point(prop: Dictionary, alpha: float, height: float) -> Vector2:
	var toward := float(prop.depth_origin)-(1.0-alpha)*float(prop.depth_metres)-height*VIEW_SIN
	return Vector2(VIEW_COS*toward,height+VIEW_SIN*toward)

## Depth map alpha of a texel (outline texels: their farthest neighbour's,
## as world_prop_wind.gdshader); 0 without data.
static func _depth_at(depth: Image, x: int, y: int) -> float:
	if depth==null: return 0.0
	var own := depth.get_pixel(x,y).a
	if own>0.0: return own
	var best := 2.0
	for offset: Vector2i in [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]:
		var at := Vector2i(x,y)+offset
		if at.x<0 or at.y<0 or at.x>=depth.get_width() or at.y>=depth.get_height(): continue
		var next := depth.get_pixel(at.x,at.y).a
		if next>0.0: best = minf(best,next)
	return best if best<=1.0 else 0.0

## True for a tuft at `point` (chunk space) in the front half of a low
## prop's stand: the grass there stays short, so no rock vanishes in it.
static func in_low_stand(stands: Array, point: Vector3) -> bool:
	for zone: Array in stands:
		var stand: Dictionary = zone[1]
		if not bool(stand.low): continue
		var rel := (point-(zone[0] as Vector3)).rotated(Vector3.UP,-CardinalFacing.SCREEN_YAW)
		if absf(rel.x-float(stand.x))>float(stand.half)+STAND_MARGIN: continue
		if rel.z<-0.05 or rel.z>float(stand.front)+STAND_FRONT: continue
		return true
	return false

## Bilinear height inside the grid; NAN on steep or unhit spots.
static func _height_at(grid: PackedFloat32Array, n: int, lx: float, lz: float) -> float:
	var i := clampi(floori(lx),0,n-2)
	var j := clampi(floori(lz),0,n-2)
	var a := grid[j*n+i]
	var b := grid[j*n+i+1]
	var c := grid[(j+1)*n+i]
	var d := grid[(j+1)*n+i+1]
	if is_nan(a) or is_nan(b) or is_nan(c) or is_nan(d): return NAN
	if maxf(maxf(a,b),maxf(c,d))-minf(minf(a,b),minf(c,d))>MAX_RISE: return NAN
	var tx := lx-i
	var tz := lz-j
	return lerpf(lerpf(a,b,tx),lerpf(c,d,tx),tz)

## Smooth value noise in [0, 1] over PATCH_METRES cells (tall-grass
## patches); `corners` caches the corner values over one build.
static func _patch(x: float, z: float, corners: Dictionary = {}) -> float:
	var fx := x/PATCH_METRES
	var fz := z/PATCH_METRES
	var ix := floori(fx)
	var iz := floori(fz)
	var key := Vector2i(ix,iz)
	if not corners.has(key): corners[key] = [_hash(ix,iz,31),_hash(ix+1,iz,31),_hash(ix,iz+1,31),_hash(ix+1,iz+1,31)]
	var c: Array = corners[key]
	var tx := fx-ix
	var tz := fz-iz
	tx = tx*tx*(3.0-2.0*tx)
	tz = tz*tz*(3.0-2.0*tz)
	return lerpf(lerpf(c[0],c[1],tx),lerpf(c[2],c[3],tx),tz)
