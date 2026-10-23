class_name CombatAim
extends RefCounted
## Where an attack is aimed (spells improvement plan, package 2; user
## 2026-10-21: the creature under the cursor plus a few pixels of snap is the
## target, and the same pick serves the hover, an ult's lock and the hit
## marker; an attack no longer lands behind a creature or a prop, or inside a
## wall). Along the camera's ray through a screen point (the pointer, or where
## the pad's reticle lies on screen):
##   * a creature the ray passes within its radius plus SNAP_PX, its body
##     taken as an upright segment from its feet (a flier's at its altitude)
##     as tall as its collision capsule, and not behind what the ray meets
##     first: the one nearest the ray;
##   * else the first surface the ray meets (ground, structures, props, cliff
##     walls; what the cutaway hides is passed through by `ray`), its point
##     on the ground there: a wall face counts as the ground at its foot in
##     front of it, a prop as the ground under it.
## What is seen is picked, never what is solid for a flight: a spell still
## ends at the first solid on its own way. Aim only, no outcome: the authority
## decides every cast and every hit.

## How far beside a creature's body the pointer still picks it (screen px).
const SNAP_PX := 6.0
## A body without a capsule of its own is picked as tall as this (m).
const DEFAULT_HEIGHT_M := 1.2
## How far the pointer's ray reaches (m), as the build aim's.
const RAY_M := 200.0
## What the ray meets: ground, structures and their pieces, props, cliff walls.
const SURFACE_MASK := PhysicsLayers.GROUND|PhysicsLayers.STRUCTURES|PhysicsLayers.SOLID_PROPS|PhysicsLayers.CLIFFS
## What counts as the ground under an aimed point (props and walls do not).
const GROUND_MASK := PhysicsLayers.GROUND|PhysicsLayers.STRUCTURES
## A face whose normal points up less than this is a wall.
const WALL_NORMAL_Y := 0.5
## A wall's foot: this far out in front of its face, looked for this far down (m).
const FOOT_OUT_M := 0.2
const FOOT_BELOW_M := 30.0
## The ground under an aimed point is looked for from this far above it (m).
const GROUND_ABOVE_M := 0.05

## The aim through `screen` (viewport pixels) of `camera`: {"ok": false}
## without one, else {"ok": true, "point": where the attack goes (a
## creature's feet, or the ground there), "surface": what the ray met (the
## creature's feet for a creature), "body": the creature or null}. `ray` is
## the cutaway-aware Callable(from, motion, mask) -> Dictionary of the build
## aim; `caster` (and whom it spares) is never picked.
static func pick(camera: Camera3D, screen: Vector2, caster: Node3D, ray: Callable) -> Dictionary:
	if camera==null or not camera.is_inside_tree() or not screen.is_finite() or not ray.is_valid(): return {"ok":false}
	var from := camera.project_ray_origin(screen)
	var along := camera.project_ray_normal(screen)
	var met: Variant = ray.call(from,along*RAY_M,SURFACE_MASK)
	var hit: Dictionary = met if met is Dictionary else {}
	var reach := RAY_M if hit.is_empty() else from.distance_to(hit.position)
	var body := _body_on(camera,from,along,reach,caster)
	if body!=null: return {"ok":true,"point":body.global_position,"surface":body.global_position,"body":body}
	if hit.is_empty(): return {"ok":false}
	return {"ok":true,"point":ground_of(hit,ray),"surface":hit.position,"body":null}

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
static func height_of(body: Node3D) -> float:
	for child: Node in body.get_children():
		var shape := child as CollisionShape3D
		if shape!=null and shape.shape is CapsuleShape3D:
			var capsule := shape.shape as CapsuleShape3D
			return maxf(shape.global_position.y+capsule.height*0.5-body.global_position.y,capsule.radius*2.0)
	return DEFAULT_HEIGHT_M

## The creature the ray passes nearest within its radius plus the snap and
## not farther than `reach` (what the ray met first) plus its radius, or null.
## A creature the views hide (CutawayPieces: its ground cut away; it keeps
## `visible`, only its render layers go) is not there to pick.
static func _body_on(camera: Camera3D, from: Vector3, along: Vector3, reach: float, caster: Node3D) -> Node3D:
	var pixels := DamageNumbers.pixels_per_metre(camera.get_viewport())
	var snap := SNAP_PX/pixels if pixels>0.0 else 0.0
	var cut := CutawayGlobals.active
	var best: Node3D = null
	var best_gap := INF
	for node: Node in camera.get_tree().get_nodes_in_group(ActorContact.GROUP):
		var body := node as Node3D
		if body==null or body==caster or body.is_queued_for_deletion() or not body.is_visible_in_tree(): continue
		if cut and CutawayPieces.cut(body.global_position): continue
		if body.has_method("spared_by") and body.spared_by(caster): continue
		var radius := float(body.get_meta(ActorContact.RADIUS_META,0.0))
		var lifted: Variant = body.get("altitude")
		var foot := body.global_position+Vector3.UP*(float(lifted) if lifted is float else 0.0)
		var closest := Geometry3D.get_closest_points_between_segments(from,from+along*RAY_M,foot,foot+Vector3.UP*height_of(body))
		var gap := closest[0].distance_to(closest[1])-radius
		if gap>snap or from.distance_to(closest[0])>reach+radius: continue
		if gap<best_gap:
			best_gap = gap
			best = body
	return best
