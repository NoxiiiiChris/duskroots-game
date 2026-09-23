class_name WorldPixelProjection
extends RefCounted
## Explicit local presentation candidate. Never changes simulation positions.
## Production camera/zoom and rebase-phase ownership are not integrated here.

# Unit isometric axes, stored as literal constants for GDScript's parser.
const RIGHT := Vector3(0.7071067811865476,0,-0.7071067811865476)
const UP := Vector3(-0.408248290463863,0.816496580927726,-0.408248290463863)
const TOWARD := Vector3(0.5773502691896258,0.5773502691896258,0.5773502691896258)
var _native_ppm: int
var _zoom: int

static func create(native_ppm: Variant, integer_zoom: Variant) -> WorldPixelProjection:
	if not WorldContract.integer(native_ppm,8,256) or not WorldContract.integer(integer_zoom,1,4): return null
	var result := WorldPixelProjection.new()
	result._native_ppm = native_ppm
	result._zoom = integer_zoom
	return result

func valid() -> bool:
	return WorldContract.integer(_native_ppm,8,256) and WorldContract.integer(_zoom,1,4)

func pixels_per_metre() -> int:
	return _native_ppm*_zoom if valid() else 0

func camera_size(viewport_height: Variant) -> float:
	if not valid() or not WorldContract.integer(viewport_height,64,8192): return NAN
	return float(viewport_height)/pixels_per_metre()

func screen_plane(point: Vector3) -> Vector2:
	return Vector2(point.dot(RIGHT),point.dot(UP))

func snap_focus(focus: Vector3, origin_pixel_phase: Vector2 = Vector2.ZERO) -> Vector3:
	if not valid() or not focus.is_finite() or focus.length()>8192.0:
		return Vector3(INF,INF,INF)
	if not origin_pixel_phase.is_finite() or origin_pixel_phase.x<0 or origin_pixel_phase.x>=1 or origin_pixel_phase.y<0 or origin_pixel_phase.y>=1:
		return Vector3(INF,INF,INF)
	var ppm := float(pixels_per_metre())
	var pixel := screen_plane(focus)*ppm+origin_pixel_phase
	var snapped := (pixel.round()-origin_pixel_phase)/ppm
	# Apply a small correction instead of reconstructing a large float32 vector.
	var correction := snapped-screen_plane(focus)
	var result := focus+RIGHT*correction.x+UP*correction.y
	var actual := screen_plane(result)*ppm+origin_pixel_phase
	var error := screen_plane(result-focus)*ppm
	# Precision is a precondition, not an excuse to silently drift. A future
	# rebase owner must keep local positions representable at the selected PPM.
	if (actual-actual.round()).abs().x>0.01 or (actual-actual.round()).abs().y>0.01 or error.abs().x>0.51 or error.abs().y>0.51:
		return Vector3(INF,INF,INF)
	return result

func camera_pose(focus: Vector3, distance: float = 30.0, origin_pixel_phase: Vector2 = Vector2.ZERO) -> Transform3D:
	var snapped := snap_focus(focus,origin_pixel_phase)
	if not snapped.is_finite() or not is_finite(distance) or distance<1 or distance>256:
		return Transform3D(Basis.IDENTITY,Vector3(INF,INF,INF))
	return Transform3D(Basis(RIGHT,UP,TOWARD),snapped+TOWARD*distance)
