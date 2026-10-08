class_name GroundCoverProps
extends RefCounted
## How props shape the standing ground cover (GroundCover, user 2026-09-28):
## each prop from its own sprite and collision shape. The ground stays free
## only inside a trunk or a rock's core (bushes hang into the cover); a rim
## of tufts roots along each prop's own bottom contour at its true depth and
## is drawn a little nearer along the view ray, so it grows over roots and a
## bush's or rock's bottom edge like cover in front of it; in a low prop's
## stand the cover stays short, so no rock vanishes in it. Props' contact
## shadows are baked into the tufts' colour.

## Share of a rock's collision box kept free: its middle only. Rocks take
## their true depth all over (world_prop_wind.gdshader), so tufts inside
## the rock stay hidden behind it and grass grows up to its real outline
## (the box is coarse: bays between chunks are open ground). Trees keep only
## the trunk's core free (their collision circle spans the roots, grass
## grows between).
const ROCK_CORE := 0.5
const TRUNK_CORE := 0.45
## Share of a round footprint and of paving kept free: all of it.
const WHOLE := 1.0
## Props this far outside a quadrant still shape its cover (stands reach
## across chunk borders).
const PROP_REACH := 4.0
## A prop's ground shapes are its CollisionShape3D children named with this
## prefix (WorldPropScatter's "Footprint"; a gate's second leg "Footprint2"),
## cylinders and boxes only.
const FOOTPRINT_PREFIX := "Footprint"
## A prop's contact shadows are its children named with this prefix (one
## under each leg of an arch).
const CONTACT_PREFIX := "ContactShadow"
## Props whose footprint is paving lying on the ground (a ruin's plaza) join
## this group. No cover grows through paving (user rule 2026-09-29 for built
## floors, here for world props): no tuft, rim or layer on the footprint, no
## tussock round the prop, and an actor on it stands in no cover.
const PAVED_GROUP := "cover_paved"
## Stand zone (short grass round a low prop): past the base's half width
## and in front of its front edge.
const STAND_MARGIN := 0.2
const STAND_FRONT := 0.15
## A low stand starts this far behind the prop's origin (m).
const STAND_BEHIND := 0.05
## A tussock reaches this many half widths behind the origin.
const TUSSOCK_BACK := 0.6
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
## A point moved d toward the camera rises d*SCREEN_RISE on the same pixel.
const SCREEN_RISE := 0.70710678
## Sine and cosine of the view's elevation (iso camera, 35.26 deg).
const VIEW_SIN := CardinalFacing.VIEW_SIN
const VIEW_COS := CardinalFacing.VIEW_COS

## The props' solids, stands and contact shadows sorted into 1 m
## buckets over the area (chunk space `from`): [[solids], [stands],
## [contacts]] per bucket, each element in every bucket its reach touches.
static func buckets(from: Vector2, size: float, solid_list: Array, stands: Array, contact_list: Array) -> Array:
	var cells := int(size)
	var result: Array = []
	for index in range(cells*cells): result.append([[],[],[]])
	var sorted := func(kind: int, element: Array, centre: Vector3, reach: float) -> void:
		var low := Vector2i(floori(centre.x-reach-from.x),floori(centre.z-reach-from.y))
		var high := Vector2i(floori(centre.x+reach-from.x),floori(centre.z+reach-from.y))
		for j in range(maxi(low.y,0),mini(high.y,cells-1)+1):
			for i in range(maxi(low.x,0),mini(high.x,cells-1)+1):
				(result[j*cells+i][kind] as Array).append(element)
	for solid: Array in solid_list:
		sorted.call(0,solid,(solid[0] as Transform3D).affine_inverse().origin,_reach(solid[1])*float(solid[2]))
	for zone: Array in stands:
		var stand: Dictionary = zone[1]
		sorted.call(1,zone,zone[0],absf(float(stand.x))+float(stand.half)*(1.0+TUSSOCK_BACK)+STAND_MARGIN+absf(float(stand.front))+STAND_FRONT+STAND_BEHIND)
	for contact: Array in contact_list:
		var basis := (contact[0] as Transform3D).affine_inverse().basis
		sorted.call(2,contact,(contact[0] as Transform3D).affine_inverse().origin,maxf(basis.x.length(),basis.z.length())*0.5)
	return result

static func bucket_of(origin: Vector2, size: float, x: float, z: float) -> int:
	var cells := int(size)
	return clampi(floori(z-origin.y),0,cells-1)*cells+clampi(floori(x-origin.x),0,cells-1)

## The ground kept free under the given props, in the chunk's space:
## [inverse transform, shape, share]. Trunk cores, rock box cores, bushes
## nothing; paved props are kept whole by paving().
static func solids(props: Array, body: Node3D, catalog: WorldPropCatalog) -> Array:
	var result: Array = []
	var into := body.global_transform.affine_inverse()
	for child: Node3D in props:
		if child.is_in_group(PAVED_GROUP): continue
		var shapes := footprints(child)
		if shapes.is_empty(): continue
		var category := str(catalog.by_id(str(child.get_meta("prop_id"))).get("category",""))
		if category=="bush": continue
		for footprint: CollisionShape3D in shapes:
			var share := TRUNK_CORE if category=="tree" else (WHOLE if footprint.shape is CylinderShape3D else ROCK_CORE)
			result.append([(into*child.global_transform*footprint.transform).affine_inverse(),footprint.shape,share])
	return result

## A prop's ground shapes (FOOTPRINT_PREFIX).
static func footprints(prop: Node) -> Array[CollisionShape3D]:
	var result: Array[CollisionShape3D] = []
	for child: Node in prop.get_children():
		var footprint := child as CollisionShape3D
		if footprint==null or not str(footprint.name).begins_with(FOOTPRINT_PREFIX): continue
		if footprint.shape is CylinderShape3D or footprint.shape is BoxShape3D: result.append(footprint)
	return result

## The paving (PAVED_GROUP) that reaches the square area from `from` of
## `span` m, as solids kept free whole, in the chunk's space. Read from the
## group, not from props_near: a plaza is wider than PROP_REACH, and both
## quadrants at a shared edge must see it.
static func paving(tree: SceneTree, body: Node3D, from: Vector2, span: float) -> Array:
	var result: Array = []
	var into := body.global_transform.affine_inverse()
	var area := Rect2(from,Vector2(span,span))
	for prop: Node3D in _paved(tree):
		for footprint: CollisionShape3D in footprints(prop):
			var placed := prop.global_transform*footprint.transform
			if area.grow(_reach(footprint.shape)).has_point(Vector2(placed.origin.x,placed.origin.z)): result.append([(into*placed).affine_inverse(),footprint.shape,WHOLE])
	return result

## True when a world position lies on paving (x/z only: paving lies on the
## ground, so nothing stands above or below it).
static func on_paving(tree: SceneTree, position: Vector3) -> bool:
	for prop: Node3D in _paved(tree):
		for footprint: CollisionShape3D in footprints(prop):
			if _inside((prop.global_transform*footprint.transform).affine_inverse()*position,footprint.shape,WHOLE): return true
	return false

## The paved props that stand in the world (a dissolved prop is hidden).
static func _paved(tree: SceneTree) -> Array[Node3D]:
	var result: Array[Node3D] = []
	for prop: Node in tree.get_nodes_in_group(PAVED_GROUP):
		if prop is Node3D and (prop as Node3D).visible: result.append(prop)
	return result

## A shape's reach from its centre on the ground (m).
static func _reach(shape: Shape3D) -> float:
	return (shape as CylinderShape3D).radius if shape is CylinderShape3D else Vector2((shape as BoxShape3D).size.x,(shape as BoxShape3D).size.z).length()*0.5

## Props standing on the resident chunks round a quadrant (its own and its
## neighbours'), within PROP_REACH of it.
static func props_near(world: GeneratedWorld, origin: Vector2, size: float) -> Array:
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
				# Water plants stand in water or on its bare bank: no stand, no rim.
				if child.has_meta(WorldPropField.WATER_META): continue
				var at := (child as Node3D).global_position
				if area.has_point(Vector2(at.x,at.z)): result.append(child)
	return result

## True inside the free ground of a solid (cylinder or box, x/z only).
static func inside_solid(solid_list: Array, point: Vector3, margin := 0.0) -> bool:
	for solid: Array in solid_list:
		if _inside((solid[0] as Transform3D)*point,solid[1],solid[2],margin): return true
	return false

## True when a point in a shape's own space lies inside `share` of it grown
## by `margin` metres (cylinder or box, x/z only).
static func _inside(local: Vector3, shape: Shape3D, share: float, margin := 0.0) -> bool:
	if shape is CylinderShape3D: return Vector2(local.x,local.z).length()<(shape as CylinderShape3D).radius*share+margin
	if shape is BoxShape3D:
		var half := (shape as BoxShape3D).size*0.5*share
		return absf(local.x)<half.x+margin and absf(local.z)<half.z+margin
	return false

## The props' contact shadows in the chunk's space: [inverse transform,
## core alpha, rim alpha] (ContactShadow: unit quad, ellipse to its rim).
static func contacts(props: Array, body: Node3D) -> Array:
	var result: Array = []
	var into := body.global_transform.affine_inverse()
	for child: Node3D in props:
		for shadow: ContactShadow in contact_shadows(child):
			result.append([(into*shadow.global_transform).affine_inverse(),ContactShadow.STRONG_CORE if shadow.strong else ContactShadow.CORE,ContactShadow.STRONG_RIM if shadow.strong else ContactShadow.RIM])
	return result

## A prop's contact shadows (CONTACT_PREFIX).
static func contact_shadows(prop: Node) -> Array[ContactShadow]:
	var result: Array[ContactShadow] = []
	for child: Node in prop.get_children():
		if child is ContactShadow and str(child.name).begins_with(CONTACT_PREFIX): result.append(child)
	return result

## Colour factor of a tuft rooted at `point` under the props' contact
## shadows (the flat shadow itself is hidden by the tufts), same two steps.
static func contact_shade(contact_list: Array, point: Vector3) -> float:
	var shade := 1.0
	for contact: Array in contact_list:
		var local: Vector3 = (contact[0] as Transform3D)*point
		var r := Vector2(local.x,local.z).length()*2.0
		if r<ContactShadow.CORE_RADIUS: shade = minf(shade,1.0-float(contact[1]))
		elif r<ContactShadow.RIM_RADIUS: shade = minf(shade,1.0-float(contact[2]))
	return shade

## Stand zones of the given props: [origin (chunk space), stand].
static func stand_zones(props: Array, body: Node3D, catalog: WorldPropCatalog) -> Array:
	var result: Array = []
	for child: Node3D in props:
		# Paving lies flat: no base to grow a tussock round.
		if child.is_in_group(PAVED_GROUP): continue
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
		if bool(zone[1].low) and _in_stand(zone,point,STAND_BEHIND): return true
	return false

## True for a tuft at `point` (chunk space) in any prop's tussock: its stand
## plus TUSSOCK_BACK half widths behind it. Cover always grows there, on free
## ground and in clearings too (user 2026-09-29: a tussock round every prop's
## foot, so nothing stands pasted on bare ground).
static func in_tussock(stands: Array, point: Vector3) -> bool:
	for zone: Array in stands:
		if _in_stand(zone,point,float(zone[1].half)*TUSSOCK_BACK): return true
	return false

## True for `point` inside a stand zone ([origin, stand]) reaching `behind`
## metres behind its origin (screen frame).
static func _in_stand(zone: Array, point: Vector3, behind: float) -> bool:
	var stand: Dictionary = zone[1]
	var rel := (point-(zone[0] as Vector3)).rotated(Vector3.UP,-CardinalFacing.SCREEN_YAW)
	if absf(rel.x-float(stand.x))>float(stand.half)+STAND_MARGIN: return false
	return rel.z>=-behind and rel.z<=float(stand.front)+STAND_FRONT
