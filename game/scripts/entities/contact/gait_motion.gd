class_name GaitMotion
extends RefCounted
## The motion data a Blender-pipeline figure brings with its sprites
## (library.json: feet_m, travel_m, travel_side_m; user 2026-10-01: planted
## feet), read in the world: where a point beside the figure lies on the
## ground as its sprite shows it, how far the body moves with a pose, where
## its feet are. Shared by everything that walks (AncientActor, GaitWalker).

## Where the figure's ground centre lies (library.json ground_anchor: what
## feet_m is measured from) when its sprite stands at `origin` on its pivot
## (library.json pivot: one in every direction, user 2026-10-02, so the feet
## keep their place on the ground through a turn): the rows between the two
## are ground behind the pivot.
static func ground_centre(data: Dictionary, origin: Vector3) -> Vector3:
	var rows := float(data.pivot[1])-float(data.ground_anchor[1])
	return origin+CardinalFacing.screen_to_world(Vector2(0.0,-rows*float(data.pixel_size)/CardinalFacing.VIEW_SIN))

## World metres on the ground per metre of depth a sprite shows: the sprites
## are rendered at a flatter angle (library.json camera_elevation_deg) than
## the game's view, so a stride toward or away from the camera covers less
## ground and the feet stay planted on screen in every direction.
static func depth_share(camera_elevation_deg: float) -> float:
	return sin(deg_to_rad(camera_elevation_deg))/CardinalFacing.VIEW_SIN

## Where a point `left` m to the figure's left and `forward` m ahead of its
## ground centre lies in the world, as its sprite shows it facing `facing`.
static func ground_offset(facing: String, left: float, forward: float, share: float) -> Vector3:
	var ahead := OctantFacing.screen_vector(facing)
	var screen := ahead*forward+Vector2(ahead.y,-ahead.x)*left
	return CardinalFacing.screen_to_world(Vector2(screen.x,screen.y*share))

## World metres the body moves per metre its planted foot slides in the
## sprite, walking along `facing`.
static func gain(facing: String, share: float) -> float:
	var ahead := OctantFacing.screen_vector(facing)
	return Vector2(ahead.x,ahead.y*share).length()

## The feet of one pose (feet_m[clip][pose]: per foot [left, forward, up])
## round `origin`: world places on the ground plane with each foot's height
## above the ground in y, as ActorFeet takes them.
static func foot_spots(feet: Array, facing: String, origin: Vector3, share: float) -> Array[Vector3]:
	var spots: Array[Vector3] = []
	for foot: Array in feet:
		var offset := ground_offset(facing,float(foot[0]),float(foot[1]),share)
		spots.append(Vector3(origin.x+offset.x,float(foot[2]),origin.z+offset.z))
	return spots

## Stride metres a clip travels forward (0 for a clip without travel).
static func clip_travel(data: Dictionary, clip: String) -> float:
	return data.travel_m.get(clip,[]).reduce(func(sum: float, metres: Variant) -> float: return sum+float(metres),0.0)

## (to its right, forward) stride metres the body moves when `pose` of
## `clip` ends, so its planted foot stays put.
static func pose_travel(data: Dictionary, clip: String, pose: int) -> Vector2:
	if not data.travel_m.has(clip): return Vector2.ZERO
	var sides: Array = data.get("travel_side_m",{}).get(clip,[])
	return Vector2(float(sides[pose]) if pose<sides.size() else 0.0,float(data.travel_m[clip][pose]))
