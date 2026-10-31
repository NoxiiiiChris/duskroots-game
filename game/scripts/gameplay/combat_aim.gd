class_name CombatAim
extends RefCounted
## Where an attack is aimed (spells improvement plan, package 2; user
## 2026-10-21: the creature under the cursor plus a few pixels of snap is the
## target, and the same pick serves the hover, an ult's lock and the hit
## marker; an attack no longer lands behind a creature or a prop, or inside a
## wall). Along the camera's ray through a screen point (the pointer, or where
## the pad's reticle lies on screen):
##   * a creature whose drawn figure lies within SNAP_PX of the point (user
##     2026-10-24: the creature as it is drawn, not its small body; the one
##     already picked within KEEP_PX, so it does not flicker as it moves), and
##     not behind what the ray meets first: the nearest, the front one of two
##     under the point. Its figure is the cell its frame fills on its canvas
##     (a sheet's frame, SheetFrame) or the whole canvas; a body without a
##     sprite is taken as an upright segment from its feet (a flier's at its
##     altitude) as tall as its collision capsule;
##   * else the first surface the ray meets (ground, structures, props, cliff
##     walls; what the cutaway hides is passed through by `ray`): a floor
##     there, a wall face there itself (user 2026-10-24: pointing up a wall
##     the aim climbs it to its edge, no jump), a prop's ground under it;
##     "ground" gives the floor for a spell that lies on it (a wall's foot in
##     front of its face).
## What is seen is picked, never what is solid for a flight: a spell still
## ends at the first solid on its own way. Aim only, no outcome: the authority
## decides every cast and every hit.

## How far beside a creature's drawn figure the pointer picks it, and keeps
## one already picked (screen px).
const SNAP_PX := 6.0
const KEEP_PX := 12.0
## A body without a capsule of its own is picked as tall as this (m).
const DEFAULT_HEIGHT_M := 1.2
## How far the pointer's ray reaches (m), as the build aim's.
const RAY_M := 200.0
## What the ray meets: ground, structures and their pieces, props, cliff walls.
const SURFACE_MASK := PhysicsLayers.GROUND|PhysicsLayers.STRUCTURES|PhysicsLayers.SOLID_PROPS|PhysicsLayers.CLIFFS
## What counts as the ground under an aimed point (props and walls do not).
const GROUND_MASK := PhysicsLayers.GROUND|PhysicsLayers.STRUCTURES
## Whose steep faces are walls aimed at where they are met (props are not).
const WALL_MASK := PhysicsLayers.GROUND|PhysicsLayers.STRUCTURES|PhysicsLayers.CLIFFS
## A face whose normal points up less than this is a wall.
const WALL_NORMAL_Y := 0.5
## A wall's foot: this far out in front of its face, looked for this far down (m).
const FOOT_OUT_M := 0.2
const FOOT_BELOW_M := 30.0
## The ground under an aimed point is looked for from this far above it (m).
const GROUND_ABOVE_M := 0.05

## The aim through `screen` (viewport pixels) of `camera`: {"ok": false}
## without one, else {"ok": true, "point": where the attack goes (a
## creature's feet, a floor, a wall face, a prop's ground), "ground": the
## floor there (a wall's foot), "surface": what the ray met (the creature's
## feet for a creature), "body": the creature or null}. `ray` is the
## cutaway-aware Callable(from, motion, mask) -> Dictionary of the build aim;
## `caster` (and whom it spares) is never picked; `keep`, picked before, is
## kept within KEEP_PX.
static func pick(camera: Camera3D, screen: Vector2, caster: Node3D, ray: Callable, keep: Node3D = null) -> Dictionary:
	if camera==null or not camera.is_inside_tree() or not screen.is_finite() or not ray.is_valid(): return {"ok":false}
	var from := camera.project_ray_origin(screen)
	var along := camera.project_ray_normal(screen)
	var met: Variant = ray.call(from,along*RAY_M,SURFACE_MASK)
	var hit: Dictionary = met if met is Dictionary else {}
	var reach := RAY_M if hit.is_empty() else from.distance_to(hit.position)
	var body := _body_on(camera,screen,from,along,reach,caster,keep)
	if body!=null: return {"ok":true,"point":body.global_position,"ground":body.global_position,"surface":body.global_position,"body":body}
	if hit.is_empty(): return {"ok":false}
	return {"ok":true,"point":point_of(hit,ray),"ground":ground_of(hit,ray),"surface":hit.position,"body":null}

## Where an attack aimed at the surface `hit` goes: a floor or a wall face
## where it was met, the ground under a prop (ground_of).
static func point_of(hit: Dictionary, ray: Callable) -> Vector3:
	var normal: Vector3 = hit.get("normal",Vector3.UP)
	var collider := hit.get("collider") as CollisionObject3D
	if normal.y<WALL_NORMAL_Y and collider!=null and collider.collision_layer&WALL_MASK!=0: return hit.position
	return ground_of(hit,ray)

## The ground an aimed surface `hit` stands for: a floor itself, the floor
## at a wall's foot in front of it, the ground under a prop; the hit's own
## point where none is found.
static func ground_of(hit: Dictionary, ray: Callable) -> Vector3:
	var at: Vector3 = hit.position
	var normal: Vector3 = hit.get("normal",Vector3.UP)
	var collider := hit.get("collider") as CollisionObject3D
	var ground := collider!=null and collider.collision_layer&GROUND_MASK!=0
	if normal.y>=WALL_NORMAL_Y and ground: return at
	var start := at+Vector3.UP*GROUND_ABOVE_M
	if normal.y<WALL_NORMAL_Y:
		var out := Vector3(normal.x,0.0,normal.z)
		if out.length_squared()>0.0: start += out.normalized()*FOOT_OUT_M
	var below: Variant = ray.call(start,Vector3.DOWN*FOOT_BELOW_M,GROUND_MASK)
	return below.position if below is Dictionary and not (below as Dictionary).is_empty() else at

## How tall `body` is picked (m): the top of its collision capsule over its
## feet, DEFAULT_HEIGHT_M without one.
static func height_of(body: Object) -> float:
	if not body is Node: return DEFAULT_HEIGHT_M
	for child: Node in (body as Node).get_children():
		var shape := child as CollisionShape3D
		if shape!=null and shape.shape is CapsuleShape3D:
			var capsule := shape.shape as CapsuleShape3D
			return maxf(shape.global_position.y+capsule.height*0.5-body.global_position.y,capsule.radius*2.0)
	return DEFAULT_HEIGHT_M

## The creature picked through `screen`: its drawn figure within SNAP_PX of
## the point (`keep` within KEEP_PX), not behind what the ray met first
## (`reach` along it, beyond its radius); the nearest, the front one of two
## under the point; null without one. A creature the views hide
## (CutawayPieces: its ground cut away; it keeps `visible`, only its render
## layers go) is not there to pick.
static func _body_on(camera: Camera3D, screen: Vector2, from: Vector3, along: Vector3, reach: float, caster: Node3D, keep: Node3D) -> Node3D:
	var pixels := DamageNumbers.pixels_per_metre(camera.get_viewport())
	var cut := CutawayGlobals.active
	var best: Object = null
	var best_gap := INF
	var best_depth := INF
	for body: Object in WorldImpacts.targets(camera.get_tree()):
		if body==null or body==caster or body.is_queued_for_deletion() or not body.is_visible_in_tree(): continue
		if cut and CutawayPieces.cut(body.global_position): continue
		if body.has_method("spared_by") and body.spared_by(caster): continue
		var radius := float(body.get_meta(ActorContact.RADIUS_META,0.0))
		var foot := _foot(body)
		var depth := (foot+Vector3.UP*height_of(body)*0.5-from).dot(along)
		if depth-radius>reach: continue
		var gap := _figure_gap(camera,screen,body)
		if is_nan(gap):
			# No sprite: its body as an upright segment, the gap in screen pixels.
			var closest := Geometry3D.get_closest_points_between_segments(from,from+along*RAY_M,foot,foot+Vector3.UP*height_of(body))
			gap = (closest[0].distance_to(closest[1])-radius)*pixels if pixels>0.0 else INF
		if gap>(KEEP_PX if body==keep else SNAP_PX): continue
		if gap<best_gap or (gap==best_gap and depth<best_depth):
			best_gap = gap
			best_depth = depth
			best = body
	return WorldImpacts.found(best) if best!=null else null

## Its feet, a flier's at its altitude.
static func _foot(body: Object) -> Vector3:
	var lifted: Variant = body.get("altitude")
	return body.global_position+Vector3.UP*(float(lifted) if lifted is float else 0.0)

## How far `screen` lies from `body`'s drawn figure (px, 0 inside it), NAN
## without a sprite showing a frame.
static func _figure_gap(camera: Camera3D, screen: Vector2, body: Object) -> float:
	var figure: Variant = figure_rect(camera,body)
	if not figure is Rect2: return NAN
	var rect: Rect2 = figure
	var outside := Vector2(maxf(maxf(rect.position.x-screen.x,0.0),screen.x-rect.end.x),maxf(maxf(rect.position.y-screen.y,0.0),screen.y-rect.end.y))
	return outside.length()

## The rect `body`'s drawn figure covers on screen (viewport pixels), or null
## without a sprite showing a frame: the cell its frame fills on its canvas
## (SheetFrame), the whole canvas for a frame of its own.
static func figure_rect(camera: Camera3D, body: Object) -> Variant:
	var sprite := _sprite_of(body)
	if sprite==null or not sprite.is_visible_in_tree(): return null
	var shown: Texture2D = FrameReader.shown_by(sprite) if sprite is AnimatedSprite3D else sprite.shown()
	if shown==null: return null
	var canvas := Vector2(shown.get_size())
	var cell := Rect2(Vector2.ZERO,canvas)
	if shown is SheetFrame: cell = Rect2(Vector2((shown as SheetFrame).at),Vector2((shown as SheetFrame).region.size))
	if sprite.flip_h: cell.position.x = canvas.x-cell.end.x
	if sprite.flip_v: cell.position.y = canvas.y-cell.end.y
	# A canvas texel (x, y) lies at (x, canvas.y - y) sprite pixels from its
	# corner (y up), shifted by the offset (and half the canvas when centred).
	var shift: Vector2 = sprite.offset-(canvas*0.5 if sprite.centered else Vector2.ZERO)
	var scale: Vector3 = sprite.global_basis.get_scale()
	var pixel: float = sprite.pixel_size
	var place: Vector3 = sprite.global_position
	var across := Vector3.RIGHT
	var up := Vector3.UP
	match sprite.billboard:
		BaseMaterial3D.BILLBOARD_FIXED_Y:
			var right := camera.global_basis.x
			across = Vector3(right.x,0.0,right.z).normalized()
		BaseMaterial3D.BILLBOARD_ENABLED:
			across = camera.global_basis.x
			up = camera.global_basis.y
		_:
			across = sprite.global_basis.x.normalized()
			up = sprite.global_basis.y.normalized()
	var low := Vector2.INF
	var high := -Vector2.INF
	for corner: Vector2 in [cell.position,cell.end]:
		var local := Vector2(corner.x,canvas.y-corner.y)+shift
		var at := place+across*(local.x*pixel*scale.x)+up*(local.y*pixel*scale.y)
		var on := camera.unproject_position(at)
		low = low.min(on)
		high = high.max(on)
	return Rect2(low,high-low)

## What `body` is drawn with, read by a sprite's names: its `visual` (a sprite,
## or a data fish's FishPicture), else its first animated sprite.
static func _sprite_of(body: Object) -> Object:
	var visual: Variant = body.get("visual")
	if visual is AnimatedSprite3D or visual is FishPicture: return visual
	if not body is Node: return null
	for child: Node in (body as Node).get_children():
		if child is AnimatedSprite3D: return child
	return null
