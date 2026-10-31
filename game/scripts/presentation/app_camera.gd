class_name AppCamera
extends RefCounted
## The application's camera: its fixed isometric angle, the zoom, and how it
## follows the figure. The App owns the camera and its focus; this moves them.

# Equal XYZ components give true orthographic isometry (35.264° elevation).
const OFFSET := Vector3(22,22,22)
# Zoom (user 2026-09-29): scaled with the player's frame (4.2 -> 3.4 m) so
# the Rifthollow keeps its screen size; the world shows 1.24x larger.
const DEFAULT_SIZE := 21.0
const MIN_SIZE := 14.5
const MAX_SIZE := 24.0
const ZOOM_STEP := 1.2
const ZOOM_SMOOTHING := 10.0
## In flight the camera aims this share of the way from the figure down to
## the ground under it (user 2026-10-29: the height stays readable; a third
## after the second play test, the figure nearer the middle) and follows at
## this rate (1/s; twice the ground's, the figure flies fast).
const FLIGHT_GROUND_SHARE := 1.0/3.0
const FLIGHT_FOLLOW_RATE := 9.0

var app: DuskrootApp

func _init(host: DuskrootApp) -> void:
	app = host

func build() -> void:
	app.camera = Camera3D.new()
	app.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	app.camera.size = DEFAULT_SIZE
	app.camera.far = 180.0
	app.add_child(app.camera)
	app.focus = Vector3(0,0,-3)
	place()
	app.camera.make_current()

func place() -> void:
	app.camera.position = app.focus + app.camera_shift + OFFSET
	app.camera.look_at(app.focus+app.camera_shift,Vector3.UP)

func zoom_by(delta_size: float) -> void:
	app.zoom_target = clampf(app.zoom_target+delta_size,MIN_SIZE,MAX_SIZE)

## One frame's follow of the figure, in play only.
func follow(delta: float) -> void:
	var player := app.player
	var camera := app.camera
	# The camera follows the figure where it is drawn (PhysicsRate).
	var drawn := player.get_global_transform_interpolated().origin
	var aim := drawn
	var flying: bool = player.flight.active and not is_nan(player.flight.ground_y)
	if flying: aim.y = lerpf(drawn.y,player.flight.ground_y,FLIGHT_GROUND_SHARE)
	app.focus = app.focus.lerp(aim+Vector3(0,0,-1),1.0-exp(-(FLIGHT_FOLLOW_RATE if flying else 4.5)*delta))
	var ult_framing := UltFraming.of(app,false)
	if app.riftweave!=null and app.riftweave.framing.active():
		# The Rissgeflecht frames the figure: its zoom and a shift, in steps.
		camera.size = app.riftweave.framing.size(app.zoom_target)
		var axes := camera.global_transform.basis
		app.camera_shift = app.riftweave.framing.shift(axes.x,axes.y,camera.size,drawn,app.focus)
	elif ult_framing!=null and ult_framing.active():
		# An ult's moment keeps its whole spell in the picture (UltFraming).
		var view := app.get_viewport().get_visible_rect().size
		var axes := camera.global_transform.basis
		ult_framing.frame(app.zoom_target,axes.x,axes.y,app.focus,view.x/maxf(view.y,1.0))
		camera.size = ult_framing.size if ult_framing.active() else app.zoom_target
		app.camera_shift = ult_framing.shift
	else:
		camera.size = lerpf(camera.size,app.zoom_target,1.0-exp(-ZOOM_SMOOTHING*delta))
		app.camera_shift = Vector3.ZERO
	place()
